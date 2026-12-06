# Routing HTTP vault

function Get-LanIpAddress {
    try {
        $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
            Sort-Object RouteMetric | Select-Object -First 1
        if ($route) {
            $addr = Get-NetIPAddress -InterfaceIndex $route.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
                Select-Object -First 1
            if ($addr -and $addr.IPAddress) { return $addr.IPAddress }
        }
    } catch { }
    return '127.0.0.1'
}

function Get-JsonBody {
    param($Request)
    $text = Read-BodyText -Request $Request
    if (-not $text.Trim()) { return $null }
    return ($text | ConvertFrom-Json)
}

function Invoke-VaultRoute {
    param($Request, $Stream, [string]$Root, [int]$Port)

    $method = $Request.Method
    $path = $Request.Path

    try {
        if ($path -eq '/api/info') {
            Send-JsonResponse -Stream $Stream -Data @{ ip = Get-LanIpAddress; port = $Port; hostname = $env:COMPUTERNAME; version = '1.0.0' }
            return
        }

        if ($path -eq '/api/entries' -and $method -eq 'GET') {
            Send-JsonResponse -Stream $Stream -Data @{ ok = $true; entries = @(Get-VaultEntries | ForEach-Object { @{ id = $_.id; title = $_.title; username = $_.username; note = $_.note; created = $_.created } }) }
            return
        }

        if ($path -eq '/api/entries' -and $method -eq 'POST') {
            $payload = Get-JsonBody -Request $Request
            try {
                $entry = Add-VaultEntry -Pin ([string]$payload.pin) -Title ([string]$payload.title) -Username ([string]$payload.username) -Note ([string]$payload.note) -Secret ([string]$payload.secret)
                Send-JsonResponse -Stream $Stream -Data @{ ok = $true; entry = $entry }
            } catch {
                Send-JsonResponse -Stream $Stream -StatusCode 400 -Data @{ ok = $false; message = $_.Exception.Message }
            }
            return
        }

        if ($path -eq '/api/entries/reveal' -and $method -eq 'POST') {
            $payload = Get-JsonBody -Request $Request
            try {
                $secret = Get-VaultSecret -Pin ([string]$payload.pin) -Id ([string]$payload.id)
                Send-JsonResponse -Stream $Stream -Data @{ ok = $true; secret = $secret }
            } catch {
                $msg = $_.Exception.Message
                $code = 400
                if ($msg -eq 'PIN salah') { $code = 401 }
                Send-JsonResponse -Stream $Stream -StatusCode $code -Data @{ ok = $false; message = $msg }
            }
            return
        }

        if ($path -eq '/api/entries' -and $method -eq 'DELETE') {
            $pin = ''
            $id = ''
            if ($Request.Query.ContainsKey('pin')) { $pin = [string]$Request.Query['pin'] }
            if ($Request.Query.ContainsKey('id')) { $id = [string]$Request.Query['id'] }
            try {
                Remove-VaultEntry -Pin $pin -Id $id
                Send-JsonResponse -Stream $Stream -Data @{ ok = $true }
            } catch {
                $code = 400
                if ($_.Exception.Message -eq 'PIN salah') { $code = 401 }
                Send-JsonResponse -Stream $Stream -StatusCode $code -Data @{ ok = $false; message = $_.Exception.Message }
            }
            return
        }

        # ---------- static ----------
        if ($path -eq '/') { $path = '/index.html' }
        if ($path -match '\.\.') {
            Send-JsonResponse -Stream $Stream -StatusCode 400 -Data @{ ok = $false; message = 'Path tidak valid' }
            return
        }
        $relative = $path.TrimStart('/') -replace '/', [System.IO.Path]::DirectorySeparatorChar
        $full = Join-Path (Join-Path $Root 'public') $relative
        if (Test-Path -LiteralPath $full -PathType Leaf) {
            $ext = [System.IO.Path]::GetExtension($full).ToLowerInvariant()
            $mime = 'application/octet-stream'
            if ($script:MimeTypes.ContainsKey($ext)) { $mime = $script:MimeTypes[$ext] }
            $bytes = [System.IO.File]::ReadAllBytes($full)
            Send-HttpResponse -Stream $Stream -StatusCode 200 -ContentType $mime -Body $bytes
            return
        }

        Send-HttpResponse -Stream $Stream -StatusCode 404 -ContentType 'text/plain; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes('Not found'))
    } catch {
        try { Send-JsonResponse -Stream $Stream -StatusCode 500 -Data @{ ok = $false; message = $_.Exception.Message } } catch { }
    }
}
