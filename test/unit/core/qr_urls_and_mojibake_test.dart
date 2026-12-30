import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lib/ contains zero mojibake, zero /verify.html generators, and zero fake QR painter refs', () {
    final libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue);

    final mojibakePatterns = [
      '\u00E2\u20AC', // â€ (bullet, dashes, quotes)
      '\u00E2\u201A\u00B9', // â‚¹ (rupee)
      '\u00F0\u0178', // ðŸ (emoji lead bytes)
      '\u00E2\u201D\u20AC', // â”€ (box-drawing)
      '\u00C3\u00A9', // Ã©
    ];

    final allowedLegacyRouteFiles = {
      'route_paths.dart',
      'route_guard.dart',
    };

    final mojibakeHits = <String>[];
    final legacyVerifyHits = <String>[];
    final fakeQrHits = <String>[];

    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final content = entity.readAsStringSync();
      final name = entity.uri.pathSegments.last;

      for (final pat in mojibakePatterns) {
        if (content.contains(pat)) {
          mojibakeHits.add('${entity.path} contains $pat');
        }
      }

      if (content.contains('/verify.html') &&
          !allowedLegacyRouteFiles.contains(name)) {
        legacyVerifyHits.add(entity.path);
      }

      if (content.contains('generateQrMatrix') ||
          content.contains('QrCodePainter')) {
        fakeQrHits.add(entity.path);
      }
    }

    expect(mojibakeHits, isEmpty, reason: mojibakeHits.join('\n'));
    expect(legacyVerifyHits, isEmpty, reason: legacyVerifyHits.join('\n'));
    expect(fakeQrHits, isEmpty, reason: fakeQrHits.join('\n'));
  });
}
