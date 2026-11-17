import 'package:audio_player_simple/core/utils/duration_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DurationUtils.format', () {
    test('formats under an hour as minutes and seconds', () {
      expect(DurationUtils.format(const Duration(seconds: 5)), '0:05');
      expect(DurationUtils.format(const Duration(minutes: 3, seconds: 7)), '3:07');
      expect(DurationUtils.format(const Duration(minutes: 90)), '1:30:00');
    });

    test('formats an hour or more with the hour', () {
      expect(
        DurationUtils.format(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
      expect(DurationUtils.format(const Duration(hours: 2)), '2:00:00');
    });

    test('pads the seconds and the minutes', () {
      expect(DurationUtils.format(const Duration(seconds: 9)), '0:09');
      expect(
        DurationUtils.format(const Duration(hours: 1, minutes: 5, seconds: 9)),
        '1:05:09',
      );
    });
  });
}
