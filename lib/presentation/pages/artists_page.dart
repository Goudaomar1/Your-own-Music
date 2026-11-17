import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../../domain/entities/track.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_state.dart';
import 'track_list_page.dart';

class ArtistsPage extends StatelessWidget {
  const ArtistsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Artists')),
      body: BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
        builder: (context, state) {
          final bloc = context.read<AudioPlayerBloc>();
          final artists = bloc.artists;
          final tracks = bloc.availableTracks;

          if (tracks.isEmpty && state is AudioPlayerLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (artists.isEmpty) {
            return Center(
              child: Text(
                state is! AudioPlayerReady
                    ? (state is AudioPlayerError
                        ? state.message
                        : 'Library not loaded yet')
                    : 'No artists found',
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
            itemCount: artists.length,
            itemBuilder: (context, index) {
              final artist = artists[index];
              return _ArtistCard(artist: artist, allTracks: tracks);
            },
          );
        },
      ),
    );
  }
}

class _ArtistCard extends StatelessWidget {
  final ArtistInfo artist;
  final List<Track> allTracks;

  const _ArtistCard({required this.artist, required this.allTracks});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          final artistTracks =
              allTracks.where((t) => t.artistId == artist.id).toList();
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => TrackListPage(
                title: artist.name,
                subtitle: 'Artist',
                tracks: artistTracks,
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: QueryArtworkWidget(
                id: artist.id,
                type: ArtworkType.ARTIST,
                artworkFit: BoxFit.cover,
                artworkWidth: double.infinity,
                artworkHeight: double.infinity,
                quality: 70,
                keepOldArtwork: true,
                nullArtworkWidget: Container(
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: Icon(
                    Icons.person,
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
                    artist.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${artist.numberOfTracks} tracks',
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
