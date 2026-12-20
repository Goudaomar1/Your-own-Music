import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/track.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_state.dart';
import 'mini_player.dart';
import 'now_playing_sheet.dart';

class MiniPlayerBar extends StatelessWidget {
  const MiniPlayerBar({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
      // The track lives on the bloc, not in the state, so a rescan that emits
      // Loading/Ready cannot make the bar disappear. Only the play/pause flag
      // and the track identity matter here.
      buildWhen: (previous, current) =>
          (previous is AudioPlayerPlaying) != (current is AudioPlayerPlaying) ||
          _trackKeyOf(previous) != _trackKeyOf(current),
      builder: (context, state) {
        final bloc = context.read<AudioPlayerBloc>();
        final currentTrack = bloc.currentTrack;
        if (currentTrack == null) return const SizedBox.shrink();

        // While a rescan is in flight the state says Loading, but the player
        // may still be playing. Ask the player instead of flickering the icon.
        final isPlaying = state is AudioPlayerPlaying ||
            ((state is AudioPlayerLoading ||
                    state is AudioLibraryAccessRequired) &&
                (bloc.repository.audioPlayer?.playing ?? false));

        return GestureDetector(
          onTap: () => openNowPlayingSheet(context, currentTrack, isPlaying),
          child: MiniPlayer(
            currentTrack: currentTrack,
            isPlaying: isPlaying,
          ),
        );
      },
    );
  }

  String? _trackKeyOf(AudioPlayerState state) {
    if (state is AudioPlayerPlaying) return _trackKey(state.currentTrack);
    if (state is AudioPlayerPaused) return _trackKey(state.currentTrack);
    return null;
  }

  String? _trackKey(Track? track) => track?.id ?? track?.path;
}
