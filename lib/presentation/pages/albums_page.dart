import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../../domain/entities/track.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_state.dart';
import 'track_list_page.dart';

class AlbumsPage extends StatelessWidget {
  const AlbumsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Albums')),
      body: BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
        builder: (context, state) {
          final bloc = context.read<AudioPlayerBloc>();
          final albums = bloc.albums;
          final tracks = bloc.availableTracks;

          if (tracks.isEmpty && state is AudioPlayerLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (albums.isEmpty) {
            return Center(
              child: Text(
                state is! AudioPlayerReady
                    ? (state is AudioPlayerError
                        ? state.message
                        : 'Library not loaded yet')
                    : 'No albums found',
                style: theme.textTheme.bodyLarge
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            );
          }

          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.82,
            ),
            itemCount: albums.length,
            itemBuilder: (context, index) {
              final album = albums[index];
              return _AlbumCard(album: album, allTracks: tracks);
            },
          );
        },
      ),
    );
  }
}

class _AlbumCard extends StatelessWidget {
  final AlbumInfo album;
  final List<Track> allTracks;

  const _AlbumCard({required this.album, required this.allTracks});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          final albumTracks = allTracks
              .where((t) => t.albumId == album.id)
              .toList();
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => TrackListPage(
                title: album.name,
                subtitle: album.artist,
                tracks: albumTracks,
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: QueryArtworkWidget(
                id: album.id,
                type: ArtworkType.ALBUM,
                artworkFit: BoxFit.cover,
                artworkWidth: double.infinity,
                artworkHeight: double.infinity,
                quality: 70,
                keepOldArtwork: true,
                nullArtworkWidget: Container(
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: Icon(
                    Icons.album,
                    size: 56,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${album.artist} · ${album.numOfSongs} tracks',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
