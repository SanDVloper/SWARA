# ARCHITECTURE.md — Arsitektur & Skema Data SWARA

Dokumen ini menjadi kontrak teknis bersama bagi 5 anggota tim agar kode **Flutter** dan backend **Supabase** menyatu rapi, konsisten mengikuti pola **`Screen – Provider – Repository`**, aman dari kebocoran data/secret, serta mudah dipahami saat verifikasi tanpa AI.

---

## 1. Tech Stack & Paket Flutter (V1)
- **Framework:** Flutter (Material 3 standar dengan custom theme) + Dart
- **State Management:** `provider` (`ChangeNotifierProvider` / `MultiProvider`)
- **Backend & Database:** `supabase_flutter` (Auth, PostgreSQL + RLS, Storage, Realtime)
- **Konfigurasi Aman:** `flutter_dotenv` (memuat `SUPABASE_URL` & `SUPABASE_ANON_KEY` dari `.env`)
- **Penyimpanan Lokal:** `shared_preferences` (cache preferensi filter, draft form unggah barang, status onboarding)
- **Tipografi:** `google_fonts` (`Outfit` & `Inter`)
- **Perangkat & Peta:**
  - `image_picker` (Kamera & Galeri untuk foto barang & dokumen KYC)
  - `geolocator` (GPS koordinat & hitung estimasi jarak lokal)
  - `flutter_map` + `latlong2` (Peta OpenStreetMap — gratis tanpa API key berbayar)
  - `flutter_local_notifications` (Notifikasi lokal saat ada chat/perubahan status)
- **Format Angka & Tanggal:** `intl` (format `Rp 280.000` & tenggat 2×24 / 3×24 jam)

---

## 2. Struktur Folder Feature-First & Kepemilikan Modul (5 Orang)

```text
lib/
├── main.dart                         # Load .env, init Supabase & MultiProvider
├── app.dart                          # MaterialApp (SwaraTheme + AppRoutes)
├── core/                             # [PIC: Santa (PM)] — fondasi bersama
│   ├── config/
│   │   └── supabase_config.dart      # Client Supabase via dotenv (NO hardcoded keys)
│   ├── routes/
│   │   └── app_routes.dart           # Named routes seluruh aplikasi
│   ├── theme/
│   │   ├── app_colors.dart           # Token warna 60-30-10
│   │   ├── app_spacing.dart          # Spacing 4/8/12/16/24 & radius 12/16
│   │   └── app_theme.dart            # ThemeData Material 3 + Outfit & Inter
│   ├── utils/
│   │   ├── currency_formatter.dart   # Format Rupiah
│   │   └── business_rules.dart       # Helper: usia <17, gap >20%, ekspedisi vs COD
│   └── widgets/
│       ├── swara_button.dart
│       ├── swara_card.dart
│       ├── swara_text_field.dart
│       ├── swara_badge.dart
│       ├── swara_state_view.dart     # Loading, Empty, Error, Content
│       ├── swara_pressable.dart      # Micro-animation AnimatedScale 120ms
│       └── swara_product_card.dart   # Golden Screen product card (maks 4 info)
└── features/
    ├── auth_profile/                 # [PIC: I Kadek Santa Buana Gotama]
    │   ├── models/user_profile.dart
    │   ├── repositories/auth_repository.dart
    │   ├── providers/auth_provider.dart
    │   └── screens/ (login, register, kyc, profile, about_team)
    ├── explore/                      # [PIC: I Ketut Guntur Putra Dangin]
    │   ├── models/explore_filter.dart
    │   ├── repositories/explore_repository.dart
    │   ├── providers/explore_provider.dart
    │   └── screens/ (home_explore_screen, map_screen, item_detail_screen)
    ├── listing/                      # [PIC: I Gede Adiwidya Utama]
    │   ├── models/item_model.dart & survey_schema.dart
    │   ├── repositories/listing_repository.dart
    │   ├── providers/listing_provider.dart
    │   └── screens/ (upload_item_screen, my_items_screen)
    ├── transaction/                  # [PIC: Ni Kadek Intan Lestari]
    │   ├── models/offer_model.dart & dispute_model.dart
    │   ├── repositories/transaction_repository.dart
    │   ├── providers/transaction_provider.dart
    │   └── screens/ (create_offer, payment_escrow, transaction_list, admin_panel)
    └── communication/                # [PIC: Putu Indra Mahardika]
        ├── models/message_model.dart & notification_model.dart
        ├── repositories/communication_repository.dart
        ├── providers/communication_provider.dart
        └── screens/ (chat_list, chat_room, mock_call_screen, notifications_screen)
```

### Aturan Aliran Data (`Screen – Provider – Repository`)
```text
[Screen / UI]  --(panggil method)-->  [Provider (ChangeNotifier)]  --(query/mutasi)-->  [Repository]  -->  [Supabase / Local]
     ▲                                        │
     └────── watch/Consumer (UiState) ────────┘
```
- **Screen** hanya merender state (`isLoading`, `errorMessage`, `data`) dan memanggil fungsi di **Provider**.
- **Provider** menyimpan state, memanggil `notifyListeners()`, dan menjalankan validasi/aturan bisnis ringan.
- **Repository** satu-satunya lapisan yang memanggil `Supabase.instance.client` atau `SharedPreferences`.

---

## 3. Skema Database Supabase (PostgreSQL) & Privasi

### A. Tabel Utama
1. **`profiles`** (1-to-1 dengan `auth.users`)
   - `id` (`uuid`, PK, ref `auth.users.id`)
   - `full_name` (`text`, not null)
   - `role` (`text`, default `'user'`, check `'user' | 'admin'`)
   - `birth_date` (`date`, **PRIVAT** — untuk hitung `is_under_17`)
   - `full_address` (`text`, **PRIVAT**)
   - `phone` (`text`, **PRIVAT**)
   - `city_label` (`text`, **PUBLIK** — mis. `"Singaraja, Buleleng"`)
   - `lat` (`double precision`), `lng` (`double precision`)
   - `kyc_status` (`text`, default `'unverified'`, check `'unverified' | 'pending' | 'verified' | 'rejected'`)
   - `kyc_doc_type` (`text`, `'ktp' | 'kartu_pelajar'`)
   - `kyc_doc_url` (`text`, **PRIVAT**)
   - `created_at` (`timestamptz`)

   > **View Publik `public_profiles`:** Hanya mengekspos `id`, `full_name`, `city_label`, `kyc_status` — sehingga `birth_date`, `full_address`, `phone`, dan `kyc_doc_url` **tidak pernah bocor** ke pengguna lain di layar Explore/Detail.

2. **`items`** (Barang Etalase + Validation Survey)
   - `id` (`uuid`, PK)
   - `owner_id` (`uuid`, FK `profiles.id`)
   - `title` (`text`), `description` (`text`)
   - `category` (`text`, check `'fashion' | 'elektronik' | 'rumah_tangga' | 'hobi'`)
   - `transaction_modes` (`text[]` — kombinasi `'barter'`, `'tukar_tambah'`, `'beli'`)
   - `estimated_value` (`integer` — input manual pemilik, dalam Rupiah)
   - `weight_kg` (`numeric` — untuk klasifikasi otomatis logistik)
   - `is_bulky` (`boolean`, default `false`)
   - `logistics_type` (`text`, check `'ekspedisi' | 'cod'`) — **otomatis `cod` jika `weight_kg > 5` atau `is_bulky = true`**
   - `survey_answers` (`jsonb` — jawaban checklist *Validation Survey* sesuai kategori)
   - `survey_score` (`integer`, 0–100)
   - `minus_note` (`text` — catatan kekurangan jujur)
   - `photo_urls` (`text[]`)
   - `city_label` (`text`), `lat` (`double precision`), `lng` (`double precision`)
   - `status` (`text`, default `'available'`, check `'available' | 'reserved' | 'completed' | 'hidden'`)
   - `created_at` (`timestamptz`)

3. **`offers`** (Penawaran Beli / Barter / Tukar Tambah + Escrow)
   - `id` (`uuid`, PK)
   - `type` (`text`, check `'beli' | 'barter' | 'tukar_tambah'`)
   - `proposer_id` (`uuid`, FK `profiles.id`)
   - `target_owner_id` (`uuid`, FK `profiles.id`)
   - `target_item_id` (`uuid`, FK `items.id`)
   - `offered_item_id` (`uuid`, FK `items.id`, nullable untuk mode `'beli'`)
   - `cash_topup` (`integer`, default `0` — selisih nilai untuk tukar tambah / harga beli)
   - `value_gap_percent` (`numeric`, default `0` — peringatan muncul jika `> 20`)
   - `logistics_type` (`text`, check `'ekspedisi' | 'cod'`)
   - `status` (`text`, check `'pending' | 'accepted' | 'rejected' | 'cancelled_reserved' | 'in_escrow' | 'shipped' | 'completed' | 'disputed' | 'auto_cancelled' | 'auto_completed'`)
   - `proposer_deposit` (`integer`, default `0`), `proposer_paid` (`boolean`, default `false`)
   - `target_deposit` (`integer`, default `0`), `target_paid` (`boolean`, default `false`)
   - `payment_method` (`text`, nullable — `'qris' | 'ovo' | 'transfer'`)
   - `auto_cancel_at` (`timestamptz` — diisi `now() + interval '48 hours'` saat disetujui)
   - `auto_complete_at` (`timestamptz` — diisi `now() + interval '72 hours'` saat dikirim)
   - `created_at` (`timestamptz`)

4. **`disputes`** (Komplain & Resolusi Admin Escrow)
   - `id` (`uuid`, PK)
   - `offer_id` (`uuid`, FK `offers.id`)
   - `reporter_id` (`uuid`, FK `profiles.id`)
   - `reason` (`text`), `evidence_photo_url` (`text`)
   - `status` (`text`, default `'open'`, check `'open' | 'resolved_refund' | 'resolved_release'`)
   - `admin_note` (`text`), `resolved_by` (`uuid`, FK `profiles.id`)
   - `created_at` (`timestamptz`)

5. **`messages`** (Chat Negosiasi & Log Simulasi Telepon)
   - `id` (`uuid`, PK)
   - `offer_id` (`uuid`, FK `offers.id`)
   - `sender_id` (`uuid`, FK `profiles.id`), `receiver_id` (`uuid`, FK `profiles.id`)
   - `content` (`text`)
   - `message_type` (`text`, default `'text'`, check `'text' | 'offer_card' | 'call_log'`)
   - `created_at` (`timestamptz`)

6. **`notifications`** (Notifikasi Chat & Status Transaksi)
   - `id` (`uuid`, PK)
   - `user_id` (`uuid`, FK `profiles.id`)
   - `title` (`text`), `body` (`text`)
   - `type` (`text`, check `'chat' | 'offer' | 'reserved' | 'escrow' | 'dispute' | 'kyc'`)
   - `related_id` (`uuid`, nullable)
   - `is_read` (`boolean`, default `false`)
   - `created_at` (`timestamptz`)

### B. Fungsi Atomik Penguncian `reserved` (RPC `accept_offer`)
Untuk mencegah transaksi ganda saat 1 barang mendapat banyak penawaran sekaligus:
1. Mengubah `offers.status` penawaran terpilih → `'accepted'` (set `auto_cancel_at = now() + 48 jam`).
2. Mengubah `items.status` pada `target_item_id` (dan `offered_item_id` jika ada) → `'reserved'`.
3. Mengubah semua penawaran `pending` lain yang melibatkan barang tersebut → `'cancelled_reserved'`.
4. Mengirim baris notifikasi bertipe `'reserved'` ke semua pihak yang penawarannya dibatalkan.

### C. Supabase Storage & RLS Ringkas
- **Bucket `item-photos`:** publik *read*, hanya user terautentikasi yang boleh unggah/hapus folder miliknya (`auth.uid()/*`).
- **Bucket `kyc-docs`:** **privat**, hanya pemilik akun dan role `'admin'` yang dapat membaca.
- **RLS Wajib:** Semua tabel mengaktifkan Row Level Security; data pribadi `profiles` hanya bisa dibaca pemilik & admin; `disputes` hanya bisa diputus oleh role `'admin'`.

---

## 4. Navigasi Utama Aplikasi
- **Auth Gate:** Belum login → `LoginScreen` / `RegisterScreen`. Sudah login → `MainShell` (4 tab `NavigationBar`: **Beranda**, **Upload**, **Chat**, **Profil**).
- **Push Routes:** `/kyc`, `/map`, `/item-detail`, `/create-offer`, `/transactions`, `/escrow-payment`, `/chat-room`, `/mock-call`, `/notifications`, `/admin-panel`, `/about`.
