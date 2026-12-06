# Vault Rahasia

[![Platform: Windows](https://img.shields.io/badge/platform-Windows%20PowerShell-8df3ff)](https://microsoft.com/powershell)
[![License: MIT](https://img.shields.io/badge/license-MIT-c9f45f)](LICENSE)

Penyimpan rahasia lokal (password, token, catatan sensitif) yang **terenkripsi di disk**:
PIN → PBKDF2-SHA256 (100.000 iterasi) → AES-256-CBC.

*English version: [README.md](README.md)*

## Kebutuhan

- Windows dengan Windows PowerShell 5.1 (atau PowerShell 7).
- Tanpa modul atau dependensi eksternal.

## Jalankan

```powershell
.\Start-Vault.ps1
```

Buka `http://localhost:8757/` lalu masukkan PIN.

Opsi: `-Port 8758` untuk ganti port, `-NoBrowser` agar browser tidak dibuka,
`-FirewallRule` untuk menambah aturan Windows Firewall (butuh Administrator).

## Cara kerja

- PIN **tidak disimpan** di server - dipakai setiap kali membuka/menghapus entri.
- Metadata (judul, user, catatan) tetap terlihat; hanya field rahasia yang dienkripsi.
- Salt acak dibuat sekali di `data/salt.txt`; entri tersimpan di `data/vault.json`.
- PIN salah → dekripsi gagal → 401 (tidak ada kebocoran isi).

## API

| Endpoint | Method | Body |
| --- | --- | --- |
| `/api/entries` | GET | - (metadata) |
| `/api/entries` | POST | `{pin,title,username,note,secret}` |
| `/api/entries/reveal` | POST | `{pin,id}` |
| `/api/entries?id=&pin=` | DELETE | - |
| `/api/info` | GET | - (IP, port, hostname, versi) |

## Tes mandiri

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-Vault.ps1
```

Tes berjalan di salinan sementara - data asli tidak disentuh. Tes memeriksa bahwa
rahasia tidak tertulis sebagai teks asli, PIN benar berhasil membuka, PIN salah
ditolak 401, dan hapus membutuhkan PIN yang benar. CI menjalankan tes ini plus
analisis statis PSScriptAnalyzer setiap push.

## Sudah diuji

- Simpan entri → file `vault.json` **tidak memuat teks rahasia** (hanya ciphertext base64).
- Buka dengan PIN benar → rahasia asli kembali; PIN salah → 401.
- Hapus butuh PIN benar; PIN salah → 401.
- UI browser: tambah entri dan lihat rahasia bekerja.
- Bug ditemukan & diperbaiki: menghapus entri terakhir menyisakan `[null]` di file
  (array kosong jadi `$null` di PowerShell) - sekarang `[]`.

## Catatan keamanan

Vault ini melindungi file dari dibaca sembarang orang, tetapi bukan pengganti
password manager penuh (tidak ada autofill, audit, atau sinkronisasi).
PIN lemah bisa di-brute force - gunakan PIN panjang.

Server mendengarkan di semua antarmuka jaringan agar HP bisa mengaksesnya;
jalankan hanya di jaringan yang dipercaya. `data/` (salt + vault terenkripsi)
di-ignore git dan tidak pernah keluar dari mesinmu.

## Lisensi

MIT - lihat [LICENSE](LICENSE).
