import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/utils/artwork_cache.dart';
import '../../domain/entities/track.dart';

/// Song artwork, read from the on-device artwork cache.
///
/// Rebuilds itself when new artwork lands in the cache.
class TrackArtwork extends StatelessWidget {
  final Track track;
  final double size;
  final double radius;
  final Color? fallbackColor;
  final Color? fallbackIconColor;

  const TrackArtwork({
    super.key,
    required this.track,
    this.size = 48,
    this.radius = 8,
    this.fallbackColor,
    this.fallbackIconColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: ArtworkCache.revision,
      builder: (context, _, __) {
        final file = ArtworkCache.fileFor(track.artworkId);
        if (file != null) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Image.file(
              file,
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              cacheWidth: (size * 2).round(),
              errorBuilder: (_, __, ___) => fallback(theme),
            ),
          );
        }
        return fallback(theme);
      },
    );
  }

  @visibleForTesting
  Widget fallback(ThemeData theme) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fallbackColor ?? theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(
        Icons.music_note,
        size: size * 0.5,
        color: fallbackIconColor ?? theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
