/// Used when the app is not running in a browser (tests, mobile).
Future<void> downloadTextFile(String filename, String content) async {
  throw UnsupportedError('Downloading files only works in the browser.');
}
