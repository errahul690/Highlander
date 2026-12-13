import 'package:Highlanders/features/chat/widgets/chat_settings_section.dart';
import 'package:flutter/material.dart';

import 'package:Highlanders/core/network/network_read.dart';
import 'package:Highlanders/core/theme/theme.dart';
import 'package:Highlanders/features/community/data/community_api.dart';
import 'package:Highlanders/shared/widgets/app_snack_bar.dart';

class ChatPresenceSettings extends StatefulWidget {
  const ChatPresenceSettings({super.key});

  @override
  State<ChatPresenceSettings> createState() => _ChatPresenceSettingsState();
}

class _ChatPresenceSettingsState extends State<ChatPresenceSettings>
    with WidgetsBindingObserver {
  bool _loading = true, _loaded = false, _saving = false;
  bool _showOnline = true, _showLastSeen = true;
  String? _error;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_saving) _load();
  }

  Future<void> _load() async {
    final version = ++_version;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data =
          await CommunityApi.instance.request('/presence-settings') as Map;
      if (!mounted || version != _version) return;
      setState(() {
        _showOnline = data['showOnline'] == true;
        _showLastSeen = data['showLastSeen'] == true;
        _loaded = true;
      });
    } catch (error) {
      if (mounted && version == _version) {
        setState(() => _error = userFacingError(error));
      }
    } finally {
      if (mounted && version == _version) setState(() => _loading = false);
    }
  }

  Future<void> _change(String field, bool value) async {
    if (_saving || _loading || !_loaded) return;
    ++_version;
    setState(() {
      _saving = true;
      if (field == 'showOnline') _showOnline = value;
      if (field == 'showLastSeen') _showLastSeen = value;
    });
    try {
      final data = await CommunityApi.instance.request(
        '/presence-settings',
        method: 'PUT',
        body: {field: value},
      ) as Map;
      if (!mounted) return;
      setState(() {
        _showOnline = data['showOnline'] == true;
        _showLastSeen = data['showLastSeen'] == true;
      });
      showAppSnackBar(context, title: 'Privacy updated');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not confirm your privacy settings. Tap Retry to reload them.';
      });
      showAppSnackBar(
        context,
        title: 'Could not update privacy',
        message: userFacingError(error),
        tone: AppSnackBarTone.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _option({
    required String field,
    required String title,
    required String description,
    required bool value,
  }) => ChatSettingsToggle(
    tileKey: ValueKey(field),
    title: title,
    subtitle: description,
    value: value,
    onChanged: _saving || _loading ? null : (value) => _change(field, value),
  );

  @override
  Widget build(BuildContext context) => _loading
      ? const Center(child: CircularProgressIndicator(color: clubRed))
      : !_loaded || _error != null
      ? Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _error ?? 'Could not load privacy settings.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                TextButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          ),
        )
      : ChatSettingsSection(
          title: 'Online & last seen',
          icon: Icons.visibility_outlined,
          subtitle: 'Choose how your activity appears to others.',
          footer: 'These options save automatically on all your devices.',
          child: Column(
            children: [
              _option(
                field: 'showOnline',
                title: 'Show online status',
                description: _showOnline
                    ? 'Visible while you use the app.'
                    : 'Your online status is hidden.',
                value: _showOnline,
              ),
              const Divider(height: 1, color: Color(0xFFF0EDEF)),
              _option(
                field: 'showLastSeen',
                title: 'Show last seen',
                description: _showLastSeen
                    ? 'Show when you were last active.'
                    : 'Your last seen is hidden.',
                value: _showLastSeen,
              ),
              if (_saving) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(color: clubRed),
              ],
            ],
          ),
        );
}
