import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/audio_library_access.dart';
import '../../domain/entities/track.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_event.dart';
import '../bloc/audio_player_state.dart';
import '../bloc/settings_cubit.dart';
import '../widgets/mini_player_bar.dart';
import '../widgets/track_tile.dart';
import 'albums_page.dart';
import 'artists_page.dart';
import 'folders_page.dart';
import 'playlists_page.dart';
import 'settings_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  int _tabIndex = 0;
  bool _permissionDeferred = false;
  List<Track> _tracks = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AudioPlayerBloc>().add(const InitializeAppEvent());
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context
          .read<AudioPlayerBloc>()
          .add(const InitializeAppEvent.checkAccess());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Audio Player'),
      ),
      drawer: _buildDrawer(context),
      body: BlocConsumer<AudioPlayerBloc, AudioPlayerState>(
        listener: (context, state) {
          if (state is AudioPlayerReady) _tracks = state.availableTracks;
          if (state is AudioLibraryAccessRequired) _tracks = const [];
          if (state is AudioPlayerError &&
              (_tracks.isNotEmpty ||
                  context.read<AudioPlayerBloc>().libraryAccess ==
                      AudioLibraryAccess.permanentlyDenied)) {
            // The library is loaded, so the error view is not shown. Surface
            // playback failures instead of leaving a silent/failed player.
            final message = state.message;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(message)),
                );
              }
            });
          }
        },
        builder: (context, state) {
          final bloc = context.read<AudioPlayerBloc>();
          final access = bloc.libraryAccess;
          if (access == AudioLibraryAccess.denied ||
              access == AudioLibraryAccess.permanentlyDenied) {
            return _buildAudioAccessView(bloc, access!);
          }
          // Keep showing content whenever we already have it, even while a
          // refresh is in flight (state == Loading) or playback is active
          // (state == Playing/Paused). Only fall back to messages when there
          // is genuinely no library data yet.
          if (_tracks.isEmpty) {
            if (state is AudioPlayerReady) {
              return _buildMessageView(
                icon: Icons.library_music_outlined,
                message: 'No audio files found on this device',
                actionLabel: 'Scan again',
                onAction: () => context
                    .read<AudioPlayerBloc>()
                    .add(const InitializeAppEvent()),
              );
            }
            if (state is AudioPlayerError) {
              return _buildMessageView(
                icon: Icons.error_outline,
                message: state.message,
                actionLabel: 'Retry',
                onAction: () => context
                    .read<AudioPlayerBloc>()
                    .add(const InitializeAppEvent()),
              );
            }
            return const Center(child: CircularProgressIndicator());
          }
          return IndexedStack(
            index: _tabIndex,
            children: [
              _TracksView(tracks: _tracks),
              const FoldersPage(),
              const PlaylistsPage(),
            ],
          );
        },
      ),
      bottomNavigationBar: _buildBottomBar(context),
    );
  }

  Widget _buildAudioAccessView(
      AudioPlayerBloc bloc, AudioLibraryAccess access) {
    final needsSettings = access == AudioLibraryAccess.permanentlyDenied;
    final String message;
    if (needsSettings) {
      message = 'Allow audio access in Android settings to find your music.';
    } else if (_permissionDeferred) {
      message = 'Audio access is off. You can turn it on when you’re ready.';
    } else {
      message =
          'Allow access to audio so the app can find and play music stored on this device.';
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.library_music_outlined, size: 40),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: needsSettings
                  ? () => bloc.add(const OpenAudioLibrarySettingsEvent())
                  : () {
                      setState(() => _permissionDeferred = false);
                      bloc.add(const InitializeAppEvent.requestAccess());
                    },
              child:
                  Text(needsSettings ? 'Open Settings' : 'Allow audio access'),
            ),
            if (!needsSettings && !_permissionDeferred)
              TextButton(
                onPressed: () => setState(() => _permissionDeferred = true),
                child: const Text('Not now'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const MiniPlayerBar(),
        NavigationBar(
          height: 68,
          selectedIndex: _tabIndex,
          onDestinationSelected: (i) => setState(() => _tabIndex = i),
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.library_music_outlined,
                  color: theme.colorScheme.onSurfaceVariant),
              selectedIcon:
                  Icon(Icons.library_music, color: theme.colorScheme.primary),
              label: 'Tracks',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_outlined,
                  color: theme.colorScheme.onSurfaceVariant),
              selectedIcon:
                  Icon(Icons.folder, color: theme.colorScheme.primary),
              label: 'Folders',
            ),
            NavigationDestination(
              icon: Icon(Icons.queue_music_outlined,
                  color: theme.colorScheme.onSurfaceVariant),
              selectedIcon:
                  Icon(Icons.queue_music, color: theme.colorScheme.primary),
              label: 'Playlists',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [scheme.primary, scheme.tertiary],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/icon/app_icon_legacy.png',
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Audio Player',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: scheme.onPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${_tracks.length} ${_tracks.length == 1 ? 'song' : 'songs'} on device',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onPrimary.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
            _drawerItem(
              context,
              icon: Icons.library_music_outlined,
              activeIcon: Icons.library_music,
              label: 'Tracks',
              selected: _tabIndex == 0,
              onTap: () => _selectTab(0),
            ),
            _drawerItem(
              context,
              icon: Icons.album_outlined,
              activeIcon: Icons.album,
              label: 'Albums',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const AlbumsPage()),
                );
              },
            ),
            _drawerItem(
              context,
              icon: Icons.person_outline,
              activeIcon: Icons.person,
              label: 'Artists',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const ArtistsPage()),
                );
              },
            ),
            _drawerItem(
              context,
              icon: Icons.folder_outlined,
              activeIcon: Icons.folder,
              label: 'Folders',
              selected: _tabIndex == 1,
              onTap: () => _selectTab(1),
            ),
            _drawerItem(
              context,
              icon: Icons.queue_music_outlined,
              activeIcon: Icons.queue_music,
              label: 'Playlists',
              selected: _tabIndex == 2,
              onTap: () => _selectTab(2),
            ),
            Divider(color: scheme.outlineVariant),
            _drawerItem(
              context,
              icon: Icons.settings_outlined,
              activeIcon: Icons.settings,
              label: 'Settings',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _selectTab(int index) {
    Navigator.pop(context);
    setState(() => _tabIndex = index);
  }

  Widget _drawerItem(
    BuildContext context, {
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required VoidCallback onTap,
    bool selected = false,
  }) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(selected ? activeIcon : icon),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.bold : FontWeight.w500,
          color: selected ? theme.colorScheme.primary : null,
        ),
      ),
      selected: selected,
      onTap: onTap,
    );
  }

  Widget _buildMessageView({
    required IconData icon,
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 72, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.refresh),
              label: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _TracksView extends StatelessWidget {
  final List<Track> tracks;

  const _TracksView({required this.tracks});

  @override
  Widget build(BuildContext context) {
    final sort = context.watch<SettingsCubit>().state.sort;
    final sorted = List<Track>.from(tracks)..sort(_comparatorFor(sort));

    return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
      builder: (context, state) {
        Track? currentTrack;
        if (state is AudioPlayerPlaying) currentTrack = state.currentTrack;
        if (state is AudioPlayerPaused) currentTrack = state.currentTrack;

        return RefreshIndicator(
          onRefresh: () async {
            final bloc = context.read<AudioPlayerBloc>();
            bloc.add(const InitializeAppEvent());
            await bloc.stream.firstWhere(
              (s) => s is AudioPlayerReady || s is AudioPlayerError,
            );
          },
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            itemExtent: 72.0,
            itemCount: sorted.length,
            itemBuilder: (context, index) {
              final t = sorted[index];
              final ct = currentTrack;
              final isSelected = ct != null &&
                  ((t.id != null && t.id == ct.id) || (t.path == ct.path));
              return TrackTile(track: t, selected: isSelected);
            },
          ),
        );
      },
    );
  }

  Comparator<Track> _comparatorFor(TrackSort sort) {
    switch (sort) {
      case TrackSort.titleDesc:
        return (a, b) => (b.title ?? '')
            .toLowerCase()
            .compareTo((a.title ?? '').toLowerCase());
      case TrackSort.artistAsc:
        return (a, b) => (a.artist ?? '')
            .toLowerCase()
            .compareTo((b.artist ?? '').toLowerCase());
      case TrackSort.titleAsc:
        return (a, b) => (a.title ?? '')
            .toLowerCase()
            .compareTo((b.title ?? '').toLowerCase());
    }
  }
}
