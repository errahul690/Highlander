import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'package:Highlanders/core/theme/theme.dart' show clubFontFamily;

final _fontStyles = _loadFontStyles();

Future<String> _loadFontStyles() async {
  const faces = {
    400: 'Regular',
    500: 'Medium',
    600: 'SemiBold',
    700: 'Bold',
    800: 'ExtraBold',
  };
  final sources = await Future.wait(
    faces.entries.map((face) async {
      final data = await rootBundle.load(
        'assets/fonts/Gilroy-${face.value}.ttf',
      );
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      return '@font-face{font-family:$clubFontFamily;font-weight:${face.key};'
          'src:url(data:font/ttf;base64,${base64Encode(bytes)}) format("truetype");'
          'font-display:swap}';
    }),
  );
  return '''
${sources.join()}
body, body *:not(i, [aria-hidden="true"], [class*="icon"], [class*="material-symbols"], svg *), svg text {
  font-family: '$clubFontFamily', sans-serif !important;
}
''';
}

Future<void> applyWebViewTypography(WebViewController controller) async {
  await controller.runJavaScript('''
(function () {
  const id = 'highlanders-typography';
  if (!document.head || document.getElementById(id)) return;
  document.querySelector('style[data-highlanders-cached-font]')?.remove();
  const style = document.createElement('style');
  style.id = id;
  style.textContent = ${jsonEncode(await _fontStyles)};
  document.head.appendChild(style);
})();
''');
}
