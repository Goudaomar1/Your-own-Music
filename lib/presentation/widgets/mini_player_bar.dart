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
      builder: (context, state) {
        Track? currentTrack;
        var isPlaying = false;
        if (state is AudioPlayerPlaying) {
          currentTrack = state.currentTrack;
          isPlaying = true;
        } else if (state is AudioPlayerPaused) {
          currentTrack = state.currentTrack;
        }

        if (currentTrack == null) return const SizedBox.shrink();

        return GestureDetector(
          onTap: () => openNowPlayingSheet(context, currentTrack!, isPlaying),
          child: MiniPlayer(
            currentTrack: currentTrack,
            isPlaying: isPlaying,
          ),
        );
      },
    );
  }
}