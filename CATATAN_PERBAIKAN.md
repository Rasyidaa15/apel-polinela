C:\Users\MyBook Hype AMD\Downloads\absen apel new\apel_polinela

# Catatan Perbaikan `apel_polinela`

## Verifikasi Awal & Sumber `flutter_face_liveness-3.7.1`
- Folder kerja terverifikasi: `pubspec.yaml` (`name: apel_polinela`), `lib/`, `android/`, `firestore.rules`.
- Sumber paket terpasang: `D:\pub_cache\hosted\pub.dev\flutter_face_liveness-3.7.1\lib\`.
- Fakta API hasil pembacaan sumber kode `flutter_face_liveness-3.7.1`:
  - `FaceIdentityService` menyimpan galeri embedding terenkripsi XOR di `SharedPreferences` (`ffl_known_faces_v4` + kunci `ffl_enc_key_v1`) — global per instalasi app, bukan per UID.
  - `FaceIdMode.registrationOnly` menolak pendaftaran jika `bestSim >= registrationDuplicateThreshold` (`0.75`) dan memanggil `onFailed('Face already registered')`.
  - `FaceIdMode.verificationOnly` memanggil `onFailed('Face not recognized — please register first')` jika tidak ada kecocokan `>= faceIdSimilarityThreshold` (`0.82`).
  - `FaceIdMode.auto` mengembalikan ID lama jika `bestSim >= faceIdSimilarityThreshold` (serta menambah embedding ke rolling window maks 5) dan mendaftarkan ID baru jika wajah belum ada.
  - `LivenessController.initialize()` mengunduh/memuat model FaceNet (`FaceModelDownloader`, ~23 MB pada pemakaian pertama) dan memuat galeri dari `SharedPreferences` ke memori saat init.
  - `FaceIdentityService` menyediakan `initialize()`, `registeredFaceIds`, `totalEmbeddingCount`, `removeFace(faceId)`, `clearAllFaces()`. `LivenessController` menyediakan `clearFaceIdentities()`.

## Analisis Hipotesis (H1–H7) dari Kode Sumber
> Catatan: Penyelidikan pada sesi ini bersifat statis terhadap kode sumber & paket (belum dijalankan di perangkat Android fisik), sehingga pembuktian log runtime `[FACE]` pada HP asli tetap perlu dilakukan saat uji perangkat.
- **H1 (Terbukti di kode):** `UserService.resetFace` hanya menghapus `face_id` dan `face_registered_at` di Firestore, sementara embedding lokal di `SharedPreferences` (`ffl_known_faces_v4`) tetap tersimpan. Karena `FaceRegisterScreen` memakai `FaceIdMode.registrationOnly`, pendaftaran ulang terblokir sebagai duplikat (`Face already registered`).
- **H2 (Terbukti di kode):** Jika Firestore memiliki `face_id` tetapi galeri lokal kosong/tidak memiliki `face_id` tersebut (reinstall, hapus data, atau pindah HP), `ScanAbsenScreen` memakai `FaceIdMode.verificationOnly` dan langsung gagal dengan `Face not recognized — please register first` -> `"Wajah tidak dikenali dalam basis data sistem."`.
- **H3 (Terbukti di kode):** `UserService.resetFace` tidak menghapus `device_id`. Sesuai `firestore.rules`, pemilik hanya boleh mengisi `device_id` bila sebelumnya kosong atau nilainya sama. Selain itu `FaceRegisterScreen` memblokir penyimpanan jika `existingDeviceId != deviceId`.
- **H4 (Terbukti di kode):** `FaceIdentityService` berbagi satu penyimpanan lokal `ffl_known_faces_v4` untuk semua akun di HP yang sama. Dengan `registrationOnly`, akun kedua dengan wajah yang sama di HP uji langsung ditolak.
- **H5 (Terbukti di kode):** `AppRoutes.createRouter` hanya mengecek `!user.isFaceRegistered` saat `isAuthScreen` (`/login`, `/register`, `/splash`). Ketika dosen sudah berada di `/dosen/home` lalu direset admin via stream realtime, router tidak mengalihkan ke `/biometric-consent` atau `/face-register`.
- **H6 (Terbukti di kode):** `faceIdSimilarityThreshold` default `0.82` cukup ketat dibandingkan variasi antara registrasi (`blink` + `turnLeft`) dan scan (`blink`), sedangkan dokumentasi sumber paket merekomendasikan menurunkan ke sekitar `0.78` bila terjadi miss (tanpa di bawah `0.75`).
- **H7 (Terbukti di kode):** `DeviceService.getDeviceId()` memakai `androidInfo.id` (`Build.ID` firmware, bukan ID unik perangkat), sehingga perangkat dengan model/firmware sama menghasilkan `device_id` identik.

## Progres Tahap & Daftar Perubahan per File
- [x] **Tahap A — Diagnosis**
  - `lib/services/face_identity_helper.dart` (baru): memeriksa `FaceIdentityService.registeredFaceIds` & `totalEmbeddingCount` secara aman di luar sesi kamera.
  - `lib/providers/auth_provider.dart`: log `[FACE]` di `saveFaceRegistration` (khusus `kDebugMode`).
  - `lib/screens/wajah/face_register_screen.dart`: log `[FACE]` pre-check, `onSuccess`, dan `onFailed` (`rawReason`) khusus `kDebugMode`.
  - `lib/screens/wajah/scan_absen_screen.dart`: log `[FACE]` pre-check, `onSuccess`, dan `onFailed`, serta meneruskan `debugInfo` ke halaman gagal khusus `kDebugMode`.
  - `lib/screens/dosen/absen_failed_screen.dart`: menampilkan kotak diagnostik teknis kecil (khusus `kDebugMode`) berisi `rawReason` dan perbandingan ID.
- [x] **Tahap B — Perbaikan pendaftaran wajah**
  - `lib/core/constants/app_constants.dart`: menambahkan `enforceUniqueFacePerDevice = false` dan `faceIdSimilarityThreshold = 0.78`.
  - `lib/services/face_identity_helper.dart`: rekonsiliasi pra-registrasi (`reconcileBeforeRegister`) & pencatatan pemilik lokal (`apel_local_face_owners_v1`).
  - `lib/screens/wajah/face_register_screen.dart`: memakai `FaceIdMode.auto`, `faceIdSimilarityThreshold = 0.78`, `FaceDetectorBackend.mlkit`, pesan error ramah, serta tombol **Coba Lagi** dengan `ValueKey<int>(_attemptKey)`.
  - `pubspec.yaml`: mendeklarasikan `shared_preferences: ^2.5.6` secara langsung.
  - **Alasan strategi (satu HP banyak akun vs satu HP satu dosen):** Karena beberapa akun uji menggunakan satu HP yang sama, `enforceUniqueFacePerDevice` diset default `false` dan mode registrasi menggunakan `FaceIdMode.auto` tanpa menghapus embedding bersama. Wajah yang sudah ada di galeri lokal dipakai ulang (`FID-...` sama) dan diperbarui embedding-nya sehingga tidak merusak akun uji lain di HP yang sama dan tidak gagal saat daftar ulang setelah reset. Jika kebijakan produksi mewajibkan 1 HP = 1 dosen, cukup set `enforceUniqueFacePerDevice = true`.
- [x] **Tahap C — Perbaikan pemindaian absen**
  - `lib/screens/wajah/scan_absen_screen.dart`: mengecek keberadaan `user.faceId` di `FaceIdentityService.registeredFaceIds` sebelum membuka kamera (menangkap H2 langsung dengan pesan `"Data wajah pada perangkat ini tidak ditemukan. Hubungi admin untuk reset wajah, lalu daftar ulang"`). Membedakan pesan gagal untuk: (a) wajah tidak cocok akun, (b) data wajah di HP hilang, (c) perangkat tidak terdaftar, (d) liveness/pencahayaan/blur/anti-spoof, dan (e) di luar radius / Mock GPS. Menggunakan `faceIdSimilarityThreshold = 0.78` dan `FaceDetectorBackend.mlkit`.
- [x] **Tahap D — Perbaikan reset oleh admin**
  - `lib/services/user_service.dart`: menambahkan `resetFaceAndDevice(uid)` untuk menghapus `face_id`, `face_registered_at`, dan `device_id` sekaligus dalam satu update.
  - `lib/screens/admin/dosen_admin_screen.dart`: menambahkan aksi **"Reset Wajah & Perangkat"** serta catatan pindah HP di dialog aksi reset terpisah.
  - `lib/screens/admin/admin_helpers.dart`: menambahkan label aksi `'reset_wajah_dan_perangkat'` untuk tampilan `log_aktivitas`.
- [x] **Tahap E — Router dan sesi dosen**
  - `lib/core/routes/app_routes.dart`: mengekstrak `AppRoutes.resolveRedirect` dan menambahkan redirect untuk dosen aktif dengan `userModel != null` tetapi `isFaceRegistered == false` pada path `/dosen/*` menuju `/biometric-consent` atau `/face-register`, bebas loop untuk dosen baru, dosen terdaftar, dosen habis direset, dan admin.
- [x] **Tahap F — Jalur uji "daftar langsung absen"**
  - `lib/core/constants/app_constants.dart`: menambahkan `debugSkipLocationRadius = kDebugMode` (otomatis `false` di release).
  - `lib/screens/admin/sesi_form_screen.dart`: default lokasi sesi baru otomatis mengambil GPS admin saat ini (pin tetap bisa digeser di peta OpenStreetMap) + preset chip radius cepat (50/100/200/500 m).
  - `lib/screens/dosen/dosen_home_screen.dart` & `lib/screens/wajah/scan_absen_screen.dart`: melewati cek radius/Fake GPS saat `debugSkipLocationRadius == true` dengan banner `"MODE DEBUG: lokasi dilewati"`.
  - `README.md`: menambahkan dokumentasi alur uji end-to-end.
- [x] **Tahap G — Perbaikan `device_id` & kompatibilitas data lama**
  - `lib/services/device_service.dart`: mengganti `getDeviceId()` dari `androidInfo.id` (`Build.ID` firmware) menjadi UUID acak per instalasi (`DEV-...` via `Random.secure()`) yang disimpan di `SharedPreferences` (`apel_device_unique_id_v1`), serta memperbaiki komentar agar tidak lagi menyebut `androidInfo.id` sebagai "unique".
  - **Trade-off & alasan pilihan:** Dibanding `android_id` (`Settings.Secure.ANDROID_ID` yang bergantung pada kunci penandatangan app debug vs release dan memerlukan plugin native tambahan), UUID per instalasi di `SharedPreferences` tidak menambah plugin native (menjaga build Android `compileSdk 37` tetap stabil), konsisten antar akun pada satu HP, dan sifatnya yang hilang saat uninstall/hapus data sejalan dengan hilangnya embedding wajah terenkripsi di `SharedPreferences` (keduanya sama-sama memerlukan Reset Wajah & Perangkat oleh admin).
  - Kompatibilitas data lama: `DeviceService.matchesRegisteredDevice()` menerima ID baru (`DEV-...`) **atau** ID lama (`androidInfo.id` / `identifierForVendor`). Di `FaceRegisterScreen`, jika akun lama masih memiliki `device_id` non-kosong yang cocok pada HP yang sama (misal hanya wajah yang direset), nilai `device_id` lama dipertahankan agar tetap mematuhi `firestore.rules` tanpa mengubah rules; akun baru menyimpan `DEV-...` baru.
- [x] **Pengujian unit**
  - `test/widget_test.dart`: ditambahkan unit test `AppRoutes.resolveRedirect`, `DeviceService`, dan konstanta biometrik.

## Langkah Uji End-to-End di Perangkat Asli
1. Buka aplikasi dengan akun **Admin** -> menu **Kelola Sesi Apel** -> buat sesi hari ini (`Jam Buka <= sekarang < Jam Tutup`). Pastikan lokasi otomatis terpusat di GPS admin (atau geser pin) dan simpan.
2. Logout, lalu daftar akun **Dosen baru** (`@polinela.ac.id`) -> login -> setujui biometrik -> lakukan registrasi wajah (`kedip` + `toleh kiri`) -> lanjut ke Beranda.
3. Pada Beranda Dosen, tekan **Absen Sekarang** -> pastikan dalam mode debug muncul banner `MODE DEBUG: lokasi dilewati` (atau dalam mode release berada dalam radius) -> lakukan kedipan -> pastikan berhasil masuk halaman **Presensi Berhasil** dan data `absensi` masuk ke Firestore.
4. Cek di akun **Admin -> Monitoring Real-time** bahwa dosen tercatat Hadir/Terlambat.
5. Di akun **Admin -> Daftar Dosen**, jalankan **Reset Wajah & Perangkat** pada dosen tersebut -> pastikan tercatat di **Aktivitas Admin Terbaru** (`log_aktivitas`).
6. Kembali ke HP dosen (baik masih login di beranda maupun login ulang): pastikan otomatis diarahkan ke `/face-register` -> daftar wajah ulang -> langsung bisa absen lagi pada sesi terbuka berikutnya.

## Hal yang Belum Teruji (Butuh HP Android Asli + Firebase Live)
- Perekaman kamera depan, download/load model TFLite FaceNet (`~23 MB` pertama kali), deteksi liveness (`blink`, `turnLeft`, anti-spoof), dan verifikasi skor kemiripan wajah nyata (`faceIdSimilarityThreshold = 0.78`) di berbagai kondisi pencahayaan.
- Pengujian live read/write Firestore (`users`, `apel_sesi`, `absensi`, `log_aktivitas`) dengan `firestore.rules` terpublikasi di project `apel-polinela`, termasuk skenario dua akun pada satu HP dan skenario akun lama dengan `Build.ID` yang masih tersimpan di `device_id`.
- Perilaku GPS nyata di luar ruangan untuk validasi radius pada build release (`debugSkipLocationRadius == false`).
