# Apel Polinela

Aplikasi presensi apel pagi dosen Politeknik Negeri Lampung: pengenalan wajah + liveness + validasi GPS. Seluruh teks UI berbahasa Indonesia.

## Fitur
- **Dosen**: registrasi & login (domain `@polinela.ac.id`), persetujuan biometrik, daftar wajah (liveness), presensi (wajah + GPS), riwayat, rekap bulanan/tahunan, pengajuan izin/sakit/dinas luar, profil.
- **Admin**: beranda ringkasan hari ini, kelola sesi apel (peta OpenStreetMap + radius), monitoring real-time, persetujuan izin, manajemen dosen (reset wajah/perangkat, nonaktifkan), absen manual, rekap bulanan (salin CSV), log aktivitas.

## Setup
1. Project terhubung ke Firebase project `apel-polinela` (`id.ac.polinela.apel_polinela`) dengan layanan **Authentication > Email/Password**, **Cloud Firestore**, dan **Firebase Storage**. Jangan jalankan ulang `flutterfire configure` bila menggunakan project Firebase yang sudah ada.
2. Deploy aturan keamanan dan composite index:
   - `firebase deploy --only firestore:indexes` (menggunakan `firestore.indexes.json` agar query `absensi`, `izin`, dan `users` berjalan tanpa error index).
   - `firebase deploy --only firestore:rules,storage` (atau salin aturan lewat Firebase Console).
3. **Usulan peningkatan keamanan Storage (`storage.rules.usulan`)**:
   - `storage.rules` bawaan mengizinkan semua user yang login membaca lampiran izin milik dosen lain.
   - File `storage.rules.usulan` membatasi `allow read` hanya untuk pemilik berkas (`isOwner(userId)`) dan admin (`firestore.get(...).data.role == 'admin'`).
   - **Syarat deploy `storage.rules.usulan`**: fitur *cross-service* Storage->Firestore Rules harus aktif pada project Firebase (saat deploy melalui Firebase Console/CLI, pastikan akun layanan Firebase Storage Rules memiliki izin IAM `Cloud Firestore Viewer` / `roles/firebaserules.firestoreServiceAgent`, dan aktifkan tautan Firestore di tab **Storage > Rules** pada Firebase Console bila diminta).
4. Buat akun admin pertama: daftar lewat aplikasi, lalu di Firestore ubah dokumen `users/{uid}` menjadi `role: "admin"`.
5. (Opsional) Isi koleksi `jurusan`, lalu buat sesi apel dari menu admin.
6. `flutter pub get` dan `flutter run` di **HP Android sungguhan** (face detection dan GPS tidak andal di emulator).

## Catatan Keamanan Penting (Tanpa Verifikasi Email)
Karena alur verifikasi email dihapus dan pengecekan domain `@polinela.ac.id` hanya dilakukan di sisi klien (aplikasi), **siapa pun secara teknis dapat memanggil Firebase Auth REST API secara langsung** untuk membuat akun dengan email bebas (non-`@polinela.ac.id`) atau email palsu.

**Opsi mitigasi yang disarankan (terapkan secara manual di Firebase Console / `firestore.rules`, tidak diubah otomatis di repo):**
1. **Validasi domain di `firestore.rules`**: pada aturan `allow create` koleksi `users/{userId}`, tambahkan pengecekan token email:
   ```
   request.auth.token.email.matches('.*@polinela\\.ac\\.id$')
   ```
   (atau `request.auth.token.email.matches('.*(\\.|@)polinela\\.ac\\.id$')` bila mengizinkan subdomain).
2. **Persetujuan Admin (Approval Workflow)**: ubah default `status_akun` saat registrasi menjadi `'menunggu'` (bukan `'aktif'`), izinkan `allow create` hanya untuk `status_akun == 'menunggu'`, dan wajibkan admin memverifikasi NIP/NIDN sebelum mengubah `status_akun` menjadi `'aktif'`.
3. *(Opsional lanjutan)* Gunakan **Firebase Auth Blocking Functions** (`beforeUserCreated`) dengan Identity Platform untuk menolak pembuatan akun non-`@polinela.ac.id` langsung di level Auth.

## Batasan yang perlu diketahui
- Satu sesi per hari (aplikasi dosen membaca satu sesi per tanggal). Form sesi menolak tanggal ganda.
- Status hadir/terlambat/izin/alpha **dihitung saat dibaca**, tidak disimpan.
- Absen manual tidak bisa menimpa absensi yang sudah ada (aturan Firestore melarang update).
- Rekap admin diekspor dengan menyalin CSV ke clipboard (belum ada ekspor file).
- Peta memakai tile publik OpenStreetMap; cukup untuk pemakaian ringan, bukan beban tinggi.
- Waktu sesi memakai zona waktu perangkat.

## Alur Uji End-to-End (Daftar Langsung Absen & Reset)
1. **Admin buat sesi hari ini**:
   - Login sebagai admin -> buka **Kelola Sesi Apel** -> buat sesi untuk tanggal hari ini dengan `Jam Buka <= sekarang < Jam Tutup`.
   - Lokasi sesi otomatis mengambil GPS admin saat ini (pin dapat digeser di peta OpenStreetMap) dan radius dapat diatur lewat chip cepat atau slider (20–500 m).
   - Catatan debug: pada build debug, `AppConstants.debugSkipLocationRadius` bernilai `true` (otomatis `false` di release) sehingga uji absensi di luar radius kampus tetap berjalan dengan banner `MODE DEBUG: lokasi dilewati`.
2. **Dosen daftar, login, setuju biometrik, dan daftar wajah**:
   - Daftar akun baru memakai email `@polinela.ac.id` -> otomatis sign out dan kembali ke `/login`.
   - Login dengan akun dosen baru -> otomatis diarahkan ke `/biometric-consent` -> centang persetujuan -> lanjut ke `/face-register`.
   - Selesaikan gerakan liveness (`kedip` + `toleh kiri`) -> tersimpan `face_id`, `face_registered_at`, dan `device_id` di Firestore -> masuk ke `/face-success` -> **Lanjut ke Beranda**.
3. **Dosen langsung absen**:
   - Di Beranda Dosen, ketuk **Absen Sekarang** -> validasi izin kamera, lokasi/radius (atau bypass pada mode debug), serta keberadaan `user.face_id` di galeri lokal perangkat -> selesaikan kedipan liveness -> masuk ke halaman bukti presensi (`/dosen/absen-success`).
4. **Admin lihat monitoring**:
   - Di akun admin, buka **Monitoring Real-time** -> status dosen langsung berubah menjadi **Hadir** atau **Terlambat** beserta waktu absen dan jarak.
5. **Admin reset wajah + perangkat**:
   - Buka **Daftar Dosen** -> pilih dosen uji -> jalankan **Reset Wajah & Perangkat** (atau **Reset data wajah** bila di HP yang sama).
   - Aksi tercatat di koleksi `log_aktivitas` dan tampil di **Aktivitas Admin Terbaru**.
6. **Dosen daftar ulang dan absen lagi**:
   - Jika dosen masih login di beranda, router otomatis mengarahkan ke `/face-register` begitu dokumen `users/{uid}` diperbarui (tanpa perlu logout).
   - Dosen mendaftarkan wajah ulang -> kembali ke beranda -> dapat melakukan scan absen lagi (untuk sesi lain/setelah penghapusan record uji).

## Checklist uji manual
- [ ] Daftar akun dosen (`@polinela.ac.id`), otomatis kembali ke `/login`, lalu login dosen
- [ ] Persetujuan biometrik dan pendaftaran wajah (liveness)
- [ ] Presensi di dalam radius -> hadir; setelah batas -> terlambat
- [ ] Presensi di luar radius -> ditolak
- [ ] Admin: buat sesi, ubah titik di peta, ubah radius
- [ ] Admin: monitoring berubah real-time saat dosen absen
- [ ] Admin: setujui/tolak izin; dosen melihat statusnya
- [ ] Admin: reset wajah/perangkat, nonaktifkan akun
- [ ] Admin: absen manual; muncul di riwayat dosen sebagai "Manual"
- [ ] Rekap bulanan sesuai hitungan manual
- [ ] Setiap aksi admin tercatat di "Aktivitas Admin Terbaru"
