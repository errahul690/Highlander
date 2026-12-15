import 'package:flutter/material.dart';

import 'package:Highlanders/core/theme/brand_colors.dart';
import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/features/posts/data/posts_api.dart';
import 'package:Highlanders/features/squad/screens/squad_screen.dart';
import 'package:Highlanders/features/squad/screens/player_screen.dart';
import 'package:Highlanders/features/squad/data/player_follow_updates.dart';
import 'package:Highlanders/shared/data/club_repository.dart';
import 'package:Highlanders/shared/models/club_content.dart';

class FollowedPlayersButton extends StatefulWidget {
  const FollowedPlayersButton({
    super.key,
    required this.userId,
    this.isOwnProfile = false,
  });

  final String userId;
  final bool isOwnProfile;

  @override
  State<FollowedPlayersButton> createState() => _FollowedPlayersButtonState();
}

class _FollowedPlayersButtonState extends State<FollowedPlayersButton> {
  static const _red = brandAccent;
  List<Map<String, dynamic>> _players = const [];
  final Set<String> _viewerFollowing = {};
  final Set<String> _saving = {};
  StateSetter? _sheetSetState;
  String _sheetFilter = 'ALL';
  bool _loading = true;
  bool _failed = false;
  int _loadRequestId = 0;

  static const _playerCategories = [
    'GOALKEEPER',
    'DEFENDER',
    'MIDFIELDER',
    'FORWARD',
    'COACH',
  ];

  @override
  void initState() {
    super.initState();
    PlayerFollowUpdates.revision.addListener(_onFollowChanged);
    _load();
  }

  void _onFollowChanged() => _load();

  @override
  void didUpdateWidget(covariant FollowedPlayersButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.isOwnProfile != widget.isOwnProfile) {
      _load();
    }
  }

  @override
  void dispose() {
    PlayerFollowUpdates.revision.removeListener(_onFollowChanged);
    super.dispose();
  }

  Future<void> _load() async {
    final requestId = ++_loadRequestId;
    if (mounted) {
      setState(() {
        _failed = false;
        _loading = true;
      });
    }
    try {
      final result = await PostsApi.instance.request(
        '/api/player-follows/user/${widget.userId}',
      );
      final rows = (result['data'] as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
      Set<String> following = {};
      if (widget.isOwnProfile) {
        following = rows.map((row) => '${row['id']}').toSet();
      } else if (Session.token.isNotEmpty) {
        try {
          final followedByViewer = await PostsApi.instance.request(
            '/api/player-follows/me',
          );
          following = (followedByViewer['data'] as List)
              .map((id) => '$id')
              .toSet();
        } catch (_) {}
      }
      if (mounted && requestId == _loadRequestId) {
        setState(() {
          _players = rows;
          _viewerFollowing
            ..clear()
            ..addAll(following);
        });
      }
    } catch (_) {
      if (mounted && requestId == _loadRequestId) {
        setState(() => _failed = true);
      }
    } finally {
      if (mounted && requestId == _loadRequestId) {
        setState(() => _loading = false);
      }
      _sheetSetState?.call(() {});
    }
  }

  Player _player(Map<String, dynamic> row) => Player(
    id: '${row['id'] ?? ''}',
    name: '${row['name'] ?? 'Player'}',
    jersey: '${row['jersey'] ?? ''}',
    position: '${row['position'] ?? ''}',
    image: ClubRepository.mediaUrl(row['image']),
  );

  String _category(Map<String, dynamic> row) {
    final position = '${row['position'] ?? ''}'.trim().toUpperCase();
    if (position.contains('KEEPER') || position == 'GK') return 'GOALKEEPER';
    if (position.contains('DEF') || position == 'DF') return 'DEFENDER';
    if (position.contains('MID') || position == 'MF') return 'MIDFIELDER';
    if (position.contains('FORWARD') ||
        position.contains('STRIKER') ||
        position == 'FW') {
      return 'FORWARD';
    }
    if (position.contains('COACH')) return 'COACH';
    return 'OTHER';
  }

  List<String> get _availableCategories => [
    'ALL',
    ..._playerCategories.where(
      (category) => _players.any((player) => _category(player) == category),
    ),
  ];

  void _openPlayer(Map<String, dynamic> row) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => PlayerScreen(player: _player(row))),
    );
  }

  Future<void> _toggleFollow(Map<String, dynamic> row) async {
    if (Session.token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Log in to follow players.')),
      );
      return;
    }
    final id = '${row['id'] ?? ''}';
    if (id.isEmpty || _saving.contains(id)) return;
    final following = _viewerFollowing.contains(id);
    setState(() => _saving.add(id));
    _sheetSetState?.call(() {});
    try {
      final result = await PostsApi.instance.request(
        '/api/player-follows/$id',
        method: 'PUT',
        body: {'following': !following},
      );
      final data = result['data'] as Map;
      PlayerFollowUpdates.notifyChanged();
      if (!mounted) return;
      setState(() {
        if (data['following'] == true) {
          _viewerFollowing.add(id);
        } else {
          _viewerFollowing.remove(id);
          if (widget.isOwnProfile) {
            _players.removeWhere((player) => '${player['id']}' == id);
            if (_sheetFilter != 'ALL' &&
                !_players.any((player) => _category(player) == _sheetFilter)) {
              _sheetFilter = 'ALL';
            }
          }
        }
      });
      _sheetSetState?.call(() {});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update follow status.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving.remove(id));
        _sheetSetState?.call(() {});
      }
    }
  }

  void _followMore(BuildContext sheetContext) {
    final navigator = Navigator.of(context);
    Navigator.pop(sheetContext);
    navigator.push<void>(
      MaterialPageRoute<void>(builder: (_) => const SquadScreen()),
    );
  }

  Future<void> _showPlayers() async {
    if (_loading) return;
    await _load();
    if (_failed || !mounted) return;
    _sheetFilter = 'ALL';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetViewContext, setSheetState) {
          _sheetSetState = setSheetState;
          final dark =
              Theme.of(sheetViewContext).brightness == Brightness.dark;
          final visiblePlayers = _sheetFilter == 'ALL'
              ? _players
              : _players
                    .where((player) => _category(player) == _sheetFilter)
                    .toList();
          return SafeArea(
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetViewContext).height * .72,
            ),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF18171C) : Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: dark ? Colors.white24 : const Color(0xFFD9D2D4),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Players followed',
                          style: TextStyle(
                            color: dark ? Colors.white : const Color(0xFF201D22),
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _followMore(sheetContext),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('Follow more'),
                        style: TextButton.styleFrom(
                          foregroundColor: _red,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                if (_players.isNotEmpty)
                  SizedBox(
                    height: 42,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          for (final category in _availableCategories) ...[
                            _categoryTab(
                              category,
                              dark: dark,
                              onTap: () => setSheetState(
                                () => _sheetFilter = category,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                  ),
                if (_players.isEmpty || visiblePlayers.isEmpty)
                  Expanded(
                    child: Center(
                      child: Text(
                        _players.isEmpty
                            ? 'No players followed yet'
                            : 'No players in this category',
                        style: const TextStyle(color: Color(0xFF77717A)),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                      itemCount: visiblePlayers.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) => _playerTile(
                        context,
                        visiblePlayers[index],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          );
        },
      ),
    );
    _sheetSetState = null;
  }

  Widget _categoryTab(
    String category, {
    required bool dark,
    required VoidCallback onTap,
  }) {
    final selected = _sheetFilter == category;
    final label = category == 'ALL' ? 'ALL' : category;
    final count = category == 'ALL'
        ? _players.length
        : _players.where((player) => _category(player) == category).length;
    return Material(
      color: selected
          ? _red
          : dark
          ? const Color(0xFF222127)
          : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? _red
                  : dark
                  ? Colors.white24
                  : const Color(0xFFE5E2E3),
            ),
          ),
          child: Text(
            '$label  $count',
            style: TextStyle(
              color: selected
                  ? Colors.white
                  : dark
                  ? Colors.white70
                  : const Color(0xFF5F5A62),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: .3,
            ),
          ),
        ),
      ),
    );
  }

  Widget _playerTile(
    BuildContext sheetContext,
    Map<String, dynamic> row,
  ) {
    final id = '${row['id'] ?? ''}';
    final player = _player(row);
    final image = player.image;
    final jersey = player.jerseyLabel;
    final details = [
      if (player.position.isNotEmpty) player.position,
      if (jersey.isNotEmpty) '#$jersey',
    ].join(' | ');
    final following = _viewerFollowing.contains(id);
    final saving = _saving.contains(id);

    Widget fallback() => Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFFDF2F1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF5D6D4)),
      ),
      child: Text(
        player.jerseyBadge,
        style: const TextStyle(
          color: _red,
          fontWeight: FontWeight.w900,
          fontSize: 15,
        ),
      ),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFECEAE4), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: ValueKey('followed-player-$id'),
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.pop(sheetContext);
            _openPlayer(row);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: const Color(0xFFF2F0EC),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: image.isEmpty
                        ? fallback()
                        : Image.network(
                            image,
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                            cacheWidth: 100,
                            frameBuilder: (context, child, frame, syncLoaded) =>
                                syncLoaded || frame != null ? child : fallback(),
                            errorBuilder: (_, _, _) => fallback(),
                          ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        player.name.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          letterSpacing: 0.3,
                          color: Color(0xFF1B1B1F),
                        ),
                      ),
                      if (details.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          details,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                            letterSpacing: 0.2,
                            color: Colors.black.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 30,
                  child: FilledButton(
                    onPressed: saving ? null : () => _toggleFollow(row),
                    style: FilledButton.styleFrom(
                      backgroundColor: following
                          ? const Color(0xFFF7E9ED)
                          : _red,
                      disabledBackgroundColor: following
                          ? const Color(0xFFF7E9ED)
                          : _red.withValues(alpha: .72),
                      foregroundColor: following ? _red : Colors.white,
                      disabledForegroundColor: following ? _red : Colors.white,
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (saving)
                          SizedBox.square(
                            dimension: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: following ? _red : Colors.white,
                            ),
                          )
                        else
                          Icon(
                            following
                                ? Icons.check_rounded
                                : Icons.person_add_alt_1_rounded,
                            size: 14,
                          ),
                        const SizedBox(width: 4),
                        Text(following ? 'Following' : 'Follow'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right, color: Colors.grey.shade400, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Tooltip(
    message: _failed
        ? 'Could not load followed players. Tap to retry.'
        : 'Players followed',
    child: Material(
      color: const Color(0xFFF7E9ED),
      shape: const StadiumBorder(),
      child: InkWell(
        key: const ValueKey('profile-followed-players'),
        onTap: _showPlayers,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 38, minHeight: 28),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_loading)
                  const SizedBox.square(
                    dimension: 13,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.7,
                      color: _red,
                    ),
                  )
                else
                  const Icon(
                    Icons.sports_soccer_rounded,
                    size: 14,
                    color: _red,
                  ),
                const SizedBox(width: 1),
                Transform.translate(
                  offset: const Offset(0, 1),
                  child: Text(
                    _failed ? '!' : '${_players.length}',
                    style: const TextStyle(
                      color: _red,
                      fontSize: 15,
                      height: 1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
