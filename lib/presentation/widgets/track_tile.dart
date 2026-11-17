import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/utils/duration_utils.dart';
import '../../domain/entities/playlist.dart';
import '../../domain/entities/track.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_event.dart';
import '../bloc/playlist_bloc.dart';
import '../pages/playlists_page.dart' show showCreatePlaylistDialog;
import 'track_artwork.dart';

class TrackTile extends StatelessWidget {
  final Track track;
  final bool selected;

  /// The list this track belongs to. When given, tapping the track plays it
  /// from that list, so a folder or playlist acts as its own queue.
  final List<Track>? queue;

  const TrackTile({
    super.key,
    required this.track,
    this.selected = false,
    this.queue,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final duration = track.duration;
    final subtitle = [
      track.artist ?? 'Unknown Artist',
      if (duration != null && duration.inSeconds > 0)
        DurationUtils.format(duration),
    ].join(' · ');

    return ListTile(
      leading: TrackArtwork(track: track, size: 48, radius: 8),
      title: Text(
        track.title ?? 'Unknown Title',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      selected: selected,
      selectedTileColor: theme.colorScheme.primary.withValues(alpha: 0.12),
      trailing: IconButton(
        icon: const Icon(Icons.more_vert),
        onPressed: () => _showMenu(context),
      ),
      onTap: () {
        final bloc = context.read<AudioPlayerBloc>();
        final list = queue;
        if (list != null) {
          bloc.add(PlayListEvent(list, startWith: track));
        } else {
          bloc.add(PlayTrackEvent(track));
        }
      },
    );
  }

  void _showMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                track.title ?? 'Unknown Title',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.playlist_add),
              title: const Text('Add to playlist'),
              onTap: () {
                Navigator.pop(sheetContext);
                _addToPlaylist(context);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _addToPlaylist(BuildContext context) {
    final playlistBloc = context.read<PlaylistBloc>();
    final state = playlistBloc.state;
    final playlists =
        state is PlaylistLoaded ? state.playlists : <Playlist>[];

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (pickerContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Add "${track.title}" to:',
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            if (playlists.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No playlists yet — create one below'),
              )
            else
              ...playlists.map((p) => ListTile(
                    leading: const Icon(Icons.queue_music),
                    title: Text(p.name),
                    subtitle: Text('${p.trackIds.length} tracks'),
                    onTap: () {
                      playlistBloc
                          .add(AddTrackToPlaylistEvent(p.id, track.id ?? ''));
                      Navigator.pop(pickerContext);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Added to "${p.name}"')),
                      );
                    },
                  )),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Create new playlist'),
              onTap: () async {
                Navigator.pop(pickerContext);
                final name = await showCreatePlaylistDialog(context);
                if (name == null || name.trim().isEmpty) {
                  return;
                }
                if (!context.mounted) return;
                // One event creates the playlist and puts the track in it, so
                // the track can never be lost to a race.
                context
                    .read<PlaylistBloc>()
                    .add(CreatePlaylistEvent(name.trim(), trackId: track.id));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(track.id == null
                        ? 'Created "${name.trim()}"'
                        : 'Added to "${name.trim()}"'),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
