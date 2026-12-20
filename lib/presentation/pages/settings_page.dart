import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_event.dart';
import '../bloc/settings_cubit.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const _SectionHeader('Appearance'),
          BlocBuilder<SettingsCubit, AppSettings>(
            builder: (context, settings) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_outlined),
                      label: Text('Dark'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode_outlined),
                      label: Text('Light'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.brightness_auto_outlined),
                      label: Text('System'),
                    ),
                  ],
                  selected: {settings.themeMode},
                  onSelectionChanged: (selection) {
                    context
                        .read<SettingsCubit>()
                        .setThemeMode(selection.first);
                  },
                ),
              );
            },
          ),
          Divider(color: scheme.outlineVariant),
          const _SectionHeader('Library'),
          BlocBuilder<SettingsCubit, AppSettings>(
            builder: (context, settings) {
              return ListTile(
                leading: const Icon(Icons.sort),
                title: const Text('Default sort order'),
                subtitle: Text(settings.sort.label),
                trailing: DropdownButton<TrackSort>(
                  value: settings.sort,
                  underline: const SizedBox.shrink(),
                  items: TrackSort.values
                      .map((s) => DropdownMenuItem(
                            value: s,
                            child: Text(s.label),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      context.read<SettingsCubit>().setSort(value);
                    }
                  },
                ),
              );
            },
          ),
          BlocBuilder<SettingsCubit, AppSettings>(
            builder: (context, settings) {
              return SwitchListTile(
                secondary: const Icon(Icons.music_off_outlined),
                title: const Text('Show short clips & ringtones'),
                subtitle: const Text('Tracks under 1 minute are hidden by default'),
                value: settings.showShortTracks,
                onChanged: (value) {
                  context.read<SettingsCubit>().setShowShortTracks(value);
                  context
                      .read<AudioPlayerBloc>()
                      .add(UpdateShortTracksFilterEvent(value));
                },
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.refresh),
            title: const Text('Rescan library'),
            subtitle: const Text('Reload all tracks from device storage'),
            onTap: () {
              context.read<AudioPlayerBloc>().add(const InitializeAppEvent());
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Rescanning library…')),
              );
            },
          ),
          Divider(color: scheme.outlineVariant),
          const _SectionHeader('About'),
          const ListTile(
            leading: Icon(Icons.music_note),
            title: Text('Audio Player'),
            subtitle: Text('A simple, beautiful local music player'),
          ),
          const _VersionTile(),
        ],
      ),
    );
  }
}

class _VersionTile extends StatefulWidget {
  const _VersionTile();

  @override
  State<_VersionTile> createState() => _VersionTileState();
}

class _VersionTileState extends State<_VersionTile> {
  late final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PackageInfo>(
      future: _packageInfo,
      builder: (context, snapshot) {
        final info = snapshot.data;
        return ListTile(
          leading: const Icon(Icons.info_outline),
          title: const Text('Version'),
          subtitle: info == null
              ? null
              : Text('${info.version} (${info.buildNumber})'),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;

  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }
}
