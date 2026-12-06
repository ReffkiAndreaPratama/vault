# Changelog

All notable changes to Vault are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and this project uses [Semantic Versioning](https://semver.org/).

## [1.0.0] - 2026-12-06

### Added

- Local web vault: store, reveal, copy, and delete secrets protected by a PIN.
- Encryption at rest: PBKDF2-SHA256 (100,000 iterations) derived key, AES-256-CBC
  with a random IV per entry and a random salt stored once.
- Minimal HTTP server (TcpListener) with a JSON API and a static web UI.
- `Test-Vault.ps1` self-test that runs on a temporary copy of the app.
- English and Indonesian README, MIT license, changelog, and CI.
- CI: PSScriptAnalyzer static analysis and the self-test on windows-latest.

### Fixed

- Deleting the last entry left `[null]` in `vault.json` (PowerShell turns an empty
  array into `$null`) - it now writes `[]`.
- The self-test now exits with a non-zero code when any check fails, so CI fails.
