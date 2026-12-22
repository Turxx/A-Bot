import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Finds the first normal video result on YouTube for [query].
///
/// Returns the 11-character video id, or null when the search page cannot
/// be read. No API key is needed.
Future<String?> firstYouTubeVideoId(String query) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  try {
    final uri = Uri.https('www.youtube.com', '/results', {
      'search_query': query,
      'hl': 'en',
      'gl': 'US',
    });
    final request = await client.getUrl(uri).timeout(const Duration(seconds: 7));
    request.headers.set(
      'User-Agent',
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/126.0 Mobile Safari/537.36',
    );
    request.headers.set('Accept-Language', 'en-US,en;q=0.9');
    final response = await request.close().timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      await response.drain<void>();
      return null;
    }
    final html = await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 8));
    return extractFirstVideoId(html);
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

/// Pulls the first video id out of a YouTube results page.
String? extractFirstVideoId(String html) {
  final regular = RegExp(
    r'"videoRenderer":\{"videoId":"([A-Za-z0-9_-]{11})"',
  ).firstMatch(html);
  if (regular != null) return regular.group(1);
  final any = RegExp(r'"videoId":"([A-Za-z0-9_-]{11})"').firstMatch(html);
  return any?.group(1);
}
