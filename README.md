# Vault

[![Platform: Windows](https://img.shields.io/badge/platform-Windows%20PowerShell-8df3ff)](https://microsoft.com/powershell)
[![License: MIT](https://img.shields.io/badge/license-MIT-c9f45f)](LICENSE)

Local secrets store (passwords, tokens, sensitive notes) that is **encrypted on disk**:
PIN → PBKDF2-SHA256 (100,000 iterations) → AES-256-CBC.

*Versi Bahasa Indonesia: [README.id.md](README.id.md)*

## Requirements

- Windows with Windows PowerShell 5.1 (or PowerShell 7).
- No external modules or dependencies.

## Run

```powershell
.\Start-Vault.ps1
```

Open `http://localhost:8757/` and enter the PIN.

Options: `-Port 8758` to change the port, `-NoBrowser` to skip opening the browser,
`-FirewallRule` to add a Windows Firewall rule (requires Administrator).

## How it works

- The PIN is **never stored** on the server - it is used every time an entry is opened or deleted.
- Metadata (title, username, note) stays visible; only the secret field is encrypted.
- A random salt is created once in `data/salt.txt`; entries are stored in `data/vault.json`.
- Wrong PIN → decryption fails → 401 (no content leaked).

## API

| Endpoint | Method | Body |
| --- | --- | --- |
| `/api/entries` | GET | - (metadata) |
| `/api/entries` | POST | `{pin,title,username,note,secret}` |
| `/api/entries/reveal` | POST | `{pin,id}` |
| `/api/entries?id=&pin=` | DELETE | - |
| `/api/info` | GET | - (IP, port, hostname, version) |

## Self-test

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-Vault.ps1
```

The test runs against a temporary copy - your real data is untouched. It checks
that the secret is not written in plaintext, the correct PIN reveals it, a wrong
PIN is rejected with 401, and deletion requires the right PIN. CI runs this test
plus PSScriptAnalyzer static analysis on every push.

## Tested

- Saving an entry → `vault.json` does **not** contain the secret text (only base64 ciphertext).
- Revealing with the right PIN → the original secret; wrong PIN → 401.
- Deleting requires the right PIN; wrong PIN → 401.
- Browser UI: adding an entry and viewing a secret works.
- Bug found & fixed: deleting the last entry left `[null]` in the file
  (an empty array becomes `$null` in PowerShell) - now `[]`.

## Security notes

This vault protects the file from casual reading, but it is not a replacement for
a full password manager (no autofill, audit, or sync). A weak PIN can be
brute-forced - use a long PIN.

The server listens on all network interfaces so your phone can reach it; only run
it on a trusted network. `data/` (salt + encrypted vault) is gitignored and never
leaves your machine.

## License

MIT - see [LICENSE](LICENSE).
