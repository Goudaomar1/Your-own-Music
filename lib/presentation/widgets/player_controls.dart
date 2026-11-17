import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;

import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_event.dart';
import '../bloc/audio_player_state.dart';

class PlayerControls extends StatelessWidget {
  final bool shuffleOn;
  final int repeatMode;
  final Color? contentColor;
  final ValueChanged<bool>? onShuffleChanged;
  final ValueChanged<int>? onRepeatChanged;

  const PlayerControls({
    super.key,
    this.shuffleOn = false,
    this.repeatMode = 0,
    this.contentColor,
    this.onShuffleChanged,
    this.onRepeatChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final audioBloc = context.read<AudioPlayerBloc>();
    final idleColor = contentColor ?? theme.colorScheme.onSurfaceVariant;

    return SafeArea(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: Icon(
              Icons.shuffle,
              color: shuffleOn ? theme.colorScheme.primary : idleColor,
            ),
            tooltip: 'Shuffle',
            onPressed: () {
              final next = !shuffleOn;
              onShuffleChanged?.call(next);
              audioBloc.add(SetShuffleModeEvent(next));
            },
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: Icon(Icons.skip_previous, size: 36, color: contentColor),
            onPressed: () => audioBloc.add(const SkipToPreviousEvent()),
          ),
          const SizedBox(width: 4),
          BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
            buildWhen: (p, c) =>
                (p is AudioPlayerPlaying) != (c is AudioPlayerPlaying),
            builder: (context, state) {
              final playing = state is AudioPlayerPlaying;
              return FloatingActionButton(
                heroTag: 'player_controls_play_pause',
                onPressed: () {
                  audioBloc
                      .add(playing ? const PauseTrackEvent() : const ResumeTrackEvent());
                },
                child: Icon(playing ? Icons.pause : Icons.play_arrow, size: 32),
              );
            },
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: Icon(Icons.skip_next, size: 36, color: contentColor),
            onPressed: () => audioBloc.add(const SkipToNextEvent()),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: Icon(
              repeatMode == 2 ? Icons.repeat_one : Icons.repeat,
              color: repeatMode > 0 ? theme.colorScheme.primary : idleColor,
            ),
            tooltip: repeatMode == 0
                ? 'Repeat off'
                : repeatMode == 1
                    ? 'Repeat all'
                    : 'Repeat one',
            onPressed: () {
              final next = (repeatMode + 1) % 3;
              onRepeatChanged?.call(next);
              final loopMode = switch (next) {
                1 => LoopMode.all,
                2 => LoopMode.one,
                _ => LoopMode.off,
              };
              audioBloc.add(SetLoopModeEvent(loopMode));
            },
          ),
        ],
      ),
    );
  }
}
