import 'package:Highlanders/shared/widgets/app_snack_bar.dart';
import 'package:Highlanders/core/theme/brand_colors.dart';
import 'package:Highlanders/shared/widgets/club_page_body.dart';
import 'package:Highlanders/shared/widgets/club_header.dart';

import 'package:flutter/material.dart';

import 'package:Highlanders/features/community/data/community_api.dart';
import 'package:Highlanders/core/network/network_read.dart';
import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/features/community/widgets/invite_members_sheet.dart';
import 'package:Highlanders/shared/widgets/user_avatar.dart';
import 'package:Highlanders/features/chat/screens/chat_settings_screen.dart';
import 'package:Highlanders/features/chat/widgets/chat_media_grid.dart';
import 'package:Highlanders/features/chat/widgets/chat_media_image.dart';
import 'package:Highlanders/features/profile/screens/user_profile_screen.dart';
import 'package:Highlanders/features/gallery/screens/photo_viewer_screen.dart';
import 'package:Highlanders/features/posts/data/posts_api.dart';
import 'package:Highlanders/features/auth/data/otp_api.dart';
import 'package:image_picker/image_picker.dart';

/// Group info laid out as a header with quick actions, then Members, Media
/// and Settings tabs.
///
/// When opened from the group's chat ([fromChat]), chat features such as
/// search, media and theme close this screen and return
/// `{'action': <name>}` so the chat can run them.
class GroupInfoScreen extends StatefulWidget {
  const GroupInfoScreen({
    super.key,
    required this.groupId,
    this.fromChat = false,
  });
  final String groupId;
  final bool fromChat;

  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen>
    with SingleTickerProviderStateMixin {
  static const _accent = brandAccent;
  static const _muted = Color(0xFF737584);
  static const _danger = Color(0xFFD0283A);
  static const _previewCount = 10;

  late final _tabs = TabController(length: 3, vsync: this);
  final _memberSearch = TextEditingController();
  Map<String, dynamic>? _info;
  String? _error;
  bool _loading = true, _leaving = false;
  bool _showAllMembers = false, _searchingMembers = false;
  List<Map<String, dynamic>> _media = [];
  bool _mediaLoading = true, _moreMedia = false;
  bool _savingPhoto = false;

  final _busy = <String>{};

  String get _path => '/groups/${widget.groupId}';
  List<Map<String, dynamic>> get _members => (_info?['members'] as List? ?? [])
      .map((row) => Map<String, dynamic>.from(row as Map))
      .toList();

  @override
  void initState() {
    super.initState();
    _load();
    _loadMedia();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _memberSearch.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await CommunityApi.instance.request('$_path/info') as Map;
      if (mounted) {
        setState(() {
          _info = Map<String, dynamic>.from(data);
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = userFacingError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMedia() async {
    final query = Uri(
      queryParameters: {
        'kind': 'groups',
        'roomId': widget.groupId,
        'type': 'media',
        'offset': '0',
        'limit': '12',
      },
    ).query;
    try {
      final data = await CommunityApi.instance.request(
        '/message-search?$query',
      );
      if (!mounted || data is! Map) return;
      setState(() {
        _media = (data['messages'] as List? ?? [])
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .where(chatMessageIsPhoto)
            .toList();
        _moreMedia = data['hasMore'] == true;
      });
    } catch (_) {
      // The media strip is optional; the rest of the screen still works.
    } finally {
      if (mounted) setState(() => _mediaLoading = false);
    }
  }

  void _chatAction(String action) => Navigator.pop(context, {'action': action});

  Future<void> _addMembers() async {
    await InviteMembersSheet.show(
      context,
      roomId: widget.groupId,
      roomTitle: '${_info?['name'] ?? 'Group'}',
      kind: 'groups',
    );
    if (mounted) await _load();
  }

  Future<void> _settings() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => ChatSettingsScreen(kind: 'groups', room: _info),
      ),
    );
    if (!mounted) return;
    if (result?['deleted'] == true) {
      Navigator.pop(context, result);
      return;
    }
    await _load();
  }

  Future<void> _follow(Map<String, dynamic> person) async {
    final id = '${person['userId']}';
    if (!_busy.add(id)) return;
    setState(() {});
    try {
      final result = await CommunityApi.instance.request(
        '/people/$id/follow',
        method: 'PUT',
        body: {'following': person['isFollowing'] != true},
      ) as Map;
      if (!mounted) return;
      final rows = _info!['members'] as List;
      final row = rows.cast<Map>().firstWhere(
        (row) => '${row['userId']}' == id,
      );
      setState(() {
        row['isFollowing'] = result['following'] == true;
        row['followRequested'] = result['requested'] == true;
      });
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  void _showError(Object error) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppSnackBar(
          tone: AppSnackBarTone.error,
          content: Text(userFacingError(error)),
        ),
      );
    }
  }

  Future<void> _setAdmin(
    Map<String, dynamic> person, {
    bool remove = false,
  }) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(remove ? 'Remove admin role?' : 'Make group admin?'),
        content: Text(
          remove
              ? '${person['name']} will remain a member and lose admin permissions.'
              : '${person['name']} will be able to manage members and group settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(remove ? 'Remove admin' : 'Make admin'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    final id = '${person['userId']}';
    setState(() => _busy.add(id));
    try {
      await CommunityApi.instance.request(
        '$_path/admins',
        method: 'PUT',
        body: {'email': person['email'], 'action': remove ? 'remove' : 'add'},
      );
      await _load();
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _leave() async {
    final admins = (_info?['adminEmails'] as List? ?? []);
    if (_info?['canManage'] == true && admins.length <= 1) {
      final hasMembers = _members.any(
        (row) => '${row['email']}' != Session.email,
      );
      final choose = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Another admin is needed'),
          content: Text(
            hasMembers
                ? 'Make another member an admin before you leave. Tap their name in Members and choose Make group admin.'
                : 'Add a member and make them an admin before leaving. You can also delete this group from group settings.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(hasMembers ? 'Choose member' : 'Add members'),
            ),
          ],
        ),
      );
      if (choose == true && mounted) {
        if (!hasMembers) {
          await _addMembers();
        } else {
          _tabs.animateTo(0);
        }
      }
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Exit group?'),
        content: Text(
          'You will leave ${_info?['name']}. A member with invite permission will need to add you again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Exit group'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _leaving = true);
    try {
      await CommunityApi.instance.request('$_path/leave', method: 'POST');
      if (mounted) Navigator.pop(context, {'left': true});
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _leaving = false);
    }
  }

  // ----------------------------------------------------------- group photo

  String get _iconImage => '${_info?['iconImage'] ?? ''}'.trim();

  String _absolute(String url) => url.startsWith('/')
      ? Uri.parse(OtpApi.apiBase).resolve(url).toString()
      : url;

  void _viewPhoto() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PhotoViewerScreen(images: [_absolute(_iconImage)]),
    ),
  );

  Future<void> _photoOptions() async {
    final manage = _info?['canManage'] == true;
    final hasPhoto = _iconImage.isNotEmpty;
    if (!manage) {
      if (hasPhoto) _viewPhoto();
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Group photo',
                style: TextStyle(
                  color: Color(0xFF1C1B22),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Choose how to update the group picture',
                style: TextStyle(color: Color(0xFF8A8590), fontSize: 13),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _photoSourceCard(
                      icon: Icons.photo_library_rounded,
                      label: 'Gallery',
                      onTap: () => Navigator.pop(sheet, 'gallery'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _photoSourceCard(
                      icon: Icons.photo_camera_rounded,
                      label: 'Camera',
                      onTap: () => Navigator.pop(sheet, 'camera'),
                    ),
                  ),
                ],
              ),
              if (hasPhoto) ...[
                const SizedBox(height: 12),
                _photoSheetRow(
                  icon: Icons.visibility_outlined,
                  label: 'View photo',
                  onTap: () => Navigator.pop(sheet, 'view'),
                ),
                _photoSheetRow(
                  icon: Icons.delete_outline_rounded,
                  label: 'Remove photo',
                  color: _danger,
                  onTap: () => Navigator.pop(sheet, 'remove'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'view':
        _viewPhoto();
      case 'remove':
        await _savePhoto('');
      case 'gallery' || 'camera':
        await _pickPhoto(
          choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        );
    }
  }

  Widget _photoSourceCard({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) => Material(
    color: brandAccentLight,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: brandAccent,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF1C1B22),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _photoSheetRow({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color color = const Color(0xFF1C1B22),
  }) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 14),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (file == null || !mounted) return;
      setState(() => _savingPhoto = true);
      final extension = file.name.split('.').last.toLowerCase();
      final uploaded = await PostsApi.instance.uploadChatAttachment(
        path: file.path,
        name: file.name,
        type: extension == 'png'
            ? 'image/png'
            : extension == 'webp'
            ? 'image/webp'
            : 'image/jpeg',
      );
      await _savePhoto('${uploaded['url']}');
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _savingPhoto = false);
    }
  }

  Future<void> _savePhoto(String url) async {
    setState(() => _savingPhoto = true);
    try {
      await CommunityApi.instance.request(
        '/groups/${widget.groupId}/settings',
        method: 'PUT',
        body: {'iconImage': url},
      );
      if (!mounted) return;
      setState(() => _info?['iconImage'] = url);
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _savingPhoto = false);
    }
  }

  Widget _groupPhoto(String emoji) {
    final manage = _info?['canManage'] == true;
    final photo = _iconImage;
    return GestureDetector(
      key: const ValueKey('group-photo'),
      onTap: _savingPhoto ? null : _photoOptions,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            radius: 46,
            backgroundColor: brandAccentLight,
            foregroundImage: photo.isEmpty
                ? null
                : NetworkImage(_absolute(photo)),
            child: emoji.isEmpty
                ? const Icon(Icons.groups_outlined, size: 46, color: _accent)
                : Text(emoji, style: const TextStyle(fontSize: 44)),
          ),
          if (_savingPhoto)
            const Positioned.fill(
              child: CircleAvatar(
                backgroundColor: Color(0x88000000),
                child: SizedBox.square(
                  dimension: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          if (manage)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: _accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                ),
                child: const Icon(
                  Icons.photo_camera,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- header

  Widget _quickAction(IconData icon, String label, VoidCallback onTap) =>
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Color(0xFFE7E5EC)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: _accent, size: 24),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _header() {
    final info = _info!;
    final description = '${info['description'] ?? ''}'.trim();
    final emoji = '${info['emoji'] ?? ''}'.trim();
    // Add members, media and settings live in their tabs; only chat search
    // has no tab of its own.
    final actions = [
      if (widget.fromChat)
        _quickAction(Icons.search, 'Search', () => _chatAction('search')),
    ];
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
      child: Column(
        children: [
          _groupPhoto(emoji),
          const SizedBox(height: 12),
          Text(
            '${info['name'] ?? 'Group'}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 3),
          Text(
            'Group · ${_members.length} members',
            style: const TextStyle(color: _muted, fontSize: 14),
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              description,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(height: 1.4, fontSize: 14),
            ),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(children: actions),
          ],
        ],
      ),
    );
  }

  // --------------------------------------------------------------- members

  List<Map<String, dynamic>> get _sortedMembers {
    int rank(Map<String, dynamic> person) => person['email'] == Session.email
        ? 0
        : person['isAdmin'] == true
        ? 1
        : 2;
    final rows = _members
      ..sort((a, b) {
        final order = rank(a).compareTo(rank(b));
        return order != 0
            ? order
            : '${a['name'] ?? ''}'.toLowerCase().compareTo(
                '${b['name'] ?? ''}'.toLowerCase(),
              );
      });
    final query = _memberSearch.text.trim().toLowerCase();
    if (query.isEmpty) return rows;
    return rows
        .where((row) => '${row['name'] ?? ''}'.toLowerCase().contains(query))
        .toList();
  }

  Future<void> _memberOptions(Map<String, dynamic> person) async {
    final id = '${person['userId']}';
    final admin = person['isAdmin'] == true;
    final name = '${person['name'] ?? 'Member'}';
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text('View $name'),
              onTap: () => Navigator.pop(sheet, 'profile'),
            ),
            ListTile(
              enabled: person['followRequested'] != true,
              leading: Icon(
                person['isFollowing'] == true
                    ? Icons.person_remove_outlined
                    : Icons.person_add_alt_outlined,
              ),
              title: Text(
                person['isFollowing'] == true
                    ? 'Unfollow $name'
                    : person['followRequested'] == true
                    ? 'Follow requested'
                    : 'Follow $name',
              ),
              onTap: () => Navigator.pop(sheet, 'follow'),
            ),
            if (_info?['canManage'] == true)
              ListTile(
                leading: Icon(
                  admin
                      ? Icons.remove_moderator_outlined
                      : Icons.admin_panel_settings_outlined,
                  color: admin ? _danger : null,
                ),
                title: Text(
                  admin ? 'Dismiss as admin' : 'Make group admin',
                  style: TextStyle(color: admin ? _danger : null),
                ),
                onTap: () => Navigator.pop(sheet, 'admin'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || choice == null || _busy.contains(id)) return;
    switch (choice) {
      case 'profile':
        openUserProfile(context, id);
      case 'follow':
        await _follow(person);
      case 'admin':
        await _setAdmin(person, remove: admin);
    }
  }

  Widget _member(Map<String, dynamic> person) {
    final own = person['email'] == Session.email;
    final id = '${person['userId']}';
    return InkWell(
      key: ValueKey('group-member-$id'),
      onTap: own || _busy.contains(id) ? null : () => _memberOptions(person),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            UserAvatar(
              userId: id,
              email: '${person['email']}',
              name: '${person['name'] ?? 'Member'}',
              image: '${person['image'] ?? ''}',
              radius: 24,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                own ? 'You' : '${person['name'] ?? 'Member'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16),
              ),
            ),
            if (_busy.contains(id))
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (person['isAdmin'] == true)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: brandAccentLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Group admin',
                  style: TextStyle(
                    color: _accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _membersTab() {
    final members = _sortedMembers;
    final searching = _memberSearch.text.trim().isNotEmpty;
    final visible = _showAllMembers || searching
        ? members
        : members.take(_previewCount).toList();
    final hidden = members.length - visible.length;
    return ListView(
      key: const PageStorageKey('group-info-members'),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 4, 4),
          child: _searchingMembers
              ? TextField(
                  key: const ValueKey('group-member-search'),
                  controller: _memberSearch,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search members',
                    border: InputBorder.none,
                    suffixIcon: IconButton(
                      tooltip: 'Close search',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() {
                        _searchingMembers = false;
                        _memberSearch.clear();
                      }),
                    ),
                  ),
                )
              : Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_members.length} members',
                        style: const TextStyle(color: _muted, fontSize: 15),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Search members',
                      icon: const Icon(Icons.search, color: _muted),
                      onPressed: () => setState(() => _searchingMembers = true),
                    ),
                  ],
                ),
        ),
        if (_info!['canInvite'] == true && !searching)
          InkWell(
            onTap: _addMembers,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: _accent,
                    child: Icon(
                      Icons.person_add_alt_1,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  SizedBox(width: 14),
                  Text('Add members', style: TextStyle(fontSize: 16)),
                ],
              ),
            ),
          ),
        for (final member in visible) _member(member),
        if (searching && members.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No members match your search.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted),
            ),
          ),
        if (hidden > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 70, top: 4),
              child: TextButton(
                onPressed: () => setState(() => _showAllMembers = true),
                style: TextButton.styleFrom(foregroundColor: _accent),
                child: Text(
                  'See all ($hidden more)',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
          ),
        if (!searching) ..._createdFooter,
      ],
    );
  }

  // ----------------------------------------------------------- media/settings

  Widget _row({
    required IconData icon,
    required String title,
    String? subtitle,
    VoidCallback? onTap,
    Color? color,
    Widget? trailing,
  }) => ListTile(
    onTap: onTap,
    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
    leading: Icon(icon, color: color ?? const Color(0xFF596275), size: 26),
    title: Text(title, style: TextStyle(fontSize: 16, color: color)),
    subtitle: subtitle == null
        ? null
        : Text(subtitle, style: const TextStyle(color: _muted)),
    trailing: trailing,
  );

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
    child: Text(text, style: const TextStyle(color: _muted, fontSize: 15)),
  );

  Widget _mediaTab() => ListView(
    key: const PageStorageKey('group-info-media'),
    padding: const EdgeInsets.only(bottom: 24),
    children: [
      InkWell(
        onTap: widget.fromChat ? () => _chatAction('media') : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 12, 10),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Media, links and docs',
                  style: TextStyle(color: _muted, fontSize: 15),
                ),
              ),
              if (_media.isNotEmpty)
                Text(
                  _moreMedia ? '${_media.length}+' : '${_media.length}',
                  style: const TextStyle(color: _muted, fontSize: 15),
                ),
              if (widget.fromChat)
                const Icon(Icons.chevron_right, color: _muted),
            ],
          ),
        ),
      ),
      if (_mediaLoading)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_media.isEmpty)
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Text('No photos shared yet.', style: TextStyle(color: _muted)),
        )
      else
        SizedBox(
          height: 104,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _media.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, index) {
              final message = _media[index];
              return ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: ChatMediaImage(
                  key: ValueKey('group-media-${message['_id']}'),
                  url: chatPhotoUrl(message),
                  thumbnail: '${message['attachmentThumbnail'] ?? ''}',
                  preview: '${message['attachmentPreview'] ?? ''}',
                  width: 104,
                  height: 104,
                  openOnTap: true,
                  compact: true,
                ),
              );
            },
          ),
        ),
      if (widget.fromChat) ...[
        const SizedBox(height: 8),
        const Divider(height: 1),
        _row(
          icon: Icons.star_outline_rounded,
          title: 'Starred messages',
          onTap: () => _chatAction('starred'),
        ),
      ],
      ..._createdFooter,
    ],
  );

  String? get _createdLine {
    final created = DateTime.tryParse('${_info?['createdAt'] ?? ''}');
    if (created == null) return null;
    final local = created.toLocal();
    final date = '${local.day}/${local.month}/${local.year % 100}';
    final creatorEmail = '${_info?['creatorEmail'] ?? ''}';
    if (creatorEmail == Session.email) return 'Created by you, $date';
    final creator = _members
        .where((row) => row['email'] == creatorEmail)
        .map((row) => '${row['name'] ?? ''}'.trim())
        .firstOrNull;
    return creator == null || creator.isEmpty
        ? 'Created $date'
        : 'Created by $creator, $date';
  }

  /// "Created by …" closes every tab, so it always sits at the very bottom of
  /// group info, whichever tab is open.
  List<Widget> get _createdFooter {
    final created = _createdLine;
    if (created == null) return const [];
    return [
      const SizedBox(height: 12),
      const Divider(height: 1),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
        child: Text(
          created,
          key: const ValueKey('group-created-by'),
          style: const TextStyle(color: _muted),
        ),
      ),
    ];
  }

  Widget _settingsTab() {
    return ListView(
      key: const PageStorageKey('group-info-settings'),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (widget.fromChat) ...[
          _sectionLabel('Chat'),
          _row(
            icon: Icons.palette_outlined,
            title: 'Chat theme',
            onTap: () => _chatAction('theme'),
          ),
          _row(
            icon: Icons.translate,
            title: 'Translate messages',
            onTap: () => _chatAction('translate'),
          ),
        ],
        if (_info!['canManage'] == true) ...[
          _sectionLabel('Group'),
          _row(
            icon: Icons.settings_outlined,
            title: 'Group settings',
            subtitle: 'Name, description, permissions and join requests',
            onTap: _settings,
          ),
        ],
        const SizedBox(height: 8),
        const Divider(height: 1),
        _row(
          icon: Icons.logout,
          title: _leaving ? 'Exiting…' : 'Exit group',
          color: _danger,
          onTap: _leaving ? null : _leave,
        ),
        ..._createdFooter,
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ClubScaffold(
    backgroundColor: Colors.white,
    scrollBehindHeader: false,
    appBar: const ClubHeader(
      title: 'Group info',
      showBack: true,
      showSearch: false,
      showSupport: false,
      uppercaseTitle: false,
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _info == null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error ?? 'Could not load group.'),
                TextButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          )
        : NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverToBoxAdapter(child: _header()),
              SliverPersistentHeader(
                pinned: true,
                delegate: _TabBarHeader(
                  TabBar(
                    controller: _tabs,
                    labelColor: const Color(0xFF1F1D24),
                    unselectedLabelColor: _muted,
                    indicatorColor: _accent,
                    indicatorWeight: 3,
                    indicatorSize: TabBarIndicatorSize.label,
                    labelStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    tabs: const [
                      Tab(text: 'Members'),
                      Tab(text: 'Media'),
                      Tab(text: 'Settings'),
                    ],
                  ),
                ),
              ),
            ],
            body: TabBarView(
              controller: _tabs,
              children: [_membersTab(), _mediaTab(), _settingsTab()],
            ),
          ),
  );
}

class _TabBarHeader extends SliverPersistentHeaderDelegate {
  _TabBarHeader(this.tabBar);
  final TabBar tabBar;

  @override
  double get minExtent => tabBar.preferredSize.height + 1;
  @override
  double get maxExtent => tabBar.preferredSize.height + 1;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: Color(0xFFEDEBF0))),
        ),
        child: tabBar,
      );

  @override
  bool shouldRebuild(_TabBarHeader oldDelegate) => oldDelegate.tabBar != tabBar;
}
