import 'package:atlasdart/data/models/file_entry.dart';
import 'package:atlasdart/data/services/mobile_auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Path handling is the part of the file manager most likely to send the daemon
/// somewhere unintended, so it gets direct coverage.
void main() {
  group('joinPath', () {
    test('appends a child to a rooted directory', () {
      expect(
        joinPath('/home/container', 'server.properties'),
        '/home/container/server.properties',
      );
    });

    test('does not double the separator on a trailing slash', () {
      expect(
        joinPath('/home/container/', 'plugins'),
        '/home/container/plugins',
      );
    });

    test('treats an absolute child as a replacement', () {
      expect(joinPath('/home/container', '/etc'), '/etc');
    });

    test('resolves .. to the parent', () {
      expect(joinPath('/home/container/plugins', '..'), '/home/container');
    });

    test('resolves .. at the root without escaping it', () {
      expect(joinPath('/', '..'), '/');
    });
  });

  group('parentOf', () {
    test('steps up one level', () {
      expect(parentOf('/home/container'), '/home');
    });

    test('ignores a trailing slash', () {
      expect(parentOf('/home/container/'), '/home');
    });

    test('clamps at the root', () {
      expect(parentOf('/home'), '/');
      expect(parentOf('/'), '/');
    });
  });

  group('FileEntry', () {
    test('inverts the daemon is_file flag into isDirectory', () {
      final dir = FileEntry.fromAttributes({
        'name': 'plugins',
        'is_file': false,
        'size': 4096,
      });
      final file = FileEntry.fromAttributes({
        'name': 'eula.txt',
        'is_file': true,
        'size': 12,
      });

      expect(dir.isDirectory, isTrue);
      expect(file.isDirectory, isFalse);
    });

    test('defaults a missing is_file to a file, matching the transformer', () {
      final entry = FileEntry.fromAttributes({'name': 'unknown'});

      expect(entry.isDirectory, isFalse);
      expect(entry.size, 0);
    });

    test('only offers editing for text-like content', () {
      expect(
        FileEntry.fromAttributes({
          'name': 'a.yml',
          'is_file': true,
          'mimetype': 'application/x-yaml',
        }).isEditable,
        isTrue,
      );
      expect(
        FileEntry.fromAttributes({
          'name': 'a.jar',
          'is_file': true,
          'mimetype': 'application/java-archive',
        }).isEditable,
        isFalse,
      );
      expect(
        FileEntry.fromAttributes({'name': 'd', 'is_file': false}).isEditable,
        isFalse,
      );
    });
  });

  group('LoginOutcome', () {
    test('a token answer is complete', () {
      final outcome = LoginOutcome.fromEnvelope({
        'data': {
          'complete': true,
          'token': 'ptlc_abc',
          'expires_at': '2026-12-20T09:00:00Z',
        },
      });

      expect(outcome.needsSecondFactor, isFalse);
      expect(outcome.token, 'ptlc_abc');
      expect(outcome.expiresAt, DateTime.utc(2026, 12, 20, 9));
    });

    test('an absent token means a second factor is required', () {
      final outcome = LoginOutcome.fromEnvelope({
        'data': {'complete': false, 'challenge_token': 'c', 'expires_in': 300},
      });

      expect(outcome.needsSecondFactor, isTrue);
      expect(outcome.token, isNull);
      expect(outcome.expiresIn, const Duration(seconds: 300));
    });

    test('an empty token string is not mistaken for a session', () {
      final outcome = LoginOutcome.fromEnvelope({
        'data': {'complete': true, 'token': ''},
      });

      expect(outcome.needsSecondFactor, isTrue);
    });

    test('a malformed body degrades to a challenge rather than throwing', () {
      final outcome = LoginOutcome.fromEnvelope(const {});

      expect(outcome.needsSecondFactor, isTrue);
      expect(outcome.expiresIn, const Duration(seconds: 300));
    });
  });
}
