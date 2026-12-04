"""Membuat template jadwal siap-impor (XLSX dan CSV).

Jalankan dari root repo:
    python tool/make_template.py

Hasil: docs/template/template_jadwal.xlsx, template_jadwal.csv, dan
contoh_kalimat.xlsx (bahan uji asisten). Isi contoh fiktif; ganti dengan
jadwal sendiri lalu impor lewat Agenda → Impor → Pilih file. Butuh
openpyxl.
"""
import csv
import datetime as dt
import os

import openpyxl
from openpyxl.styles import Font

OUT = os.path.join('docs', 'template')
os.makedirs(OUT, exist_ok=True)

HEAD = ['Tanggal', 'Kegiatan', 'Jam', 'Kategori', 'Catatan']
ROWS = [
    (dt.date(2027, 1, 4), 'Awal semester', '', 'Pekerjaan',
     'Jam kosong = kegiatan tanpa jam (tanpa pengingat)'),
    (dt.date(2027, 1, 6), 'Rapat guru', '13.00-15.00', 'Pekerjaan',
     'Rentang jam: mulai-selesai'),
    (dt.date(2027, 1, 8), 'Kuliah basis data', '08.00', 'Kuliah',
     'Hanya jam mulai juga boleh'),
    (dt.date(2027, 1, 9), 'Servis motor', '16.00', 'Pribadi',
     'Kategori: nama kategori di Pengaturan → Kategori (boleh kosong)'),
    (dt.date(2027, 1, 11), 'Libur yayasan', '', '',
     'Kegiatan beberapa hari: tulis satu baris per hari'),
    (dt.date(2027, 1, 12), 'Libur yayasan', '', '', ''),
    (dt.date(2027, 1, 13), 'Rapat koordinasi bulanan', '09.00-11.00',
     'Rapat Koordinasi', 'Kategori baru: bawaannya Alarm'),
    (dt.date(2027, 1, 14), 'Setor tabungan', '10.00', 'Bank', ''),
]

PETUNJUK = [
    'Template jadwal Pengingat Pribadi. Satu baris = satu kegiatan.',
    'Tanggal: isi sebagai tanggal (Excel) atau teks 2027-01-04. Hindari 04/01 yang ambigu.',
    'Kegiatan: judul (wajib).',
    'Jam: kosong = tanpa jam; "08.00" = jam mulai; "13.00-15.00" = mulai-selesai.',
    'Kategori: nama kategori (Pribadi, Kuliah, Pekerjaan, Rapat Event, Agenda Yayasan, '
    'Rapat Koordinasi, Rapat TU / TPS, Organisasi, Bank, atau buatan sendiri). '
    'Kosong = pilihan "Kategori bila kolom kosong".',
    'Catatan: opsional (lokasi, keterangan).',
    'Jangan ubah judul kolom di baris 1; aplikasi mengenali kolom dari judulnya.',
    'Impor: Agenda → Impor → Pilih file → pilih sheet "Jadwal" → Tabel → Lanjut.',
]


def xlsx():
    wb = openpyxl.Workbook()
    ws = wb.active
    ws.title = 'Jadwal'
    ws.append(HEAD)
    for c in ws[1]:
        c.font = Font(bold=True)
    for r in ROWS:
        ws.append(list(r))
        ws.cell(row=ws.max_row, column=1).number_format = 'DD/MM/YYYY'
    for col, w in zip('ABCDE', [13, 30, 13, 12, 55]):
        ws.column_dimensions[col].width = w
    ws.freeze_panes = 'A2'
    info = wb.create_sheet('Petunjuk')
    for line in PETUNJUK:
        info.append([line])
    info.column_dimensions['A'].width = 100
    wb.save(os.path.join(OUT, 'template_jadwal.xlsx'))


def csv_file():
    with open(os.path.join(OUT, 'template_jadwal.csv'), 'w', newline='',
              encoding='utf-8') as f:
        w = csv.writer(f)
        w.writerow(HEAD)
        for d, *rest in ROWS:
            w.writerow([d.isoformat(), *rest])


# ---- Bahan uji asisten (permintaan pemilik produk 30 Nov 2026)
KALIMAT_HEAD = ['Kalimat', 'Keterangan (opsional)']
KALIMAT_CONTOH = [
    ('bsk rakor jm 9 di aula', 'singkatan'),
    ('eh besok ada rapat TU jam 2 siang ya', 'santai'),
    ('Mohon diingatkan rapat koordinasi besok pukul 09.00', 'formal'),
    ('jam 9 besok rakor', 'urutan dibalik'),
    ('setor ke bank tgl 5 jam 10 pagi', 'tanggal'),
    ('rapat kordinasi besk jam 9', 'salah ketik (sengaja)'),
    ('rakor besok', 'info kurang: harus ditanya jamnya'),
    ('rakor besok mundur jadi jam 10', 'ubah jadwal'),
    ('batalkan rakor besok', 'batal'),
    ('besok ada apa aja?', 'lihat agenda'),
]
KALIMAT_PETUNJUK = [
    'Tulis kalimat seperti saat mengetik ke chat RITME, satu kalimat per baris.',
    'Tidak perlu menulis jawaban yang benar; Claude yang memberi label.',
    'Variasi yang berguna: singkatan (bsk, jm, tgl), santai/formal, urutan dibalik,',
    'format jam (09.00, 9:00, jam 9 pagi), tanggal (lusa, Senin depan, tgl 5, 5 Des),',
    'salah ketik, kalimat sengaja kurang (tanpa jam), ubah/batal/selesai/tunda,',
    'dan melihat agenda. Target 50–100 kalimat; baris contoh boleh dihapus.',
    'Kalimat di file ini tidak dikirim ke mana pun kecuali Anda sendiri yang membagikannya.',
]


def kalimat_xlsx():
    wb = openpyxl.Workbook()
    ws = wb.active
    ws.title = 'Kalimat'
    ws.append(KALIMAT_HEAD)
    for c in ws[1]:
        c.font = Font(bold=True)
    for r in KALIMAT_CONTOH:
        ws.append(list(r))
    ws.column_dimensions['A'].width = 60
    ws.column_dimensions['B'].width = 35
    ws.freeze_panes = 'A2'
    info = wb.create_sheet('Petunjuk')
    for line in KALIMAT_PETUNJUK:
        info.append([line])
    info.column_dimensions['A'].width = 100
    wb.save(os.path.join(OUT, 'contoh_kalimat.xlsx'))


xlsx()
csv_file()
kalimat_xlsx()
print('Template dibuat di', OUT)
