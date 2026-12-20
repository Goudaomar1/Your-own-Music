import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/audio_library_access.dart';
import '../../domain/entities/track.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_event.dart';
import '../bloc/audio_player_state.dart';
import '../widgets/mini_player_bar.dart';
import '../widgets/track_tile.dart';

class TrackListPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Track> tracks;

  const TrackListPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.tracks,
  });

  @override
  Widget build(BuildContext context) {
    return BlocSelector<AudioPlayerBloc, AudioPlayerState, bool>(
      selector: (_) {
        final access = context.read<AudioPlayerBloc>().libraryAccess;
        return access == AudioLibraryAccess.denied ||
            access == AudioLibraryAccess.permanentlyDenied;
      },
      builder: (context, needsAccess) => needsAccess
          ? Scaffold(
              appBar: AppBar(title: Text(title)),
              bottomNavigationBar: const MiniPlayerBar(),
              body: const Center(child: Text('Audio access is required')),
            )
          : _buildTrackList(context),
    );
  }

  Widget _buildTrackList(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (tracks.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.play_arrow),
              tooltip: 'Play all',
              onPressed: () {
                context.read<AudioPlayerBloc>().add(PlayListEvent(tracks));
              },
            ),
          IconButton(
            icon: const Icon(Icons.shuffle),
            tooltip: 'Shuffle all',
            onPressed: tracks.isEmpty
                ? null
                : () {
                    context
                        .read<AudioPlayerBloc>()
                        .add(PlayListEvent(tracks, shuffle: true));
                  },
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: const MiniPlayerBar(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              '$subtitle · ${tracks.length} ${tracks.length == 1 ? 'track' : 'tracks'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: tracks.isEmpty
                ? Center(
                    child: Text(
                      'No tracks found',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : ListView.builder(
                    itemExtent: 72.0,
                    itemCount: tracks.length,
                    itemBuilder: (context, index) {
                      return TrackTile(track: tracks[index], queue: tracks);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
