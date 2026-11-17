import 'package:audio_player_simple/domain/entities/track.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

void main() {
  test('constructs transport events', () {
    expect(InitializeAppEvent(), isA<AudioPlayerEvent>());
    expect(PauseTrackEvent(), isA<AudioPlayerEvent>());
    expect(ResumeTrackEvent(), isA<AudioPlayerEvent>());
    expect(SkipToNextEvent(), isA<AudioPlayerEvent>());
    expect(SkipToPreviousEvent(), isA<AudioPlayerEvent>());
    expect(StopTrackEvent(), isA<AudioPlayerEvent>());
  });

  test('constructs events with payloads', () {
    const track = Track(id: '1', path: '/a.mp3');
    final play = PlayTrackEvent(track);
    final list = PlayListEvent(const [track], startWith: track, shuffle: true);
    final seek = SeekToEvent(const Duration(seconds: 5));
    final volume = SetVolumeEvent(0.5);
    final shuffle = SetShuffleModeEvent(true);
    final loop = SetLoopModeEvent(LoopMode.all);
    final filter = UpdateShortTracksFilterEvent(true);

    expect(play.track, track);
    expect(list.tracks, [track]);
    expect(list.startWith, track);
    expect(list.shuffle, isTrue);
    expect(seek.position, const Duration(seconds: 5));
    expect(volume.volume, 0.5);
    expect(shuffle.enabled, isTrue);
    expect(loop.mode, LoopMode.all);
    expect(filter.showShortTracks, isTrue);
  });
}
