# STFlutter — Sinar Anugrah Mobile Sales Tracking & Distribution

Aplikasi mobile **Flutter (Clean Architecture + Riverpod + GoRouter + Dio)** untuk sistem operasional **CV Sinar Anugrah** (Sales, Supervisor, Admin, Kepala Gudang, dan Supir), terintegrasi dengan backend RESTful API `/api/v1` pada proyek `Sales-Tracking-System`.

---

## Fitur per Peran (RBAC)

- **Sales (`SALES`)**: Target PJP harian, Check-In/Check-Out outlet (GPS anti-mock + kamera bukti), lapor toko tutup, ajukan unlock, daftar & buat Order (idempoten UUID), serta registrasi NOO (validasi telepon Indonesia & NIK 16 digit / NPWP).
- **Supervisor (`SUPERVISOR`)**: Command Center KPI, antrean persetujuan (Toko Tutup, Unlock GPS, Off-PJP), pantau Live GPS tim, dan Master Cluster.
- **Admin (`ADMIN`)**: Hub Admin, antrean persetujuan Order & NOO, explorer Master Data (Pengguna, Outlet, Produk), dan laporan Dashboard + Daily Call Monitor.
- **Kepala Gudang (`KEPALA_GUDANG`)**: Ringkasan gudang, kelola & rilis Packing List, serta monitor rute pengiriman & armada.
- **Supir (`SUPIR`)**: Daftar trip & titik kirim berurutan, navigasi Google Maps (HTTPS allowlist), presensi tiba GPS + kamera faktur, serta update serah terima (`DELIVERED`, `PARTIAL_REJECT`, `REJECTED`).
- **Notifikasi**: Inbox notifikasi lintas peran dengan tandai baca satuan & massal.

---

## Struktur Direktori

```text
lib/
├── core/
│   ├── config/        # AppConfig (--dart-define & fail-closed HTTPS check)
│   ├── constants/     # UserRole enum & route mapping
│   ├── network/       # Dio client, ApiException, single-flight AuthInterceptor
│   ├── router/        # GoRouter + resolveAuthorizedRedirect RBAC guard
│   ├── security/      # SecureStorage, TLS pinning, anti-mock GPS, DeviceIntegrity, LogRedactor, Validators, SessionTimeout
│   ├── theme/         # Light theme (#1B66CA / #01144C)
│   ├── utils/         # Type-safe JSON helpers & formatters
│   └── widgets/       # Reusable UI & AuthenticatedEvidenceImage
└── features/
    ├── auth/          # Login, /auth/me verification, AuthController
    ├── notifications/ # Notifikasi in-app
    ├── sales/         # Workspace Sales, Check-In/Out, Orders, NOO
    ├── supervisor/    # Command Center, Approvals, Team GPS
    ├── admin/         # Hub Admin, Approvals, Master, Reports
    ├── warehouse/     # Packing List & Route Monitor
    ├── driver/        # Trip & Delivery Confirmation
    └── shell/         # Role-tailored AppShell + Security Sheet
```

---

## Menjalankan Lokal (Development)

Pastikan backend `Sales-Tracking-System/server` berjalan di port `5000`, lalu jalankan di Android Emulator:

```bash
flutter pub get
flutter run \
  --dart-define=API_BASE_URL=http://10.0.2.2:5000/api/v1 \
  --dart-define=ALLOW_INSECURE_DEV_HTTP=true \
  --dart-define=STRICT_DEVICE_INTEGRITY=false
```

---

## Pengujian & Verifikasi Statis

```bash
flutter analyze
flutter test
```

Lihat detail pengamanan OWASP MASVS dan audit backend di [`SECURITY.md`](./SECURITY.md).
