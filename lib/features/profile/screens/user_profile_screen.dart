import 'package:Highlanders/core/theme/brand_colors.dart';
import 'package:Highlanders/core/theme/app_motion.dart';
import 'package:Highlanders/core/media/media_cache.dart';
import 'package:Highlanders/shared/widgets/startup_loader.dart';
import 'package:Highlanders/features/profile/widgets/profile_identity_header.dart';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport, RenderBox;

import 'package:Highlanders/shared/widgets/user_avatar.dart';

import 'package:flutter/services.dart';

import 'package:Highlanders/shared/data/club_repository.dart';
import 'package:Highlanders/features/community/data/community_api.dart';
import 'package:Highlanders/core/network/network_read.dart';
import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/features/posts/data/post_pager.dart';
import 'package:Highlanders/features/posts/widgets/post_list_view.dart';
import 'package:Highlanders/features/chat/screens/chat_screen.dart';
import 'package:Highlanders/features/profile/screens/profile_screen.dart';

/// Opens the signed-in user's own profile when a list includes their account.
Future<void> openUserProfile(BuildContext context, String id) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => id == Session.userId
            ? const ProfileScreen()
            : UserProfileScreen(userId: id),
      ),
    );

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key, required this.userId});
  final String userId;
  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen>
    with WidgetsBindingObserver {
  static const _red = Color(0xFFA50034);
  static const _deepMaroon = Color(0xFF780022);
  static const _softAccent = Color(0xFFF8EAF0);
  static const _surface = Color(0xFFFAF9F8);
  static const _ink = Color(0xFF201D22);
  static const _muted = Color(0xFF757078);
  static const _line = Color(0xFFEAE5E7);
  static const _gutter = 20.0;
  Color _pageSurface(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF111115)
      : _surface;
  Color _pageInk(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFF5F2F4)
      : _ink;
  Color _pageMuted(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFB6ADB4)
      : _muted;
  Color _pageLine(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF373239)
      : _line;
  final _scroll = ScrollController();
  final _activityStart = GlobalKey();
  final _heroKey = GlobalKey();
  Map<String, dynamic>? _profile;
  late final PostPager _pager;
  String? _error;
  String _section = 'posts';
  List<Map<String, dynamic>> _people = [];
  String? _peopleError;
  bool _peopleLoading = false, _saving = false;
  int _listRequest = 0;
  Map get _person => _profile?['person'] as Map? ?? {};
  String get _name => (_person['full_name'] ?? 'Highlander').toString();
  String get _cover =>
      (_person['cover_photo'] ?? _person['coverImage'] ?? '').toString();

  String _profileLocation(Map person) {
    final city = '${person['city'] ?? ''}'.trim();
    final state = '${person['state'] ?? ''}'.trim();
    final savedLocation = '${person['location'] ?? ''}'.trim();
    final locality = city.isEmpty ? savedLocation : city;
    if (locality.isEmpty) return state;
    if (state.isEmpty) return savedLocation.isEmpty ? locality : savedLocation;
    final includesState = locality
        .split(',')
        .any((part) => part.trim().toLowerCase() == state.toLowerCase());
    return includesState ? locality : '$locality, $state';
  }

  String? _lastActiveLabel() {
    final recorded = DateTime.tryParse('${_person['lastActiveAt'] ?? ''}');
    if (recorded == null) return null;
    final elapsed = DateTime.now().difference(recorded);
    if (elapsed.isNegative) return null;
    if (elapsed.inHours < 1) return 'Last active recently';
    if (elapsed.inDays == 0) return 'Last active ${elapsed.inHours}h ago';
    return 'Last active ${elapsed.inDays}d ago';
  }

  String? _joinedLabel(BuildContext context) {
    final month = _person['joinedMonth'];
    if (month is! String) return null;
    final date = DateTime.tryParse('$month-01');
    if (date == null) return null;
    return 'Joined ${MaterialLocalizations.of(context).formatMonthYear(date)}';
  }

  Duration _motion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : appMotionDuration;

  double get _scrollOffset => _scroll.hasClients ? _scroll.offset : 0;

  double _pageInset(BuildContext context) =>
      ((MediaQuery.sizeOf(context).width - 720) / 2)
          .clamp(_gutter, double.infinity)
          .toDouble();

  void _selectActivity(String section) {
    if (section == _section) return;

    final anchor = _activityStart.currentContext?.findRenderObject();
    if (anchor != null && anchor.attached && _scroll.hasClients) {
      final viewport = RenderAbstractViewport.maybeOf(anchor);
      if (viewport != null) {
        final position = _scroll.position;
        final offset = viewport
            .getOffsetToReveal(anchor, 0)
            .offset
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble();
        if (position.pixels > offset + 1) _scroll.jumpTo(offset);
      }
    }

    HapticFeedback.selectionClick();
    _select(section);
  }

  @override
  void initState() {
    super.initState();
    _pager = PostPager((cursor) async {
      final data = Map<String, dynamic>.from(
        await CommunityApi.instance.request(
          Uri(
            path: '/people/${widget.userId}/profile',
            queryParameters: {'limit': '10', 'cursor': ?cursor},
          ).toString(),
        ) as Map,
      );
      final person = data['person'];
      if (_profile == null && person is Map) {
        final cover = (person['cover_photo'] ?? person['coverImage'] ?? '')
            .toString()
            .trim();
        if (cover.isNotEmpty) await MediaCache.instance.ensure(cover);
      }
      return data;
    })..addListener(_pageChanged);
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _pager.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  void _pageChanged() {
    if (mounted) {
      setState(() {
        if (_pager.response.isNotEmpty) _profile = _pager.response;
        final failure = _pager.failure;
        _error = _profile != null
            ? null
            : switch (failure) {
                ApiRequestException(statusCode: 403) =>
                  'This profile is unavailable.',
                ApiRequestException(statusCode: 404) =>
                  'This profile could not be found.',
                ApiRequestException(statusCode: 401) =>
                  'Please sign in to view this profile.',
                _ =>
                  _pager.error == null
                      ? null
                      : 'Could not load this profile. Try again.',
              };
      });
    }
  }

  Future<void> _load() => _pager.refresh();

  Future<void> _select(String section) async {
    final request = ++_listRequest;
    setState(() {
      _section = section;
      _peopleLoading = section != 'posts';
      _peopleError = null;
      _people = [];
    });
    if (section == 'posts') return;
    try {
      final rows = await CommunityApi.instance.list(
        '/people/${widget.userId}/connections?relation=$section',
      );
      if (mounted && request == _listRequest) setState(() => _people = rows);
    } catch (_) {
      if (mounted && request == _listRequest) {
        setState(
          () => _peopleError = 'Could not load this list. Pull down to retry.',
        );
      }
    } finally {
      if (mounted && request == _listRequest) {
        setState(() => _peopleLoading = false);
      }
    }
  }

  Future<void> _refresh() async {
    await Future.wait([_load(), if (_section != 'posts') _select(_section)]);
  }

  Future<void> _follow() async {
    await HapticFeedback.selectionClick();
    setState(() => _saving = true);
    try {
      final result = await CommunityApi.instance.request(
        '/people/${widget.userId}/follow',
        method: 'PUT',
        body: {
          'following':
              _profile?['isFollowing'] != true &&
              _profile?['followRequested'] != true,
        },
      );
      if (!mounted) return;
      setState(() {
        _profile!['isFollowing'] = result['following'] == true;
        _profile!['followRequested'] = result['requested'] == true;
      });
      await _load();
      if (mounted && _section == 'followers') await _select(_section);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(userFacingError(error))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _chat() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          title: '${_person['full_name'] ?? 'Highlander'}',
          image: '${_person['profile_photo'] ?? _person['profileImage'] ?? ''}',
          recipientEmail: '${_person['email']}',
        ),
      ),
    );
    if (mounted) await _load();
  }

  Widget _avatar(Map person, double radius) {
    final url = ClubRepository.mediaUrl(
      person['profile_photo']?.toString().isNotEmpty == true
          ? person['profile_photo']
          : person['profileImage'] ?? '',
    );
    final name = '${person['full_name'] ?? 'Highlander'}';
    return UserAvatar(
      userId: '${person['_id'] ?? ''}',
      email: '${person['email'] ?? ''}',
      name: name,
      image: url,
      radius: radius,
      backgroundColor: _softAccent,
      foregroundColor: _deepMaroon,
    );
  }

  Widget _hero(BuildContext context) {
    final location = _profileLocation(_person);
    final joined = location.isEmpty ? _joinedLabel(context) : null;
    final lastActive = location.isEmpty && joined == null
        ? _lastActiveLabel()
        : null;
    return ProfileIdentityHeader(
      key: const ValueKey('user-profile-hero'),
      name: _name,
      subtitle: joined ?? lastActive ?? location,
      subtitleIcon: joined != null
          ? Icons.calendar_today_outlined
          : lastActive != null
          ? Icons.access_time_rounded
          : Icons.location_on_outlined,
      hasLocation: location.isNotEmpty,
      cover: _cover,
      coverKey: const ValueKey('user-profile-cover'),
      scroll: _scroll,
      inset: _pageInset(context),
      avatarBuilder: (radius) => _avatar(_person, radius),
      actions: _profileActions(context),
    );
  }

  Widget _profileActions(BuildContext context) {
    final requested = _profile?['followRequested'] == true;
    final following = _profile?['isFollowing'] == true;
    final selected = requested || following;
    const actionInk = _deepMaroon;
    final followHint = requested
        ? 'Follow requested. Cancel request'
        : following
        ? 'Following. Unfollow'
        : 'Follow';
    final followIcon = requested
        ? Icons.schedule_rounded
        : following
        ? Icons.check_rounded
        : Icons.person_add_alt_1_rounded;

    final label = requested
        ? 'Requested'
        : following
        ? 'Following'
        : 'Follow';
    const actionText = TextStyle(fontSize: 13, fontWeight: FontWeight.w500);

    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          toggled: selected,
          child: Tooltip(
            message: _saving ? 'Updating follow status' : followHint,
            child: _ProfilePressScale(
              child: FilledButton.icon(
                key: const ValueKey('user-profile-follow'),
                onPressed: _saving ? null : _follow,
                icon: AnimatedSwitcher(
                  duration: _motion(context),
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: _saving
                      ? SizedBox.square(
                          key: const ValueKey('follow-progress'),
                          dimension: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: actionInk,
                          ),
                        )
                      : Icon(followIcon, key: ValueKey(followIcon), size: 15),
                ),
                label: AnimatedSwitcher(
                  duration: _motion(context),
                  child: Text(
                    label,
                    key: ValueKey(label),
                    textAlign: TextAlign.center,
                  ),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  backgroundColor: Colors.white,
                  foregroundColor: actionInk,
                  disabledBackgroundColor: _softAccent,
                  disabledForegroundColor: actionInk,
                  visualDensity: VisualDensity.standard,
                  tapTargetSize: MaterialTapTargetSize.padded,
                  textStyle: actionText,
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ),
        ),
        if (_profile?['canChat'] == true)
          _ProfilePressScale(
            child: Tooltip(
              message: 'Message',
              child: OutlinedButton(
                key: const ValueKey('user-profile-chat'),
                onPressed: _chat,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 36),
                  fixedSize: const Size(48, 36),
                  padding: EdgeInsets.zero,
                  foregroundColor: actionInk,
                  backgroundColor: Colors.white,
                  side: BorderSide.none,
                  visualDensity: VisualDensity.standard,
                  tapTargetSize: MaterialTapTargetSize.padded,
                  shape: const StadiumBorder(),
                ),
                child: const Icon(
                  Icons.mail_outline_rounded,
                  size: 17,
                  semanticLabel: 'Message',
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _activityTabs(BuildContext context) {
    final counts = _profile?['counts'] as Map? ?? {};
    return ProfileStatsBar(
      counts: {
        'posts': '${counts['posts'] ?? 0}',
        'followers': '${counts['followers'] ?? 0}',
        'following': '${counts['following'] ?? 0}',
      },
      selected: _section,
      onSelect: _selectActivity,
      inset: _pageInset(context),
      keyPrefix: 'user-profile',
    );
  }

  Widget _sectionHeading() {
    if (_section != 'posts' || _pager.posts.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        header: true,
        child: Text(
          'Recent posts',
          style: TextStyle(
            color: _pageInk(context),
            fontFamily: 'Gilroy',
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _activityState({
    required IconData icon,
    required String title,
    VoidCallback? onRetry,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF1C1B20)
            : Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _pageLine(context)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A24131E),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: brandAccentLight,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 19, color: _red),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 12.5,
                height: 1.32,
                fontWeight: FontWeight.w600,
                color: _pageInk(context),
              ),
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(width: 4),
            IconButton.outlined(
              tooltip: 'Retry',
              onPressed: onRetry,
              style: IconButton.styleFrom(
                foregroundColor: _red,
                minimumSize: const Size.square(40),
                side: BorderSide(color: _pageLine(context)),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 19),
            ),
          ],
        ],
      ),
    );
  }

  Widget _activityLoading() => const Padding(
    padding: EdgeInsets.symmetric(vertical: 24),
    child: Center(
      child: SizedBox.square(
        dimension: 23,
        child: CircularProgressIndicator(strokeWidth: 2, color: _red),
      ),
    ),
  );

  Widget _postsFooter() {
    if (_pager.refreshing && _pager.posts.isNotEmpty) {
      return const SizedBox.shrink();
    }
    if (_pager.loading) return _activityLoading();
    if (_pager.refreshError case final message?) {
      return _activityState(
        icon: Icons.cloud_off_outlined,
        title: message,
        onRetry: _pager.refresh,
      );
    }
    if (_pager.error case final message?) {
      return _activityState(
        icon: Icons.cloud_off_outlined,
        title: message,
        onRetry: _pager.retry,
      );
    }
    if (_pager.posts.isEmpty) {
      return _activityState(
        icon: Icons.grid_view_rounded,
        title: 'No posts yet',
      );
    }
    if (!_pager.hasMore) return const SizedBox.shrink();
    return Center(
      child: IconButton.outlined(
        tooltip: 'Load more posts',
        onPressed: _pager.next,
        style: IconButton.styleFrom(foregroundColor: _red),
        icon: const Icon(Icons.expand_more_rounded),
      ),
    );
  }

  Widget _connectionsSliver() {
    if (_peopleLoading) return SliverToBoxAdapter(child: _activityLoading());
    if (_peopleError case final message?) {
      return SliverToBoxAdapter(
        child: _activityState(
          icon: Icons.cloud_off_outlined,
          title: message,
          onRetry: () => _select(_section),
        ),
      );
    }
    if (_people.isEmpty) {
      final followers = _section == 'followers';
      return SliverToBoxAdapter(
        child: _activityState(
          icon: followers
              ? Icons.group_outlined
              : Icons.person_add_alt_1_outlined,
          title: followers ? 'No followers yet' : 'Not following anyone yet',
        ),
      );
    }

    return SliverList.separated(
      itemCount: _people.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final person = _people[index];
        final city = (person['city'] ?? '').toString().trim();
        final id = '${person['_id']}';

        return Material(
          key: ValueKey(id),
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF1C1B20)
              : Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: _pageLine(context)),
          ),
          child: ListTile(
            horizontalTitleGap: 10,
            minVerticalPadding: 8,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            leading: _avatar(person, 19),
            title: Text(
              '${person['full_name'] ?? 'Highlander'}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _pageInk(context),
                fontFamily: 'Gilroy',
                fontSize: 15,
                height: 1.15,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: city.isEmpty
                ? null
                : Text(
                    city,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _pageMuted(context),
                      fontFamily: 'Manrope',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              size: 19,
              color: _red,
            ),
            onTap: () => openUserProfile(context, id),
          ),
        );
      },
    );
  }

  Widget _backControl() => IconButton(
    tooltip: 'Back',
    onPressed: () => Navigator.of(context).maybePop(),
    icon: const Icon(Icons.arrow_back_rounded),
    style: IconButton.styleFrom(
      foregroundColor: _error == null ? Colors.white : _pageInk(context),
      backgroundColor: _error == null
          ? const Color(0x780F0A0D)
          : _pageSurface(context),
    ),
  );

  Widget _profileError(String message) {
    final canRetry = switch (_pager.failure) {
      ApiRequestException(statusCode: 401 || 403 || 404) => false,
      _ => true,
    };
    final dark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(24, 72, 24, 24),
      child: Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: ProfileIdentityHeader.entrance(
              context,
              Container(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFF1C1B20) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _pageLine(context)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: dark ? const Color(0xFF442333) : _softAccent,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          canRetry
                              ? Icons.cloud_off_outlined
                              : Icons.person_off_outlined,
                          color: dark ? const Color(0xFFF5CBDB) : _red,
                          size: 28,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Semantics(
                      header: true,
                      liveRegion: true,
                      child: Text(
                        canRetry ? 'Couldn’t load this profile' : message,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _pageInk(context),
                          fontFamily: 'Gilroy',
                          fontSize: 22,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: canRetry
                          ? _load
                          : () => Navigator.of(context).maybePop(),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        backgroundColor: _red,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(canRetry ? 'Try again' : 'Go back'),
                    ),
                    if (canRetry)
                      TextButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: const Text('Go back'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inset = _pageInset(context);
    return Scaffold(
      backgroundColor: _pageSurface(context),
      body: ListenableBuilder(
        listenable: _scroll,
        builder: (context, child) {
          final coverVisible =
              _profile != null &&
              _scrollOffset <
                  ProfileIdentityHeader.coverHeight(
                        MediaQuery.sizeOf(context).width,
                      ) -
                      12;
          final dark = Theme.of(context).brightness == Brightness.dark;
          final overlay = coverVisible || dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlay.copyWith(statusBarColor: Colors.transparent),
            child: child!,
          );
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: switch ((_error, _profile)) {
                (final error?, _) => _profileError(error),
                (_, null) => const StartupLoader(),
                _ => PrimaryScrollController(
                  controller: _scroll,
                  child: RefreshIndicator(
                    onRefresh: _refresh,
                    color: _red,
                    backgroundColor: _pageSurface(context),
                    child: PostListView(
                      pager: _pager,
                      onChanged: _load,
                      spacing: 10,
                      subtleCards: true,
                      viewedProfileId: widget.userId,
                      postFooter: _section == 'posts' ? _postsFooter() : null,
                      showPosts: _section == 'posts',
                      alternativeSliver: _section == 'posts'
                          ? null
                          : _connectionsSliver(),
                      beforeHeader: Column(
                        key: _heroKey,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [_hero(context)],
                      ),
                      pinnedHeader: ListenableBuilder(
                        listenable: _scroll,
                        child: _activityTabs(context),
                        builder: (context, child) {
                          final hero = _heroKey.currentContext
                              ?.findRenderObject();
                          final topInset =
                              MediaQuery.paddingOf(context).top + 48;
                          final nearTop =
                              hero is RenderBox &&
                              hero.hasSize &&
                              _scrollOffset >= hero.size.height - topInset;
                          return ColoredBox(
                            color: _pageSurface(context),
                            child: Padding(
                              padding: EdgeInsets.only(
                                top: nearTop ? topInset : 0,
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
                      header: [
                        SizedBox(key: _activityStart, height: 0),
                        _sectionHeading(),
                      ],
                    ),
                  ),
                ),
              },
            ),
            PositionedDirectional(
              start: 8,
              top: MediaQuery.paddingOf(context).top + 2,
              child: _backControl(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfilePressScale extends StatefulWidget {
  const _ProfilePressScale({required this.child});
  final Widget child;

  @override
  State<_ProfilePressScale> createState() => _ProfilePressScaleState();
}

class _ProfilePressScaleState extends State<_ProfilePressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed && !reducedMotion ? .98 : 1,
        duration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 120),
        child: widget.child,
      ),
    );
  }
}
