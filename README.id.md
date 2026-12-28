# Cute Mac Monitoring

[English](README.md) | Bahasa Indonesia

Kucing kecil di tepi layar yang memantau MacBook kamu. Kalau Mac panas, dia ikut kesal. Kalau kepalanya dielus dengan kursor, dia senang.

![Widget terbuka di mode terang](gambar/terang.png)

## Yang ditampilkan

- Pemakaian dan suhu CPU serta GPU, juga RAM terpakai
- Tiga aplikasi yang paling membebani CPU. Klik namanya untuk menutup aplikasi itu.
- Sisa waktu baterai, kesehatan baterai, kesehatan SSD, dan kipas
- Kecepatan internet (dinyalakan lewat pengaturan)
- Baterai headset, mouse, atau keyboard yang sedang tersambung

Klik ikon gerigi di widget untuk memilih data yang tampil dan mengganti temanya. Ada 20 tema bergambar dan satu tema polos, masing-masing untuk mode terang dan gelap.

![Widget terbuka di mode gelap](gambar/gelap.png)

## Ganti karakternya

Klik ikon gerigi, lalu pilih salah satu dari enam kepala 3D: kucing MATCH ON, kucing putih, shiba, pudel, panda, atau rubah. Semuanya melirik kursor, bisa dielus, dan kesal kalau Mac panas.

![Pilihan karakter dan tema di jendela pengaturan](gambar/karakter.png)

## Bahasa

Tulisan di widget mengikuti bahasa utama macOS. Kalau macOS memakai bahasa Indonesia, widget ikut berbahasa Indonesia. Untuk bahasa lain, widget memakai bahasa Inggris.

## Yang dibutuhkan

- Mac dengan chip Apple (M1 atau lebih baru)
- macOS 13 atau lebih baru

Aplikasi ini baru dicoba di satu MacBook dengan macOS 15. Di model lain, sebagian data bisa tampil sebagai "–".

## Cara pasang

1. Unduh `Cute-Mac-Monitoring-1.0.zip` dari halaman Releases, lalu buka.
2. Pindahkan `Cute Mac Monitoring.app` ke folder Applications.
3. Buka aplikasinya. macOS akan memblokirnya, karena aplikasi ini tidak terdaftar di Apple.
4. Buka System Settings > Privacy & Security, gulir ke bawah, lalu klik **Open Anyway**.

Widget muncul di tepi kanan layar. Arahkan kursor ke sana untuk membukanya, klik kanan untuk melihat menu.

Saat pertama dibuka, aplikasi meminta izin notifikasi untuk peringatan panas dan mengatur dirinya agar terbuka saat login. Keduanya bisa dimatikan dari menu klik kanan.

## Build sendiri

Pasang alat pengembang Apple dengan `xcode-select --install`, lalu jalankan:

```sh
./build.sh
```

Hasilnya ada di `~/Applications/Cute Mac Monitoring.app`.

## Privasi

Semua data dibaca dan ditampilkan di Mac kamu sendiri. Aplikasi ini tidak mengirim apa pun ke internet.

## Batasan

Suhu dan baterai headset dibaca lewat fungsi internal macOS, karena Apple tidak menyediakan cara resminya. Data itu bisa berhenti muncul setelah macOS diperbarui.

## Cara hapus

1. Klik kanan widget, matikan **Buka saat login** (**Open at login**), lalu pilih **Tutup Cute Mac Monitoring** (**Quit Cute Mac Monitoring**).
2. Hapus `Cute Mac Monitoring.app`.
3. Untuk menghapus pengaturannya juga, jalankan `defaults delete local.monitor-mac`.

## Lisensi

Kode memakai lisensi MIT, lihat `LICENSE`. Gambar hewan dan logonya punya aturan sendiri, lihat `LICENSE-GAMBAR.md`.
