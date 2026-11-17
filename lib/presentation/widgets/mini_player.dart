import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/track.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_event.dart';
import '../bloc/audio_player_state.dart';
import 'artwork_backdrop.dart';
import 'track_artwork.dart';

class MiniPlayer extends StatelessWidget {
  final Track currentTrack;
  final bool isPlaying;

  const MiniPlayer({
    super.key,
    required this.currentTrack,
    required this.isPlaying,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    final audioBloc = context.read<AudioPlayerBloc>();

    final contentColor = isLight ? Colors.white : scheme.onSurfaceVariant;

    return SafeArea(bottom: false,
      child: Material(
        elevation: 8,
        color: Colors.transparent,
        child: ArtworkBackdrop(
          track: currentTrack,
          lightOverlay: isLight,
          scrimStrength: isLight ? 0.9 : 1.0,
          child: SizedBox(
            height: 72,
            child: Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 10),
                        child: TrackArtwork(
                          track: currentTrack,
                          size: 44,
                          radius: 6,
                          fallbackColor:
                              isLight ? Colors.white24 : scheme.primaryContainer,
                          fallbackIconColor:
                              isLight ? Colors.white : scheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentTrack.title ?? 'Unknown Title',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: contentColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              currentTrack.artist ?? 'Unknown Artist',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: isLight
                                    ? Colors.white.withValues(alpha: 0.85)
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.skip_previous, color: contentColor),
                        onPressed: () =>
                            audioBloc.add(const SkipToPreviousEvent()),
                      ),
                      BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
                        buildWhen: (p, c) =>
                            (p is AudioPlayerPlaying) !=
                            (c is AudioPlayerPlaying),
                        builder: (context, state) {
                          final playing = state is AudioPlayerPlaying;
                          final playBg =
                              isLight ? Colors.white : scheme.primaryContainer;
                          final playFg = isLight
                              ? const Color(0xFF5B4BFF)
                              : scheme.onPrimaryContainer;
                          return Container(
                            decoration: !isLight
                                ? BoxDecoration(
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: scheme.primary
                                            .withValues(alpha: 0.30),
                                        blurRadius: 14,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  )
                                : null,
                            child: IconButton.filledTonal(
                              style: IconButton.styleFrom(
                                backgroundColor: playBg,
                                foregroundColor: playFg,
                              ),
                              icon: Icon(
                                  playing ? Icons.pause : Icons.play_arrow),
                              onPressed: () {
                                audioBloc.add(playing
                                    ? const PauseTrackEvent()
                                    : const ResumeTrackEvent());
                              },
                            ),
                          );
                        },
                      ),
                      IconButton(
                        icon: Icon(Icons.skip_next, color: contentColor),
                        onPressed: () => audioBloc.add(const SkipToNextEvent()),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
                ),
                SizedBox(
                  height: 2,
                  child: _NeonMiniProgress(isLight: isLight),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NeonMiniProgress extends StatelessWidget {
  final bool isLight;
  const _NeonMiniProgress({required this.isLight});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      initialData: Duration.zero,
      stream: context.read<AudioPlayerBloc>().repository.positionStream,
      builder: (c, posSnap) {
        return StreamBuilder<Duration?>(
          initialData: null,
          stream: context.read<AudioPlayerBloc>().repository.durationStream,
          builder: (c, durSnap) {
            final position = posSnap.data ?? Duration.zero;
            final duration = durSnap.data ?? Duration.zero;
            final total = duration.inMilliseconds.toDouble();
            final cur = position.inMilliseconds.toDouble();
            final ratio = total <= 0 ? 0.0 : (cur / total).clamp(0.0, 1.0);
            return ShaderMask(
              shaderCallback: (rect) {
                return const LinearGradient(
                  colors: [
                    Color(0xFF5B4BFF),
                    Color(0xFFE91EC4),
                    Color(0xFF00B8D4),
                  ],
                ).createShader(rect);
              },
              blendMode: BlendMode.srcIn,
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 2,
                color: Colors.white,
                backgroundColor: isLight
                    ? Colors.white.withValues(alpha: 0.3)
                    : Colors.white.withValues(alpha: 0.10),
              ),
            );
          },
        );
      },
    );
  }
}

