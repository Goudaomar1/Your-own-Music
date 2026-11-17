import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

import '../../domain/entities/playlist.dart';

abstract class PlaylistEvent {
  const PlaylistEvent();
}

class LoadPlaylistsEvent extends PlaylistEvent {
  const LoadPlaylistsEvent();
}

/// Creates a playlist and, when [trackId] is given, adds that track to it.
class CreatePlaylistEvent extends PlaylistEvent {
  final String name;
  final String? trackId;
  const CreatePlaylistEvent(this.name, {this.trackId});
}

class RenamePlaylistEvent extends PlaylistEvent {
  final String id;
  final String newName;
  const RenamePlaylistEvent(this.id, this.newName);
}

class DeletePlaylistEvent extends PlaylistEvent {
  final String id;
  const DeletePlaylistEvent(this.id);
}

class AddTrackToPlaylistEvent extends PlaylistEvent {
  final String playlistId;
  final String trackId;
  const AddTrackToPlaylistEvent(this.playlistId, this.trackId);
}

class RemoveTrackFromPlaylistEvent extends PlaylistEvent {
  final String playlistId;
  final String trackId;
  const RemoveTrackFromPlaylistEvent(this.playlistId, this.trackId);
}

abstract class PlaylistState {
  const PlaylistState();
}

class PlaylistInitial extends PlaylistState {
  const PlaylistInitial();
}

class PlaylistLoaded extends PlaylistState with EquatableMixin {
  final List<Playlist> playlists;
  const PlaylistLoaded(this.playlists);

  bool containsTrack(String playlistId, String trackId) {
    final p = playlists.where((p) => p.id == playlistId).firstOrNull;
    return p != null && p.trackIds.contains(trackId);
  }

  @override
  List<Object?> get props => [playlists];
}

class PlaylistBloc extends HydratedBloc<PlaylistEvent, PlaylistState> {
  PlaylistBloc() : super(const PlaylistLoaded([])) {
    on<LoadPlaylistsEvent>(_onLoadPlaylists);
    on<CreatePlaylistEvent>(_onCreatePlaylist);
    on<RenamePlaylistEvent>(_onRenamePlaylist);
    on<DeletePlaylistEvent>(_onDeletePlaylist);
    on<AddTrackToPlaylistEvent>(_onAddTrackToPlaylist);
    on<RemoveTrackFromPlaylistEvent>(_onRemoveTrackFromPlaylist);
  }

  List<Playlist> get _current =>
      state is PlaylistLoaded ? (state as PlaylistLoaded).playlists : [];

  void _emit(List<Playlist> playlists, Emitter<PlaylistState> emit) {
    emit(PlaylistLoaded(playlists));
    debugPrint('[PlaylistBloc] ${playlists.length} playlists');
  }

  Future<void> _onLoadPlaylists(
      LoadPlaylistsEvent event, Emitter<PlaylistState> emit) async {
    _emit(_current, emit);
  }

  Future<void> _onCreatePlaylist(
      CreatePlaylistEvent event, Emitter<PlaylistState> emit) async {
    final name = event.name.trim();
    if (name.isEmpty) return;
    if (_current.any((p) => p.name.toLowerCase() == name.toLowerCase())) return;

    final trackIds = <String>[];
    if (event.trackId != null && event.trackId!.isNotEmpty) {
      trackIds.add(event.trackId!);
    }

    final playlist = Playlist(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      trackIds: trackIds,
      createdAt: DateTime.now(),
    );
    _emit([..._current, playlist], emit);
  }

  Future<void> _onRenamePlaylist(
      RenamePlaylistEvent event, Emitter<PlaylistState> emit) async {
    final newName = event.newName.trim();
    if (newName.isEmpty) return;
    _emit(
      _current
          .map((p) => p.id == event.id ? p.copyWith(name: newName) : p)
          .toList(),
      emit,
    );
  }

  Future<void> _onDeletePlaylist(
      DeletePlaylistEvent event, Emitter<PlaylistState> emit) async {
    _emit(
      _current.where((p) => p.id != event.id).toList(),
      emit,
    );
  }

  Future<void> _onAddTrackToPlaylist(
      AddTrackToPlaylistEvent event, Emitter<PlaylistState> emit) async {
    _emit(
      _current.map((p) {
        if (p.id != event.playlistId) return p;
        if (p.trackIds.contains(event.trackId)) return p;
        return p.copyWith(trackIds: [...p.trackIds, event.trackId]);
      }).toList(),
      emit,
    );
  }

  Future<void> _onRemoveTrackFromPlaylist(
      RemoveTrackFromPlaylistEvent event, Emitter<PlaylistState> emit) async {
    _emit(
      _current.map((p) {
        if (p.id != event.playlistId) return p;
        return p.copyWith(
          trackIds: p.trackIds.where((t) => t != event.trackId).toList(),
        );
      }).toList(),
      emit,
    );
  }

  @override
  Map<String, dynamic>? toJson(PlaylistState state) {
    if (state is PlaylistLoaded) {
      return {
        'playlists': state.playlists.map((p) => p.toJson()).toList(),
      };
    }
    return null;
  }

  @override
  PlaylistState? fromJson(Map<String, dynamic> json) {
    try {
      final list = json['playlists'] as List<dynamic>?;
      if (list == null) return const PlaylistLoaded([]);
      return PlaylistLoaded(
        list
            .map((e) => Playlist.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
    } catch (_) {
      return const PlaylistLoaded([]);
    }
  }
}
