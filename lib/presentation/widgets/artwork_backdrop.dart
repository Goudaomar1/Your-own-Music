import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/utils/artwork_cache.dart';
import '../../domain/entities/track.dart';

class ArtworkBackdrop extends StatelessWidget {
  final Track? track;
  final bool lightOverlay;
  final Widget child;
  final double scrimStrength;

  const ArtworkBackdrop({
    super.key,
    required this.track,
    required this.child,
    this.lightOverlay = false,
    this.scrimStrength = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final artFile = ArtworkCache.fileFor(track?.artworkId);
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: artFile != null
                  ? _BlurredImage(
                      file: artFile,
                      key: ValueKey(track?.artworkId),
                    )
                  : const _NeonFallback(key: ValueKey('fallback')),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: _Scrim(
              light: lightOverlay,
              strength: scrimStrength,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _BlurredImage extends StatelessWidget {
  final File file;
  const _BlurredImage({required this.file, super.key});

  @override
  Widget build(BuildContext context) {
    return ImageFiltered(
      imageFilter: ui.ImageFilter.blur(sigmaX: 35, sigmaY: 35),
      child: Transform.scale(
        scale: 1.3,
        child: SizedBox.expand(
          child: Image.file(
            file,
            cacheWidth: 120,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: blurredErrorBuilder,
          ),
        ),
      ),
    );
  }
}

@visibleForTesting
Widget blurredErrorBuilder(
        BuildContext context, Object error, StackTrace? stack) =>
    const _NeonFallback();

class _Scrim extends StatelessWidget {
  final bool light;
  final double strength;
  const _Scrim({required this.light, required this.strength});

  @override
  Widget build(BuildContext context) {
    if (light) {
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.5, 1.0],
            colors: [
              Colors.white.withValues(alpha: 0.62 * strength),
              Colors.white.withValues(alpha: 0.75 * strength),
              Colors.white.withValues(alpha: 0.88 * strength),
            ],
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.45, 1.0],
          colors: [
            Colors.black.withValues(alpha: 0.45 * strength),
            Colors.black.withValues(alpha: 0.60 * strength),
            Colors.black.withValues(alpha: 0.80 * strength),
          ],
        ),
      ),
    );
  }
}

class _NeonFallback extends StatelessWidget {
  const _NeonFallback({super.key});

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: isLight
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF5B4BFF),
                  Color(0xFF8B3BE8),
                  Color(0xFFE91EC4),
                  Color(0xFF00B8D4),
                ],
                stops: [0.0, 0.45, 0.75, 1.0],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF1E1C3A),
                  Color(0xFF2A1A40),
                  Color(0xFF1A2030),
                  Color(0xFF162228),
                ],
                stops: [0.0, 0.35, 0.65, 1.0],
              ),
      ),
    );
  }
}
