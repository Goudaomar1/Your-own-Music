import 'package:audio_player_simple/domain/entities/track.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

void main() {
  test('AudioPlayerPaused props include track, shuffle and loop', () {
    const track = Track(id: '1', title: 'Song');
    const a = AudioPlayerPaused(
      currentTrack: track,
      isShuffleEnabled: true,
      loopMode: LoopMode.one,
    );
    const b = AudioPlayerPaused(
      currentTrack: track,
      isShuffleEnabled: true,
      loopMode: LoopMode.one,
    );
    expect(a, equals(b));
    expect(a.props, [track, true, LoopMode.one]);
  });
}
