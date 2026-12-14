import 'package:flutter_test/flutter_test.dart';
import 'package:pranala/services/link_launcher.dart';

void main() {
  group('validateDeeplink', () {
    test('accepts custom schemes and web links', () {
      for (final link in [
        'test://',
        'myapp://product/42?ref=qa',
        'https://example.com/path',
        'http://localhost:8080',
        'tel:+123456',
        'mailto:someone@example.com',
        'intent-app.v2+x://deep',
        '  myapp://trimmed  ',
      ]) {
        expect(validateDeeplink(link), isNull, reason: link);
      }
    });

    test('rejects empty input', () {
      expect(validateDeeplink(''), 'Enter a deeplink');
      expect(validateDeeplink('   '), 'Enter a deeplink');
    });

    test('rejects links without a scheme', () {
      expect(validateDeeplink('example.com'), contains('scheme'));
      expect(validateDeeplink('//host/path'), contains('scheme'));
      expect(validateDeeplink('1app://x'), contains('scheme'));
    });

    test('rejects inner whitespace', () {
      expect(validateDeeplink('myapp://a b'), contains('spaces'));
    });
  });

  test('UrlLinkLauncher reports invalid input without launching', () async {
    final outcome = await const UrlLinkLauncher().open('not a link');
    expect(outcome.status, LaunchStatus.invalid);
    expect(outcome.opened, isFalse);
  });
}
