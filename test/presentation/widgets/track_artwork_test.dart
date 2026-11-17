import 'dart:io';

import 'package:audio_player_simple/core/utils/artwork_cache.dart';
import 'package:audio_player_simple/domain/entities/track.dart';
import 'package:audio_player_simple/presentation/widgets/track_artwork.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    final tempDir = Directory.systemTemp.createTempSync('artwork_widget');
    for (final name in [
      'plugins.flutter.io/path_provider',
      'plugins.flutter.io/path_provider_windows',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        MethodChannel(name),
        (call) async => tempDir.path,
      );
    }
    await ArtworkCache.ensure();
  });

  testWidgets('shows the fallback icon when there is no cached artwork',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: TrackArtwork(track: _track)),
      ),
    );

    expect(find.byIcon(Icons.music_note), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('shows the artwork file when the id is cached', (tester) async {
    ArtworkCache.markCached(7);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: TrackArtwork(track: _track)),
      ),
    );

    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('rebuilds when the cache revision changes', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: TrackArtwork(track: _otherTrack)),
      ),
    );
    expect(find.byType(Image), findsNothing);

    ArtworkCache.markCached(9);
    ArtworkCache.notifyChanged();
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('fallback builder and image error show fallback icon',
      (tester) async {
    const widget = TrackArtwork(track: Track(id: '8', title: 'Song', artworkId: 88));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Builder(builder: (context) {
          return widget.fallback(Theme.of(context));
        })),
      ),
    );
    expect(find.byIcon(Icons.music_note), findsOneWidget);

    ArtworkCache.markCached(404);
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {};
    addTearDown(() => FlutterError.onError = prevOnError);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TrackArtwork(
              track: Track(id: '404', title: 'Song', artworkId: 404)),
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byIcon(Icons.music_note), findsWidgets);
  });
}

const _track = Track(
  id: '1',
  title: 'Song',
  artworkId: 7,
);

const _otherTrack = Track(
  id: '2',
  title: 'Other song',
  artworkId: 9,
);
