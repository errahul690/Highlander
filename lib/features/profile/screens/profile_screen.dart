import 'package:Highlanders/core/theme/theme.dart' show clubFontFamily;
import 'package:Highlanders/core/network/session_http_client.dart';
import 'package:Highlanders/shared/widgets/app_popup_menu.dart';
import 'package:Highlanders/core/theme/brand_colors.dart';

import 'dart:async';
import 'dart:convert';

import 'package:image_picker/image_picker.dart';

import 'package:flutter/material.dart';

import 'package:Highlanders/features/profile/widgets/profile_identity_header.dart';
import 'package:Highlanders/core/media/media_cache.dart';
import 'package:Highlanders/shared/widgets/startup_loader.dart';
import 'package:Highlanders/features/posts/data/posts_api.dart';

import 'package:Highlanders/shared/widgets/user_avatar.dart';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'package:Highlanders/core/network/realtime_client.dart';
import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/features/auth/data/otp_api.dart';
import 'package:Highlanders/shared/data/club_repository.dart';
import 'package:Highlanders/features/posts/data/post_pager.dart';
import 'package:Highlanders/features/posts/widgets/post_list_view.dart';
import 'package:Highlanders/features/settings/screens/settings_screen.dart';
import 'package:Highlanders/features/profile/screens/edit_profile_screen.dart';
import 'package:Highlanders/features/profile/screens/user_profile_screen.dart';
import 'package:Highlanders/features/chat/screens/chat_screen.dart';
import 'package:Highlanders/app/shell.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.client,
    this.onBack,
    this.isActive = false,
  });
  final http.Client? client;
  final VoidCallback? onBack;
  final bool isActive;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final http.Client _client;
  late final PostPager _pager;
  final _scroll = ScrollController();
  final _heroKey = GlobalKey();
  StreamSubscription<Map<String, dynamic>>? _postsSubscription;
  int? _postCount, _followersCount, _followingCount;
  String _section = 'posts';
  List<Map<String, dynamic>> _people = [];
  bool _peopleLoading = false;
  String? _peopleError;
  String _peopleQuery = '';
  final Set<String> _relationshipSaving = {};
  int _peopleRequest = 0, _countsRequest = 0;
  bool _uploadingCover = false;
  bool _restoringCover = true;
  int _coverRevision = 0;

  @override
  void initState() {
    super.initState();
    _client = SessionHttpClient(widget.client ?? http.Client());
    _pager = PostPager(
      (cursor) => _get(
        Uri(
          path: '/api/user/posts',
          queryParameters: {
            'mine': 'true',
            'limit': '10',
            if (cursor != null) 'cursor': cursor,
          },
        ).toString(),
      ),
    )..addListener(_pageChanged);
    _loadUserPosts();
    _loadCounts();
    unawaited(_prepareCover());
    _postsSubscription = RealtimeClient.instance.settingsChanges.listen((
      event,
    ) {
      if ((event['resource'] == 'posts' || event['resource'] == 'all') &&
          event['action'] != 'liked') {
        _loadUserPosts();
        _loadCounts();
      }
    });
  }

  @override
  void didUpdateWidget(ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _loadUserPosts();
      _loadCounts();
    }
  }

  @override
  void dispose() {
    _postsSubscription?.cancel();
    _pager.dispose();
    _scroll.dispose();
    if (widget.client == null) _client.close();
    super.dispose();
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final response = await _client
        .get(
          Uri.parse('${OtpApi.apiBase}$path'),
          headers: {'Authorization': 'Bearer ${Session.token}'},
        )
        .timeout(const Duration(seconds: 10));
    final result = jsonDecode(response.body);
    if (response.statusCode != 200 ||
        result is! Map<String, dynamic> ||
        result['success'] != true) {
      throw Exception('Could not load data. Please try again.');
    }
    return result;
  }

  void _pageChanged() {
    if (mounted)
      setState(() {
        _postCount =
            (_pager.response['total'] as num?)?.toInt() ??
            (_pager.response.isEmpty ? _postCount : _pager.posts.length);
      });
  }

  Future<void> _loadUserPosts() => _pager.refresh();

  Future<void> _loadCounts() async {
    final request = ++_countsRequest;
    try {
      final data = (await _get('/api/community/people-counts'))['data'] as Map;
      if (mounted && request == _countsRequest) {
        setState(() {
          _followersCount = data['followers'] as int;
          _followingCount = data['following'] as int;
        });
      }
    } catch (_) {
      /* Keep unavailable counts blank until a successful refresh. */
    }
  }

  Future<void> _selectSection(String section) async {
    final request = ++_peopleRequest;
    setState(() {
      _section = section;
      _people = [];
      _peopleError = null;
      _peopleQuery = '';
    });
    if (section == 'posts') return;
    setState(() => _peopleLoading = true);
    try {
      final data = await _get('/api/community/people?relation=$section');
      if (mounted && request == _peopleRequest) {
        setState(() {
          _people = (data['data'] as List)
              .map((row) => Map<String, dynamic>.from(row as Map))
              .toList();
        });
      }
    } catch (_) {
      if (mounted && request == _peopleRequest) {
        setState(
          () => _peopleError = 'Could not load this list. Pull down to retry.',
        );
      }
    } finally {
      if (mounted && request == _peopleRequest) {
        setState(() => _peopleLoading = false);
      }
    }
  }

  Future<void> _unfollow(Map<String, dynamic> person) async {
    final id = '${person['_id']}';
    if (_relationshipSaving.contains(id)) return;
    setState(() => _relationshipSaving.add(id));
    try {
      final response = await _client
          .put(
            Uri.parse('${OtpApi.apiBase}/api/community/people/$id/follow'),
            headers: {
              'Authorization': 'Bearer ${Session.token}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'following': false}),
          )
          .timeout(const Duration(seconds: 10));
      final result = jsonDecode(response.body);
      if (response.statusCode != 200 || result['success'] != true) {
        throw Exception(
          result['message'] ?? 'Could not unfollow. Please try again.',
        );
      }
      if (!mounted) return;
      setState(() {
        if (_section == 'following')
          _people.removeWhere((row) => '${row['_id']}' == id);
        if (_followingCount != null && _followingCount! > 0)
          _followingCount = _followingCount! - 1;
      });
      await _loadCounts();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not unfollow. Please try again.'),
          ),
        );
    } finally {
      if (mounted) setState(() => _relationshipSaving.remove(id));
    }
  }

  Future<void> _manageFollower(
    Map<String, dynamic> person, {
    required bool block,
  }) async {
    final id = '${person['_id']}';
    final name = person['full_name'] ?? 'this user';
    final action = block ? 'Block' : 'Remove';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          block ? 'Block $name?' : 'Remove $name from your followers?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _relationshipSaving.contains(id)) {
      return;
    }
    setState(() => _relationshipSaving.add(id));
    try {
      final headers = {'Authorization': 'Bearer ${Session.token}'};
      final base = '${OtpApi.apiBase}/api/community';
      final request = block
          ? _client.put(
              Uri.parse('$base/direct/block')
                  .replace(queryParameters: {'email': '${person['email']}'}),
              headers: {...headers, 'Content-Type': 'application/json'},
              body: jsonEncode({'blocked': true}),
            )
          : _client.delete(
              Uri.parse('$base/people/$id/follower'),
              headers: headers,
            );
      final response = await request.timeout(const Duration(seconds: 10));
      if (response.statusCode != 200 ||
          jsonDecode(response.body)['success'] != true) {
        throw Exception('Follower action failed');
      }
      if (!mounted) return;
      if (_section == 'followers' || (block && _section == 'following')) {
        if (_peopleLoading) {
          await _selectSection(_section);
        } else {
          setState(() => _people.removeWhere((row) => '${row['_id']}' == id));
        }
      }
      await _loadCounts();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not ${action.toLowerCase()} this user. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _relationshipSaving.remove(id));
    }
  }

  Future<void> _followBack(Map<String, dynamic> person) async {
    final id = '${person['_id']}';
    if (_relationshipSaving.contains(id)) return;
    setState(() => _relationshipSaving.add(id));
    try {
      final response = await _client
          .put(
            Uri.parse('${OtpApi.apiBase}/api/community/people/$id/follow'),
            headers: {
              'Authorization': 'Bearer ${Session.token}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'following': true}),
          )
          .timeout(const Duration(seconds: 10));
      final result = jsonDecode(response.body);
      if (response.statusCode != 200 || result['success'] != true) {
        throw Exception(
          result['message'] ??
              'Could not follow this person. Please try again.',
        );
      }
      final data = result['data'] is Map ? result['data'] as Map : const {};
      if (!mounted) return;
      setState(() {
        person['isFollowing'] = data['following'] == true;
        person['followRequested'] = data['requested'] == true;
      });
      await _loadCounts();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not follow this person. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _relationshipSaving.remove(id));
    }
  }

  Future<void> _message(Map<String, dynamic> person) async {
    final email = '${person['email'] ?? ''}'.trim();
    if (email.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          title: '${person['full_name'] ?? 'Highlander'}',
          recipientEmail: email,
        ),
      ),
    );
  }

  Future<void> _refresh() async {
    await Future.wait([
      _loadUserPosts(),
      _loadCounts(),
      if (_section != 'posts') _selectSection(_section),
    ]);
  }

  Widget _sectionContent() {
    if (_peopleLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (_peopleError != null) return _empty(_peopleError!);
    if (_people.isEmpty) {
      return _empty(
        _section == 'followers'
            ? 'No followers yet'
            : 'You are not following anyone yet',
      );
    }
    return _connectionsContent();
  }

  Widget _connectionsContent() {
    final query = _peopleQuery.trim().toLowerCase();
    final visiblePeople = query.isEmpty
        ? _people
        : _people
              .where(
                (person) => '${person['full_name'] ?? ''}'
                    .toLowerCase()
                    .contains(query),
              )
              .toList();
    return Column(
      children: [
        TextField(
          key: ValueKey('profile-people-search-$_section'),
          onChanged: (value) => setState(() => _peopleQuery = value),
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: 'Search',
            hintStyle: const TextStyle(
              color: Color(0xFF8B8F97),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            prefixIcon: const Icon(
              Icons.search,
              size: 20,
              color: Color(0xFF8B8F97),
            ),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE7E4DE)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE7E4DE)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: brandAccent),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (visiblePeople.isEmpty) _empty('No matching people found'),
        for (final person in visiblePeople) _connectionRow(person),
      ],
    );
  }

  Widget _connectionRow(Map<String, dynamic> person) {
    final id = '${person['_id']}';
    final name = '${person['full_name'] ?? 'Highlander'}';
    final image = ClubRepository.mediaUrl(
      person['profile_photo']?.toString().isNotEmpty == true
          ? person['profile_photo']
          : person['profileImage'] ?? '',
    );
    final saving = _relationshipSaving.contains(id);
    final following = person['isFollowing'] == true;
    final requested = person['followRequested'] == true;
    final action = _section == 'followers' && !following
        ? _connectionButton(
            key: ValueKey('profile-follow-back-$id'),
            label: saving
                ? 'Saving…'
                : requested
                ? 'Requested'
                : 'Follow back',
            primary: !requested,
            onPressed: saving || requested ? null : () => _followBack(person),
          )
        : _connectionButton(
            key: ValueKey('profile-message-$id'),
            label: 'Message',
            primary: false,
            onPressed: saving ? null : () => _message(person),
          );

    return Container(
      key: ValueKey('profile-person-$id'),
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEAE5E6)),
      ),
      child: Row(
        children: [
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () async {
              await openUserProfile(context, id);
              if (mounted) await _refresh();
            },
            child: UserAvatar(
              userId: id,
              email: '${person['email'] ?? ''}',
              name: name,
              image: image,
              radius: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: () async {
                await openUserProfile(context, id);
                if (mounted) await _refresh();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF202126),
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          action,
          AppPopupMenu<String>(
            key: ValueKey('profile-$_section-menu-$id'),
            tooltip: 'More options for $name',
            enabled: !saving,
            buttonSize: 34,
            icon: Transform.translate(
              offset: const Offset(2, 0),
              child: const Icon(Icons.more_vert, size: 20),
            ),
            onSelected: (value) {
              if (value == 'unfollow') {
                _unfollow(person);
              } else {
                _manageFollower(person, block: value == 'block');
              }
            },
            itemBuilder: (_) => [
              if (_section == 'following')
                AppMenuItem<String>(
                  value: 'unfollow',
                  label: 'Unfollow',
                  icon: Icons.person_remove_outlined,
                  danger: true,
                ),
              if (_section == 'followers')
                AppMenuItem<String>(
                  value: 'remove',
                  label: 'Remove follower',
                  icon: Icons.person_remove_outlined,
                  danger: true,
                ),
              AppMenuItem<String>(
                value: 'block',
                label: 'Block user',
                icon: Icons.block,
                danger: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _connectionButton({
    required Key key,
    required String label,
    required bool primary,
    required VoidCallback? onPressed,
  }) => TextButton(
    key: key,
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: primary ? Colors.white : brandAccent,
      backgroundColor: primary ? brandAccent : const Color(0xFFFAEDF1),
      disabledForegroundColor: const Color(0xFF8B8F97),
      disabledBackgroundColor: const Color(0xFFF0F0F1),
      minimumSize: const Size(76, 32),
      padding: const EdgeInsets.symmetric(horizontal: 11),
      shape: const StadiumBorder(),
      tapTargetSize: MaterialTapTargetSize.padded,
    ),
    child: Text(
      label,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );

  Widget _empty(String message) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36),
    child: Center(
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Color(0xFF656D7B)),
      ),
    ),
  );

  Widget _profileActions() => Wrap(
    alignment: WrapAlignment.end,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 8,
    runSpacing: 4,
    children: [
      FilledButton.icon(
        key: const ValueKey('profile-edit-btn'),
        onPressed: _openEditProfile,
        icon: const Icon(Icons.edit_outlined, size: 15),
        label: const Text('Edit Profile', textAlign: TextAlign.center),
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF780022),
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          visualDensity: VisualDensity.standard,
          tapTargetSize: MaterialTapTargetSize.padded,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
      Tooltip(
        message: 'Settings',
        child: OutlinedButton(
          key: const ValueKey('profile-settings-btn'),
          onPressed: _openSettings,
          style: OutlinedButton.styleFrom(
            fixedSize: const Size(48, 36),
            minimumSize: const Size(48, 36),
            padding: EdgeInsets.zero,
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF780022),
            side: BorderSide.none,
            visualDensity: VisualDensity.standard,
            tapTargetSize: MaterialTapTargetSize.padded,
            shape: const StadiumBorder(),
          ),
          child: const Icon(Icons.settings_outlined, size: 17),
        ),
      ),
    ],
  );

  void _openSettings() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
  }

  Future<void> _openEditProfile({bool focusCity = false}) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditProfileScreen(focusCity: focusCity),
      ),
    );
    if (updated == true && mounted) {
      setState(() {});
    }
  }

  String _getDisplayName() {
    if (Session.name.isNotEmpty && Session.name != 'Highlander') {
      return Session.name;
    }
    return 'Highlander';
  }

  void _handleBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    if (widget.onBack != null) {
      widget.onBack!();
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AppShell(initialIndex: 2)),
      (_) => false,
    );
  }

  Future<void> _prepareCover() async {
    final cache = MediaCache.instance;
    var cover = Session.coverPhoto.trim();
    if (cover.isEmpty) {
      await _restoreCover(prefetch: false);
      cover = Session.coverPhoto.trim();
    } else {
      unawaited(_restoreCover());
    }
    if (cover.isNotEmpty && cache.bytesFor(cover) == null) {
      await cache.ensure(cover);
    }
    if (mounted) setState(() => _restoringCover = false);
  }

  Future<void> _restoreCover({bool prefetch = true}) async {
    final revision = _coverRevision;
    final userId = Session.userId;
    try {
      final data = (await _get('/api/auth/me'))['data'];
      if (!mounted ||
          revision != _coverRevision ||
          userId != Session.userId ||
          data is! Map) {
        return;
      }
      final cover =
          '${data['cover_photo']?.toString().isNotEmpty == true ? data['cover_photo'] : data['coverImage'] ?? ''}';
      if (cover != Session.coverPhoto) {
        if (prefetch && cover.trim().isNotEmpty) {
          await MediaCache.instance.ensure(cover.trim());
          if (!mounted ||
              revision != _coverRevision ||
              userId != Session.userId) {
            return;
          }
        }
        await Session.updateDetails(coverPhoto: cover);
        if (mounted) setState(() {});
      }
    } catch (_) {
      /* Keep the saved cover while offline. */
    }
  }

  Future<void> _changeCover() async {
    if (_uploadingCover) return;
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        maxHeight: 1000,
        imageQuality: 85,
      );
      if (photo == null || !mounted) return;
      setState(() => _uploadingCover = true);
      _coverRevision++;
      final userId = Session.userId;
      final url = await PostsApi.instance.upload(photo);
      if (userId != Session.userId) return;
      await PostsApi.instance.request(
        '/api/auth/me',
        method: 'PUT',
        body: {'cover_photo': url, 'coverImage': url},
      );
      if (userId != Session.userId) return;
      await Session.updateDetails(coverPhoto: url);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not upload cover photo. Please try again.'),
          ),
        );
    } finally {
      if (mounted) setState(() => _uploadingCover = false);
    }
  }

  Widget _profileHero(double inset) {
    final location = Session.city.trim();
    return ProfileIdentityHeader(
      key: _heroKey,
      name: _getDisplayName(),
      subtitle: location.isNotEmpty ? location : 'Add location',
      subtitleIcon: location.isNotEmpty
          ? Icons.location_on_outlined
          : Icons.add_location_alt_outlined,
      hasLocation: location.isNotEmpty,
      onSubtitleTap: location.isEmpty
          ? () => _openEditProfile(focusCity: true)
          : null,
      cover: Session.coverPhoto,
      coverKey: const ValueKey('profile-cover'),
      scroll: _scroll,
      inset: inset,
      avatarBuilder: (radius) => UserAvatar(
        currentUser: true,
        radius: radius,
        backgroundColor: const Color(0xFFF8EAF0),
        foregroundColor: const Color(0xFF780022),
      ),
      actions: _profileActions(),
      coverAction: IconButton(
        key: const ValueKey('edit-profile-cover'),
        tooltip: 'Change cover photo',
        onPressed: _uploadingCover ? null : _changeCover,
        style: IconButton.styleFrom(
          backgroundColor: const Color(0x650F0A0D),
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0x650F0A0D),
          minimumSize: const Size.square(34),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
        icon: _uploadingCover
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.add_a_photo_outlined, size: 16),
      ),
    );
  }

  Widget _profileStats(double inset) => ProfileStatsBar(
    inset: inset,
    counts: {
      'posts': _postCount?.toString() ?? '?',
      'followers': _followersCount?.toString() ?? '?',
      'following': _followingCount?.toString() ?? '?',
    },
    selected: _section,
    onSelect: _selectSection,
  );

  @override
  Widget build(BuildContext context) {
    final inset = ((MediaQuery.sizeOf(context).width - 720) / 2)
        .clamp(20.0, double.infinity)
        .toDouble();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: ListenableBuilder(
        listenable: _scroll,
        builder: (context, child) {
          final offset = _scroll.hasClients ? _scroll.offset : 0.0;
          final coverHeight = ProfileIdentityHeader.coverHeight(
            MediaQuery.sizeOf(context).width,
          );
          final style = !_restoringCover && offset < coverHeight - 12
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: style.copyWith(statusBarColor: Colors.transparent),
            child: child!,
          );
        },
        child: Scaffold(
          backgroundColor: ProfileIdentityHeader.surface(context),
          body: Stack(
            children: [
              if (_restoringCover)
                const Positioned.fill(child: StartupLoader())
              else
                RefreshIndicator(
                  onRefresh: _refresh,
                  color: brandAccent,
                  backgroundColor: ProfileIdentityHeader.surface(context),
                  edgeOffset: MediaQuery.paddingOf(context).top + 48,
                  child: PrimaryScrollController(
                    controller: _scroll,
                    child: PostListView(
                      pager: _pager,
                      onChanged: _loadUserPosts,
                      showPosts: _section == 'posts',
                      viewedProfileId: Session.userId,
                      subtleCards: true,
                      alternative: _section == 'posts'
                          ? null
                          : _sectionContent(),
                      beforeHeader: _profileHero(inset),
                      pinnedHeader: ListenableBuilder(
                        listenable: _scroll,
                        child: _profileStats(inset),
                        builder: (context, child) {
                          final hero = _heroKey.currentContext
                              ?.findRenderObject();
                          final topInset =
                              MediaQuery.paddingOf(context).top + 48;
                          final pinned =
                              hero is RenderBox &&
                              hero.hasSize &&
                              _scroll.hasClients &&
                              _scroll.offset >= hero.size.height - topInset;
                          return ColoredBox(
                            color: ProfileIdentityHeader.surface(context),
                            child: Padding(
                              padding: EdgeInsets.only(
                                top: pinned ? topInset : 0,
                              ),
                              child: child,
                            ),
                          );
                        },
                      ),
                      padding: EdgeInsets.fromLTRB(
                        inset,
                        16,
                        inset,
                        MediaQuery.paddingOf(context).bottom + 18,
                      ),
                      spacing: 10,
                      header: [
                        if (_section != 'posts' || _pager.posts.isNotEmpty) ...[
                          Semantics(
                            header: true,
                            child: Text(
                              _section == 'posts'
                                  ? 'Recent posts'
                                  : _section == 'followers'
                                  ? 'Followers'
                                  : 'Following',
                              style: TextStyle(
                                color: ProfileIdentityHeader.ink(context),
                                fontFamily: clubFontFamily,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  ),
                ),
              PositionedDirectional(
                start: 8,
                top: MediaQuery.paddingOf(context).top + 2,
                child: IconButton(
                  tooltip: 'Back',
                  onPressed: _handleBack,
                  style: IconButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: const Color(0x780F0A0D),
                  ),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
