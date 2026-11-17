import 'package:audio_player_simple/core/errors/audio_exceptions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('exception messages and types', () {
    final base = AudioException('base');
    final notFound = AudioFileNotFoundException('missing');
    final playback = AudioPlaybackException('playback');
    final permission = AudioPermissionException('denied');

    expect(base.toString(), 'base');
    expect(notFound, isA<AudioException>());
    expect(notFound.toString(), 'missing');
    expect(playback.toString(), 'playback');
    expect(permission, isA<AudioException>());
    expect(permission.toString(), 'denied');
  });
}
