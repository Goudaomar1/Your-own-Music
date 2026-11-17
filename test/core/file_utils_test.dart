import 'package:audio_player_simple/core/utils/file_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FileUtils.formatFileSize', () {
    test('formats bytes', () {
      expect(FileUtils.formatFileSize(0), '0 B');
      expect(FileUtils.formatFileSize(512), '512 B');
    });

    test('formats kilobytes', () {
      expect(FileUtils.formatFileSize(1024), '1.00 KB');
      expect(FileUtils.formatFileSize(1536), '1.50 KB');
    });

    test('formats megabytes', () {
      expect(FileUtils.formatFileSize(1024 * 1024), '1.00 MB');
      expect(FileUtils.formatFileSize(5 * 1024 * 1024), '5.00 MB');
    });

    test('formats a size just below the next unit', () {
      expect(FileUtils.formatFileSize(1023), '1023 B');
      expect(FileUtils.formatFileSize(1024 * 1024 - 1), '1024.00 KB');
    });
  });
}
