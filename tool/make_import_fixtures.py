"""Membuat file contoh terkontrol untuk test impor (Tahap C).

Jalankan dari root repo:
    python tool/make_import_fixtures.py

Hasil: test/fixtures/import/*. Semua nama dan isi fiktif (bukan data
pengguna). Butuh openpyxl.
"""
import datetime as dt
import os
import zipfile

import openpyxl

OUT = os.path.join('test', 'fixtures', 'import')
os.makedirs(OUT, exist_ok=True)


def roster_dates():
    wb = openpyxl.Workbook()
    ws = wb.active
    ws.title = 'Roster Des 2026'
    ws['A1'] = 'JADWAL SHIFT DESEMBER 2026'
    ws['A2'] = 'Nama'
    ws['B2'] = 'Jabatan'
    start = dt.date(2026, 12, 1)
    for i in range(14):
        c = ws.cell(row=2, column=3 + i, value=start + dt.timedelta(days=i))
        c.number_format = 'dd/mm/yyyy'
    rows = {
        'Andi': ['S', 'S', 'M', 'M', 'OFF', 'OS', 'OS', 'X', 's', 'S', 'M', '-', 'CUTI', 'OS'],
        'Budi': ['M', 'M', 'OFF', 'S', 'S', 'S', 'OFF', 'OS', 'OS', 'M', 'M', 'OFF', 'S', 'S'],
        'Citra': ['OS'] * 14,
    }
    for r, (name, codes) in enumerate(rows.items(), start=3):
        ws.cell(row=r, column=1, value=name)
        ws.cell(row=r, column=2, value='Operator')
        for i, code in enumerate(codes):
            ws.cell(row=r, column=3 + i, value=code)
    notes = wb.create_sheet('Catatan')
    notes['A1'] = 'S = Shift pagi 07-15, M = Shift malam 23-07'
    wb.save(os.path.join(OUT, 'roster_mendatar.xlsx'))


def roster_day_numbers():
    wb = openpyxl.Workbook()
    ws = wb.active
    ws.title = 'Januari 2027'
    ws['A1'] = 'Nama'
    for i in range(1, 11):
        ws.cell(row=1, column=1 + i, value=i)
    ws['A2'] = 'Andi'
    for i, code in enumerate(['S', 'S', 'M', 'M', 'OFF', 'S', 'S', 'M', 'M', 'OFF']):
        ws.cell(row=2, column=2 + i, value=code)
    wb.save(os.path.join(OUT, 'roster_nomor_hari.xlsx'))


def class_table():
    wb = openpyxl.Workbook()
    ws = wb.active
    ws.title = 'Ganjil 2026'
    ws.append(['Jadwal Kuliah Semester Ganjil'])
    ws.append(['Hari/Tanggal', 'Mata Kuliah', 'Jam', 'Ruang', 'Kategori'])
    ws.append(['01/12/2026', 'Basis Data', '08.00-09.40', 'R. 201', 'Kuliah'])
    ws.append(['02/12/2026', 'Rekayasa Perangkat Lunak', '10:00 - 11:40', 'R. 105', 'Kuliah'])
    d = ws.cell(row=5, column=1, value=dt.datetime(2026, 12, 3, 13, 0))
    d.number_format = 'dd/mm/yyyy hh:mm'
    ws.cell(row=5, column=2, value='Praktikum Jaringan')
    ws.cell(row=5, column=3, value='')
    ws.append([])
    ws.append(['04/12/2026', '', '08.00', '', ''])
    ws.append(['31/02/2026', 'Tanggal salah', '08.00', '', ''])
    ws.append(['05/12/2026', 'Ujian tengah semester', '', 'Aula', 'Kuliah'])
    wb.create_sheet('Kosong')
    wb.save(os.path.join(OUT, 'jadwal_kuliah.xlsx'))


def csv_files():
    rows = [
        'Tanggal;Kegiatan;Mulai;Selesai;Catatan',
        '01/02/2027;Rapat K3;09.00;10.30;"Ruang rapat; lantai 2"',
        '15/02/2027;Inspeksi SP 21;08.00;10.00;',
        '03/03/2027;Servis motor;16.00;;Bengkel',
    ]
    with open(os.path.join(OUT, 'jadwal_semicolon_bom.csv'), 'wb') as f:
        f.write(b'\xef\xbb\xbf' + '\r\n'.join(rows).encode('utf-8'))
    latin = 'Date,Event,Start\n2027-01-10,Caf\xe9 dengan klien,19.00\n'
    with open(os.path.join(OUT, 'jadwal_latin1.csv'), 'wb') as f:
        f.write(latin.encode('latin-1'))


ICS = r"""BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//Contoh//Kuliah//ID
BEGIN:VTIMEZONE
TZID:Asia/Jakarta
BEGIN:STANDARD
DTSTART:19700101T000000
TZOFFSETFROM:+0700
TZOFFSETTO:+0700
END:STANDARD
END:VTIMEZONE
BEGIN:VEVENT
UID:kuliah-basisdata@contoh
SUMMARY:Kuliah Basis Data
LOCATION:R. 201
DTSTART;TZID=Asia/Jakarta:20261130T080000
DTEND;TZID=Asia/Jakarta:20261130T094000
RRULE:FREQ=WEEKLY;BYDAY=MO,WE;UNTIL=20261231T235959Z
BEGIN:VALARM
TRIGGER:-PT15M
ACTION:DISPLAY
DESCRIPTION:Pengingat
END:VALARM
END:VEVENT
BEGIN:VEVENT
UID:kuliah-rpl@contoh
SUMMARY:Kuliah RPL
DTSTART;TZID=Asia/Jakarta:20261201T100000
DTEND;TZID=Asia/Jakarta:20261201T114000
RRULE:FREQ=WEEKLY;UNTIL=20261222T235959Z
EXDATE;TZID=Asia/Jakarta:20261208T100000
END:VEVENT
BEGIN:VEVENT
UID:kuliah-rpl@contoh
RECURRENCE-ID;TZID=Asia/Jakarta:20261215T100000
SUMMARY:Kuliah RPL (ruang pindah)
DTSTART;TZID=Asia/Jakarta:20261215T130000
DTEND;TZID=Asia/Jakarta:20261215T144000
END:VEVENT
BEGIN:VEVENT
UID:rapat-utc@contoh
SUMMARY:Rapat daring\, sesi 1
DESCRIPTION:Baris pertama\nBaris kedua
DTSTART:20261205T020000Z
DURATION:PT1H30M
END:VEVENT
BEGIN:VEVENT
UID:libur@contoh
SUMMARY:Libur nasional
DTSTART;VALUE=DATE:20261225
DTEND;VALUE=DATE:20261226
END:VEVENT
BEGIN:VEVENT
UID:batal@contoh
SUMMARY:Seminar dibatalkan
STATUS:CANCELLED
DTSTART;TZID=Asia/Jakarta:20261210T090000
END:VEVENT
BEGIN:VEVENT
UID:asistensi@contoh
SUMMARY:Asistensi
DTSTART;TZID=Asia/Jakarta:20261202T150000
DTEND;TZID=Asia/Jakarta:20261202T160000
RRULE:FREQ=DAILY;COUNT=3
END:VEVENT
BEGIN:VEVENT
UID:senin-kedua@contoh
SUMMARY:Rapat bulanan
DTSTART;TZID=Asia/Jakarta:20261214T090000
DTEND;TZID=Asia/Jakarta:20261214T100000
RRULE:FREQ=MONTHLY;BYDAY=2MO
END:VEVENT
BEGIN:VEVENT
UID:tanpa-mulai@contoh
SUMMARY:Rusak
END:VEVENT
BEGIN:VEVENT
UID:lama@contoh
SUMMARY:Sudah lewat
DTSTART;TZID=Asia/Jakarta:20250101T090000
END:VEVENT
END:VCALENDAR
"""


def ics():
    # Lipat satu baris panjang (RFC 5545: baris lanjutan diawali spasi).
    text = ICS.replace(
        'SUMMARY:Kuliah Basis Data',
        'SUMMARY:Kuliah Basis\r\n  Data',
    )
    with open(os.path.join(OUT, 'kuliah.ics'), 'wb') as f:
        f.write(text.replace('\n', '\r\n').encode('utf-8'))


def rejected():
    with zipfile.ZipFile(os.path.join(OUT, 'makro.xlsm'), 'w') as z:
        z.writestr('[Content_Types].xml', '<Types/>')
        z.writestr('xl/workbook.xml', '<workbook/>')
        z.writestr('xl/vbaProject.bin', b'\x00' * 16)
    with open(os.path.join(OUT, 'lama.xls'), 'wb') as f:
        f.write(bytes([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]) + b'\x00' * 504)


roster_dates()
roster_day_numbers()
class_table()
csv_files()
ics()
rejected()
print('Fixture dibuat di', OUT)
