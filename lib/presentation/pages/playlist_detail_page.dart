import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/playlist.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_event.dart';
import '../bloc/audio_player_state.dart';
import '../bloc/playlist_bloc.dart';
import '../widgets/mini_player_bar.dart';
import '../widgets/track_tile.dart';
import 'playlists_page.dart' show resolvePlaylistTracks;

class PlaylistDetailPage extends StatelessWidget {
  final Playlist playlist;

  const PlaylistDetailPage({super.key, required this.playlist});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(playlist.name)),
      bottomNavigationBar: const MiniPlayerBar(),
      body: BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
        builder: (context, audioState) {
          final library =
              context.read<AudioPlayerBloc>().availableTracks;
          return BlocBuilder<PlaylistBloc, PlaylistState>(
            builder: (context, plState) {
              if (plState is! PlaylistLoaded) {
                return const Center(child: CircularProgressIndicator());
              }
              final current =
                  plState.playlists.where((p) => p.id == playlist.id).firstOrNull;
              if (current == null) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (context.mounted) Navigator.of(context).maybePop();
                });
                return const SizedBox.shrink();
              }

              final tracks = resolvePlaylistTracks(current.trackIds, library);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Row(
                      children: [
                        Text(
                          '${tracks.length} ${tracks.length == 1 ? 'track' : 'tracks'}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const Spacer(),
                        if (tracks.isNotEmpty)
                          FilledButton.tonalIcon(
                            onPressed: () {
                              context
                                  .read<AudioPlayerBloc>()
                                  .add(PlayListEvent(tracks));
                            },
                            icon: const Icon(Icons.play_arrow, size: 20),
                            label: const Text('Play all'),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: tracks.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.music_off,
                                    size: 56,
                                    color: theme.colorScheme.onSurfaceVariant),
                                const SizedBox(height: 16),
                                const Text('This playlist is empty'),
                                const SizedBox(height: 8),
                                Text(
                                  'Add songs from the ⋮ menu on any track',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            itemCount: tracks.length,
                            itemBuilder: (context, index) {
                              final track = tracks[index];
                              return Dismissible(
                                key: ValueKey(track.id ?? track.path),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 24),
                                  color: theme.colorScheme.errorContainer,
                                  child: Icon(
                                    Icons.delete_outline,
                                    color: theme.colorScheme.onErrorContainer,
                                  ),
                                ),
                                onDismissed: (_) {
                                  context.read<PlaylistBloc>().add(
                                        RemoveTrackFromPlaylistEvent(
                                            playlist.id, track.id ?? ''),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                          'Removed "${track.title ?? 'track'}"'),
                                    ),
                                  );
                                },
                                child: TrackTile(track: track, queue: tracks),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
