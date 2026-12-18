# AI-Log — I Ketut Guntur Putra Dangin (NIM: [Lengkapi])

> **Modul:** Explore, Filter Biasa, Peta GPS & Detail Barang (`lib/features/explore/`) | **Task:** `T06`–`T08`

---

<!-- Tambahkan entri baru di bawah garis ini (append, jangan hapus catatan lama) -->

### 2026-12-14 | T06 - Beranda / Explore Screen + Search & Filter Biasa
- **Prompt Asli:** "oke siap"
- **Tindakan Agen:**
  - Membuat branch `feat/T06-explore` dan membangun modul Explore mengikuti pola `Screen -> Provider -> Repository` untuk mengambil barang berstatus `available` dari Supabase serta menyimpan filter terakhir di `SharedPreferences`.
  - Membangun `HomeExploreScreen` (*Golden Screen* 2 kolom memakai `SwaraProductCard` & `SwaraStateView` untuk 4 kondisi Loading/Empty/Error/Success) beserta `ExploreFilterSheet` (validasi rentang harga, mode transaksi, dan lokasi) dan verifikasi `flutter analyze` + `flutter test` lolos tanpa error.
  - File diubah/ditambah: `lib/features/explore/models/explore_item.dart`, `lib/features/explore/models/explore_filter.dart`, `lib/features/explore/repositories/explore_repository.dart`, `lib/features/explore/providers/explore_provider.dart`, `lib/features/explore/widgets/explore_filter_sheet.dart`, `lib/features/explore/screens/home_explore_screen.dart`, `lib/app.dart`, `docs/TASKS.md`.
- **Verifikasi Mahasiswa:** Sudah diuji di Chrome (mode mobile) — halaman Beranda/Explore, search bar, chip kategori, dan BottomSheet filter berjalan lancar serta alur Screen -> Provider -> Repository sudah dipahami.

### 2026-12-14 | T07 - Peta Lokasi Lokal berbasis GPS (geolocator + flutter_map)
- **Prompt Asli:** "oke lanjut"
- **Tindakan Agen:**
  - Membuat branch `feat/T07-map-gps` dan menambahkan `resolveUserLocation()` (penanganan izin GPS + fallback Singaraja, Buleleng) serta `calculateDistanceKm()` di `ExploreRepository`.
  - Membangun `ExploreMapProvider` dan `MapScreen` (`flutter_map` OpenStreetMap) dengan banner status GPS, marker barang berstatus `available` + estimasi jarak, tombol pusatkan lokasi, kartu pratinjau barang, dan 4 state UI (`SwaraStateView`), lalu verifikasi `flutter analyze` & `flutter test` lolos.
  - File diubah/ditambah: `lib/features/explore/repositories/explore_repository.dart`, `lib/features/explore/providers/explore_map_provider.dart`, `lib/features/explore/screens/map_screen.dart`, `lib/features/explore/screens/home_explore_screen.dart`, `lib/app.dart`, `docs/TASKS.md`.
- **Verifikasi Mahasiswa:** Sudah diuji di Chrome (mode mobile) — tombol Peta membuka MapScreen, penanganan izin GPS & fallback Singaraja berfungsi, dan alur Screen -> Provider -> Repository sudah dipahami.

### 2026-12-14 | T08 - Detail Barang Screen (Hero, Validation Survey, Logistik & Privasi Pemilik)
- **Prompt Asli:** "oke lanjut"
- **Tindakan Agen:**
  - Membuat branch `feat/T08-item-detail`, model `PublicOwnerProfile` (dari view `public.public_profiles` agar data sensitif pemilik terlindungi), query `fetchItemById` & `fetchPublicOwnerProfile` di `ExploreRepository`, serta `ItemDetailProvider`.
  - Membangun `ItemDetailScreen` dengan galeri foto `Hero`, indikator Ekspedisi+Escrow vs COD, kartu hasil *Validation Survey* per kategori (ikon centang `TweenAnimationBuilder` 260ms + catatan minus jujur), profil publik pemilik, tombol aksi Chat (T16) & Ajukan Penawaran (T12), serta 4 state UI (`SwaraStateView`).
  - Menghubungkan navigasi `/item-detail` dari `HomeExploreScreen` & `MapScreen` di `lib/app.dart` dan memastikan `flutter analyze` & `flutter test` lolos.
  - File diubah/ditambah: `lib/features/explore/models/public_owner_profile.dart`, `lib/features/explore/repositories/explore_repository.dart`, `lib/features/explore/providers/item_detail_provider.dart`, `lib/features/explore/screens/item_detail_screen.dart`, `lib/features/explore/screens/home_explore_screen.dart`, `lib/features/explore/screens/map_screen.dart`, `lib/app.dart`, `docs/TASKS.md`.
- **Verifikasi Mahasiswa:** Sudah dicek alur navigasi di Chrome (data `items` Supabase masih kosong) serta `flutter analyze` & `flutter test` lulus; alur Screen -> Provider -> Repository untuk `ItemDetailScreen` dan view `public_profiles` sudah dipahami.
