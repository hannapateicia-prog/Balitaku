CREATE DATABASE IF NOT EXISTS db_balitaku
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE db_balitaku;

-- 1. Tabel Puskesmas (Tingkat Wilayah)
CREATE TABLE puskesmas (
    id INT AUTO_INCREMENT PRIMARY KEY,
    kode_puskesmas VARCHAR(20) NOT NULL UNIQUE,
    nama_puskesmas VARCHAR(120) NOT NULL,
    kecamatan VARCHAR(100) NOT NULL,
    kota VARCHAR(100) NOT NULL,
    alamat TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 2. Tabel Posyandu (Di bawah naungan Puskesmas)
CREATE TABLE posyandu (
    id INT AUTO_INCREMENT PRIMARY KEY,
    puskesmas_id INT NOT NULL,
    nama_posyandu VARCHAR(120) NOT NULL,
    kelurahan VARCHAR(100) NOT NULL,
    alamat TEXT,
    kode_terminal_kader VARCHAR(50) NOT NULL COMMENT 'Kode akses komputer admin untuk login Kader',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (puskesmas_id) REFERENCES puskesmas(id) ON DELETE RESTRICT
);

-- 3. Tabel Users (Autentikasi 4 Role)
CREATE TABLE users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nama_lengkap VARCHAR(120) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    no_hp VARCHAR(20),
    role ENUM(
        'orang_tua',
        'admin_posyandu',
        'koordinator_puskesmas',
        'kader_posyandu'
    ) NOT NULL,
    posyandu_id INT NULL COMMENT 'Terisi untuk Admin Posyandu & Kader',
    puskesmas_id INT NULL COMMENT 'Terisi untuk Koordinator Puskesmas',
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (posyandu_id) REFERENCES posyandu(id) ON DELETE SET NULL,
    FOREIGN KEY (puskesmas_id) REFERENCES puskesmas(id) ON DELETE SET NULL
);

-- 4. Tabel Peserta (Data Inti Balita 0-5 Tahun & Ibu Hamil)
CREATE TABLE peserta (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL COMMENT 'Akun Orang Tua / Ibu Hamil pemilik data',
    posyandu_id INT NOT NULL,
    nik VARCHAR(16) NOT NULL UNIQUE,
    nama_lengkap VARCHAR(120) NOT NULL,
    kategori ENUM('balita', 'ibu_hamil') NOT NULL,
    jenis_kelamin ENUM('L', 'P') NOT NULL,
    tanggal_lahir DATE NOT NULL,
    nama_ibu_kandung VARCHAR(120),
    alamat_domisili TEXT,
    -- Khusus Ibu Hamil (NULL jika kategori = balita)
    hpht DATE NULL COMMENT 'Hari Pertama Haid Terakhir',
    golongan_darah ENUM('A', 'B', 'AB', 'O', '-') DEFAULT '-',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (posyandu_id) REFERENCES posyandu(id) ON DELETE RESTRICT
);

-- 5. Tabel Jadwal Posyandu (Dikelola oleh Kader di Komputer Admin)
CREATE TABLE jadwal_posyandu (
    id INT AUTO_INCREMENT PRIMARY KEY,
    posyandu_id INT NOT NULL,
    judul_kegiatan VARCHAR(150) NOT NULL,
    tanggal DATE NOT NULL,
    jam_mulai TIME NOT NULL,
    jam_selesai TIME NOT NULL,
    nama_kader_nakes VARCHAR(150) NOT NULL,
    lokasi VARCHAR(200) NOT NULL,
    kuota_antrean INT DEFAULT 50,
    status ENUM('terjadwal', 'berlangsung', 'selesai', 'dibatalkan') DEFAULT 'terjadwal',
    created_by INT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (posyandu_id) REFERENCES posyandu(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL
);

-- 6. Tabel Antrean Online
CREATE TABLE antrean (
    id INT AUTO_INCREMENT PRIMARY KEY,
    jadwal_id INT NOT NULL,
    peserta_id INT NOT NULL,
    nomor_antrean INT NOT NULL,
    kode_tiket VARCHAR(20) NOT NULL UNIQUE COMMENT 'Contoh: A-001',
    status ENUM('menunggu', 'diperiksa', 'selesai', 'batal') DEFAULT 'menunggu',
    waktu_daftar TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_jadwal_peserta (jadwal_id, peserta_id),
    FOREIGN KEY (jadwal_id) REFERENCES jadwal_posyandu(id) ON DELETE CASCADE,
    FOREIGN KEY (peserta_id) REFERENCES peserta(id) ON DELETE CASCADE
);

-- 7. Tabel Riwayat Pemeriksaan / Checkup (Sumber Grafik Real-Time)
CREATE TABLE riwayat_pemeriksaan (
    id INT AUTO_INCREMENT PRIMARY KEY,
    peserta_id INT NOT NULL,
    antrean_id INT NULL,
    jadwal_id INT NULL,
    diinput_oleh INT NULL COMMENT 'ID Kader Posyandu yang menginput via Komputer Admin',
    tanggal_periksa DATE NOT NULL,
    berat_badan_kg DECIMAL(5,2) NOT NULL,
    -- Metrik Khusus Balita
    tinggi_badan_cm DECIMAL(5,2) NULL,
    lingkar_kepala_cm DECIMAL(5,2) NULL,
    imunisasi_diberikan VARCHAR(150) NULL,
    -- Metrik Khusus Ibu Hamil
    usia_kehamilan_minggu INT NULL,
    tinggi_fundus_uteri_cm DECIMAL(5,2) NULL,
    tekanan_darah VARCHAR(20) NULL COMMENT 'Contoh: 110/70',
    lila_cm DECIMAL(4,1) NULL COMMENT 'Lingkar Lengan Atas',
    -- Evaluasi Umum
    status_gizi ENUM('gizi_baik', 'gizi_kurang', 'gizi_lebih', 'stunting', 'normal_kehamilan', 'risiko_tinggi') NOT NULL,
    catatan_petugas TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (peserta_id) REFERENCES peserta(id) ON DELETE CASCADE,
    FOREIGN KEY (antrean_id) REFERENCES antrean(id) ON DELETE SET NULL,
    FOREIGN KEY (jadwal_id) REFERENCES jadwal_posyandu(id) ON DELETE SET NULL,
    FOREIGN KEY (diinput_oleh) REFERENCES users(id) ON DELETE SET NULL
);

-- 8. Tabel Artikel Edukasi (Terintegrasi URL Resmi)
CREATE TABLE artikel_edukasi (
    id INT AUTO_INCREMENT PRIMARY KEY,
    judul VARCHAR(200) NOT NULL,
    kategori ENUM('gizi_balita', 'imunisasi', 'kehamilan', 'tumbuh_kembang', 'parenting') NOT NULL,
    ringkasan TEXT NOT NULL,
    sumber_resmi VARCHAR(100) NOT NULL COMMENT 'Contoh: Kemenkes RI, IDAI, WHO, BKKBN',
    url_resmi VARCHAR(500) NOT NULL,
    created_by INT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL
);

-- 9. Tabel Masukan & Pengaduan
CREATE TABLE pengaduan (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    posyandu_id INT NOT NULL,
    kategori ENUM('pelayanan', 'jadwal', 'fasilitas', 'aplikasi', 'lainnya') NOT NULL,
    subjek VARCHAR(150) NOT NULL,
    isi_pesan TEXT NOT NULL,
    status ENUM('baru', 'diproses', 'selesai') DEFAULT 'baru',
    balasan_admin TEXT NULL,
    replied_by INT NULL,
    replied_at TIMESTAMP NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (posyandu_id) REFERENCES posyandu(id) ON DELETE CASCADE,
    FOREIGN KEY (replied_by) REFERENCES users(id) ON DELETE SET NULL
);

-- 10. Tabel Laporan Bulanan (Dikelola Admin Posyandu)
CREATE TABLE laporan_bulanan (
    id INT AUTO_INCREMENT PRIMARY KEY,
    posyandu_id INT NOT NULL,
    bulan TINYINT NOT NULL CHECK (bulan BETWEEN 1 AND 12),
    tahun YEAR NOT NULL,
    total_kunjungan_balita INT DEFAULT 0,
    total_kunjungan_bumil INT DEFAULT 0,
    total_stunting INT DEFAULT 0,
    catatan_evaluasi TEXT,
    created_by INT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_laporan_periode (posyandu_id, bulan, tahun),
    FOREIGN KEY (posyandu_id) REFERENCES posyandu(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL
);

-- A. View Terbatas untuk Kader Posyandu
-- Menyembunyikan data inti sensitif (NIK, alamat, no HP orang tua) saat Kader melihat antrean
CREATE OR REPLACE VIEW v_antrean_kader AS
SELECT
    a.id AS antrean_id,
    a.kode_tiket,
    a.nomor_antrean,
    a.status AS status_antrean,
    j.id AS jadwal_id,
    j.tanggal AS tanggal_jadwal,
    p.id AS peserta_id,
    p.nama_lengkap AS nama_peserta,
    p.kategori,
    p.jenis_kelamin,
    TIMESTAMPDIFF(MONTH, p.tanggal_lahir, CURDATE()) AS usia_bulan
FROM antrean a
JOIN jadwal_posyandu j ON a.jadwal_id = j.id
JOIN peserta p ON a.peserta_id = p.id;

-- B. View Rekap Statistik Wilayah untuk Koordinator Puskesmas
CREATE OR REPLACE VIEW v_rekap_statistik_puskesmas AS
SELECT
    pk.id AS puskesmas_id,
    pk.nama_puskesmas,
    pk.kecamatan,
    COUNT(DISTINCT py.id) AS jumlah_posyandu,
    COUNT(DISTINCT CASE WHEN p.kategori = 'balita' THEN p.id END) AS total_balita,
    COUNT(DISTINCT CASE WHEN p.kategori = 'ibu_hamil' THEN p.id END) AS total_ibu_hamil,
    COUNT(DISTINCT CASE WHEN rp.status_gizi = 'stunting' THEN rp.peserta_id END) AS kasus_stunting,
    COUNT(DISTINCT CASE WHEN rp.status_gizi = 'risiko_tinggi' THEN rp.peserta_id END) AS bumil_risiko_tinggi
FROM puskesmas pk
LEFT JOIN posyandu py ON py.puskesmas_id = pk.id
LEFT JOIN peserta p ON p.posyandu_id = py.id
LEFT JOIN riwayat_pemeriksaan rp ON rp.peserta_id = p.id
GROUP BY pk.id, pk.nama_puskesmas, pk.kecamatan;

INSERT INTO puskesmas (kode_puskesmas, nama_puskesmas, kecamatan, kota, alamat)
VALUES ('PKM-001', 'Puskesmas Kecamatan Utara', 'Medan Utara', 'Medan', 'Jl. Kesehatan No. 10');

INSERT INTO posyandu (puskesmas_id, nama_posyandu, kelurahan, alamat, kode_terminal_kader)
VALUES (1, 'Posyandu Melati 04', 'Kelurahan Harapan', 'Balai Warga RW 04', 'POSYANDU2026');

-- Catatan: Ganti password_hash dengan hash bcrypt di backend produksi
INSERT INTO users (nama_lengkap, email, password_hash, no_hp, role, posyandu_id, puskesmas_id) VALUES
('Nadia Putri', 'ibu.nadia@gmail.com', '$2y$10$contohhash123456', '081234567890', 'orang_tua', 1, NULL),
('Siti Rahma (Admin)', 'admin@posyandu-melati.id', '$2y$10$contohhash123456', '081298765432', 'admin_posyandu', 1, NULL),
('dr. Hendra Wijaya', 'koor@puskesmas-utara.go.id', '$2y$10$contohhash123456', '081311223344', 'koordinator_puskesmas', NULL, 1),
('Kader Lestari', 'kader@posyandu-melati.id', '$2y$10$contohhash123456', '081355667788', 'kader_posyandu', 1, NULL);

INSERT INTO peserta (user_id, posyandu_id, nik, nama_lengkap, kategori, jenis_kelamin, tanggal_lahir, nama_ibu_kandung, alamat_domisili)
VALUES (1, 1, '1271015005240001', 'Arka Pratama', 'balita', 'L', '2024-05-10', 'Nadia Putri', 'Jl. Melati No. 12 RW 04');

INSERT INTO jadwal_posyandu (posyandu_id, judul_kegiatan, tanggal, jam_mulai, jam_selesai, nama_kader_nakes, lokasi, created_by)
VALUES (1, 'Penimbangan & Imunisasi Rutin', '2026-12-15', '08:00:00', '11:30:00', 'Bidan Rina & Kader Lestari', 'Balai Warga RW 04', 4);

INSERT INTO artikel_edukasi (judul, kategori, ringkasan, sumber_resmi, url_resmi, created_by)
VALUES (
    'Panduan MPASI Sesuai Usia untuk Cegah Stunting',
    'gizi_balita',
    'Pedoman resmi pemberian makanan pendamping ASI mulai usia 6 bulan.',
    'Kemenkes RI',
    'https://ayosehat.kemkes.go.id/',
    2
);