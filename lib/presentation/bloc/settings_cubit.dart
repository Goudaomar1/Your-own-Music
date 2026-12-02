import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

enum TrackSort {
  titleAsc('Title A-Z'),
  titleDesc('Title Z-A'),
  artistAsc('Artist A-Z');

  final String label;
  const TrackSort(this.label);
}

class AppSettings extends Equatable {
  final TrackSort sort;
  final ThemeMode themeMode;
  final bool showShortTracks;
  final String? lastTrackId;
  final int lastPositionMs;

  const AppSettings({
    this.sort = TrackSort.titleAsc,
    this.themeMode = ThemeMode.dark,
    this.showShortTracks = false,
    this.lastTrackId,
    this.lastPositionMs = 0,
  });

  AppSettings copyWith({
    TrackSort? sort,
    ThemeMode? themeMode,
    bool? showShortTracks,
    String? lastTrackId,
    int? lastPositionMs,
  }) {
    return AppSettings(
      sort: sort ?? this.sort,
      themeMode: themeMode ?? this.themeMode,
      showShortTracks: showShortTracks ?? this.showShortTracks,
      lastTrackId: lastTrackId ?? this.lastTrackId,
      lastPositionMs: lastPositionMs ?? this.lastPositionMs,
    );
  }

  @override
  List<Object?> get props => [
        sort,
        themeMode,
        showShortTracks,
        lastTrackId,
        lastPositionMs,
      ];
}

class SettingsCubit extends HydratedCubit<AppSettings> {
  SettingsCubit() : super(const AppSettings());

  void setSort(TrackSort sort) => emit(state.copyWith(sort: sort));

  void setThemeMode(ThemeMode mode) => emit(state.copyWith(themeMode: mode));

  void setShowShortTracks(bool value) {
    emit(state.copyWith(showShortTracks: value));
  }

  void savePlaybackState(String trackId, int positionMs) {
    emit(state.copyWith(
      lastTrackId: trackId,
      lastPositionMs: positionMs,
    ));
  }

  void clearPlaybackState() {
    // Do not use copyWith: it cannot set lastTrackId back to null.
    emit(AppSettings(
      sort: state.sort,
      themeMode: state.themeMode,
      showShortTracks: state.showShortTracks,
      lastTrackId: null,
      lastPositionMs: 0,
    ));
  }

  @override
  AppSettings? fromJson(Map<String, dynamic> json) {
    try {
      final sortIndex = json['sort'] as int?;
      final themeIndex = json['themeMode'] as int?;
      return AppSettings(
        sort: sortIndex != null && sortIndex >= 0 && sortIndex < TrackSort.values.length
            ? TrackSort.values[sortIndex]
            : TrackSort.titleAsc,
        themeMode: themeIndex != null && themeIndex >= 0 && themeIndex < ThemeMode.values.length
            ? ThemeMode.values[themeIndex]
            : ThemeMode.dark,
        showShortTracks: json['showShortTracks'] as bool? ?? false,
        lastTrackId: json['lastTrackId'] as String?,
        lastPositionMs: (json['lastPositionMs'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return const AppSettings();
    }
  }

  @override
  Map<String, dynamic>? toJson(AppSettings state) => {
        'sort': state.sort.index,
        'themeMode': state.themeMode.index,
        'showShortTracks': state.showShortTracks,
        'lastTrackId': state.lastTrackId,
        'lastPositionMs': state.lastPositionMs,
      };
}
