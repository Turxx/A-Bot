import 'package:companion/services/media_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('finds the first regular video id', () {
    const html = '''
    {"contents":{"twoColumnSearchResultsRenderer":{"primaryContents":{
      "sectionListRenderer":{"contents":[{"itemSectionRenderer":{"contents":[
        {"videoRenderer":{"videoId":"dQw4w9WgXcQ","title":{"runs":[{"text":"Song"}]}}},
        {"videoRenderer":{"videoId":"aaaaaaaaaaa","title":{"runs":[{"text":"Next"}]}}}
      ]}}]}}}}}
    ''';
    expect(extractFirstVideoId(html), 'dQw4w9WgXcQ');
  });

  test('falls back to any video id and returns null on junk', () {
    expect(extractFirstVideoId('{"videoId":"abcDEF12345"}'), 'abcDEF12345');
    expect(extractFirstVideoId('<html>consent</html>'), isNull);
  });
}
