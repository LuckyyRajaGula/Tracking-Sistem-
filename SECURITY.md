# Security Architecture & Hardening Guide — STFlutter

`STFlutter` dirancang mengikuti standar **OWASP Mobile Application Security Verification Standard (MASVS v2)** untuk aplikasi operasional distribusi **CV Sinar Anugrah**.

---

## 1. Matriks Kontrol Keamanan (OWASP MASVS)

| Domain MASVS | Kontrol yang Diterapkan | Implementasi File |
| :--- | :--- | :--- |
| **MASVS-STORAGE** | Token JWT (`accessToken`, `refreshToken`) & profil sesi disimpan hanya di **Android EncryptedSharedPreferences / Keystore** & **iOS Keychain** (`first_unlock_this_device`). Tidak ada token di `SharedPreferences` biasa atau SQLite. | `lib/core/security/secure_storage_service.dart` |
| **MASVS-STORAGE** | Backup Android & transfer perangkat dinonaktifkan total (`allowBackup="false"`, `fullBackupContent="false"`, `data_extraction_rules.xml`). | `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/res/xml/data_extraction_rules.xml` |
| **MASVS-STORAGE** | Foto bukti kamera (`image_picker`) langsung dibaca ke memori, dikodekan, dan berkas sementaranya dihapus segera di blok `finally`. | `lib/core/security/camera_evidence_service.dart` |
| **MASVS-NETWORK** | Wajib HTTPS di mode rilis (`AppConfig.resolveApiBaseUrl` fail-closed jika bukan `https://`); `usesCleartextTraffic="false"` & `network_security_config.xml` (cleartext hanya `10.0.2.2`/`localhost` pada debug). | `lib/core/config/app_config.dart`, `android/app/src/main/res/xml/network_security_config.xml` |
| **MASVS-NETWORK** | Penolakan sertifikat self-signed/untrusted (`badCertificateCallback => false`) + dukungan **SHA-256 Certificate Pinning** via `--dart-define=TLS_CERT_SHA256_PINS=...`. | `lib/core/security/tls_pinning_adapter.dart` |
| **MASVS-AUTH** | Single-flight token refresh dengan `sessionRevision` guard (mencegah cross-account token bleed), verifikasi otoritatif server `GET /auth/me` saat cold-start, client-side backoff setelah gagal login berulang, serta pencabutan sesi di server (`POST /auth/logout`) + wipe Keystore. | `lib/core/network/auth_interceptor.dart`, `lib/features/auth/presentation/auth_controller.dart` |
| **MASVS-AUTH** | Auto-logout / session expiry jika aplikasi idle atau berpindah ke background melebihi `IDLE_TIMEOUT_MINUTES` (default 15 menit). | `lib/core/security/session_timeout_guard.dart` |
| **MASVS-PLATFORM** | RBAC router guard (`resolveAuthorizedRedirect`) memblokir deep-link/navigasi silang antar peran (`SALES`, `SUPERVISOR`, `ADMIN`, `KEPALA_GUDANG`, `SUPIR`). | `lib/core/router/app_router.dart` |
| **MASVS-PLATFORM** | `FLAG_SECURE` aktif di `MainActivity` untuk mencegah screenshot & kebocoran data PII/order di Android Recents. | `android/app/src/main/kotlin/id/sinaranugrah/st_flutter/MainActivity.kt` |
| **MASVS-PLATFORM** | Pembatasan `url_launcher` hanya ke skema `https://www.google.com/maps/...` (`isAllowedExternalMapUrl`) guna mencegah intent/scheme hijacking. | `lib/core/security/input_validators.dart` |
| **MASVS-RESILIENCE** | Deteksi sinyal kompromi perangkat Android (`su` binaries, `test-keys`, `FLAG_DEBUGGABLE`) melalui `MethodChannel`, serta anti-mock GPS (`position.isMocked`) & batas akurasi GPS. | `lib/core/security/device_integrity_service.dart`, `lib/core/security/location_security_service.dart` |
| **MASVS-CODE** | Redaksi otomatis kredensial, token JWT, NIK/NPWP, dan data URI gambar pada debug log (`LogRedactor`); ProGuard/R8 stripping `android.util.Log` & obfuscation pada rilis. | `lib/core/security/log_redactor.dart`, `android/app/proguard-rules.pro`, `android/app/build.gradle.kts` |

---

## 2. Perintah Build Rilis Produksi (Hardened)

Jangan pernah meletakkan secret di dalam kode. Gunakan `--dart-define` saat build rilis:

```bash
flutter build apk --release \
  --obfuscate \
  --split-debug-info=build/debug-info \
  --dart-define=API_BASE_URL=https://api.sinaranugrah.co.id/api/v1 \
  --dart-define=TLS_CERT_SHA256_PINS=<64_CHAR_SHA256_HEX_PIN> \
  --dart-define=IDLE_TIMEOUT_MINUTES=15 \
  --dart-define=STRICT_DEVICE_INTEGRITY=true
```

> **Catatan Signing:** Sebelum distribusi produksi, ganti `signingConfig = signingConfigs.getByName("debug")` di `android/app/build.gradle.kts` dengan release keystore resmi yang kredensialnya disuntikkan melalui environment variable CI/CD (tidak di-commit ke Git).

---

## 3. Audit Keamanan Backend (`Sales-Tracking-System/server`) — Read-Only

Selama penyelarasan kontrak API dengan `Sales-Tracking-System`, ditemukan beberapa celah di sisi backend yang disarankan segera diperbaiki pada repositori server:

1. **[HIGH] Static `/uploads` Dapat Diakses Tanpa Autentikasi** (`server/src/app.js:101`)
   - **Temuan:** `app.use('/uploads', express.static(path.join(process.cwd(), 'uploads')))` melayani berkas secara publik tanpa middleware `authenticate`, berbeda dengan `/api/v1/evidence/:domain/:ym/:filename` (`server/src/routes/evidence.routes.js:35`) yang sudah terproteksi JWT.
   - **Risiko:** Kebocoran foto KTP/NPWP NOO, foto presensi, dan bukti faktur apabila file berada di folder `uploads/`.
   - **Rekomendasi:** Hapus static mount `/uploads` publik dan migrasikan seluruh berkas bukti ke penyimpanan disk terproteksi (`/api/v1/evidence/...`) dengan `EVIDENCE_STORAGE_MODE=DISK`.
2. **[MEDIUM] Refresh Token Tidak Dirotasi Saat `/auth/refresh`** (`server/src/modules/auth/services/refresh-access-token.service.js:51-55`)
   - **Temuan:** Endpoint refresh hanya menerbitkan `accessToken` baru tanpa merotasi atau mencatat `jti` `refreshToken` yang sudah dipakai.
   - **Risiko:** Jika refresh token bocor, token tetap dapat digunakan ulang hingga masa kedaluwarsa berakhir (kecuali user logout untuk menaikkan `tokenVersion`).
   - **Rekomendasi:** Terapkan refresh token rotation + reuse detection (revoke seluruh sesi user jika refresh token lama dipakai kembali).
3. **[MEDIUM] Bypass Rate Limiter & CORS Permisif di Mode Development** (`server/src/app.js:27,43,87`)
   - **Temuan:** `globalLimiter`, `authLimiter`, dan `cors({ origin: true })` di-bypass ketika `config.env === 'development'`.
   - **Rekomendasi:** Pastikan `NODE_ENV=production` selalu tervalidasi saat startup produksi dan batasi `CLIENT_ORIGIN` ke origin resmi saja.
4. **[LOW] `.passthrough()` pada Skema Registrasi NOO** (`server/src/modules/customer-registrations/customer-registrations.schema.js:106`)
   - **Temuan:** `baseRegistrationBody` memakai `.passthrough()`, mengizinkan properti ekstra melewati validasi Zod.
   - **Rekomendasi:** Ganti dengan `.strip()` (default Zod) atau `.strict()` agar hanya field yang diizinkan yang diteruskan ke layer service.
