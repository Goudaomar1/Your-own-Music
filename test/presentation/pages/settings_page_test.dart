import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/settings_cubit.dart';
import 'package:audio_player_simple/presentation/pages/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/test_helpers.dart';

void main() {
  setUpAll(registerFallbacks);

  Widget wrap(AudioPlayerBloc bloc, SettingsCubit settings, Widget child) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AudioPlayerBloc>.value(value: bloc),
        BlocProvider<SettingsCubit>.value(value: settings),
      ],
      child: MaterialApp(home: child),
    );
  }

  testWidgets('changes the theme', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    final settings = makeSettings();

    await tester.pumpWidget(wrap(env.bloc, settings, const SettingsPage()));
    await settle(tester);

    await tester.tap(find.text('Light'));
    await pumpModal(tester);

    verify(() => settings.setThemeMode(ThemeMode.light)).called(1);
  });

  testWidgets('changes the sort order', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    final settings = makeSettings();

    await tester.pumpWidget(wrap(env.bloc, settings, const SettingsPage()));
    await settle(tester);

    await tester.tap(find.byType(DropdownButton<TrackSort>));
    await pumpModal(tester);
    await tester.tap(find.text('Artist A-Z').last);
    await pumpModal(tester);

    verify(() => settings.setSort(TrackSort.artistAsc)).called(1);
  });

  testWidgets('turns the short-clip filter on', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    final settings = makeSettings();

    await tester.pumpWidget(wrap(env.bloc, settings, const SettingsPage()));
    await settle(tester);

    await tester.tap(find.byType(SwitchListTile));
    await pumpModal(tester);

    verify(() => settings.setShowShortTracks(true)).called(1);
  });

  testWidgets('rescans the library', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    final settings = makeSettings();

    await tester.pumpWidget(wrap(env.bloc, settings, const SettingsPage()));
    await settle(tester);
    clearInteractions(env.repository);

    await tester.tap(find.text('Rescan library'));
    await settle(tester);

    verify(() => env.repository.scanLocalMusic()).called(1);
  });
}
