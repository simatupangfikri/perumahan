# Perumahan Mobile

Aplikasi Flutter untuk Android dan iOS. Warga dan pengelola memakai [server Go](../perumahan_backend/README.md) dan SQLite yang sama dengan [web Next.js](../perumahan_web/README.md). Flutter mengakses [API v1](../perumahan_backend/API.md), tanpa mengakses berkas database atau menyertakan kunci server dalam aplikasi. Cuaca tetap berasal dari BMKG dan pemutaran kamera memakai alamat yang diatur pengelola.

## Phase 34

Buka **Menu** dari Beranda, Laporan, CCTV atau Profil. Cari layanan dengan kata kunci atau pilih dari kelompok layanan. Empat pintasan di beranda mengikuti peran di perumahan aktif. Lihat [panduan navigasi dan dasbor](../perumahan_web/PHASE-34.md).

## Phase 33

Sebagai pemilik, buka **Jadwal iuran bulanan → Terlewat**. Periksa pembayar, nominal asli dan jatuh tempo. Tinjau pilihan sebelum menagih atau tutup tanpa menerbitkan. Setiap keputusan menutup seluruh bulan untuk jadwal itu. Lihat [panduan dan riwayat keputusan](../perumahan_web/PHASE-33.md). Gunakan server Go Phase 33. Konfirmasi memerlukan koneksi.

## Phase 32

Pengelola membuka **CCTV → Rekaman & arsip → Penyimpanan dan retensi**. Tinjau ukuran klip, status perlindungan, tenggat, riwayat dan dampak pengaturan sebelum menyetujui jadwal. Penghapusan selalu memerlukan koneksi ke API. Baca [panduan Phase 32](../perumahan_web/PHASE-32.md).

## Phase 31

Buka **Pos keamanan → Kasus keamanan**, atau ikuti notifikasi keamanan. Petugas melihat penugasan dan mengirim hasil. Pengelola dan koordinator dapat mengatur kasus dari sumber yang dapat mereka akses. Warga hanya menerima pembaruan yang dibagikan. Baca [panduan kasus](../perumahan_web/PHASE-31.md).

## Phase 29

Buka **Layanan perumahan → Riwayat layanan** atau **CCTV → Rekaman & arsip**. Ketuk **Filter pencarian** untuk memilih tanggal WIB, bagian, status, pelaku dan kamera sesuai jenis riwayat. **Ekspor Excel** membuka pemilih lokasi simpan bawaan Android atau iOS untuk seluruh hasil yang diizinkan. Lihat [panduan riwayat](../perumahan_web/PHASE-29.md) dan gunakan [server skema 32](../perumahan_backend/OPERATIONS.md#peningkatan-ke-skema-32).

## Phase 28

Buka **CCTV → Rekaman & arsip** atau pilih **Rekaman CCTV** dari laporan keamanan pengelola, SOS atau temuan patroli. Pengelola dan koordinator keamanan aktif dapat menelusuri Frigate, melihat klip dan menyimpan tindak lanjut sesuai hak akses. Android memakai VideoView dan iOS memakai AVPlayer. Pemutaran menggunakan berkas sementara privat. Impor manual MP4 dan penghapusan klip tersedia di web pengelola.

Gunakan [panduan CCTV](../perumahan_web/PHASE-28.md) bersama [backend skema 31](../perumahan_backend/OPERATIONS.md#peningkatan-ke-skema-31). Uji layar dengan `flutter test test/recordings_test.dart` dan verifikasi codec menggunakan perangkat sasaran sebelum distribusi.

## Phase 27

Buka **Layanan → Meter air** atau pilih prioritas meter di dasbor. Pengelola dapat memfilter rumah per bulan, menetapkan tarif bertingkat, mencatat penggantian dengan foto, melihat pratinjau dan memverifikasi pemakaian. Warga melihat riwayat untuk akun mereka. Gunakan [backend skema 30](../perumahan_backend/OPERATIONS.md#peningkatan-ke-skema-30) dan [panduan meter air](../perumahan_web/PHASE-27.md).

## Phase 26

Pilih **Pos keamanan → Patroli**. Pengelola dan koordinator dapat mengatur rute, menampilkan QR, menjadwalkan putaran pada piket dan meninjau bukti. Petugas absen masuk lalu memotret QR dan kondisi lokasi secara terpisah. Izinkan kamera dan pastikan terhubung ke backend skema 29. Pembacaan QR berlangsung di perangkat. Pemindaian tersimpan setelah server menerima bukti. Periksa notifikasi **Jadwal piket**. Lihat [panduan patroli](../perumahan_web/PHASE-26.md).

## Phase 25

Di **Layanan → Persediaan dan pengadaan**, buka stok, pesanan, vendor, tiket atau riwayat. Pengelola dapat membuat pesanan dari penawaran dan menyertakan foto untuk penerimaan serta faktur. Bendahara aktif dapat memeriksa mutasi. Perubahan memerlukan koneksi ke backend skema 28. Setelah konflik versi, muat ulang dan periksa transaksi terakhir. Lihat [alur lengkap](../perumahan_web/PHASE-25.md) dan [API](../perumahan_backend/API.md#phase-25).

## Phase 24

Di **Booking**, **Fasilitas** atau **Riwayat reservasi**, pilih **Daftar tunggu dan deposit**. Periksa batas waktu giliran dalam WIB. Dari kartu deposit, ketuk nama fasilitas untuk melihat saldo tersedia, pengembalian, potongan serta bukti. Gunakan [panduan reservasi](../perumahan_web/PHASE-24.md) dan [backend skema 27](../perumahan_backend/OPERATIONS.md#peningkatan-ke-skema-27).

## Phase 23

Pilih **Layanan perumahan → Agenda dan suara** atau buka notifikasi keputusan rapat. Pengurus dapat memeriksa tenggat, mencatat kemajuan dan mengajukan hasil beserta bukti internal. Pemilik atau sekretaris menerbitkan ringkasan untuk warga. Gunakan [panduan rapat](../perumahan_web/PHASE-23.md) dan backend dengan [skema 26](../perumahan_backend/OPERATIONS.md#peningkatan-ke-skema-26).

## Phase 22

Di **Iuran**, isi nominal yang dibayar sekarang dan referensi unik per tahap. Pantau sisa serta simpan PDF dari riwayat pembayaran bertahap. Di **Rekonsiliasi**, pemilik dan bendahara dapat menggabungkan transfer lintas periode terbuka, memeriksa saran dan membatalkan kelompok. Pemilik mengatur otomasi selisih. Gunakan [panduan Phase 22](../perumahan_web/PHASE-22.md) dan backend dengan [skema 25](../perumahan_backend/OPERATIONS.md#peningkatan-ke-skema-25).

## Phase 21

Buka **Pusat tindak lanjut** di beranda pemilik, bendahara atau auditor. Gunakan filter jenis tugas, status dan penanggung jawab untuk menemukan kewajiban. Ketuk pemberitahuan untuk membuka riwayat. Pemilik dan bendahara dapat menambahkan bukti dan mencatat pengembalian yang disetujui pengurus lain. Tindakan keuangan memerlukan koneksi ke server Go. Lihat [panduan Phase 21](../perumahan_web/PHASE-21.md) dan [API skema 24](../perumahan_backend/API.md#phase-21).

## Phase 20

Pemilik membuka **Serah terima penghuni** di beranda. Cari penghuni dengan mengetik nama, email atau alamat lalu tekan tombol cari pada papan ketik. Buka nama penghuni untuk meninjau kewajiban, memilih tujuan, melepas rumah, menonaktifkan akses atau membaca riwayat. Aktifkan **Penghuni nonaktif** untuk menelusuri keputusan sebelumnya. Pratinjau dan penyimpanan memerlukan koneksi ke Go dengan skema 23. [Panduan serah terima](../perumahan_web/PHASE-20.md).

## Phase 19

Buka **Rekonsiliasi dan tutup buku** dengan backend skema 22. Pemilik dan bendahara dapat meninjau usulan otomatis, memilih beberapa kuitansi untuk satu transfer, menandai selisih, mengubah dan membatalkan alokasi. Auditor dapat memeriksa riwayat. [Panduan rekonsiliasi](../perumahan_web/PHASE-19.md) menjelaskan proses untuk warga dan pengelola. Perubahan memerlukan koneksi ke API dan versi buku terbaru.

## Phase 18

Untuk pemilik, buka **Jadwal iuran bulanan** dari beranda atau melalui **Layanan perumahan → Tarif, cicilan dan saldo**. Gunakan [panduan pratinjau](../perumahan_web/PHASE-18.md) dan API Go terbaru. Periksa total serta daftar rumah sebelum menyimpan. Bila tagihan dijadwalkan terbit hari ini, konfirmasi akan langsung menerbitkannya. Pengaturan ini memerlukan koneksi. Keputusan untuk periode terlewat tersedia di Flutter dan web.

## Phase 17

Gunakan backend skema 20 dan [panduan operator](../perumahan_web/PHASE-17.md). Di layar masuk, buka tautan HTTPS tepercaya dari email atau tempel kode secara manual. Aplikasi memeriksa server tujuan, jenis tindakan dan kode. Pengguna tetap perlu menyetujui formulir.

- Android mengambil host dari `--dart-define=API_BASE_URL=https://warga.example.org/api/v1`. Konfigurasikan nama paket dan sidik jari sertifikat penandatangan build tersebut di server. Tanpa HTTPS filter memakai `local.invalid`.
- Untuk Universal Links, salin `ios/Flutter/LocalLinks.xcconfig.example` ke `ios/Flutter/LocalLinks.xcconfig`, ganti host, aktifkan Associated Domains pada App ID dan perbarui profil. Build iOS dengan `API_BASE_URL` yang sama. APNs memakai kapabilitas Push Notifications tersendiri.
- Tombol gambar terbaru di CCTV hanya muncul jika server mengizinkan akses. Buka buku bulanan untuk mengambil mutasi BRIAPI bila penyedia sudah dikonfigurasi dan pengguna berwenang. Tinjau sebelum menyimpan.

## Phase 16

Gunakan API skema 20 dan [panduan operator](../perumahan_web/PHASE-16.md). Aktifkan autentikator dari Keamanan akun. Simpan delapan kode pemulihan secara pribadi. Layar masuk juga menerima tautan email lewat **Verifikasi email** atau **Pakai tautan reset**. Jika alamat portal di Mac berbeda dari alamat emulator, salin 64 karakter kode dari tautan. Aplikasi hanya menghubungi API yang dipilih.

Buka **Layanan perumahan** dari beranda untuk melihat pilihan sesuai peran. Warga dapat menemukan kode paket, memilih usulan per rumah, memantau saldo dan membuka pesan laporan. **Surat warga** menangani permohonan dan PDF. Pengurus yang berhak dapat membuka **Rekonsiliasi dan tutup buku**, menempel CSV atau memeriksa pengeluaran. Simpan perubahan sensitif saat terhubung. Antrean luring tetap terbatas pada jenis kiriman yang didukung sebelumnya.

Setelah membuka **Kontak darurat** dalam keadaan tersambung, daftar terakhir dapat dipakai selama 30 hari jika jaringan terputus dan sesi masih tersedia. Waktu simpan ditampilkan pada daftar. Salinan di penyimpanan aman dipisah per akun, API dan perumahan lalu dibersihkan saat keluar. Uji push di **Perangkat aktif** memerlukan pendaftaran penerima. Setelah sesi berakhir, masuk kembali dan aktifkan push lagi.

## Perbaikan setelah audit

Gunakan [API skema 20](../perumahan_backend/OPERATIONS.md). Pemilik memberi tugas pada anggota aktif dari web. Di beranda Flutter, pemilik dan bendahara dapat memilih **Verifikasi iuran warga**. Ketuk tagihan untuk melihat bukti, referensi, serta pilihan menyetujui atau menolak dengan alasan. Kuitansi PDF tersedia setelah lunas. Pemeriksa memiliki akses baca. Tagihan sendiri memerlukan pengurus lain. Jika seseorang sudah memutuskan lebih dahulu, kembali ke daftar agar data diperbarui.

Pada notifikasi, gunakan **Lebih lama** atau **Lebih baru** untuk berpindah halaman. Filter berlaku untuk halaman yang ditampilkan. Saat koneksi putus, periksa status kiriman dalam antrean sebelum mengganti server. Permintaan SOS dan keputusan pembayaran selalu membutuhkan koneksi langsung.

## Phase 15 · Koneksi Server Manager

Jika [Server Manager](../perumahan_server/README.md) sudah mengelola demo, jangan jalankan `make demo` kedua. Pada build debug, keluar dari akun, buka **Koneksi server** di halaman login dan foto QR dari menu **Koneksi** di Mac. Pilih Wi-Fi untuk ponsel fisik atau Genymotion untuk emulator tersebut. Alamat juga bisa ditempel manual. Periksa alamat, ketuk **Uji dan simpan alamat**, lalu login kembali. Gunakan data demo di jaringan pribadi.

Pilihan disimpan per alamat bawaan build. Sesi dan antrean lokal terpisah per alamat. Kirim perubahan tertunda sebelum berganti server. Jika IP berubah, perbarui alamat dengan QR terbaru atau gunakan nama Bonjour pada perangkat yang mendukungnya. Build distribusi tetap memakai HTTPS yang ditetapkan saat build.

## Phase 14 — Pengaduan dan evaluasi

Gunakan [backend skema 13](../perumahan_backend/OPERATIONS.md). Dari **Laporan**, pilih kategori dan lampirkan foto JPG/PNG opsional hingga 2 MB dan 8 megapiksel. Pengiriman awal saat offline masuk antrean bersama foto. Tenggat mulai dihitung saat Go menerima laporan. Tindakan lainnya membutuhkan koneksi.

Ketuk kartu laporan untuk melihat tenggat, eskalasi, riwayat foto dan hasil. Setelah selesai, pelapor bisa memberi 1–5 bintang dan ulasan satu kali per penanganan. Bila kendala berlanjut, pilih **Ajukan ulang**, isi alasan dan tambahkan foto jika perlu.

Pengelola dapat membuka **Laporan warga** untuk menangani langsung, atau **Evaluasi layanan** untuk mengubah tenggat kategori dan memeriksa kinerja teknisi serta vendor. Untuk laporan bertiket, gunakan **Operasional**. Lampirkan foto sebelum saat mulai dan foto sesudah saat mengirim hasil. Pelapor dapat melihat foto, serta catatan hasil yang disetujui. Jangan sertakan informasi pribadi.

## Menjalankan pengembangan lokal

Gunakan Flutter 3.47.6 sesuai `.fvmrc`, SDK Android 36 dengan JDK 17, atau Xcode untuk simulator iOS. Bila memakai FVM, ganti `flutter` dengan `fvm flutter`.

Aplikasi utama dan Kabar memakai Gradle Wrapper 9.4.1, Android Gradle Plugin 9.2.1 dan Kotlin 2.4.20 melalui dukungan bawaan AGP. Setelah `flutter pub get`, jalankan `flutter analyze --suggestions` untuk memeriksa kompatibilitas. Uji kedua modul dengan `./gradlew --warning-mode=all :app:assembleDevDebug :push:assembleDevDebug` dari folder `android`. Di Windows gunakan `gradlew.bat`.

Flutter 3.47.6 masih memakai `applicationVariants` dan mengharuskan `android.newDsl=false`. Saat meningkatkan Flutter, uji DSL baru sebelum beralih ke AGP 10. Konfigurasi lokal di `android/flutter_pdfview` hanya berlaku untuk paket PDF 1.4.4. Versi lain memakai skrip bawaan paket dan perlu diuji ulang dengan perintah Gradle di atas.

1. Di direktori `perumahan_web` jalankan `make build` setelah dependensi web tersedia, lalu `make demo`. Server di `127.0.0.1:8080` melayani API dan web. Demo memakai `perumahan_backend/data/demo.db`. Pertahankan satu proses server per database.
2. Buka [portal lokal](http://localhost:8080) untuk membuat akun pengelola dan perumahan. Ikuti tautan verifikasi lokal di `perumahan_backend/data/outbox` pada komputer server. Undang akun penghuni atau petugas dan selesaikan pendaftaran lewat tautannya. Untuk akun dari impor lama, gunakan **Lupa kata sandi?**. Akun yang sudah terdaftar dapat menempel tautan atau kode di **Terima undangan**.
3. Jalankan `flutter pub get` di direktori ini, lalu pilih target perangkat.

| Target | Perintah |
| --- | --- |
| Android Emulator standar | `flutter run --flavor dev`. Host bawaan `10.0.2.2` mengarah ke Mac atau PC. |
| Genymotion lokal | Pilih **PERUMAHAN DEV (Genymotion)** di VS Code atau jalankan `.fvm/flutter_sdk/bin/flutter run --flavor dev --dart-define=API_BASE_URL=http://10.0.3.2:8080/api/v1` dari folder Flutter. Hentikan proses Flutter sebelumnya dan jalankan ulang saat mengganti alamat API. |
| Simulator iOS | `flutter run -d <id-simulator>`. Host bawaan `127.0.0.1`. |
| Android fisik dengan USB debugging | Jalankan `adb reverse tcp:8080 tcp:8080` lalu `flutter run --flavor dev --dart-define=API_BASE_URL=http://127.0.0.1:8080/api/v1`. |
| Server HTTPS | `flutter run --flavor dev --dart-define=API_BASE_URL=https://domain-anda/api/v1` |

Untuk pengujian melalui Wi-Fi, gunakan alamat server yang dapat dijangkau ponsel dan batasi akses jaringan ke perangkat uji. Gunakan data fiktif pada koneksi HTTP. Untuk build distribusi, tetapkan `API_BASE_URL` HTTPS dan siapkan penandatanganan sesuai platform. Contoh Android dengan `flutter build apk --release --flavor prod --dart-define=API_BASE_URL=https://domain-anda/api/v1`. Skrip Windows membaca variabel lingkungan `API_BASE_URL`.

## Phase 9 — Alamat dan penanggung jawab iuran

Setelah masuk, buka **Profil → Alamat Rumah**. Penanda **Penanggung jawab iuran rumah** berlaku untuk tagihan per rumah yang diterbitkan berikutnya, termasuk saat dipilih otomatis. Pengelola mengatur hubungan rumah dan keanggotaan di web. Ketika tersambung, aplikasi memperbarui profil melalui peristiwa `access` dan `houses`.

Pindah rumah tidak mengalihkan tagihan atau kuitansi lama. Penonaktifan akses di satu perumahan menyembunyikan layanan perumahan itu. Akun dan keanggotaan di tempat lain tetap tersedia. Hubungi pengelola untuk mengaktifkan kembali akses.

## Phase 8 — Keuangan dan dokumen

Gunakan backend skema 7. Dari **Iuran → Keuangan perumahan**, penghuni melihat saldo saat ini, arus kas, anggaran dan realisasi per kategori. Pilih bulan atau tahun. Laporan menggunakan WIB dan mengikuti perubahan server saat tersambung. Pengelola mengisi transaksi dan anggaran di web.

- Untuk tagihan per rumah, cek blok dan nomor rumah sebelum membayar. Hanya akun penerima yang melihat tagihan tersebut di antara penghuni.
- Saat konfirmasi, ketik referensi dan pilih **Lampirkan bukti transfer** bila diperlukan. Gunakan berkas JPG atau PNG maksimal 2 MiB dan 8 megapiksel melalui pemilih berkas perangkat. Di iOS simpan gambar ke File terlebih dahulu. Tutupi informasi pribadi yang tidak relevan. Konfirmasi memerlukan koneksi ke server.
- Setelah disetujui, tekan **Simpan kuitansi PDF** dan pilih lokasi yang privat. Menutup pemilih hanya membatalkan penyimpanan. Nomor kuitansi tetap sama saat diunduh lagi. Pemilih dokumen memakai integrasi Android dan iOS sehingga aplikasi perlu dibangun ulang setelah pembaruan ini.

## Phase 7 — Iuran dan tunggakan

Buka **Iuran** untuk melihat total tunggakan dan memilih **Semua**, **Tunggakan** atau rentang keterlambatan yang tersedia. Umur tagihan dihitung dalam hari kalender WIB. Pembayaran yang sedang diverifikasi tidak dihitung. Bila referensi ditolak, periksa alasannya lalu gunakan **Konfirmasi** untuk mengirim ulang.

Tagihan berulang ditandai **Iuran bulanan**. Tanggal pengingat terakhir menunjukkan kapan server memasukkan pengingat ke kotak masuk. Untuk mendapat pemberitahuan di ponsel, aktifkan kategori **Iuran warga**, izin notifikasi dan penerima push. Pengelola mengatur jadwal dari web. Aplikasi hanya menampilkan tagihan milik akun yang masuk.

## Keamanan akun

Buka **Profil → Keamanan akun**. Akun yang belum memiliki perumahan juga dapat membuka keamanan dari halaman awal setelah login.

- **Perangkat** menampilkan tiap sesi aktif dan pendaftaran push yang terkait. Sentuh pensil untuk memberi nama, termasuk jika beberapa sesi berasal dari satu ponsel. Pilih satu perangkat lain atau semua perangkat lain, lalu konfirmasi untuk mengakhiri akses dan pendaftaran push terkait. Perangkat yang sedang offline akan meminta login setelah tersambung kembali.
- **Aktivitas** menampilkan riwayat akses dan perubahan akun yang dicatat sejak server memakai skema 5. Muat halaman berikutnya untuk melihat aktivitas lama.
- **Notifikasi** mengatur pengumuman, iuran, laporan, kunjungan tamu dan forum di semua perangkat akun, termasuk perubahan dari web. Kotak masuk tetap menyimpan pemberitahuan saat kategori dimatikan. Untuk menerima push, aktifkan juga izin sistem dan pendaftaran pada ponsel.

Gunakan backend dengan [API keamanan akun](../perumahan_backend/API.md#keamanan-akun-dan-perangkat). Masa berlaku sesi tujuh hari. Nama perangkat perlu diatur kembali setelah login baru.

## Sinkronisasi

- Token Bearer disimpan melalui penyimpanan aman perangkat. Aplikasi memeriksa sesi saat dibuka kembali. Perubahan kata sandi mencabut sesi di semua perangkat.
- Flutter menerima SSE dari `/events` dan memuat ulang data terkait lewat REST. Dasbor web memperbarui laporan, iuran, pengumuman dan informasi perumahan tanpa memuat ulang halaman. Saat aplikasi aktif kembali, Flutter melanjutkan dari posisi terakhir per akun dan server. Jika riwayat tidak lagi tersedia aplikasi membaca kondisi terbaru.
- Ikon lonceng menampilkan jumlah yang belum dibaca dalam 100 pemberitahuan terbaru di perumahan terpilih. **Tandai semua dibaca** tersinkron antarperangkat. Aktifkan **Notifikasi perangkat** di halaman tersebut untuk meminta izin sistem. Pesan singkat hanya dikirim selama koneksi aplikasi berjalan. Jika sistem menangguhkan atau menutup aplikasi, pembaruan diambil saat aplikasi aktif kembali. Untuk tetap menerima pesan setelah proses aplikasi utama berhenti, aktifkan push sesuai petunjuk berikut.
- Saat koneksi gagal setelah formulir dibuka, laporan, pendaftaran tamu, topik dan balasan forum masuk antrean lokal yang dilindungi. Maksimum 50 kiriman per akun dan server. Pengiriman ulang memakai ID yang sama. Ketuk indikator kiriman tertunda untuk memeriksa, mencoba lagi atau menghapus kiriman. Keluar dari akun tidak menghapus antreannya. Hanya akun yang sama di server yang sama yang dapat melanjutkannya.
- Akses pertama ke data, konfirmasi pembayaran, pemesanan fasilitas, perubahan akun dan pencatatan kedatangan membutuhkan server. Tidak ada salinan lengkap data penghuni di perangkat.

## Push saat aplikasi ditutup

Pengiriman aktif setelah pengguna mendaftarkan perangkat. Server Go harus tetap berjalan. Setiap sesi berlaku tujuh hari. Setelah sesi berakhir, login lalu aktifkan push lagi. Logout yang diterima server atau penggantian kata sandi mencabut akses. Gunakan **Notifikasi → Push saat aplikasi ditutup** untuk mengaktifkan atau mencabut pendaftaran saat terhubung. Selama opsi ini aktif, aplikasi menghindari notifikasi lokal ganda dan tetap memperbarui tampilan melalui sinkronisasi biasa.

### Android 8 atau lebih baru

Pasang dua APK dengan flavor dan sertifikat penandatanganan yang sama. **Kabar Perumahan** adalah aplikasi pendamping yang menjaga koneksi langsung ke Go. Penerima memakai izin terpisah, menyimpan rahasia dengan Android Keystore dan menampilkan pesan ringkas seperti *Pengumuman baru*. Data lengkap tetap di aplikasi utama. Penerima memakai data dan baterai serta menampilkan status koneksi yang bisa dihentikan pengguna.

Dari direktori `perumahan`, untuk emulator standar dengan server demo di komputer jalankan

```sh
flutter build apk --flavor dev --debug
(cd android && ./gradlew :push:assembleDevDebug)
adb install -r build/app/outputs/flutter-apk/app-dev-debug.apk
adb install -r build/push/outputs/apk/dev/debug/push-dev-debug.apk
```

Untuk ponsel uji lewat USB, jalankan `adb reverse tcp:8080 tcp:8080` dan tambahkan `--dart-define=API_BASE_URL=http://127.0.0.1:8080/api/v1` ke perintah build aplikasi utama. Pertahankan koneksi USB. Penerima memakai alamat dari aplikasi utama. Untuk pemakaian mandiri, tetapkan URL HTTPS yang dapat dijangkau ponsel. Gunakan `--flavor prod --release` untuk aplikasi utama dan `:push:assembleProdRelease` untuk penerima. Siapkan `android/key.properties` dan periksa kedua sertifikat distribusi. Untuk Google Play, deklarasikan dan jelaskan penggunaan [foreground service specialUse](https://developer.android.com/develop/background-work/services/fgs/service-types) di Play Console sebelum distribusi.

1. Masuk ke Perumahan, ketuk lonceng dan nyalakan **Push saat aplikasi ditutup**. Pilih **Aktifkan penerima** di Kabar Perumahan. Izinkan notifikasi jika diminta.
2. Pastikan status **Terhubung ke server** muncul. Tutup Perumahan. Untuk pengujian debug, gunakan `adb shell am force-stop com.app.perumahan.dev`. Buat pengumuman di web dari akun pengelola di perumahan yang sama. Periksa panel notifikasi. `adb shell pidof com.app.perumahan.dev` semestinya tidak mencetak PID sampai aplikasi dibuka kembali.
3. Jika koneksi terputus, penerima mencoba kembali dan melanjutkan pesan yang belum dibaca sejak posisi terakhir. Penghematan baterai dapat menunda pengiriman. Setelah reboot atau jika sistem menghentikan penerima, buka Kabar Perumahan dan pilih **Sambungkan kembali**. Jika memilih **Hentikan** atau menghapus data penerima, matikan lalu nyalakan ulang opsi push di Perumahan untuk memasangkan ulang. Status pendaftaran di aplikasi utama menunjukkan catatan server. Periksa notifikasi Kabar Perumahan untuk melihat status koneksi saat ini.

### iPhone

Gunakan Apple Push Notification service (APNs). Tidak perlu aplikasi pendamping. Aktifkan kapabilitas **Push Notifications** di Apple Developer untuk App ID dan pastikan target Runner memakai tim, bundle ID dan profil dengan entitlement `aps-environment`. Debug menggunakan development dan server sandbox. Profile dan Release menggunakan production dengan profil distribusi yang sesuai. Cocokkan dengan [konfigurasi APNs di server](../perumahan_backend/README.md#push-mobile).

Bangun aplikasi dengan `API_BASE_URL` HTTPS yang bisa diakses iPhone. Aktifkan push dari halaman notifikasi, izinkan pemberitahuan, lalu tutup aplikasi dan kirim pengumuman dari web. Uji pengiriman nyata pada iPhone dengan provisioning yang sesuai. Build simulator dan pengujian penyedia tiruan hanya memvalidasi integrasi kode. Pengiriman bergantung pada APNs, izin, konektivitas dan pengaturan iOS. Setelah pengguna menghentikan paksa aplikasi, buka kembali untuk memulihkan registrasi bila perlu.

## Pengujian

```sh
flutter analyze
(cd ../perumahan_backend && make build)
GO_TEST_BINARY="$PWD/../perumahan_backend/perumahan" flutter test
```

Variabel `GO_TEST_BINARY` mengaktifkan pengujian Flutter ke server Go baru di port loopback acak dengan database dan email sementara. Tanpa variabel ini hanya pengujian unit dan widget yang berjalan.

Uji manual memakai dua sesi dengan perumahan sama. Buat pengumuman di web saat kotak notifikasi mobile terbuka. Kirim laporan dari ponsel, ubah status di web dan periksa riwayat di ponsel. Terakhir putus jaringan, simpan satu laporan, lalu sambungkan kembali dan pastikan hanya ada satu laporan baru.

## Phase 10 — Pos keamanan

Buka **Pos keamanan** dari beranda. Pendaftaran tamu mendukung antrean. Setelah persetujuan, pendaftar dapat memperlihatkan QR atau membagikan tangkapan layar secara pribadi. Petugas memilih **Pindai QR**, mengambil foto atau memilih gambar, memeriksa identitas dan mengonfirmasi masuk. Kode juga dapat ditempel manual. QR hanya berlaku sekali pada tanggal kunjungan WIB. Foto diproses di perangkat.

Daftarkan pelat di **Kendaraan**. Petugas dapat mencari kendaraan serta mencatat masuk dan keluar. Pengelola menjadwalkan piket. Petugas mulai piket sesuai rentang jadwal dan mengakhiri dengan catatan serah terima.

**Minta bantuan darurat** mengirim kategori dan lokasi ke petugas serta pengelola. Pastikan lokasi benar. Permintaan memerlukan koneksi langsung, tanpa antrean atau pengiriman ulang otomatis. Periksa status sampai ada respons. Gunakan tombol kontak bila tidak ada respons. Aplikasi tidak menelepon layanan darurat umum. Penerimaan push saat aplikasi ditutup tetap memerlukan konfigurasi perangkat.

## Phase 11 — Fasilitas dan lingkungan

Gunakan [server Go skema 10](../perumahan_backend/OPERATIONS.md#fasilitas-dan-lingkungan). Pengelola mengatur katalog, jadwal, kamera, publikasi dan kode wilayah cuaca melalui [portal web](http://localhost:8080/lingkungan/).

- Buka **Booking** untuk melihat fasilitas dan jam penggunaan dalam WIB. Satu slot berlaku untuk satu pemesan. Periksa **Riwayat reservasi** untuk membaca keputusan dan alasan. Pengelola juga bisa menyetujui, menolak atau membatalkan lewat layar ini. Pembatalan harus dilakukan sebelum mulai.
- **CCTV** menyaring kamera sesuai hak akses. Status diatur oleh pengelola. Perangkat perlu bisa menjangkau alamat layanan siaran.
- Beranda menampilkan pengangkutan sampah terdekat dan kondisi lingkungan. Buka **Jadwal** untuk semua rute, atau **Kontak** untuk membuka nomor di aplikasi telepon. Notifikasi baru mengarah ke jenis informasi yang sesuai. **Cuaca** mengambil prakiraan dari BMKG bila kode wilayah tersedia.

## Phase 12 — Operasional

Buka **Lainnya → Operasional** atau ketuk notifikasi pekerjaan. Pengelola mengatur inventaris, teknisi, vendor dan jadwal melalui [web](http://localhost:8080/operasional/). Di ponsel pengelola dapat meninjau data tersebut, membuat tiket, memilih penanggung jawab, memeriksa hasil dan mencatat biaya. Pembukuan lewat ponsel memakai tanggal server saat ini dalam WIB. Gunakan web untuk tanggal pengeluaran lain dan koreksi buku kas.

Teknisi yang terhubung ke akun anggota aktif hanya melihat tugas miliknya. Pilih **Mulai pekerjaan**, lalu **Kirim hasil** dengan catatan. Pengelola dapat mengembalikan pekerjaan, menyelesaikannya atau membatalkan dengan alasan. Perubahan memerlukan koneksi server. Jika koneksi putus saat menyimpan, muat ulang tiket dan cek riwayat sebelum mencoba lagi.

## Phase 13 — Dasbor prioritas dan notifikasi

Gunakan server Go dengan skema 12. Beranda menyajikan pekerjaan sesuai peran di perumahan terpilih, diperbarui saat ada perubahan data dan tiap menit. Kotak masuk menampilkan sampai 100 pesan, dapat dicari dan difilter menurut kategori atau status baca. Menandai satu pesan atau semua pesan akan tersinkron ke web dan perangkat lain. Pengaturan push tidak menyembunyikan pekerjaan. Peringatan darurat selalu aktif.

Pengelola bisa melihat daftar iuran dan laporan warga melalui prioritas. Tombol tindak lanjut membuka portal di host server Go dan memerlukan sesi web. Akses warga dan petugas tetap mengikuti keanggotaan aktif.
