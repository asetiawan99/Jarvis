import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Lisensi komponen yang tidak tercakup otomatis oleh daftar paket Dart:
/// data bahasa Tesseract, model Qwen3 (bila diunduh), dan pustaka
/// llama.cpp/llamadart-native (PRD §12: lisensi model dan runtime
/// disertakan pada distribusi).
void registerExtraLicenses() {
  LicenseRegistry.addLicense(() async* {
    final apache = await rootBundle.loadString('assets/legal/apache-2.0.txt');
    yield LicenseEntryWithLineBreaks([
      'Tesseract tessdata_fast (ind, eng)',
    ], apache);
    yield LicenseEntryWithLineBreaks(
      [
        'Qwen3-0.6B, Qwen3-1.7B, Qwen3-4B-Instruct-2507 (model AI lokal, '
            'diunduh pengguna)',
      ],
      'Model Qwen3 oleh Qwen Team, Alibaba Cloud. Dilisensikan di bawah '
      'Apache License 2.0.\n\n$apache',
    );
    yield const LicenseEntryWithLineBreaks(
      ['llama.cpp / ggml / llamadart-native'],
      'MIT License\n\nCopyright (c) 2023-2026 The ggml authors; '
      'llamadart-native by leehack.\n\nPermission is hereby granted, free '
      'of charge, to any person obtaining a copy of this software and '
      'associated documentation files (the "Software"), to deal in the '
      'Software without restriction, including without limitation the '
      'rights to use, copy, modify, merge, publish, distribute, '
      'sublicense, and/or sell copies of the Software, and to permit '
      'persons to whom the Software is furnished to do so, subject to the '
      'following conditions:\n\nThe above copyright notice and this '
      'permission notice shall be included in all copies or substantial '
      'portions of the Software.\n\nTHE SOFTWARE IS PROVIDED "AS IS", '
      'WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED.',
    );
  });
}
