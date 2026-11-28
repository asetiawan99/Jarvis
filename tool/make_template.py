"""Membuat template jadwal siap-impor (XLSX dan CSV).

Jalankan dari root repo:
    python tool/make_template.py

Hasil: docs/template/template_jadwal.xlsx dan template_jadwal.csv. Isi
contoh fiktif; ganti dengan jadwal sendiri lalu impor lewat
Agenda → Impor → Pilih file. Butuh openpyxl.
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
     'Jam kosong = kegiatan seharian (tanpa notifikasi)'),
    (dt.date(2027, 1, 6), 'Rapat guru', '13.00-15.00', 'Pekerjaan',
     'Rentang jam: mulai-selesai'),
    (dt.date(2027, 1, 8), 'Kuliah basis data', '08.00', 'Kuliah',
     'Hanya jam mulai juga boleh'),
    (dt.date(2027, 1, 9), 'Servis motor', '16.00', 'Pribadi',
     'Kategori: Pribadi, Kuliah, atau Pekerjaan (boleh kosong)'),
    (dt.date(2027, 1, 11), 'Libur yayasan', '', '',
     'Kegiatan beberapa hari: tulis satu baris per hari'),
    (dt.date(2027, 1, 12), 'Libur yayasan', '', '', ''),
]

PETUNJUK = [
    'Template jadwal Pengingat Pribadi. Satu baris = satu kegiatan.',
    'Tanggal: isi sebagai tanggal (Excel) atau teks 2027-01-04. Hindari 04/01 yang ambigu.',
    'Kegiatan: judul (wajib).',
    'Jam: kosong = seharian; "08.00" = jam mulai; "13.00-15.00" = mulai-selesai.',
    'Kategori: Pribadi, Kuliah, atau Pekerjaan. Kosong = pilihan "Kategori bila kolom kosong".',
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


xlsx()
csv_file()
print('Template dibuat di', OUT)
