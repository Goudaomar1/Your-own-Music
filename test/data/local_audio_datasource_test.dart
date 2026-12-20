import 'dart:io';

import 'package:audio_player_simple/core/errors/audio_exceptions.dart';
import 'package:audio_player_simple/core/utils/artwork_cache.dart';
import 'package:audio_player_simple/data/datasources/local_audio_datasource.dart';
import 'package:audio_player_simple/domain/entities/audio_library_access.dart';
import 'package:audio_player_simple/domain/entities/track.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

class MockOnAudioQuery extends Mock implements OnAudioQuery {}

class _TestableDataSource extends LocalAudioDataSourceImpl {
  _TestableDataSource({super.query});

  bool android = false;
  int sdkInt = 33;
  final Map<Permission, PermissionStatus> statuses = {};
  final Map<Permission, PermissionStatus> requestResults = {};
  final checks = <Permission>[];
  final requests = <Permission>[];

  @override
  bool get platformIsAndroid => android;

  @override
  Future<int> getAndroidSdkInt() async => sdkInt;

  @override
  Future<PermissionStatus> getPermissionStatus(Permission permission) async {
    checks.add(permission);
    return statuses[permission] ?? PermissionStatus.denied;
  }

  @override
  Future<PermissionStatus> request(Permission permission) async {
    requests.add(permission);
    return requestResults[permission] ?? PermissionStatus.denied;
  }
}

SongModel song({
  int id = 1,
  String data = '/music/song.mp3',
  int size = 2048,
  int duration = 180000,
  String title = 'Song',
  String? artist = 'Artist',
  String? album = 'Album',
  int? albumId = 10,
  int? artistId = 20,
}) {
  return SongModel({
    '_id': id,
    '_data': data,
    '_size': size,
    'duration': duration,
    'title': title,
    'artist': artist,
    'album': album,
    'album_id': albumId,
    'artist_id': artistId,
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockOnAudioQuery query;
  late LocalAudioDataSourceImpl dataSource;
  late _TestableDataSource testable;
  late Directory tempDir;

  setUpAll(() async {
    registerFallbackValue(SongSortType.DATE_ADDED);
    registerFallbackValue(AlbumSortType.ALBUM);
    registerFallbackValue(ArtistSortType.ARTIST);
    registerFallbackValue(OrderType.ASC_OR_SMALLER);
    registerFallbackValue(UriType.EXTERNAL);
    registerFallbackValue(ArtworkType.AUDIO);
    registerFallbackValue(ArtworkFormat.JPEG);

    tempDir = Directory.systemTemp.createTempSync('ds_artwork_cache_test');
    for (final name in [
      'plugins.flutter.io/path_provider',
      'plugins.flutter.io/path_provider_windows',
      'plugins.flutter.io/path_provider_linux',
      'plugins.flutter.io/path_provider_macos',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(name), (call) async {
        return tempDir.path;
      });
    }
    await ArtworkCache.ensure();
  });

  tearDownAll(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  setUp(() {
    query = MockOnAudioQuery();
    dataSource = LocalAudioDataSourceImpl(query: query);
    testable = _TestableDataSource(query: query);

    when(() => query.querySongs(
          sortType: any(named: 'sortType'),
          orderType: any(named: 'orderType'),
          uriType: any(named: 'uriType'),
          ignoreCase: any(named: 'ignoreCase'),
        )).thenAnswer((_) async => <SongModel>[]);

    when(() => query.queryAlbums(
          sortType: any(named: 'sortType'),
          orderType: any(named: 'orderType'),
          uriType: any(named: 'uriType'),
        )).thenAnswer((_) async => <AlbumModel>[]);

    when(() => query.queryArtists(
          sortType: any(named: 'sortType'),
          orderType: any(named: 'orderType'),
          uriType: any(named: 'uriType'),
        )).thenAnswer((_) async => <ArtistModel>[]);

    when(() => query.queryArtwork(
          any(),
          any(),
          format: any(named: 'format'),
          size: any(named: 'size'),
          quality: any(named: 'quality'),
        )).thenAnswer((_) async => null);
  });

  Future<void> withSongs(List<SongModel> songs) async {
    when(() => query.querySongs(
          sortType: any(named: 'sortType'),
          orderType: any(named: 'orderType'),
          uriType: any(named: 'uriType'),
          ignoreCase: any(named: 'ignoreCase'),
        )).thenAnswer((_) async => songs);
  }

  group('getAllTracks', () {
    test('returns the tracks from the query', () async {
      await withSongs([song(id: 7, title: 'A')]);

      final tracks = await dataSource.getAllTracks();

      expect(tracks.length, 1);
      expect(tracks.first.id, '7');
      expect(tracks.first.title, 'A');
      expect(tracks.first.artist, 'Artist');
      expect(tracks.first.album, 'Album');
      expect(tracks.first.albumId, 10);
      expect(tracks.first.artistId, 20);
      expect(tracks.first.path, '/music/song.mp3');
      expect(tracks.first.duration, const Duration(milliseconds: 180000));
      expect(tracks.first.isDownloaded, isTrue);
      expect(tracks.first.sizeBytes, 2048);
      expect(tracks.first.sizeFormatted, isNotEmpty);
    });

    test('skips tracks without a duration', () async {
      await withSongs([song(id: 1, duration: 0), song(id: 2, duration: 0)]);

      expect(await dataSource.getAllTracks(), isEmpty);
    });

    test('skips tracks without a size', () async {
      await withSongs([song(id: 1, size: 0)]);

      expect(await dataSource.getAllTracks(), isEmpty);
    });

    test('skips tracks with an empty path', () async {
      await withSongs([song(id: 1, data: '')]);

      expect(await dataSource.getAllTracks(), isEmpty);
    });

    test('skips temporary files', () async {
      await withSongs([
        song(id: 1, data: '/music/a.crdownload'),
        song(id: 2, data: '/music/b.part'),
        song(id: 3, data: '/music/c.mp3'),
      ]);

      final tracks = await dataSource.getAllTracks();

      expect(tracks.length, 1);
      expect(tracks.first.id, '3');
    });

    test('drops duplicate paths', () async {
      await withSongs([
        song(id: 1, data: '/music/a.mp3'),
        song(id: 2, data: '/music/A.MP3'),
      ]);

      expect(await dataSource.getAllTracks(), hasLength(1));
    });

    test('sorts the tracks by title', () async {
      await withSongs([
        song(id: 1, title: 'Zebra', data: '/music/z.mp3'),
        song(id: 2, title: 'Apple', data: '/music/a.mp3'),
      ]);

      final tracks = await dataSource.getAllTracks();

      expect(tracks.map((t) => t.title).toList(), ['Apple', 'Zebra']);
    });

    test('uses a fallback title and drops unknown names', () async {
      await withSongs([
        song(id: 1, title: '<unknown>', artist: '<unknown>', album: ''),
      ]);

      final track = (await dataSource.getAllTracks()).single;

      expect(track.title, 'Unknown Title');
      expect(track.artist, isNull);
      expect(track.album, isNull);
    });

    test('a failing query propagates the error', () async {
      when(() => query.querySongs(
            sortType: any(named: 'sortType'),
            orderType: any(named: 'orderType'),
            uriType: any(named: 'uriType'),
            ignoreCase: any(named: 'ignoreCase'),
          )).thenThrow(Exception('plugin exploded'));

      expect(dataSource.getAllTracks(), throwsA(isA<Exception>()));
    });

    test('does not request access or query tracks while denied', () async {
      testable.android = true;
      await withSongs([song()]);

      await expectLater(
          testable.getAllTracks(), throwsA(isA<AudioPermissionException>()));
      expect(testable.requests, isEmpty);
      verifyNever(() => query.querySongs(
            sortType: any(named: 'sortType'),
            orderType: any(named: 'orderType'),
            uriType: any(named: 'uriType'),
            ignoreCase: any(named: 'ignoreCase'),
          ));
    });
  });

  group('permissions', () {
    test('does not request access when it was already granted', () async {
      testable
        ..android = true
        ..statuses[Permission.audio] = PermissionStatus.granted;
      expect(await testable.requestLibraryAccess(), AudioLibraryAccess.granted);
      expect(testable.requests, isEmpty);
    });

    test('API 32 checks and requests only legacy read access', () async {
      testable
        ..android = true
        ..sdkInt = 32
        ..requestResults[Permission.storage] = PermissionStatus.granted;
      expect(await testable.requestLibraryAccess(), AudioLibraryAccess.granted);
      expect(testable.checks, [Permission.storage]);
      expect(testable.requests, [Permission.storage]);
    });

    test('API 33 checks and requests only audio access', () async {
      testable
        ..android = true
        ..requestResults[Permission.audio] = PermissionStatus.granted;
      expect(await testable.requestLibraryAccess(), AudioLibraryAccess.granted);
      expect(testable.checks, [Permission.audio]);
      expect(testable.requests, [Permission.audio]);
    });

    test('a denied request does not fall back to broader permissions',
        () async {
      testable.android = true;
      expect(await testable.requestLibraryAccess(), AudioLibraryAccess.denied);
      expect(testable.requests, [Permission.audio]);
    });

    test('reports permanent denial from a request', () async {
      testable
        ..android = true
        ..requestResults[Permission.audio] = PermissionStatus.permanentlyDenied;
      expect(await testable.requestLibraryAccess(),
          AudioLibraryAccess.permanentlyDenied);
    });

    test('does not request again after permanent denial', () async {
      testable
        ..android = true
        ..statuses[Permission.audio] = PermissionStatus.permanentlyDenied;
      expect(await testable.requestLibraryAccess(),
          AudioLibraryAccess.permanentlyDenied);
      expect(testable.requests, isEmpty);
    });
  });

  group('albums, artists and artwork', () {
    test('getAllAlbums maps the album models', () async {
      when(() => query.queryAlbums(
            sortType: any(named: 'sortType'),
            orderType: any(named: 'orderType'),
            uriType: any(named: 'uriType'),
          )).thenAnswer((_) async => [
            AlbumModel({
              '_id': 3,
              'album': 'Album',
              'artist': 'Artist',
              'artist_id': 4,
              'numsongs': 5,
            }),
          ]);

      final albums = await dataSource.getAllAlbums();

      expect(albums.length, 1);
      expect(albums.first.id, 3);
      expect(albums.first.name, 'Album');
      expect(albums.first.artist, 'Artist');
      expect(albums.first.numOfSongs, 5);
    });

    test('getAllAlbums falls back for an unknown album name', () async {
      when(() => query.queryAlbums(
            sortType: any(named: 'sortType'),
            orderType: any(named: 'orderType'),
            uriType: any(named: 'uriType'),
          )).thenAnswer((_) async => [
            AlbumModel({
              '_id': 3,
              'album': '<unknown>',
              'artist': '<unknown>',
              'artist_id': 4,
              'numsongs': 5,
            }),
          ]);

      final album = (await dataSource.getAllAlbums()).single;

      expect(album.name, 'Unknown Album');
      expect(album.artist, 'Unknown Artist');
    });

    test('getAllAlbums does not query when audio access is denied', () async {
      testable.android = true;
      await expectLater(
          testable.getAllAlbums(), throwsA(isA<AudioPermissionException>()));
      verifyZeroInteractions(query);
    });

    test('getAllAlbums surfaces a failed query', () async {
      when(() => query.queryAlbums(
            sortType: any(named: 'sortType'),
            orderType: any(named: 'orderType'),
            uriType: any(named: 'uriType'),
          )).thenThrow(Exception('boom'));
      await expectLater(dataSource.getAllAlbums(), throwsException);
    });

    test('getAllArtists maps the artist models', () async {
      when(() => query.queryArtists(
            sortType: any(named: 'sortType'),
            orderType: any(named: 'orderType'),
            uriType: any(named: 'uriType'),
          )).thenAnswer((_) async => [
            ArtistModel({
              '_id': 8,
              'artist': 'Artist',
              'number_of_albums': 2,
              'number_of_tracks': 9,
            }),
          ]);

      final artists = await dataSource.getAllArtists();

      expect(artists.length, 1);
      expect(artists.first.id, 8);
      expect(artists.first.name, 'Artist');
      expect(artists.first.numberOfTracks, 9);
    });

    test('getAllArtists falls back for an unknown artist name', () async {
      when(() => query.queryArtists(
            sortType: any(named: 'sortType'),
            orderType: any(named: 'orderType'),
            uriType: any(named: 'uriType'),
          )).thenAnswer((_) async => [
            ArtistModel({
              '_id': 8,
              'artist': '',
              'number_of_albums': 2,
              'number_of_tracks': 9,
            }),
          ]);

      expect((await dataSource.getAllArtists()).single.name, 'Unknown Artist');
    });

    test('getAllArtists does not query when audio access is denied', () async {
      testable.android = true;
      await expectLater(
          testable.getAllArtists(), throwsA(isA<AudioPermissionException>()));
      verifyZeroInteractions(query);
    });

    test('getAllArtists surfaces a failed query', () async {
      when(() => query.queryArtists(
            sortType: any(named: 'sortType'),
            orderType: any(named: 'orderType'),
            uriType: any(named: 'uriType'),
          )).thenThrow(Exception('boom'));
      await expectLater(dataSource.getAllArtists(), throwsException);
    });

    test('getArtwork returns the bytes from the query', () async {
      final bytes = Uint8List.fromList([1, 2, 3]);
      when(() => query.queryArtwork(
            1,
            ArtworkType.AUDIO,
            format: any(named: 'format'),
            size: any(named: 'size'),
            quality: any(named: 'quality'),
          )).thenAnswer((_) async => bytes);

      expect(await dataSource.getArtwork(1), bytes);
    });

    test('getArtwork returns null when the query fails', () async {
      when(() => query.queryArtwork(
            1,
            ArtworkType.AUDIO,
            format: any(named: 'format'),
            size: any(named: 'size'),
            quality: any(named: 'quality'),
          )).thenThrow(Exception('no artwork'));

      expect(await dataSource.getArtwork(1), isNull);
    });
  });

  group('base permission hooks', () {
    const channel = MethodChannel('flutter.baseflow.com/permissions/methods');

    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'checkPermissionStatus') {
          return 1; // granted
        }
        if (call.method == 'requestPermissions') {
          final ids = (call.arguments as List).cast<int>();
          return {for (final id in ids) id: 1};
        }
        return null;
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('base status and request use permission_handler', () async {
      expect(await dataSource.getPermissionStatus(Permission.audio),
          PermissionStatus.granted);
      expect(
        await dataSource.request(Permission.audio),
        PermissionStatus.granted,
      );
    });
  });

  group('cacheArtwork', () {
    Track trackWithArtwork(int? artworkId, {String id = 'x'}) => Track(
          id: id,
          title: 'T',
          path: '/m/t.mp3',
          artworkId: artworkId,
        );

    test('writes artwork bytes and notifies when new art is cached', () async {
      final bytes = Uint8List.fromList([9, 8, 7]);
      when(() => query.queryArtwork(
            501,
            any(),
            format: any(named: 'format'),
            size: any(named: 'size'),
            quality: any(named: 'quality'),
          )).thenAnswer((_) async => bytes);

      final rev = ArtworkCache.revision.value;
      await dataSource.cacheArtwork([trackWithArtwork(501, id: '501')]);

      expect(ArtworkCache.has(501), isTrue);
      expect(ArtworkCache.revision.value, greaterThan(rev));
      final file = ArtworkCache.fileFor(501);
      expect(file, isNotNull);
      expect(file!.existsSync(), isTrue);
    });

    test('skips tracks without artwork id and already cached ids', () async {
      ArtworkCache.markCached(777);
      await dataSource.cacheArtwork([
        trackWithArtwork(null, id: 'n'),
        trackWithArtwork(777, id: '777'),
      ]);
      verifyNever(() => query.queryArtwork(
            777,
            any(),
            format: any(named: 'format'),
            size: any(named: 'size'),
            quality: any(named: 'quality'),
          ));
    });

    test('continues when artwork query throws or returns empty bytes',
        () async {
      when(() => query.queryArtwork(
            601,
            any(),
            format: any(named: 'format'),
            size: any(named: 'size'),
            quality: any(named: 'quality'),
          )).thenThrow(Exception('fail'));
      when(() => query.queryArtwork(
            602,
            any(),
            format: any(named: 'format'),
            size: any(named: 'size'),
            quality: any(named: 'quality'),
          )).thenAnswer((_) async => Uint8List(0));

      await dataSource.cacheArtwork([
        trackWithArtwork(601, id: '601'),
        trackWithArtwork(602, id: '602'),
      ]);
      expect(ArtworkCache.has(601), isFalse);
      expect(ArtworkCache.has(602), isFalse);
    });
  });
}
