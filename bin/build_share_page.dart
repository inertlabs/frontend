import 'dart:io';

/// Writes build/web/share.html, the page served for /share/* links: build/web/index.html with a link preview that says
/// a class or group was shared, the same for every link (no class or sender details). It drops og:url and the
/// canonical link, which would send link previews to the app's own card.
/// Run after `flutter build web` and bin/update_version.dart.
///
/// Usage: dart bin/build_share_page.dart
void main() {
  const title = 'A class or group was shared with you';
  const description = 'Open it in Helium to add it to your planner.';

  final indexFile = File('build/web/index.html');
  if (!indexFile.existsSync()) {
    stderr.writeln('Error: build/web/index.html not found. Run `flutter build web` first.');
    exit(1);
  }

  var html = indexFile.readAsStringSync();
  html = _replaceOnce(
    html,
    RegExp(r'<meta name="description" content="[^"]*">'),
    _meta('name', 'description', description),
  );
  html = _replaceOnce(
    html,
    RegExp(r'<meta property="og:title" content="[^"]*">'),
    _meta('property', 'og:title', title),
  );
  html = _replaceOnce(
    html,
    RegExp(r'<meta property="og:description" content="[^"]*">'),
    _meta('property', 'og:description', description),
  );
  html = _replaceOnce(html, RegExp(r'\n *<meta property="og:url" content="[^"]*">'), '');
  html = _replaceOnce(html, RegExp(r'\n *<link rel="canonical" href="[^"]*">'), '');

  File('build/web/share.html').writeAsStringSync(html);
  stdout.writeln('Wrote build/web/share.html');
}

String _meta(String attribute, String name, String content) => '<meta $attribute="$name" content="$content">';

String _replaceOnce(String html, Pattern pattern, String replacement) {
  final count = pattern.allMatches(html).length;
  if (count != 1) {
    stderr.writeln('Error: expected one "$pattern" in build/web/index.html, found $count');
    exit(1);
  }
  return html.replaceFirst(pattern, replacement);
}
