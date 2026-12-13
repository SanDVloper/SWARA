# DESIGN_SYSTEM.md — Sistem Desain Anti-Slop SWARA

Dokumen ini menjadi acuan visual tunggal bagi seluruh 5 anggota tim agar aplikasi **SWARA** terasa serasi (*satu rasa*), bersih, modern, dan bebas dari *AI UI slop*.

---

## 1. Prinsip & Arah Visual
- **Basis Kode:** **Flutter Material 3 Standar** yang di-theme ulang di `lib/core/theme/` + komponen bersama di `lib/core/widgets/` (tanpa library UI pihak ketiga yang menyulitkan modifikasi tanpa AI).
- **Estetika:** Minimalis bersih ala `shadcn/ui` & `forui` (permukaan datar, border tipis 1px, tanpa drop shadow hitam tebal, tanpa gradien dekoratif).
- **Pola UX Referensi:** **Vinted** (feed 2 kolom lega, badge validasi & kepercayaan bersih) + **Carousell** (kartu penawaran barter di dalam chat & filter lokal/peta).

---

## 2. Token Warna (`lib/core/theme/app_colors.dart`) — Aturan 60-30-10
Dilarang menulis `Colors.*` atau `Color(0x...)` langsung di dalam screen fitur. Wajib panggil `AppColors.*`.

| Token | Hex | Proporsi & Penggunaan |
|---|---|---|
| `AppColors.background` | `#F8F9F7` | **60% Canvas** — latar belakang utama Scaffold |
| `AppColors.surface` | `#FFFFFF` | Permukaan Card, AppBar, BottomNav, Input |
| `AppColors.surfaceMuted` | `#F3F4F6` | Placeholder foto, bubble chat lawan bicara, skeleton |
| `AppColors.border` | `#E5E7EB` | Garis tepi 1px Card, Divider, OutlineInput |
| `AppColors.textPrimary` | `#111827` | **30% Teks** — judul, isi utama, ikon aktif |
| `AppColors.textSecondary` | `#6B7280` | Metadata lokasi, jam chat, hint input |
| `AppColors.primary` | `#0F766E` | **10% Aksen Utama (Deep Teal)** — CTA utama, tab aktif, Escrow Aman, Terverifikasi |
| `AppColors.primarySoft` | `#F0FDFA` | Latar banner Escrow / chip aktif lembut |
| `AppColors.primaryBorder` | `#CCFBF1` | Border lembut komponen primary |
| `AppColors.accent` | `#EA7D1E` | **Aksen Sekunder (Warm Terracotta)** — hemat, khusus tag `Barter` & sorotan penting |
| `AppColors.accentSoft` | `#FFF7ED` | Latar pill Barter / peringatan ringan |
| `AppColors.accentBorder` | `#FED7AA` | Border pill Barter |
| `AppColors.success` | `#059669` | Status lolos survey, transaksi selesai, online |
| `AppColors.warning` | `#D97706` | Catatan minus jujur, ketimpangan nilai >20%, tenggat |
| `AppColors.error` | `#DC2626` | Error validasi, sengketa, pembatalan, tombol hapus/logout |

---

## 3. Tipografi (`google_fonts` di `lib/core/theme/app_theme.dart`)
Wajib menggunakan `Theme.of(context).textTheme.*` (dilarang hardcode `fontFamily` di screen).

| Gaya TextTheme | Font Family | Ukuran & Weight | Penggunaan |
|---|---|---|---|
| `headlineSmall` | **Outfit** | `22sp · Bold (700)` | Judul halaman auth, header utama |
| `titleLarge` | **Outfit** | `18sp · Bold (700)` | Nama produk di Detail, angka harga besar (`Rp 280.000`) |
| `titleMedium` | **Outfit** | `15sp · SemiBold (600)` | AppBar title, judul section, judul kartu |
| `titleSmall` | **Outfit** | `13sp · Bold (700)` | Harga di kartu grid (`Est. Rp 280.000`) |
| `bodyMedium` | **Inter** | `14sp · Regular (400)` | Deskripsi, isi chat, checklist Validation Survey |
| `bodySmall` | **Inter** | `12sp · Regular (400)` | Lokasi (`Singaraja · 1.2 km`), timestamp, helper text |
| `labelLarge` | **Inter** | `14sp · SemiBold (600)` | Teks tombol utama/sekunder |
| `labelSmall` | **Inter** | `11–12sp · SemiBold (600)` | Pill mode transaksi (`Barter`, `Tukar Tambah`, `Preloved`, `COD`) |

---

## 4. Spacing, Radius, Elevation & Ikon (`lib/core/theme/app_spacing.dart`)
- **Spacing Baku:** `xs = 4`, `sm = 8`, `md = 12`, `lg = 16`, `xl = 24`. Padding layar standar: `16px`.
- **Border Radius:** `rInput = 12` (tombol, input, chip) dan `rCard = 16` (kartu, bottom sheet).
- **Elevation:** `0` untuk semua `Card` dan `AppBar` — gunakan border 1px `AppColors.border` agar bersih dan konsisten.
- **Ikon:** Wajib 1 keluarga ikon saja: **`Icons.*_rounded`** (Material Rounded). **Dilarang memakai emoji sebagai ikon UI.**

---

## 5. Komponen Bersama Wajib (`lib/core/widgets/`)
Dibangun sekali di Hari 1 oleh Ketua/PM sebelum fitur paralel dimulai:
1. `SwaraButton` — Primary (`FilledButton` Teal), Secondary (`OutlinedButton`), dan Danger (`Error`), dilengkapi efek *press-in*.
2. `SwaraTextField` — `TextFormField` dengan border radius `12`, label jelas, dan error validasi konsisten.
3. `SwaraCard` — `Card(elevation: 0)` putih dengan border 1px `#E5E7EB` dan radius `16`.
4. `SwaraBadge` — Pill kecil untuk mode transaksi (`Barter`, `Tukar Tambah`, `Preloved`), logistik (`Escrow`, `COD`), dan status (`Reserved`, `Disputed`).
5. `SwaraStateView` — Pembungkus standar untuk 4 kondisi UI (**Loading Skeleton**, **Empty State**, **Error State + tombol Coba Lagi**, dan **Content**) dengan transisi `AnimatedSwitcher`.
6. `SwaraProductCard` — Kartu grid 2 kolom **Golden Screen** yang membatasi **maksimal 4 informasi**:
   - Foto produk (rasio 4:3/1:1 + badge skor survey di sudut kiri atas)
   - Judul barang (maks. 1 baris dengan `TextOverflow.ellipsis`)
   - Estimasi nilai / harga (`Outfit` Bold Teal)
   - 1 pill mode transaksi + 1 baris lokasi/jarak (`Singaraja · 1.2 km`)

---

## 6. Spesifikasi Micro-Animation Ringan (Anti-Slop)
Seluruh animasi menggunakan **widget bawaan Flutter** dengan kurva `Curves.easeOutCubic` dan durasi **`120–280ms`**:
1. **Beranda → Detail (`Hero`):** Foto produk meluncur mulus (`Hero(tag: 'item-${item.id}')`).
2. **Tap Kartu & Tombol (`AnimatedScale`):** Skala `0.97` selama `120ms` (terpasang di `SwaraPressable` / `SwaraButton`).
3. **Chip Filter & Stepper Escrow (`AnimatedContainer` + `AnimatedSwitcher`):** Perubahan warna/tahap selama `200ms`.
4. **Loading → Konten (`AnimatedSwitcher` + Skeleton `#ECEEEB`):** Transisi *fade* `220ms` di `SwaraStateView`.
5. **Momen Sukses (`TweenAnimationBuilder`):** Ikon centang *Lolos Validation Survey* / *Escrow Terkunci* muncul sekali dengan `Curves.easeOutBack` (`260ms`).

**Larangan Keras:** Tidak boleh ada animasi *slide/bounce* per item saat scroll `ListView`/`GridView`, tidak boleh ada `AnimationController` kompleks di screen fitur, dan tidak boleh ada file Lottie berat.
