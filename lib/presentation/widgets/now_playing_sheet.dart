import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/utils/duration_utils.dart';
import '../../domain/entities/track.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_event.dart';
import '../bloc/audio_player_state.dart';
import 'artwork_backdrop.dart';
import 'player_controls.dart';
import 'track_artwork.dart';

Future<void> openNowPlayingSheet(
    BuildContext context, Track initialTrack, bool initiallyPlaying) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => NowPlayingSheet(
      initialTrack: initialTrack,
      initiallyPlaying: initiallyPlaying,
    ),
  );
}

class NowPlayingSheet extends StatefulWidget {
  final Track initialTrack;
  final bool initiallyPlaying;

  const NowPlayingSheet({
    super.key,
    required this.initialTrack,
    required this.initiallyPlaying,
  });

  @override
  State<NowPlayingSheet> createState() => _NowPlayingSheetState();
}

class _NowPlayingSheetState extends State<NowPlayingSheet> {
  /// The value being dragged, or null when the user is not dragging.
  ///
  /// Seeking on every pixel makes the audio stutter; the platform call is
  /// made once, when the drag ends.
  double? _dragValue;

  Color _colorFromTitle(String title) {
    final hash = title.hashCode.abs();
    final hue = (hash % 360).toDouble();
    return HSLColor.fromAHSL(1.0, hue, 0.45, 0.35).toColor();
  }

  bool _isShuffleOn(AudioPlayerState state) {
    if (state is AudioPlayerPlaying) return state.isShuffleEnabled;
    if (state is AudioPlayerPaused) return state.isShuffleEnabled;
    return false;
  }

  int _repeatModeOf(AudioPlayerState state) {
    var lm = LoopMode.off;
    if (state is AudioPlayerPlaying) lm = state.loopMode;
    if (state is AudioPlayerPaused) lm = state.loopMode;
    return switch (lm) {
      LoopMode.all => 1,
      LoopMode.one => 2,
      _ => 0,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    final contentColor = isLight ? Colors.white : scheme.onSurface;
    final subContentColor = isLight
        ? Colors.white.withValues(alpha: 0.85)
        : scheme.onSurfaceVariant;

    return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
      buildWhen: (p, c) => _currentOf(p) != _currentOf(c),
      builder: (context, state) {
        // Loading and Ready carry no track. Fall back to the bloc's current
        // track, not the one captured when the sheet opened, so a rescan does
        // not swap the artwork back to a stale track and cross-fade twice.
        final bgTrack =
            context.read<AudioPlayerBloc>().currentTrack ??
                _currentOf(state) ??
                widget.initialTrack;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.94,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              clipBehavior: Clip.antiAlias,
              child: ArtworkBackdrop(
                track: bgTrack,
                lightOverlay: isLight,
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                  child: BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
                    // Rebuild only when the track, shuffle or repeat changes.
                    // Position ticks are handled by their own stream builder.
                    buildWhen: (previous, current) =>
                        _currentOf(previous) != _currentOf(current) ||
                        _isShuffleOn(previous) != _isShuffleOn(current) ||
                        _repeatModeOf(previous) != _repeatModeOf(current),
                    builder: (context, state) {
                      final track =
                          context.read<AudioPlayerBloc>().currentTrack ??
                              _currentOf(state) ??
                              widget.initialTrack;
                      final shuffleOn = _isShuffleOn(state);
                      final repeatMode = _repeatModeOf(state);

                      return Column(
                        children: [
                          Container(
                            width: 40,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 24),
                            decoration: BoxDecoration(
                              color: contentColor.withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          _buildArtwork(track, scheme),
                          const SizedBox(height: 28),
                          Text(
                            track.title ?? 'Unknown Title',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: contentColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${track.artist ?? 'Unknown Artist'}${track.album != null ? ' · ${track.album}' : ''}',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: subContentColor,
                            ),
                          ),
                          const SizedBox(height: 24),
                          _buildSeekSection(
                              context, contentColor, subContentColor),
                          const SizedBox(height: 20),
                          PlayerControls(
                            shuffleOn: shuffleOn,
                            repeatMode: repeatMode,
                            contentColor: isLight ? Colors.white : null,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Shuffle ${shuffleOn ? 'on' : 'off'}',
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(color: subContentColor)),
                              Text(
                                switch (repeatMode) {
                                  1 => 'Repeat all',
                                  2 => 'Repeat one',
                                  _ => 'Repeat off',
                                },
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: subContentColor),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Track? _currentOf(AudioPlayerState s) {
    if (s is AudioPlayerPlaying) return s.currentTrack;
    if (s is AudioPlayerPaused) return s.currentTrack;
    return null;
  }

  Widget _buildArtwork(Track track, ColorScheme scheme) {
    final fallbackColor = _colorFromTitle(track.title ?? 'unknown');
    return Center(
      child: TrackArtwork(
        track: track,
        size: 280,
        radius: 20,
        fallbackColor: fallbackColor,
        fallbackIconColor: Colors.white70,
      ),
    );
  }

  Widget _buildSeekSection(
      BuildContext context, Color contentColor, Color subContentColor) {
    final audioBloc = context.read<AudioPlayerBloc>();
    return StreamBuilder<Duration>(
      initialData: Duration.zero,
      stream: audioBloc.repository.positionStream,
      builder: (c, posSnap) {
        return StreamBuilder<Duration?>(
          initialData: null,
          stream: audioBloc.repository.durationStream,
          builder: (c, durSnap) {
            final position = posSnap.data ?? Duration.zero;
            final duration = durSnap.data ?? Duration.zero;
            final maxSec = duration.inMilliseconds > 0
                ? duration.inMilliseconds.toDouble()
                : 1.0;
            final posSec =
                position.inMilliseconds.toDouble().clamp(0.0, maxSec);
            final shownPosition = _dragValue != null
                ? Duration(milliseconds: _dragValue!.round())
                : position;

            return Column(
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                  ),
                  child: Slider(
                    value: _dragValue ?? posSec,
                    max: maxSec,
                    onChanged: (value) {
                      setState(() => _dragValue = value);
                    },
                    onChangeEnd: (value) {
                      audioBloc.add(SeekToEvent(
                          Duration(milliseconds: value.round())));
                      setState(() => _dragValue = null);
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        DurationUtils.format(shownPosition),
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: subContentColor),
                      ),
                      Text(
                        DurationUtils.format(duration),
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: subContentColor),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}