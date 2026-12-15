import 'dart:async';

import 'package:flutter/material.dart';

import 'package:Highlanders/core/network/network_read.dart';
import 'package:Highlanders/core/theme/brand_colors.dart';
import 'package:Highlanders/features/auth/data/otp_api.dart';
import 'package:Highlanders/features/chat/screens/chat_screen.dart';
import 'package:Highlanders/features/chat/widgets/chat_media_grid.dart';
import 'package:Highlanders/features/chat/widgets/chat_media_image.dart';
import 'package:Highlanders/features/chat/widgets/disappearing_avatar_badge.dart';
import 'package:Highlanders/features/community/data/community_api.dart';
import 'package:Highlanders/features/community/screens/community_screen.dart';
import 'package:Highlanders/features/gallery/screens/photo_viewer_screen.dart';
import 'package:Highlanders/features/profile/screens/user_profile_screen.dart';
import 'package:Highlanders/shared/widgets/app_snack_bar.dart';
import 'package:Highlanders/shared/widgets/club_page_body.dart';
import 'package:Highlanders/shared/widgets/user_avatar.dart';

/// Contact info for a direct chat, opened by tapping the person's name.
///
/// Chat features (search, media, starred, disappearing, theme, translate,
/// block, clear) close this screen and return `{'action': <name>}` so the
/// chat runs them.
class ContactInfoScreen extends StatefulWidget {
  const ContactInfoScreen({
    super.key,
    required this.email,
    required this.name,
    this.image = '',
    this.disappearSeconds = 0,
    this.blocked = false,
  });

  final String email, name, image;
  final int disappearSeconds;
  final bool blocked;

  @override
  State<ContactInfoScreen> createState() => _ContactInfoScreenState();
}

class _ContactInfoScreenState extends State<ContactInfoScreen> {
  static const _accent = brandAccent;
  static const _muted = Color(0xFF737584);
  static const _danger = Color(0xFFD0283A);

  Map<String, dynamic>? _contact;
  String? _error;
  bool _loading = true;
  bool _openingSupport = false;
  List<Map<String, dynamic>> _media = [];
  bool _moreMedia = false;

  Map<String, dynamic> get _person =>
      Map<String, dynamic>.from(_contact?['person'] as Map? ?? {});
  String get _name {
    final name = '${_person['full_name'] ?? ''}'.trim();
    return name.isNotEmpty ? name : widget.name;
  }

  String get _image {
    final image = '${_person['image'] ?? ''}'.trim();
    return image.isNotEmpty ? image : widget.image;
  }

  bool get _blocked => _contact?['blocked'] as bool? ?? widget.blocked;

  @override
  void initState() {
    super.initState();
    _load();
    _loadMedia();
  }

  Future<void> _load() async {
    if (mounted)
      setState(() {
        _loading = true;
        _error = null;
      });
    try {
      final data = await CommunityApi.instance.request(
        '/direct/contact?${Uri(queryParameters: {'email': widget.email}).query}',
      );
      if (mounted && data is Map) {
        setState(() {
          _contact = Map<String, dynamic>.from(data);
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
        'email': widget.email,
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
      // The media strip is optional.
    }
  }

  void _chatAction(String action) => Navigator.pop(context, {'action': action});

  String _absolute(String url) => url.startsWith('/')
      ? Uri.parse(OtpApi.apiBase).resolve(url).toString()
      : url;

  Widget _unavailable() => SafeArea(
    child: Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.maybePop(context),
            color: _accent,
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.person_off_outlined, size: 52, color: _muted),
              const SizedBox(height: 12),
              const Text(
                'Contact unavailable',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                _error ?? 'This account could not be found.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: _openingSupport ? null : _openSupport,
                child: const Text('Connect with Admin'),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Future<void> _openSupport() async {
    setState(() => _openingSupport = true);
    try {
      final contact = await CommunityApi.instance.request('/support-contact');
      if (!mounted || contact is! Map) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatScreen(
            title: '${contact['name'] ?? 'Support Hub'}',
            recipientEmail: '${contact['email']}',
            isCare: false,
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(userFacingError(error))));
      }
    } finally {
      if (mounted) setState(() => _openingSupport = false);
    }
  }

  void _viewPhoto() {
    if (_image.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoViewerScreen(images: [_absolute(_image)]),
      ),
    );
  }

  void _openProfile() {
    final id = '${_person['_id'] ?? ''}';
    if (id.isNotEmpty) openUserProfile(context, id);
  }

  void _openGroup(Map<String, dynamic> group) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ChatScreen(
        title: '${group['name'] ?? 'Group'}',
        kind: 'groups',
        room: group,
        image: '${group['iconImage'] ?? ''}',
      ),
    ),
  );

  List<Map<String, dynamic>> get _groups =>
      (_contact?['commonGroups'] as List? ?? [])
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();

  void _snack(String text, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        AppSnackBar(
          tone: error ? AppSnackBarTone.error : AppSnackBarTone.success,
          content: Text(text),
        ),
      );

  /// Adds this person to [group]; people who don't allow direct adds get an
  /// invitation instead. Returns whether the request went through.
  Future<bool> _addTo(Map<String, dynamic> group) async {
    try {
      final result = await CommunityApi.instance.request(
        '/groups/${group['_id']}/invite',
        method: 'POST',
        body: {
          'emails': [widget.email],
        },
      );
      final added = result is Map && (result['addedCount'] as num? ?? 0) > 0;
      if (mounted) {
        _snack(
          added
              ? '$_name added to ${group['name'] ?? 'the group'}'
              : 'Invitation sent to $_name',
        );
      }
      return true;
    } catch (error) {
      if (mounted) _snack(userFacingError(error), error: true);
      return false;
    }
  }

  Future<void> _createGroupWith() async {
    final created = await showCreateGroupSheet(context);
    if (created == null || !mounted) return;
    await _addTo(created);
    if (!mounted) return;
    unawaited(_load());
    _openGroup(created);
  }

  Future<void> _addToGroup() async {
    final group = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddToGroupSheet(
        name: _name,
        exclude: {for (final group in _groups) '${group['_id']}'},
      ),
    );
    if (group == null || !mounted) return;
    if (await _addTo(group)) unawaited(_load());
  }

  String get _timerLabel => switch (widget.disappearSeconds) {
    86400 => '24 hours',
    604800 => '7 days',
    7776000 => '90 days',
    _ => 'Off',
  };

  // ---------------------------------------------------------------- pieces

  // A Material (not a coloured box) so list rows show their tap ripple.
  Widget _card(List<Widget> children) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    ),
  );

  Widget _actionCircle(IconData icon) => CircleAvatar(
    radius: 22,
    backgroundColor: _accent,
    child: Icon(icon, color: Colors.white, size: 22),
  );

  Widget _row({
    required IconData icon,
    required String title,
    String? subtitle,
    VoidCallback? onTap,
    Color? color,
    Widget? trailing,
    Key? key,
    bool compact = false,
  }) => ListTile(
    key: key,
    onTap: onTap,
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
    dense: compact,
    visualDensity: compact ? const VisualDensity(vertical: -2) : null,
    minVerticalPadding: compact ? 0 : null,
    leading: Icon(icon, color: color ?? const Color(0xFF596275), size: 24),
    title: Text(title, style: TextStyle(fontSize: 16, color: color)),
    subtitle: subtitle == null
        ? null
        : Text(subtitle, style: const TextStyle(color: _muted)),
    trailing: trailing,
  );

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
    final location = '${_person['location'] ?? ''}'.trim();
    final phone = '${_person['maskedPhone'] ?? ''}'.trim();
    return Container(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      color: Colors.white,
      child: Column(
        children: [
          GestureDetector(
            key: const ValueKey('contact-photo'),
            onTap: _viewPhoto,
            child: DisappearingAvatarBadge(
              seconds: widget.disappearSeconds,
              size: 28,
              child: UserAvatar(
                email: widget.email,
                name: _name,
                image: _image,
                radius: 82,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w500),
          ),
          if (phone.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(phone, style: const TextStyle(color: _muted, fontSize: 15)),
          ],
          if (location.isNotEmpty) ...[
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.place_outlined, size: 15, color: _muted),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    location,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _muted, fontSize: 14),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _about() {
    final bio = '${_person['bio'] ?? ''}'.trim();
    if (bio.isEmpty) return const SizedBox.shrink();
    return _card([
      const Padding(
        padding: EdgeInsets.fromLTRB(18, 14, 18, 4),
        child: Text('About', style: TextStyle(color: _muted, fontSize: 14)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
        child: Text(bio, style: const TextStyle(fontSize: 16, height: 1.4)),
      ),
    ]);
  }

  Widget _mediaCard() => _media.isEmpty
      ? const SizedBox.shrink()
      : _card([
          InkWell(
            onTap: () => _chatAction('media'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Media, links and docs',
                      style: TextStyle(color: _muted, fontSize: 14),
                    ),
                  ),
                  if (_media.isNotEmpty)
                    Text(
                      _moreMedia ? '${_media.length}+' : '${_media.length}',
                      style: const TextStyle(color: _muted, fontSize: 14),
                    ),
                  const Icon(Icons.chevron_right, color: _muted),
                ],
              ),
            ),
          ),
          if (_media.isNotEmpty)
            SizedBox(
              height: 132,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                itemCount: _media.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final message = _media[index];
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: ChatMediaImage(
                      key: ValueKey('contact-media-${message['_id']}'),
                      url: chatPhotoUrl(message),
                      thumbnail: '${message['attachmentThumbnail'] ?? ''}',
                      preview: '${message['attachmentPreview'] ?? ''}',
                      width: 112,
                      height: 112,
                      openOnTap: true,
                      compact: true,
                    ),
                  );
                },
              ),
            ),
        ]);

  Widget _commonGroups() {
    final groups = _groups;
    // Group actions need a loaded, unblocked contact on both sides.
    final canGroup =
        _contact != null &&
        !_blocked &&
        _contact?['blockedMe'] != true &&
        '${_person['_id'] ?? ''}'.isNotEmpty;
    if (groups.isEmpty && !canGroup) return const SizedBox.shrink();
    return _card([
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
        child: Text(
          groups.isEmpty
              ? 'No groups in common'
              : '${groups.length} ${groups.length == 1 ? 'group' : 'groups'} in common',
          style: const TextStyle(color: _muted, fontSize: 14),
        ),
      ),
      if (canGroup) ...[
        ListTile(
          key: const ValueKey('contact-create-group'),
          onTap: _createGroupWith,
          contentPadding: const EdgeInsets.symmetric(horizontal: 18),
          leading: _actionCircle(Icons.group_add_rounded),
          title: Text(
            'Create group with $_name',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16),
          ),
        ),
        ListTile(
          key: const ValueKey('contact-add-to-group'),
          onTap: _addToGroup,
          contentPadding: const EdgeInsets.symmetric(horizontal: 18),
          leading: _actionCircle(Icons.person_add_alt_1_rounded),
          title: Text(
            'Add $_name to a group',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16),
          ),
        ),
      ],
      for (final group in groups)
        ListTile(
          key: ValueKey('common-group-${group['_id']}'),
          onTap: () => _openGroup(group),
          contentPadding: const EdgeInsets.symmetric(horizontal: 18),
          leading: '${group['iconImage'] ?? ''}'.isNotEmpty
              ? UserAvatar(
                  name: '${group['name'] ?? 'Group'}',
                  image: '${group['iconImage']}',
                  radius: 22,
                )
              : CircleAvatar(
                  radius: 22,
                  backgroundColor: brandAccentLight,
                  child: '${group['emoji'] ?? ''}'.isEmpty
                      ? const Icon(Icons.groups_outlined, color: _accent)
                      : Text(
                          '${group['emoji']}',
                          style: const TextStyle(fontSize: 20),
                        ),
                ),
          title: Text(
            '${group['name'] ?? 'Group'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16),
          ),
          subtitle: Text(
            '${group['memberCount'] ?? 0} members',
            style: const TextStyle(color: _muted),
          ),
        ),
      const SizedBox(height: 6),
    ]);
  }

  @override
  Widget build(BuildContext context) => ClubScaffold(
    backgroundColor: Colors.white,
    scrollBehindHeader: false,
    appBar: null,
    body: _loading && _contact == null
        ? const Center(child: CircularProgressIndicator())
        : _contact == null
        ? _unavailable()
        : ListView(
            key: const ValueKey('contact-info'),
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              SizedBox(
                height: 36 + MediaQuery.paddingOf(context).top,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Transform.translate(
                      offset: const Offset(0, 8),
                      child: IconButton(
                        tooltip: 'Back',
                        onPressed: () => Navigator.maybePop(context),
                        color: _accent,
                        icon: const Icon(Icons.arrow_back),
                      ),
                    ),
                    const Spacer(),
                    Transform.translate(
                      offset: const Offset(0, 8),
                      child: PopupMenuButton<String>(
                        tooltip: 'More options',
                        color: Colors.white,
                        icon: const Icon(Icons.more_vert, color: _accent),
                        onSelected: (value) {
                          if (value == 'block') _chatAction('block');
                          if (value == 'report') _chatAction('report');
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'block', child: Text('Block')),
                          PopupMenuItem(value: 'report', child: Text('Report')),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              _header(),
              const ColoredBox(
                color: Color(0xFFF3F2F5),
                child: SizedBox(height: 8),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(color: _danger),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => _loading = true);
                          _load();
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              _about(),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _mediaCard(),
              ),
              _card([
                _row(
                  icon: Icons.star_outline_rounded,
                  title: 'Starred messages',
                  onTap: () => _chatAction('starred'),
                  trailing: const Icon(Icons.chevron_right, color: _muted),
                ),
              ]),
              _card([
                _row(
                  key: const ValueKey('contact-disappearing'),
                  icon: Icons.timelapse_rounded,
                  title: 'Disappearing messages',
                  subtitle: _timerLabel,
                  onTap: () => _chatAction('disappear'),
                ),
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
              ]),
              _commonGroups(),
              _card([
                _row(
                  key: const ValueKey('contact-block'),
                  compact: true,
                  icon: _blocked ? Icons.lock_open_rounded : Icons.block,
                  title: _blocked ? 'Unblock $_name' : 'Block $_name',
                  color: _danger,
                  onTap: () => _chatAction('block'),
                ),
                _row(
                  compact: true,
                  icon: Icons.delete_sweep_outlined,
                  title: 'Clear chat',
                  color: _danger,
                  onTap: () => _chatAction('clear'),
                ),
              ]),
            ],
          ),
  );
}

/// Picks one of my groups, where I may add people, to add [name] to.
class _AddToGroupSheet extends StatefulWidget {
  const _AddToGroupSheet({required this.name, required this.exclude});

  final String name;
  final Set<String> exclude;

  @override
  State<_AddToGroupSheet> createState() => _AddToGroupSheetState();
}

class _AddToGroupSheetState extends State<_AddToGroupSheet> {
  final _search = TextEditingController();
  List<Map<String, dynamic>> _groups = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await CommunityApi.instance.list('/groups');
      if (!mounted) return;
      setState(() {
        _groups = rows
            .where(
              (row) =>
                  row['canInvite'] == true &&
                  !widget.exclude.contains('${row['_id']}'),
            )
            .toList();
      });
    } catch (error) {
      if (mounted) setState(() => _error = userFacingError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final groups = _groups
        .where((row) => '${row['name'] ?? ''}'.toLowerCase().contains(query))
        .toList();
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .8,
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Add ${widget.name} to a group',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search groups',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    filled: true,
                    fillColor: const Color(0xFFF3F4F6),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Flexible(
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : _error != null
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(0xFFD0283A)),
                            ),
                            TextButton(
                              onPressed: _load,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : groups.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(28),
                        child: Text(
                          _groups.isEmpty
                              ? 'No groups to add ${widget.name} to. Only groups where you can add members are shown.'
                              : 'No groups match "${_search.text.trim()}".',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFF737584)),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        padding: const EdgeInsets.only(bottom: 12),
                        itemCount: groups.length,
                        itemBuilder: (context, index) {
                          final group = groups[index];
                          final icon = '${group['iconImage'] ?? ''}';
                          final emoji = '${group['emoji'] ?? ''}';
                          return ListTile(
                            key: ValueKey('add-to-group-${group['_id']}'),
                            onTap: () => Navigator.pop(context, group),
                            leading: icon.isNotEmpty
                                ? UserAvatar(
                                    name: '${group['name'] ?? 'Group'}',
                                    image: icon,
                                    radius: 22,
                                  )
                                : CircleAvatar(
                                    radius: 22,
                                    backgroundColor: brandAccentLight,
                                    child: emoji.isEmpty
                                        ? const Icon(
                                            Icons.groups_outlined,
                                            color: brandAccent,
                                          )
                                        : Text(
                                            emoji,
                                            style: const TextStyle(
                                              fontSize: 20,
                                            ),
                                          ),
                                  ),
                            title: Text(
                              '${group['name'] ?? 'Group'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${group['memberCount'] ?? 0} members',
                              style: const TextStyle(color: Color(0xFF737584)),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
