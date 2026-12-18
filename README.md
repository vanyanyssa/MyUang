# MyUang — Aplikasi Manajemen Keuangan Pribadi (Offline-First & Firebase)

**MyUang** adalah aplikasi pencatat keuangan pribadi berbasis Flutter dengan tampilan modern, santai, dan responsif (mendukung Android, Web, dan Desktop). Aplikasi ini menggabungkan **Clean Architecture**, **BLoC/Cubit**, **SQLite Offline-First**, serta integrasi **Firebase** (Authentication, Cloud Firestore, dan Firebase Storage).

---

## ✨ Fitur Utama

1. **Autentikasi & Multi-Akun (`Firebase Authentication`)**
   - Registrasi akun baru, login email/password, logout, dan kirim tautan reset password.
   - Isolasi data lokal SQLite dan cloud per `UID` pengguna.
   - Mendukung **Mode Lokal Offline** jika file konfigurasi Firebase belum dipasang.

2. **Dashboard Santai & Informatif (`Beranda`)**
   - Kartu saldo kumulatif dengan fitur **sembunyikan/tampilkan nominal**.
   - Ringkasan arus kas bulan berjalan lengkap dengan indikator kesehatan pengeluaran (`Hemat Banget`, `Masih Aman`, `Agak Ketat`, `Over Budget`).
   - Badge **Status Sinkronisasi** (`Tersinkron`, `Menyinkronkan...`, `Menunggu Sinkronisasi`, `Mode Offline`, `Gagal Sinkronisasi`, `Mode Lokal`).
   - Akses cepat ke Catat Baru, Anggaran, Statistik, dan Laporan PDF.

3. **Pencatatan Transaksi & Foto Bukti (`Receipt`)**
   - Tambah/ubah/hapus pemasukan & pengeluaran lengkap dengan **chip nominal cepat** (`+ 10rb` s.d. `+ 500rb`) dan pemilih kategori visual.
   - **Lampiran Foto Bukti Transaksi**: ambil foto lewat kamera atau pilih dari galeri (`image_picker`), simpan salinan permanen di direktori aplikasi (`path_provider`), pratinjau/zoom (`InteractiveViewer`), ganti atau hapus foto, serta unggah otomatis ke **Firebase Storage** (`users/{uid}/receipts/{transactionId}/{fileName}`).

4. **Anggaran Bulanan (`Budget`)**
   - Atur batas anggaran per kategori pengeluaran setiap bulan & tahun (1 kategori unik per periode).
   - Hitung otomatis pengeluaran aktual kategori terkait (pemasukan tidak dihitung), sisa anggaran, persentase pemakaian, serta indikator **Aman**, **Hampir Habis (>= 80%)**, dan **Melewati Batas (> 100%)**.

5. **Pengingat Harian (`Reminder`)**
   - Aktif/nonaktifkan notifikasi pengingat harian dan atur jam pengingat melalui `flutter_local_notifications` + `timezone`.
   - Pengaturan tersimpan di `SharedPreferences` dan menangani perizinan notifikasi Android.

6. **Riwayat Transaksi, Statistik Interaktif, & Laporan PDF**
   - Pencarian real-time, filter jenis & kategori, pengurutan, dan bottom sheet detail transaksi beserta foto bukti.
   - Statistik **Bulanan**, **3 Bulan**, dan **Tahunan** (`fl_chart`) serta ekspor laporan PDF (`pdf` & `printing`).

---

## 🗄️ Strategi Offline-First & Struktur Database

### SQLite Lokal (`myuang.db` Versi 2)
Migrasi dari versi 1 ke versi 2 menjaga seluruh data transaksi lama tetap utuh (`ALTER TABLE`):
- **`transactions`**: `id`, `type`, `amount`, `category`, `note`, `date`, `user_id`, `image_path`, `receipt_url`, `receipt_storage_path`, `sync_status`, `updated_at`, `deleted_at` (soft delete/tombstone).
- **`budgets`**: `id`, `user_id`, `category`, `amount`, `month`, `year`, `created_at`, `updated_at`, `sync_status`, `deleted_at`.
- **`sync_queue`**: `id`, `user_id`, `entity_type`, `entity_id`, `operation`, `payload`, `created_at`, `retry_count`, `last_error`.

### Cloud Firestore & Storage
- Firestore:
  - `users/{userId}/transactions/{transactionId}`
  - `users/{userId}/budgets/{budgetId}`
  - `users/{userId}/settings/{settingId}`
- Firebase Storage:
  - `users/{userId}/receipts/{transactionId}/{fileName}`
- Aturan keamanan tersedia pada [firestore.rules](firestore.rules) dan [storage.rules](storage.rules).

---

## 🏗️ Arsitektur Proyek

```text
lib/
├── main.dart
├── core/
│   ├── config/firebase_bootstrap.dart
│   ├── constants/categories.dart
│   ├── theme/app_theme.dart
│   └── utils/
├── data/
│   ├── datasources/        # SQLite, SyncQueue, SharedPreferences, Firebase Auth/Firestore/Storage
│   ├── models/             # TransactionModel, BudgetModel, SyncQueueItemModel
│   ├── repositories/       # Implementasi Auth, Transaction, Budget, Settings, Reminder
│   └── services/           # SyncService & LocalReceiptStorageService
├── domain/
│   ├── entities/           # Transaction, Budget, BudgetUsage, AppUser, ReminderSetting, SyncStatus
│   ├── repositories/       # Abstraksi repository
│   └── usecases/           # Use case transaksi, auth, anggaran, dan statistik
└── presentation/
    ├── bloc/               # AuthCubit, TransactionBloc, BudgetBloc, ReminderCubit, SyncCubit, ThemeCubit
    ├── pages/              # Login/Register/Reset, HomePage, AllTransactionsPage, BudgetsPage, StatisticsPage, SettingsPage, PdfPreviewPage
    ├── services/           # PdfReportService & NotificationService
    └── widgets/            # Komponen UI reusable & responsif
```

---

## ⚙️ Instalasi & Konfigurasi Firebase

1. **Pasang dependensi Flutter:**
   ```bash
   cd myuang
   flutter pub get
   ```

2. **Hubungkan ke Project Firebase Anda:**
   - Pastikan sudah login Firebase CLI (`firebase login`) dan aktifkan **Authentication (Email/Password)**, **Cloud Firestore**, dan **Firebase Storage** di Firebase Console.
   - Jalankan FlutterFire CLI:
     ```bash
     flutterfire configure
     ```
     Atau letakkan file `google-services.json` ke `android/app/google-services.json` (plugin `com.google.gms.google-services` pada `android/app/build.gradle.kts` akan aktif otomatis saat file tersebut tersedia).
   - Deploy security rules ke project Firebase Anda:
     ```bash
     firebase deploy --only firestore:rules,storage
     ```

3. **Jalankan Aplikasi:**
   ```bash
   flutter run -d android
   # atau untuk Web:
   flutter run -d chrome
   ```

---

## 🧪 Pengujian & Build Rilis

- **Analisis statis:**
  ```bash
  flutter analyze
  ```
- **Menjalankan seluruh unit & widget tests:**
  ```bash
  flutter test
  ```
- **Build APK & Web Release:**
  ```bash
  flutter build apk --release
  flutter build web --release
  ```
