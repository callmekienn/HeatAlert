// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:convert';
import 'dart:html' as html;

/// Saves [content] as a file through the browser's download.
/// A UTF-8 byte-order mark is added so Excel reads symbols like "°" correctly.
Future<void> downloadTextFile(String filename, String content) async {
  final bytes = <int>[0xEF, 0xBB, 0xBF, ...utf8.encode(content)];
  final blob = html.Blob([bytes], 'text/csv;charset=utf-8');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final link = html.AnchorElement(href: url)..download = filename;
  html.document.body?.append(link);
  link.click();
  link.remove();
  html.Url.revokeObjectUrl(url);
}
