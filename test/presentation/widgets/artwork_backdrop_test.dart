import 'dart:io';

import 'package:audio_player_simple/core/utils/artwork_cache.dart';
import 'package:audio_player_simple/domain/entities/track.dart';
import 'package:audio_player_simple/presentation/widgets/artwork_backdrop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    final tempDir = Directory.systemTemp.createTempSync('artwork_backdrop');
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

  testWidgets('renders the child', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ArtworkBackdrop(
          track: null,
          child: Text('Inside'),
        ),
      ),
    );

    expect(find.text('Inside'), findsOneWidget);
  });

  testWidgets('shows the fallback gradient without artwork', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ArtworkBackdrop(
          track: null,
          child: Text('Inside'),
        ),
      ),
    );

    expect(find.byType(Image), findsNothing);
    expect(find.byType(DecoratedBox), findsWidgets);
  });

  testWidgets('shows the blurred image when the artwork is cached',
      (tester) async {
    ArtworkCache.markCached(5);

    await tester.pumpWidget(
      const MaterialApp(
        home: ArtworkBackdrop(
          track: Track(id: '1', title: 'Song', artworkId: 5),
          child: Text('Inside'),
        ),
      ),
    );

    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('blurred error builder returns neon fallback', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(builder: (context) {
          return blurredErrorBuilder(context, Exception('x'), null);
        }),
      ),
    );
    expect(find.byType(DecoratedBox), findsWidgets);
  });
}
