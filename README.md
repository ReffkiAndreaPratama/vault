# Vault Rahasia

Penyimpan rahasia lokal (password, token, catatan sensitif) yang **terenkripsi di disk**:
PIN → PBKDF2-SHA256 (100.000 iterasi) → AES-256-CBC.

## Jalankan

```powershell
.\Start-Vault.ps1
```

Buka `http://localhost:8757/` lalu masukkan PIN.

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

## Sudah diuji

- Simpan entri → file `vault.json` **tidak memuat teks rahasia** (hanya ciphertext base64).
- Buka dengan PIN benar → rahasia asli kembali; PIN salah → 401.
- Hapus butuh PIN benar; PIN salah → 401.
- UI browser: tambah entri dan lihat rahasia bekerja.
- Bug ditemukan & diperbaiki: menghapus entri terakhir menyisakan `[null]` di file
  (array kosong jadi `$null` di PowerShell) - sekarang `[]`.

## Peringatan

Vault ini melindungi file dari dibaca sembarang orang, tetapi bukan pengganti
password manager penuh (tidak ada autofill, audit, atau sinkronisasi).
PIN lemah bisa di-brute force - gunakan PIN panjang.
