import 'package:xml/xml.dart';

import 'layout_table.dart';

/// Kata dan kotaknya dari keluaran hOCR Tesseract. Kata dengan keyakinan
/// sangat rendah tetap dibawa (pengguna yang memutuskan), tetapi kata
/// kosong dibuang.
List<TextBox> parseHocrWords(String hocr) {
  final XmlDocument doc;
  try {
    doc = XmlDocument.parse(hocr);
  } on XmlException {
    return const [];
  }
  final out = <TextBox>[];
  for (final span in doc.findAllElements('span')) {
    if (span.getAttribute('class') != 'ocrx_word') continue;
    final text = span.innerText.trim();
    if (text.isEmpty) continue;
    final title = span.getAttribute('title') ?? '';
    final m = RegExp(r'bbox (\d+) (\d+) (\d+) (\d+)').firstMatch(title);
    if (m == null) continue;
    out.add(
      TextBox(
        text,
        double.parse(m[1]!),
        double.parse(m[2]!),
        double.parse(m[3]!),
        double.parse(m[4]!),
      ),
    );
  }
  return out;
}
