# RantauKas Project Rules

- Bangun aplikasi mobile Android menggunakan Flutter (Dart) dengan desain Material 3 yang bersih, modern, dan mendukung Light/Dark Mode.
- Gunakan Bahasa Indonesia yang natural untuk seluruh teks antarmuka (UI), label, pesan error, notifikasi, dan hasil ekspor laporan.
- Format semua nominal uang dalam Rupiah Indonesia (contoh: `Rp 150.000`) menggunakan package `intl`.
- Pisahkan kode secara modular di dalam `lib/` dengan struktur: `core/`, `models/`, `services/`, dan `features/` (auth, dashboard, transactions, reports, settings).
- Gunakan `supabase_flutter` untuk Auth, Database PostgreSQL, dan Storage.
- JANGAN PERNAH melakukan hardcode `SUPABASE_URL` atau `SUPABASE_ANON_KEY` di dalam kode sumber. Wajib baca dari file `.env` menggunakan `flutter_dotenv`, sediakan `.env.example`, dan pastikan `.env` masuk ke `.gitignore`.
- Setiap foto struk yang diunggah wajib dikompres terlebih dahulu di perangkat (target sekitar 100-200 KB) sebelum dikirim ke Supabase Storage bucket `receipts` pada path `<user_id>/<timestamp>.jpg`.
- JANGAN menambahkan fitur kalkulator jatah harian (Safe-to-Spend).
- Sebelum menyatakan perubahan selesai, jalankan `flutter analyze` di terminal dan pastikan tidak ada error.