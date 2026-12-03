// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:typed_data';

bool saveCard(Uint8List bytes) {
  final url = html.Url.createObjectUrlFromBlob(html.Blob([bytes], 'image/png'));
  final anchor = html.AnchorElement(href: url)
    ..download = 'mates-taste-wrapped.png';
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Future<void>.delayed(
    const Duration(seconds: 30),
    () => html.Url.revokeObjectUrl(url),
  );
  return true;
}
