import 'dart:async';

import 'package:Highlanders/core/theme/app_motion.dart';
import 'package:Highlanders/shared/widgets/app_snack_bar.dart';
import 'package:Highlanders/shared/widgets/app_popup_menu.dart';
import 'package:Highlanders/core/theme/brand_colors.dart';
import 'package:Highlanders/core/network/network_read.dart';

import 'package:flutter/material.dart';

import 'package:Highlanders/shared/widgets/club_header.dart';
import 'package:Highlanders/shared/widgets/club_page_body.dart';

import 'package:Highlanders/shared/widgets/user_avatar.dart';

import 'package:Highlanders/shared/data/club_repository.dart';
import 'package:Highlanders/features/community/data/community_api.dart';
import 'package:Highlanders/core/theme/theme.dart';
import 'package:Highlanders/features/chat/screens/chat_screen.dart';
import 'package:Highlanders/features/profile/screens/user_profile_screen.dart';
import 'package:Highlanders/features/community/widgets/friends_banner.dart';

const _tabRadius = Radius.circular(14);

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({
    super.key,
    required this.title,
    this.showBack = false,
    this.isActive = true,
    this.initialTab = 0,
  });

  final String title;
  final bool showBack;
  final bool isActive;
  final int initialTab;

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen>
    with WidgetsBindingObserver {
  static const _tabs = ['Friends', 'Requests', 'Suggestions'];
  static const _relations = ['following', 'followers', 'suggestions'];
  static const _personActionStyle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
  );

  int _tab = 0;
  late int _friendTab;
  final _peopleReads = List.generate(
    _relations.length,
    (_) => RetainedRead<List<Map<String, dynamic>>>(),
  );
  final _peopleLoads = <int, Future<void>>{};
  final _peopleErrors = <int>{};
  int? get _currentRelation => switch (_tab) {
    0 => _friendTab,
    2 => 2,
    _ => null,
  };
  Map<String, dynamic>? _requestData;
  bool _requestsLoading = true;
  String? _requestsError;
  int _requestLoadVersion = 0;
  final _busy = <String>{};
  final _dismissed = <String>{};
  final _followStatus = <String, ({bool following, bool requested})>{};
  Map<String, dynamic>? _counts;
  int _countsVersion = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tab = widget.initialTab < 0
        ? 0
        : widget.initialTab > 2
        ? 2
        : widget.initialTab;
    _friendTab = widget.title == 'Followers' ? 1 : 0;
    _load();
  }

  @override
  void didUpdateWidget(covariant FriendsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) _load(restartPeople: false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.isActive) {
      setState(_load);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _load({bool restartPeople = true}) {
    _followStatus.clear();
    for (var relation = 0; relation < _relations.length; relation++) {
      unawaited(_loadPeople(relation, restart: restartPeople));
    }
    _loadCounts();
    Future.microtask(_loadRequests);
  }

  Future<void> _loadCounts() async {
    final version = ++_countsVersion;
    try {
      final data = await CommunityApi.instance.request('/people-counts');
      if (mounted && version == _countsVersion && data is Map) {
        setState(() => _counts = Map<String, dynamic>.from(data));
      }
    } catch (_) {
      /* Keep the last confirmed counts until refresh succeeds. */
    }
  }

  Future<void> _loadPeople(int relation, {bool restart = false}) {
    final pending = _peopleLoads[relation];
    if (!restart && pending != null) return pending;

    _peopleErrors.remove(relation);
    late final Future<void> load;
    void finish({bool failed = false}) {
      if (!identical(_peopleLoads[relation], load)) return;
      _peopleLoads.remove(relation);
      if (failed) _peopleErrors.add(relation);
      if (mounted && _currentRelation == relation) setState(() {});
    }

    load = _peopleReads[relation]
        .load(
          () => CommunityApi.instance.list(
            '/people?relation=${_relations[relation]}',
          ),
        )
        .then<void>(
          (_) => finish(),
          onError: (Object _, StackTrace _) => finish(failed: true),
        );
    return _peopleLoads[relation] = load;
  }

  Future<void> _loadRequests() async {
    final version = ++_requestLoadVersion;
    if (mounted) {
      setState(() {
        _requestsLoading = true;
        _requestsError = null;
      });
    }
    try {
      final result = Map<String, dynamic>.from(
        await CommunityApi.instance.request('/follow-requests') as Map,
      );
      if (mounted && version == _requestLoadVersion) {
        setState(() => _requestData = result);
      }
    } catch (error) {
      if (mounted && version == _requestLoadVersion) {
        setState(() => _requestsError = userFacingError(error));
      }
    } finally {
      if (mounted && version == _requestLoadVersion) {
        setState(() => _requestsLoading = false);
      }
    }
  }

  void _selectTab(int index) {
    setState(() {
      _tab = index;
      if (_currentRelation case final relation?) {
        unawaited(_loadPeople(relation));
      }
    });
    if (index == 1) _loadRequests();
  }

  Future<void> _follow(Map<String, dynamic> person) async {
    final id = '${person['_id']}';
    if (_busy.contains(id)) return;
    final current = _followStatus[id];
    final following = current?.following ?? person['isFollowing'] == true;
    final requested = current?.requested ?? person['followRequested'] == true;
    setState(() => _busy.add(id));
    try {
      final result = await CommunityApi.instance.request(
        '/people/$id/follow',
        method: 'PUT',
        body: {'following': !following && !requested},
      );
      final data = result is Map
          ? Map<String, dynamic>.from(result)
          : <String, dynamic>{};
      if (mounted) {
        setState(() {
          _followStatus[id] = (
            following: data['following'] == true,
            requested:
                data['requested'] == true || data['followRequested'] == true,
          );
        });
        _loadCounts();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBar(
            tone: AppSnackBarTone.error,
            content: Text(userFacingError(error)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _message(Map<String, dynamic> person) async {
    final email = '${person['email'] ?? ''}'.trim();
    if (email.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          title: '${person['full_name'] ?? 'Highlander'}',
          image: '${person['profile_photo'] ?? person['profileImage'] ?? ''}',
          recipientEmail: email,
        ),
      ),
    );
  }

  Future<void> _review(Map<String, dynamic> request, String action) async {
    final id = '${request['_id']}';
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await CommunityApi.instance.request(
        '/follow-requests/$id',
        method: 'PUT',
        body: {'action': action},
      );
      await _loadRequests();
      if (action == 'approve' && mounted) setState(_load);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBar(
            tone: AppSnackBarTone.error,
            content: Text(userFacingError(error)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  PreferredSizeWidget _header() => ClubHeader(
    title: 'Friends',
    // subtitle: 'Your fellow Highlanders',
    embedded: true,
    showBack: true,
    showSearch: false,
    showNotifications: false,
    uppercaseTitle: false,
    titleFontSize: 20,
  );

  int get _pendingRequestCount =>
      (_requestData?['received'] as List?)?.length ?? 0;

  static const _tabIcons = [
    Icons.people_alt_rounded,
    Icons.mark_email_unread_rounded,
    Icons.person_search_rounded,
  ];

  Widget _tabsBar(bool reduceMotion) => Container(
    margin: const EdgeInsets.fromLTRB(14, 4, 14, 12),
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: const Color(0xFFF4F0F2),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFF0ECEE)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0F18132C),
          blurRadius: 14,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Stack(
      children: [
        ExcludeSemantics(
          child: TweenAnimationBuilder<double>(
            key: ValueKey(reduceMotion),
            tween: Tween(end: _tab.toDouble()),
            duration: reduceMotion ? Duration.zero : appMotionDuration,
            curve: appMotionCurve,
            child: _tabLabels(onHighlight: false),
            builder: (context, position, labels) {
              final offset = Directionality.of(context) == TextDirection.rtl
                  ? _tabs.length - 1 - position
                  : position;
              return Stack(
                children: [
                  labels!,
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment(
                        -1 + 2 * offset / (_tabs.length - 1),
                        0,
                      ),
                      child: FractionallySizedBox(
                        widthFactor: 1 / _tabs.length,
                        heightFactor: 1,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [brandAccent, brandAccentDark],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.all(_tabRadius),
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x33900F32),
                                blurRadius: 10,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Paint the light text only where the sliding highlight covers it.
                  Positioned.fill(
                    child: ClipRRect(
                      key: const ValueKey('friends-tab-highlight-labels'),
                      clipper: _TabHighlightClipper(offset, _tabs.length),
                      child: _tabLabels(onHighlight: true),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        Positioned.fill(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < _tabs.length; index++)
                Expanded(
                  child: Semantics(
                    key: ValueKey('friends-tab-${_tabs[index].toLowerCase()}'),
                    button: true,
                    selected: _tab == index,
                    label: index == 1 && _pendingRequestCount > 0
                        ? 'Requests, $_pendingRequestCount pending'
                        : _tabs[index],
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        borderRadius: const BorderRadius.all(_tabRadius),
                        splashFactory: reduceMotion
                            ? NoSplash.splashFactory
                            : null,
                        onTap: () => _selectTab(index),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _tabLabels({required bool onHighlight}) => IgnorePointer(
    child: SizedBox(
      height: 46,
      child: Row(
        children: [
          for (var index = 0; index < _tabs.length; index++)
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _tabIcons[index],
                    size: 17,
                    color: onHighlight ? Colors.white : const Color(0xFF6E6875),
                  ),
                  SizedBox(width: index == 2 ? 1 : 4),
                  Flexible(
                    child: Text(
                      _tabs[index],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: onHighlight
                            ? Colors.white
                            : const Color(0xFF3A3640),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (index == 1 && _pendingRequestCount > 0) ...[
                    const SizedBox(width: 5),
                    Container(
                      constraints: const BoxConstraints(minWidth: 18),
                      height: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: onHighlight ? Colors.white : brandAccent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        '$_pendingRequestCount',
                        style: TextStyle(
                          color: onHighlight ? brandAccent : Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    ),
  );

  Widget _connectionStats() => Row(
    children: [
      for (var index = 0; index < 2; index++) ...[
        if (index == 1) const SizedBox(width: 10),
        Expanded(child: _statCard(index)),
      ],
    ],
  );

  Widget _statCard(int index) {
    final selected = _friendTab == index;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeInOutCubic,
      decoration: BoxDecoration(
        gradient: selected
            ? const LinearGradient(
                colors: [Color(0xFFFFF5F7), Color(0xFFF8E7ED)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: selected ? null : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? brandAccent : const Color(0xFFF0ECEE),
          width: selected ? 1.4 : 1,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: brandAccent.withValues(alpha: .12),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ]
            : const [],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
        key: ValueKey('friends-relation-${_relations[index]}'),
        onTap: () => setState(() {
          _friendTab = index;
          unawaited(_loadPeople(index));
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected ? brandAccent : const Color(0xFFF5F2F4),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  index == 0
                      ? Icons.person_add_alt_1_rounded
                      : Icons.groups_rounded,
                  size: 20,
                  color: selected ? Colors.white : const Color(0xFF6E6875),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_counts?[_relations[index]] ?? '—'}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: selected ? brandAccent : const Color(0xFF1C1B22),
                        height: 1.1,
                      ),
                    ),
                    Text(
                      index == 0 ? 'Following' : 'Followers',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        color: Color(0xFF8A8590),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.arrow_forward_ios_rounded,
                size: selected ? 17 : 13,
                color: selected ? brandAccent : const Color(0xFFB0AAB2),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _avatar(Map<String, dynamic> person, {double radius = 23}) {
    final name = '${person['full_name'] ?? 'Highlander'}';
    final image = ClubRepository.mediaUrl(
      person['profile_photo']?.toString().isNotEmpty == true
          ? person['profile_photo']
          : person['profileImage'],
    );
    return UserAvatar(
      userId: '${person['_id'] ?? ''}',
      email: '${person['email'] ?? ''}',
      name: name,
      image: image,
      viewPhotoOnTap: false,
      radius: radius,
    );
  }

  Widget _personDetails(Map<String, dynamic> person) {
    final name = '${person['full_name'] ?? 'Highlander'}';
    final city = '${person['city'] ?? ''}'.trim();
    final location = city.isEmpty ? '${person['location'] ?? ''}'.trim() : city;
    final mutual = person['mutualCount'] ?? person['mutualFriends'];
    final hasLocation = location.isNotEmpty;
    final subtitle = hasLocation
        ? location
        : mutual is num && mutual > 0
        ? '$mutual mutual ${mutual == 1 ? 'friend' : 'friends'}'
        : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF1C1B22),
            fontFamily: clubFontFamily,
            fontSize: 15,
            height: 1.2,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                hasLocation ? Icons.location_on_outlined : Icons.people_outline,
                size: 13,
                color: hasLocation ? brandAccent : const Color(0xFF8A8590),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF8A8590),
                    fontFamily: clubFontFamily,
                    fontSize: 12.5,
                    height: 1.3,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _person(
    Map<String, dynamic> person,
    int relationIndex, {
    bool canDismiss = true,
  }) {
    final id = '${person['_id']}';
    final name = '${person['full_name'] ?? 'Highlander'}';
    final saved = _followStatus[id];
    final following = saved?.following ?? person['isFollowing'] == true;
    final requested = saved?.requested ?? person['followRequested'] == true;
    final saving = _busy.contains(id);
    final message = relationIndex == 0 && following;
    final label = saving
        ? 'Saving...'
        : message
        ? 'Message'
        : requested
        ? 'Requested'
        : following
        ? 'Following'
        : relationIndex == 1
        ? 'Follow back'
        : 'Follow';
    return Container(
      key: ValueKey('friend-card-$id'),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1EDEF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D18132C),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            children: [
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () async {
                  await openUserProfile(context, id);
                  if (mounted) setState(_load);
                },
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: brandAccentLight,
                  ),
                  child: _avatar(person, radius: 21),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: () async {
                    await openUserProfile(context, id);
                    if (mounted) setState(_load);
                  },
                  child: _personDetails(person),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 32,
                child: FilledButton.icon(
                  key: ValueKey(
                    message ? 'friend-message-$id' : 'friend-follow-$id',
                  ),
                  onPressed: saving
                      ? null
                      : () => message ? _message(person) : _follow(person),
                  style: FilledButton.styleFrom(
                    foregroundColor: following || requested
                        ? brandAccent
                        : Colors.white,
                    backgroundColor: following || requested
                        ? brandAccentLight
                        : brandAccent,
                    elevation: 0,
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: const StadiumBorder(),
                  ),
                  icon: Icon(
                    message
                        ? Icons.chat_bubble_outline_rounded
                        : following || requested
                        ? Icons.check_rounded
                        : Icons.person_add_alt_1_rounded,
                    size: 14,
                  ),
                  label: Text(label, style: _personActionStyle),
                ),
              ),
              if (relationIndex == 0 || relationIndex == 1)
                AppPopupMenu<String>(
                  key: ValueKey('friend-menu-$id'),
                  tooltip: 'More options for $name',
                  enabled: !saving,
                  icon: const Icon(
                    Icons.more_vert,
                    size: 20,
                    color: Color(0xFF8A8590),
                  ),
                  onSelected: (choice) async {
                    switch (choice) {
                      case 'profile':
                        await openUserProfile(context, id);
                        if (mounted) setState(_load);
                      case 'message':
                        await _message(person);
                      case 'unfollow' || 'cancel':
                        await _follow(person);
                    }
                  },
                  itemBuilder: (_) => [
                    AppMenuItem<String>(
                      value: 'profile',
                      label: 'View profile',
                      icon: Icons.person_outline_rounded,
                    ),
                    if (!message &&
                        '${person['email'] ?? ''}'.trim().isNotEmpty)
                      AppMenuItem<String>(
                        value: 'message',
                        label: 'Message',
                        icon: Icons.chat_bubble_outline_rounded,
                      ),
                    if (requested)
                      AppMenuItem<String>(
                        value: 'cancel',
                        label: 'Cancel request',
                        icon: Icons.close_rounded,
                      )
                    else if (following)
                      AppMenuItem<String>(
                        value: 'unfollow',
                        label: 'Unfollow',
                        icon: Icons.person_remove_outlined,
                        danger: true,
                      ),
                  ],
                ),
              if (relationIndex == 2 && canDismiss)
                IconButton(
                  tooltip: 'Dismiss suggestion for $name',
                  onPressed: () => setState(() => _dismissed.add(id)),
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 36,
                  ),
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Color(0xFFA19CA6),
                  ),
                ),
              if (relationIndex == 2 && !canDismiss) const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _requestCard(Map<String, dynamic> request, {required bool received}) {
    final id = '${request['_id']}';
    final person = Map<String, dynamic>.from(request['person'] as Map);
    final name = '${person['full_name'] ?? 'Highlander'}';
    final saving = _busy.contains(id);
    return Container(
      key: ValueKey('friend-request-$id'),
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE5E5E8)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 5,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => openUserProfile(context, '${person['_id']}'),
              child: Row(
                children: [
                  _avatar(person),
                  const SizedBox(width: 10),
                  Expanded(child: _personDetails(person)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 7),
          if (received) ...[
            FilledButton(
              key: ValueKey('friend-request-accept-$id'),
              onPressed: saving ? null : () => _review(request, 'approve'),
              style: FilledButton.styleFrom(
                backgroundColor: authRed,
                minimumSize: const Size(66, 32),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                ),
              ),
              child: Text(
                saving ? 'Wait…' : 'Accept',
                style: _personActionStyle,
              ),
            ),
            const SizedBox(width: 5),
            IconButton.outlined(
              key: ValueKey('friend-request-reject-$id'),
              tooltip: 'Reject request from $name',
              onPressed: saving ? null : () => _review(request, 'reject'),
              constraints: const BoxConstraints.tightFor(width: 34, height: 34),
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                foregroundColor: authRed,
                side: const BorderSide(color: authRed),
              ),
              icon: const Icon(Icons.close, size: 17),
            ),
          ] else
            TextButton(
              key: ValueKey('friend-request-cancel-$id'),
              onPressed: saving ? null : () => _review(request, 'cancel'),
              style: TextButton.styleFrom(
                foregroundColor: authMuted,
                backgroundColor: const Color(0xFFF0F1F3),
                minimumSize: const Size(68, 32),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                ),
              ),
              child: Text(
                saving ? 'Wait…' : 'Pending',
                style: _personActionStyle,
              ),
            ),
        ],
      ),
    );
  }

  Widget _peopleContent(int relation, bool reduceMotion) {
    if (_peopleErrors.contains(relation)) {
      return _errorState('Could not load people.', () {
        setState(() => unawaited(_loadPeople(relation)));
      });
    }

    final data = _peopleReads[relation].value;
    final people = (data ?? const <Map<String, dynamic>>[])
        .where((row) => relation != 2 || !_dismissed.contains('${row['_id']}'))
        .toList();
    final heading = switch (relation) {
      0 => 'People You Follow',
      1 => 'Your Followers',
      _ => 'People You May Know',
    };
    return RefreshIndicator(
      onRefresh: () async {
        setState(_load);
        await _peopleLoads[relation];
      },
      child: ListView.builder(
        key: PageStorageKey(
          relation == 2 ? 'friends-suggestions' : 'friends-people',
        ),
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          14,
          4,
          14,
          MediaQuery.paddingOf(context).bottom + 100,
        ),
        itemCount: 1 + people.length,
        itemBuilder: (context, index) {
          if (index > 0) return _person(people[index - 1], relation);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (relation != 2) ...[
                _connectionStats(),
                const SizedBox(height: 14),
                const FriendsBanner(),
                const SizedBox(height: 14),
              ],
              AnimatedSwitcher(
                duration: reduceMotion ? Duration.zero : appMotionDuration,
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                layoutBuilder: (currentChild, previousChildren) =>
                    currentChild ?? const SizedBox.shrink(),
                transitionBuilder: (child, animation) =>
                    FadeTransition(opacity: animation, child: child),
                child: Column(
                  key: ValueKey('people-list-$relation'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 3,
                          height: 18,
                          decoration: BoxDecoration(
                            color: brandAccent,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            heading,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF17182D),
                            ),
                          ),
                        ),
                        if (people.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: brandAccentLight,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${people.length}',
                              style: const TextStyle(
                                color: brandAccent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (data == null)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (people.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Column(
                          children: [
                            Text(
                              relation == 0
                                  ? 'You are not following anyone yet.'
                                  : relation == 1
                                  ? 'Your followers will appear here.'
                                  : 'No suggestions right now.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: authMuted,
                                fontSize: 13,
                              ),
                            ),
                            if (relation != 2) ...[
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: () => _selectTab(2),
                                style: FilledButton.styleFrom(
                                  backgroundColor: brandAccent,
                                  shape: const StadiumBorder(),
                                ),
                                icon: const Icon(
                                  Icons.person_search_rounded,
                                  size: 16,
                                ),
                                label: const Text('Find people'),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _requestsContent() {
    if (_requestsLoading && _requestData == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_requestsError != null && _requestData == null) {
      return _errorState(_requestsError!, _loadRequests);
    }
    final received = (_requestData?['received'] as List?) ?? const [];
    final sent = (_requestData?['sent'] as List?) ?? const [];
    return RefreshIndicator(
      onRefresh: _loadRequests,
      child: ListView(
        key: const PageStorageKey('friends-requests'),
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          const Text(
            'PENDING REQUESTS',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
          const SizedBox(height: 11),
          if (received.isEmpty)
            const _EmptySection(message: 'No pending follow requests.'),
          for (final row in received)
            _requestCard(Map<String, dynamic>.from(row as Map), received: true),
          const SizedBox(height: 16),
          const Text(
            'SENT REQUESTS',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
          const SizedBox(height: 11),
          if (sent.isEmpty)
            const _EmptySection(message: 'No sent follow requests.'),
          for (final row in sent)
            _requestCard(
              Map<String, dynamic>.from(row as Map),
              received: false,
            ),
        ],
      ),
    );
  }

  Widget _errorState(String message, VoidCallback retry) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message, textAlign: TextAlign.center),
        TextButton(onPressed: retry, child: const Text('Retry')),
      ],
    ),
  );

  Widget _tabContent(bool reduceMotion) {
    final panel = KeyedSubtree(
      key: ValueKey('friends-panel-$_tab'),
      child: _tab == 1
          ? _requestsContent()
          : _peopleContent(_tab == 2 ? 2 : _friendTab, reduceMotion),
    );
    if (reduceMotion) return panel;

    return AnimatedSwitcher(
      duration: appMotionDuration,
      switchInCurve: appMotionCurve,
      switchOutCurve: appMotionCurve.flipped,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(.035, 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      layoutBuilder: (current, previous) => Stack(
        fit: StackFit.expand,
        children: [
          for (final child in [...previous, ?current])
            ExcludeSemantics(
              key: child.key,
              excluding: child != current,
              child: ExcludeFocus(
                excluding: child != current,
                child: IgnorePointer(ignoring: child != current, child: child),
              ),
            ),
        ],
      ),
      child: panel,
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F5),
      body: ClubHeaderLayout(
        header: _header(),
        scrollBehindHeader: false,
        body: ClubPageBody(
          color: const Color(0xFFFAF8F5),
          child: Column(
            children: [
              _tabsBar(reduceMotion),
              Expanded(child: _tabContent(reduceMotion)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabHighlightClipper extends CustomClipper<RRect> {
  const _TabHighlightClipper(this.position, this.tabCount);

  final double position;
  final int tabCount;

  @override
  RRect getClip(Size size) {
    final width = size.width / tabCount;
    return RRect.fromRectAndRadius(
      Rect.fromLTWH(width * position, 0, width, size.height),
      _tabRadius,
    );
  }

  @override
  bool shouldReclip(_TabHighlightClipper oldClipper) =>
      position != oldClipper.position || tabCount != oldClipper.tabCount;
}

class _EmptySection extends StatelessWidget {
  const _EmptySection({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 12),
    margin: const EdgeInsets.only(bottom: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFF8F8F9),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: const TextStyle(color: authMuted, fontSize: 12),
    ),
  );
}
