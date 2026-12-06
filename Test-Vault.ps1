# Tes mandiri Vault - berjalan di SALINAN sementara, data asli tidak disentuh.
# Pakai: powershell -ExecutionPolicy Bypass -File .\Test-Vault.ps1

$ErrorActionPreference = 'Stop'
$Port = 18757
$Base = "http://localhost:$Port"
$script:Pass = 0
$script:Fail = 0

function Test-Item {
    param([string]$Name, [scriptblock]$Body)
    try {
        & $Body
        Write-Host "  PASS  $Name" -ForegroundColor Green
        $script:Pass++
    } catch {
        Write-Host "  FAIL  $Name" -ForegroundColor Red
        Write-Host "        $($_.Exception.Message)" -ForegroundColor DarkRed
        $script:Fail++
    }
}

Write-Host ''
Write-Host '  Vault - Tes Mandiri' -ForegroundColor Cyan
Write-Host '  -------------------' -ForegroundColor Cyan
Write-Host ''

# salin project ke folder sementara
$temp = Join-Path $env:TEMP ('vault_test_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
Copy-Item (Join-Path $PSScriptRoot '*') $temp -Recurse

$launcher = Join-Path $temp 'Start-Vault.ps1'
$argLine = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Port {1} -NoBrowser' -f $launcher, $Port
$outFile = Join-Path $temp 'server.out'
$errFile = Join-Path $temp 'server.err'
$proc = Start-Process powershell -ArgumentList $argLine -PassThru -WindowStyle Hidden -RedirectStandardOutput $outFile -RedirectStandardError $errFile

try {
    $ready = $false
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Milliseconds 500
        if ($proc.HasExited) { throw 'Server tes berhenti terlalu cepat' }
        $client = [System.Net.Sockets.TcpClient]::new()
        try {
            if ($client.ConnectAsync('127.0.0.1', $Port).Wait(800) -and $client.Connected) { $ready = $true; break }
        } catch { } finally { $client.Dispose() }
    }
    if (-not $ready) { throw 'Server tidak siap' }

    $id = ''
    Test-Item 'Simpan rahasia terenkripsi' {
        $body = @{ pin = '1234'; title = 'Tes WiFi'; username = 'admin'; note = 'n'; secret = 'RAHASIA-ABC' } | ConvertTo-Json
        $r = Invoke-RestMethod "$Base/api/entries" -Method Post -Body $body -ContentType 'application/json'
        if (-not $r.ok) { throw 'gagal simpan' }
        $script:id = $r.entry.id
    }
    Test-Item 'File di disk tidak berisi teks asli' {
        $raw = Get-Content (Join-Path $temp 'data\vault.json') -Raw
        if ($raw.Contains('RAHASIA-ABC')) { throw 'teks asli bocor ke disk!' }
    }
    Test-Item 'Buka dengan PIN benar' {
        $r = Invoke-RestMethod "$Base/api/entries/reveal" -Method Post -Body (@{ pin = '1234'; id = $script:id } | ConvertTo-Json) -ContentType 'application/json'
        if ($r.secret -ne 'RAHASIA-ABC') { throw "rahasia salah: $($r.secret)" }
    }
    Test-Item 'PIN salah ditolak 401' {
        try {
            Invoke-RestMethod "$Base/api/entries/reveal" -Method Post -Body (@{ pin = '9999'; id = $script:id } | ConvertTo-Json) -ContentType 'application/json' | Out-Null
            throw 'seharusnya ditolak'
        } catch {
            if ([int]$_.Exception.Response.StatusCode -ne 401) { throw }
        }
    }
    Test-Item 'Hapus dengan PIN salah ditolak' {
        try {
            Invoke-RestMethod "$Base/api/entries?id=$($script:id)&pin=9999" -Method Delete | Out-Null
            throw 'seharusnya ditolak'
        } catch {
            if ([int]$_.Exception.Response.StatusCode -ne 401) { throw }
        }
    }
    Test-Item 'Hapus dengan PIN benar' {
        $r = Invoke-RestMethod "$Base/api/entries?id=$($script:id)&pin=1234" -Method Delete
        if (-not $r.ok) { throw 'gagal hapus' }
        $list = Invoke-RestMethod "$Base/api/entries"
        if (@($list.entries).Count -ne 0) { throw 'masih ada entri' }
    }
} finally {
    if ($proc -and -not $proc.HasExited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
    Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host ''
    Write-Host "  Hasil: $script:Pass lulus, $script:Fail gagal" -ForegroundColor $(if ($script:Fail -eq 0) { 'Green' } else { 'Red' })
    Write-Host ''
}

# Kode keluar non-nol kalau ada tes gagal, supaya CI ikut gagal.
if ($script:Fail -gt 0) { exit 1 }
