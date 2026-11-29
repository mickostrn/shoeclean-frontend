# Shoeclean Mobile

Aplikasi Flutter untuk Shoeclean, sistem manajemen dan kasir usaha cuci sepatu. Terhubung ke REST API pada repositori backend.

## Teknologi

- Flutter (Dart)
- `http` dan `http_parser` untuk API, termasuk unggah foto multipart
- `shared_preferences` untuk menyimpan token JWT
- `image_picker` untuk foto sebelum dan sesudah dicuci
- `url_launcher` untuk membuka halaman pembayaran Midtrans
- `iconify_flutter` untuk icon

## Menjalankan

### 1. Prasyarat

Flutter SDK, perangkat atau emulator Android, dan backend yang sudah berjalan.

### 2. Pasang dependensi

```bash
flutter pub get
```

### 3. Atur alamat backend

Ubah `_baseUrl` di `lib/services/api.dart`:

```dart
static const String _baseUrl = 'https://<alamat-backend>/api';
```


### 4. Jalankan

```bash
flutter run
```

## Alur pembayaran Midtrans

1. Kasir atau admin membuka detail pesanan yang belum lunas, lalu menekan **Bayar via Midtrans**.
2. Aplikasi meminta transaksi ke backend dan membuka halaman pembayaran di browser.
3. Setelah pelanggan membayar dan kembali ke aplikasi, status diperiksa otomatis ke backend (yang bertanya langsung ke Midtrans), lalu daftar pesanan disegarkan.

## Struktur

```
lib/
  main.dart
  pages/
    auth/             splash, welcome, login
    admin/            manajemen pegawai, daftar akun
    dashboard/        halaman utama, layanan, profil
      order/          daftar, buat pesanan, detail pesanan
  services/api.dart   klien API (token, request JSON dan multipart)
  utils/format.dart   format rupiah dan tanggal
  widgets/            detail sheet, photo picker, status badge
```
