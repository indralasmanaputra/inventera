---
name: "INVENTERA Design System"
description: "Sistem desain mobile SaaS yang bersih, modern, dan presisi untuk aplikasi manajemen inventaris INVENTERA."
---

## Overview

INVENTERA adalah aplikasi manajemen inventaris mobile yang dirancang untuk pemilik usaha, manajer gudang, dan tim operasional ritel modern di Indonesia. Antarmuka mengusung estetika SaaS modern yang bersih dan tepercaya: latar belakang abu-abu sangat lembut (`#F7F8FC`), kartu putih bersih (`#FFFFFF`) dengan bayangan halus, serta aksen biru royal (`#4361EE`) yang tegas sebagai penanda aksi utama dan status aktif.

Identitas merek INVENTERA bertumpu pada simbol kubus isometrik geometris yang melambangkan keteraturan stok, presisi pelacakan SKU, dan efisiensi gudang. Seluruh teks antarmuka menggunakan Bahasa Indonesia yang ringkas, jelas, dan berorientasi tindakan.

## Colors

Palet warna mempertahankan warna merek yang ditentukan pengguna dengan peran kontras dan kontainer turunan yang memenuhi standar aksesibilitas WCAG AA.

- **Primary (`#4361EE`) & Secondary (`#6C8CFF`):** Biru royal untuk tombol utama, tab navigasi aktif, tautan, dan elemen merek inti.
- **Background (`#F7F8FC`) & Surface (`#FFFFFF`):** Latar kanvas lembut yang memisahkan kartu putih bersih tanpa memerlukan garis tepi tebal.
- **Teks (`#172033` & `#8A94A6`):** Teks utama biru-slate gelap untuk keterbacaan tinggi, dan teks sekunder abu-abu sejuk untuk metadata serta label pendukung.
- **Semantik (`#16A36A`, `#F4A62A`, `#E5484D`):** Hijau untuk stok aman/tersedia, kuning-amber untuk stok menipis, dan merah untuk stok habis atau peringatan kritis.

```yaml
colors:
  primary: "#4361EE"
  on-primary: "#FFFFFF"
  primary-secondary: "#6C8CFF"
  primary-container: "#DEE1FF"
  on-primary-container: "#00218D"
  primary-soft: "#F0EFFF"
  background: "#F7F8FC"
  on-background: "#172033"
  surface: "#FFFFFF"
  on-surface: "#172033"
  surface-container-low: "#F7F8FC"
  surface-container: "#EBF1FF"
  surface-container-high: "#D9E3F7"
  on-surface-variant: "#555F6F"
  text-secondary: "#8A94A6"
  outline: "#BDC7DA"
  outline-variant: "#D9E3F7"
  success: "#16A36A"
  on-success: "#282828"
  success-container: "#C0FFD7"
  on-success-container: "#005232"
  warning: "#F4A62A"
  on-warning: "#2A1800"
  warning-container: "#FFEEDD"
  on-warning-container: "#643F00"
  danger: "#E5484D"
  on-danger: "#181818"
  danger-container: "#FFEDEB"
  on-danger-container: "#92011A"
```

## Typography

Sistem tipografi menggunakan **Inter** secara eksklusif untuk judul dan teks antarmuka agar informasi inventaris, angka stok, dan nilai aset terbaca tajam di layar ponsel, dipadukan dengan **JetBrains Mono** untuk kode SKU dan nomor barcode. Angka metrik, harga Rupiah, dan kuantitas stok wajib menggunakan `tabular-nums`.

```yaml
typography:
  display-lg:
    fontFamily: "Inter"
    fontSize: 36px
    fontWeight: 700
    lineHeight: 42px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Inter"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: -0.4px
  headline-lg:
    fontFamily: "Inter"
    fontSize: 24px
    fontWeight: 700
    lineHeight: 30px
    letterSpacing: -0.3px
  headline-md:
    fontFamily: "Inter"
    fontSize: 20px
    fontWeight: 700
    lineHeight: 26px
    letterSpacing: -0.2px
  title-lg:
    fontFamily: "Inter"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: -0.1px
  title-md:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  title-sm:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  body-lg:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0px
  body-md:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0.1px
  label-md:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.2px
  label-sm:
    fontFamily: "Inter"
    fontSize: 11px
    fontWeight: 500
    lineHeight: 14px
    letterSpacing: 0.2px
  mono-sm:
    fontFamily: "JetBrains Mono"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.2px
```

## Layout & Spacing

Aplikasi dirancang *mobile-first* pada lebar bingkai 390px dengan margin sisi konsisten `16px` (`page-margin`) dan ritme spasi berbasis kelipatan `4px` / `8px`. Layar dengan bilah navigasi bawah tetap menyisakan ruang aman bawah (`pb-24`) agar konten terakhir dan tombol aksi mengambang tidak tertutup navigasi.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 24px
  section: 24px
  page-margin: 16px
```

## Elevation & Depth

Hierarki kedalaman mengandalkan kontras tonal antara latar kanvas `#F7F8FC` dan kartu `#FFFFFF`, diperkuat oleh bayangan ambient sangat halus (`0 4px 16px rgba(23, 32, 51, 0.04)`) dan garis tepi tipis `outline-variant` hanya pada elemen input atau pemisah daftar. Hindari bayangan gelap yang berat atau tumpukan kartu bersarang lebih dari dua tingkat.

## Shapes

Sudut membulat yang konsisten menciptakan kesan ramah namun tetap presisi: kartu konten menggunakan `lg` (`16px`), tombol dan kolom input menggunakan `md` (`12px`), dan lencana status atau chip filter menggunakan `full` (`9999px`).

```yaml
rounded:
  sm: 8px
  DEFAULT: 12px
  md: 12px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Transisi antarmuka terasa cepat, responsif, dan terukur. Perubahan status tombol dan tab berlangsung singkat (`120ms`), sedangkan kemunculan dialog konfirmasi atau lembar bawah (*bottom sheet*) melambat halus (`220ms`). Animasi hanya mengubah `transform` dan `opacity`.

```yaml
motion:
  state-change:
    duration: 120ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 220ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

- **Nada Suara:** Profesional, ringkas, membantu, dan langsung pada inti informasi. Hindari istilah pemasaran berlebihan.
- **Bahasa & Kapitalisasi:** Seluruh teks antarmuka wajib menggunakan **Bahasa Indonesia** dengan *Sentence case* untuk kalimat/deskripsi dan *Title Case* ringkas untuk judul halaman, label tab, serta tombol aksi.
- **Label Aksi:** Gunakan kata kerja spesifik (*Simpan Barang*, *Tambah Stok*, *Pindai Barcode*, *Keluar Akun*) alih-alih kata umum seperti *OK* atau *Kirim*.
- **Format Angka & Mata Uang:** Gunakan pemisah ribuan titik untuk angka Indonesia (`1.248 unit`), format mata uang `Rp 148.500.000`, serta format tanggal `24 Nov 2026`.
- **Status Kosong & Peringatan:** Sertakan pesan yang jelas dan satu langkah lanjutan yang dapat dilakukan pengguna (misalnya: *"Belum ada barang di kategori ini. Tambah barang baru untuk mulai melacak stok."*).

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Badge** → `@components/badge.html`: `badge-numeric`, `badge-dot`
- **Button** → `@components/button.html`: `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html`: `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Input Field** → `@components/input-field.html`: `input-field-text`, `input-field-icon`
- **Searchbar** → `@components/searchbar.html`: `searchbar-standard`, `searchbar-with-suggestions`
