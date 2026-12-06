# Enkripsi vault: PBKDF2 (PIN -> key) + AES-CBC

$script:VaultDir = $null
$script:VaultFile = $null
$script:SaltFile = $null

function Initialize-Vault {
    param([string]$Dir)
    $script:VaultDir = $Dir
    if (-not (Test-Path -LiteralPath $Dir)) { New-Item -ItemType Directory -Path $Dir -Force | Out-Null }
    $script:VaultFile = Join-Path $Dir 'vault.json'
    $script:SaltFile = Join-Path $Dir 'salt.txt'

    if (-not (Test-Path -LiteralPath $script:SaltFile)) {
        $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
        $salt = New-Object byte[] 16
        $rng.GetBytes($salt)
        $rng.Dispose()
        [System.IO.File]::WriteAllText($script:SaltFile, [Convert]::ToBase64String($salt))
    }
    if (-not (Test-Path -LiteralPath $script:VaultFile)) {
        [System.IO.File]::WriteAllText($script:VaultFile, '{"entries":[]}', (New-Object System.Text.UTF8Encoding($false)))
    }
}

function Get-VaultKey {
    param([string]$Pin)
    if (-not $Pin) { throw 'PIN kosong' }
    $salt = [Convert]::FromBase64String((Get-Content -LiteralPath $script:SaltFile -Raw).Trim())
    try {
        $kdf = New-Object System.Security.Cryptography.Rfc2898DeriveBytes($Pin, $salt, 100000, [System.Security.Cryptography.HashAlgorithmName]::SHA256)
    } catch {
        $kdf = New-Object System.Security.Cryptography.Rfc2898DeriveBytes($Pin, $salt, 100000)
    }
    $key = $kdf.GetBytes(32)
    $kdf.Dispose()
    return $key
}

function Protect-Text {
    param([string]$Text, [byte[]]$Key)
    $aes = [System.Security.Cryptography.Aes]::Create()
    try {
        $aes.KeySize = 256
        $aes.Mode = [System.Security.Cryptography.CipherMode]::CBC
        $aes.Padding = [System.Security.Cryptography.PaddingMode]::PKCS7
        $aes.Key = $Key
        $aes.GenerateIV()
        $iv = $aes.IV
        $encryptor = $aes.CreateEncryptor()
        $plain = [System.Text.Encoding]::UTF8.GetBytes($Text)
        $cipher = $encryptor.TransformFinalBlock($plain, 0, $plain.Length)
        $encryptor.Dispose()
        return @{ iv = [Convert]::ToBase64String($iv); data = [Convert]::ToBase64String($cipher) }
    } finally {
        $aes.Dispose()
    }
}

function Unprotect-Text {
    param([string]$Iv, [string]$Data, [byte[]]$Key)
    $aes = [System.Security.Cryptography.Aes]::Create()
    try {
        $aes.KeySize = 256
        $aes.Mode = [System.Security.Cryptography.CipherMode]::CBC
        $aes.Padding = [System.Security.Cryptography.PaddingMode]::PKCS7
        $aes.Key = $Key
        $aes.IV = [Convert]::FromBase64String($Iv)
        $decryptor = $aes.CreateDecryptor()
        $cipher = [Convert]::FromBase64String($Data)
        $plain = $decryptor.TransformFinalBlock($cipher, 0, $cipher.Length)
        $decryptor.Dispose()
        return [System.Text.Encoding]::UTF8.GetString($plain)
    } finally {
        $aes.Dispose()
    }
}

function Get-VaultEntries {
    $raw = Get-Content -LiteralPath $script:VaultFile -Raw -Encoding UTF8
    $obj = $raw | ConvertFrom-Json
    return @($obj.entries | Where-Object { $_ })
}

function Save-VaultEntries {
    param($Entries)
    $obj = @{ entries = @($Entries | Where-Object { $_ }) }
    $json = $obj | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText($script:VaultFile, $json, (New-Object System.Text.UTF8Encoding($false)))
}

function Add-VaultEntry {
    param([string]$Pin, [string]$Title, [string]$Username, [string]$Note, [string]$Secret)
    if (-not $Title) { throw 'Judul wajib diisi' }
    if (-not $Secret) { throw 'Rahasia (password) wajib diisi' }
    $key = Get-VaultKey -Pin $Pin
    $enc = Protect-Text -Text $Secret -Key $key
    $entry = @{
        id       = [guid]::NewGuid().ToString('N').Substring(0, 12)
        title    = $Title
        username = $Username
        note     = $Note
        iv       = $enc.iv
        data     = $enc.data
        created  = (Get-Date).ToString('yyyy-MM-dd HH:mm')
    }
    $entries = @(Get-VaultEntries)
    $entries = @($entry) + $entries
    Save-VaultEntries -Entries $entries
    return @{ id = $entry.id; title = $entry.title; username = $entry.username; note = $entry.note; created = $entry.created }
}

function Get-VaultSecret {
    param([string]$Pin, [string]$Id)
    $entry = Get-VaultEntries | Where-Object { $_.id -eq $Id } | Select-Object -First 1
    if (-not $entry) { throw 'Entri tidak ditemukan' }
    $key = Get-VaultKey -Pin $Pin
    try {
        return (Unprotect-Text -Iv $entry.iv -Data $entry.data -Key $key)
    } catch {
        throw 'PIN salah'
    }
}

function Remove-VaultEntry {
    param([string]$Pin, [string]$Id)
    # pastikan PIN benar dengan mencoba dekripsi
    [void](Get-VaultSecret -Pin $Pin -Id $Id)
    $entries = @(@(Get-VaultEntries) | Where-Object { $_ -and $_.id -ne $Id })
    Save-VaultEntries -Entries $entries
}
