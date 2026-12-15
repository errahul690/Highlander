import 'package:Highlanders/shared/widgets/app_snack_bar.dart';
import 'package:Highlanders/features/chat/widgets/message_info_sheet.dart';
import 'package:Highlanders/shared/widgets/app_popup_menu.dart';
import 'package:Highlanders/core/notifications/chat_notifications.dart';

import 'dart:async';

import 'package:Highlanders/shared/widgets/club_header.dart';
import 'package:Highlanders/shared/widgets/chat_header_background.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:Highlanders/features/chat/widgets/chat_attachment_sheet.dart';
import 'package:Highlanders/features/chat/screens/chat_media_preview_screen.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'package:Highlanders/features/community/data/community_api.dart';
import 'package:Highlanders/features/profile/screens/user_profile_screen.dart';
import 'package:Highlanders/core/network/network_read.dart';
import 'package:Highlanders/features/chat/data/chat_media_cache.dart';
import 'package:Highlanders/features/chat/data/chat_drafts.dart';
import 'package:Highlanders/features/chat/widgets/chat_media_image.dart';
import 'package:Highlanders/features/chat/widgets/chat_media_grid.dart';
import 'package:Highlanders/features/chat/widgets/chat_system_notice.dart';
import 'package:Highlanders/features/chat/widgets/chat_scheduled.dart';
import 'package:Highlanders/features/chat/widgets/chat_delete_dialog.dart';
import 'package:Highlanders/features/chat/widgets/disappearing_avatar_badge.dart';
import 'package:Highlanders/features/chat/screens/contact_info_screen.dart';
import 'package:Highlanders/features/chat/widgets/chat_file_attachment.dart';
import 'package:Highlanders/features/chat/data/chat_updates.dart';
import 'package:Highlanders/features/auth/data/otp_api.dart';
import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/features/support/data/support_hub_repository.dart';
import 'package:Highlanders/features/chat/utils/chat_dates.dart';
import 'package:Highlanders/core/theme/theme.dart';
import 'package:Highlanders/features/chat/widgets/chat_wallpaper.dart';
import 'package:Highlanders/features/chat/widgets/chat_reply_preview.dart';
import 'package:Highlanders/features/chat/widgets/chat_keyboard_inset.dart';
import 'package:Highlanders/features/chat/widgets/chat_message_bubble.dart';
import 'package:Highlanders/features/chat/widgets/chat_post_preview.dart';
import 'package:Highlanders/features/support/widgets/highlander_care_chat.dart';
import 'package:Highlanders/features/chat/widgets/earlier_messages_button.dart';
import 'package:Highlanders/shared/widgets/user_avatar.dart';
import 'package:Highlanders/features/community/widgets/group_invitation_actions.dart';
import 'package:Highlanders/features/chat/screens/chat_settings_screen.dart';
import 'package:Highlanders/features/community/screens/group_info_screen.dart';
import 'package:Highlanders/features/posts/widgets/post_share_sheet.dart';

part 'chat_screen_actions.dart';
part 'chat_inline_edit.dart';
part 'chat_in_place_search.dart';
part 'chat_scheduled_actions.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.title,
    this.recipientEmail,
    this.kind,
    this.room,
    this.image = '',
    this.isCare = false,
  });
  final String title;
  final String? recipientEmail, kind;
  final Map<String, dynamic>? room;
  final String image;
  final bool isCare;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  void _update(VoidCallback change) => setState(change);
  static const _appLinks = MethodChannel('highlanders/app_links');
  final _text = TextEditingController();
  Timer? _draftSaveTimer;
  // This sender's scheduled messages for this chat, soonest first.
  List<Map<String, dynamic>> _scheduled = [];
  bool _scheduling = false;
  String? _scheduledBusy;
  final _scroll = ScrollController();
  final _textFocus = FocusNode();
  Map<String, dynamic>? _replyTo;
  Map<String, dynamic>? _editingMessage;
  TextEditingValue? _draftBeforeEdit;
  Map<String, dynamic>? _attachmentBeforeEdit, _replyBeforeEdit;
  bool _savingEdit = false;
  DateTime? _editDeadline;
  String? _editError;
  final _searchText = TextEditingController();
  final _searchFocus = FocusNode();
  bool _emojiPanelOpen = false;
  int _emojiCategory = 0;
  final List<String> _recentEmojis = [];
  bool _searching = false, _searchBusy = false, _searchMore = false;
  Timer? _searchDebounce;
  int _searchVersion = 0, _searchIndex = -1;
  List<Map<String, dynamic>> _searchHits = [];
  DateTime? _searchDate;
  String? _searchError;
  final _selectedIds = <String>{};
  final _translations = <String, String>{};
  final _hiddenTranslations = <String>{};
  final _translationPending = <String>{};
  final _autoTranslated = <String>{};
  bool _translationBaselineReady = false;
  Map<String, dynamic> _chatOptions = {};
  int _optionsVersion = 0;
  Duration _serverTimeOffset = Duration.zero;
  bool _actionBusy = false;
  Timer? _expiryTimer;
  final _messageAnchors = <String, GlobalKey>{};
  var _anchorIds = <String, String>{};
  String? _highlightedMessage;
  Timer? _highlightTimer;
  int _quoteNavigation = 0;
  bool _replySupportConfirmed = false;
  List<Map<String, dynamic>> _messages = [];
  Map<String, dynamic>? _attachmentDraft;
  bool _mediaPreviewOpen = false;
  bool _loading = true, _sending = false, _uploadingAttachment = false;
  String? _loadError;
  bool _recipientUnavailable = false;
  bool _openingSupportHub = false;
  late String _permission;
  late Map<String, dynamic> _roomInfo;
  bool _joiningHuddle = false;
  Timer? _previewRefresh;
  bool get _preview =>
      widget.kind == 'circles' &&
      _roomInfo['membership'] != 'active' &&
      _roomInfo['canManage'] != true;
  io.Socket? _socket;
  int _loadVersion = 0;
  static const _pageSize = 100;
  bool _hasOlder = false, _loadingOlder = false, _olderError = false;
  int _historyEpoch = 0;
  bool _careBlocked = false, _careCleared = false, _careOnline = false;
  bool _blockedBy = false;
  bool _careBusy = false;
  DateTime? _lastSeen;
  bool _presenceAvailable = false;
  Timer? _presenceTimer;
  int _presenceRevision = 0;
  String? get _presenceSubtitle {
    if (!_direct ||
        _careBlocked ||
        _blockedBy ||
        !_presenceAvailable ||
        _socket?.connected != true)
      return null;
    if (_careOnline) return 'Online';
    return _lastSeen == null ? null : chatLastSeenLabel(_lastSeen!);
  }

  void _applyPresence(dynamic data) {
    if (!mounted ||
        !_direct ||
        data is! Map ||
        data['email'] != widget.recipientEmail?.toLowerCase())
      return;
    _presenceRevision++;
    setState(() {
      _presenceAvailable = data['available'] == true;
      _careOnline = _presenceAvailable && data['isOnline'] == true;
      _lastSeen = _presenceAvailable && !_careOnline
          ? DateTime.tryParse('${data['lastSeen'] ?? ''}')
          : null;
    });
  }

  void _refreshPresence() {
    if (!_direct || _socket?.connected != true) return;
    final revision = _presenceRevision;
    _socket!.emitWithAck(
      'checkStatus',
      widget.recipientEmail,
      ack: (data) {
        if (_socket?.connected == true && revision == _presenceRevision) {
          _applyPresence(data);
        }
      },
    );
  }

  bool get _direct => widget.recipientEmail != null;
  String get _draftKey => _direct
      ? ChatDrafts.directKey(widget.recipientEmail!)
      : ChatDrafts.roomKey(
          widget.kind ?? 'groups',
          '${widget.room?['_id'] ?? ''}',
        );

  void _onDraftChanged() {
    if (_preview || _editingMessage != null) return;
    _draftSaveTimer?.cancel();
    _draftSaveTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(
        ChatDrafts.save(
          _draftKey,
          _text.text,
          title: widget.title,
          image: widget.image,
          isCare: widget.isCare,
        ),
      );
    });
  }

  Future<void> _restoreChatDraft() async {
    if (_preview) return;
    try {
      final draft = (await ChatDrafts.readAll())[_draftKey];
      if (!mounted || draft == null || draft.isEmpty || _text.text.isNotEmpty) {
        return;
      }
      _text.value = TextEditingValue(
        text: draft,
        selection: TextSelection.collapsed(offset: draft.length),
      );
    } catch (_) {
      // Drafts are best-effort local state; chat remains usable if storage fails.
    }
  }

  bool get _visible =>
      mounted &&
      (ModalRoute.of(context)?.isCurrent ?? false) &&
      (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed);
  bool _markingRead = false, _readPending = false;
  late final bool Function(Map<String, dynamic>) _notificationVisible =
      (data) =>
          _visible &&
          (_direct
              ? data['kind'] == 'chat' && data['email'] == widget.recipientEmail
              : data['kind'] == 'room' &&
                    data['roomId'] == widget.room?['_id']);
  Future<void> _markRead() async {
    if (!_visible || _preview) return;
    if (_markingRead) {
      _readPending = true;
      return;
    }
    _markingRead = true;
    try {
      do {
        _readPending = false;
        if (!_direct) {
          final unread = _messages
              .where(
                (message) =>
                    message['senderEmail'] != Session.email &&
                    message['deletedAt'] == null &&
                    !(message['readBy'] is List &&
                        (message['readBy'] as List).contains(Session.email)),
              )
              .toList();
          if (unread.isNotEmpty) {
            final message = unread.last;
            final success = await ChatNotifications.action({
              'kind': 'room',
              'messageId': '${message['_id']}',
              'recipientEmail': Session.email,
            }, 'read');
            if (success) {
              for (final row in unread) {
                row['readBy'] = [...?row['readBy'] as List?, Session.email];
              }
            }
          }
          continue;
        }
        // Persist through HTTP too: seeing history must not depend on a socket
        // having connected, or on a read broadcast reaching the shell socket.
        await CommunityApi.instance.request(
          '/direct/read',
          method: 'PUT',
          body: {'senderEmail': widget.recipientEmail},
        );
        ChatUpdates.instance.notifyChanged();
      } while (_readPending && _visible);
    } catch (_) {
      if (_direct && _visible && _socket?.connected == true) {
        _socket!.emitWithAck(
          'markAllRead',
          {'senderEmail': widget.recipientEmail},
          ack: (result) {
            if (result is Map && result['success'] == true)
              ChatUpdates.instance.notifyChanged();
          },
        );
      }
    } finally {
      _markingRead = false;
    }
  }

  void _receipt(dynamic data, {required bool read, bool single = false}) {
    if (!mounted || data is! Map) return;
    if (!_direct && data['conversationId'] != widget.room?['_id']) return;
    if (_direct &&
        !single &&
        (read ? data['readerEmail'] : data['receiverEmail']) !=
            widget.recipientEmail)
      return;
    final ids = data['messageIds'];
    setState(() {
      for (final message in _messages) {
        if (message['senderEmail'] != Session.email ||
            (_direct && message['receiverEmail'] != widget.recipientEmail))
          continue;
        if (single && '${message['_id']}' != '${data['messageId']}') continue;
        if (ids is List && !ids.contains('${message['_id']}')) continue;
        message['delivered'] = true;
        if (read) message['read'] = true;
      }
    });
    // Supersede any history request that started before this persisted receipt.
    _load();
  }

  bool get _canSend =>
      !_preview &&
      !_recipientUnavailable &&
      !_careBlocked &&
      !_blockedBy &&
      !_careBusy &&
      (_direct ||
          (_permission != 'off' &&
              (_permission != 'admins' || _roomInfo['canManage'] == true)));
  String get _path => _direct
      ? '/direct/messages'
      : '/${widget.kind}/${widget.room!['_id']}/${_preview ? 'preview' : 'messages'}';
  @override
  void initState() {
    super.initState();
    _text.addListener(_onDraftChanged);
    _textFocus.addListener(() {
      if (_textFocus.hasFocus && _emojiPanelOpen && mounted) {
        setState(() => _emojiPanelOpen = false);
      }
    });
    _roomInfo = {...?widget.room};
    ChatNotifications.visibleChats.add(_notificationVisible);
    unawaited(_loadChatOptions());
    _expiryTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _removeExpired();
      if (mounted && (_selectedIds.isNotEmpty || _editingMessage != null))
        _update(() {});
    });
    _permission = '${widget.room?['chatPermission'] ?? 'all'}';
    unawaited(_restoreChatDraft());
    if (widget.kind == 'circles')
      _previewRefresh = Timer.periodic(const Duration(seconds: 15), (_) {
        if (mounted && _visible && _preview && !_joiningHuddle) _load();
      });
    if (widget.kind == 'groups') _refreshGroupInfo();
    WidgetsBinding.instance.addObserver(this);
    _presenceTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_visible) _refreshPresence();
    });
    _load();
    unawaited(_loadScheduled());
    if (_direct) _loadCareStatus();
    if (Session.token.isNotEmpty) {
      _socket = io.io(
        OtpApi.apiBase,
        io.OptionBuilder()
            .setTransports(['websocket'])
            .setAuth({'token': Session.token, 'presence': false})
            .disableAutoConnect()
            .enableForceNew()
            .build(),
      );
      _socket!.onConnect((_) {
        final state = WidgetsBinding.instance.lifecycleState;
        _socket!.emit('setPresence', {
          'active': state == null || state == AppLifecycleState.resumed,
        });
        if (_direct) _loadCareStatus();
        _refreshPresence();
        if (!_direct && !_preview) {
          _socket!.emit('joinConversation', '${widget.room!['_id']}');
        }
        _load();
        unawaited(_loadScheduled());
      });
      if (_direct) {
        _socket!.on('userPresence', _applyPresence);
        _socket!.onDisconnect((_) {
          _presenceRevision++;
          if (mounted)
            setState(() {
              _careOnline = false;
              _presenceAvailable = false;
              _lastSeen = null;
            });
        });
      }
      _socket!.on('receiveMessage', (dynamic message) {
        if (message is! Map) return;
        final relevant = _direct
            ? (message['senderEmail'] == widget.recipientEmail &&
                      message['receiverEmail'] == Session.email) ||
                  (message['receiverEmail'] == widget.recipientEmail &&
                      message['senderEmail'] == Session.email)
            : message['conversationId'] == widget.room!['_id'];
        if (relevant) _load();
      });
      _socket!.on('chatMessagesChanged', (dynamic event) {
        if (event is Map && event['conversationId'] == _conversationKey) {
          if (event['action'] == 'star' || event['action'] == 'edit') {
            _applyMessageChange(Map<String, dynamic>.from(event));
          } else {
            unawaited(_reloadChatActions());
          }
        }
      });
      _socket!.on('blockStatusChanged', (data) {
        if (mounted &&
            _direct &&
            data is Map &&
            data['email'] == widget.recipientEmail) {
          setState(() {
            _careBlocked = data['blocked'] == true;
            _blockedBy = data['blockedBy'] == true;
          });
          _refreshPresence();
        }
      });
      _listenForScheduled(_socket!);
      _socket!.on('messagesDelivered', (data) => _receipt(data, read: false));
      _socket!.on(
        'messageRead',
        (data) => _receipt(data, read: true, single: true),
      );
      _socket!.on('allMessagesRead', (data) => _receipt(data, read: true));
      _socket!.connect();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _socket?.connect();
      if (_socket?.connected == true) {
        _socket!.emit('setPresence', {'active': true});
      }
      _load();
      if (_direct) _loadCareStatus();
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _draftSaveTimer?.cancel();
      if (!_preview && _editingMessage == null) {
        unawaited(
          ChatDrafts.save(
            _draftKey,
            _text.text,
            title: widget.title,
            image: widget.image,
            isCare: widget.isCare,
          ),
        );
      }
      if (_socket?.connected == true) {
        _socket!.emit('setPresence', {'active': false});
      }
      _socket?.disconnect();
    }
  }

  @override
  void didChangeMetrics() {
    if (_editingMessage != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _revealEditedMessage(),
      );
    }
  }

  @override
  void dispose() {
    _draftSaveTimer?.cancel();
    if (!_preview && _editingMessage == null) {
      unawaited(
        ChatDrafts.save(
          _draftKey,
          _text.text,
          title: widget.title,
          image: widget.image,
          isCare: widget.isCare,
        ),
      );
    }
    _presenceTimer?.cancel();
    ChatNotifications.visibleChats.remove(_notificationVisible);
    _searchDebounce?.cancel();
    _searchVersion++;
    _searchText.dispose();
    _searchFocus.dispose();
    _expiryTimer?.cancel();
    _previewRefresh?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    // Disposing emits disconnect synchronously while mounted can still be true.
    // Detach the UI callback before tearing down this screen's socket.
    _socket?.off('disconnect');
    _socket?.dispose();
    _quoteNavigation++;
    _highlightTimer?.cancel();
    _text.removeListener(_onDraftChanged);
    _text.dispose();
    _textFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _historyPath({Map<String, dynamic>? before}) {
    final query = <String, String>{
      if (_direct) 'email': widget.recipientEmail!,
      'limit': '$_pageSize',
      if (before != null) ...{
        'before': messageDate(before)!.toUtc().toIso8601String(),
        'beforeId': '${before['_id']}',
      },
    };
    return '$_path?${Uri(queryParameters: query).query}';
  }

  void _mergeHistory(List<Map<String, dynamic>> rows) {
    final byId = <String, Map<String, dynamic>>{
      for (final message in _messages) '${message['_id']}': message,
      for (final message in rows) '${message['_id']}': message,
    };
    _messages = byId.values.toList()
      ..sort((first, second) {
        final a = messageDate(first);
        final b = messageDate(second);
        final dateOrder = a != null && b != null ? a.compareTo(b) : 0;
        return dateOrder != 0
            ? dateOrder
            : '${first['_id']}'.compareTo('${second['_id']}');
      });
    unawaited(ChatMediaCache.instance.prefetchMessages(_messages));
  }

  Future<void>? _olderRequest;
  Future<void> _loadOlder() {
    if (_olderRequest != null) return _olderRequest!;
    final request = _fetchOlder();
    _olderRequest = request;
    return request.whenComplete(() {
      if (identical(_olderRequest, request)) _olderRequest = null;
    });
  }

  Future<void> _fetchOlder() async {
    if (_loadingOlder || !_hasOlder || _messages.isEmpty) return;
    final epoch = _historyEpoch;
    setState(() {
      _loadingOlder = true;
      _olderError = false;
    });
    try {
      final rows = await CommunityApi.instance.list(
        _historyPath(before: _messages.first),
      );
      if (!mounted || epoch != _historyEpoch) return;
      _autoTranslated.addAll(rows.map((row) => '${row['_id']}'));
      setState(() {
        _hasOlder = rows.length >= _pageSize;
        _mergeHistory(
          rows
              .skip(rows.length > _pageSize ? rows.length - _pageSize : 0)
              .toList(),
        );
      });
    } catch (_) {
      if (mounted && epoch == _historyEpoch) {
        setState(() => _olderError = true);
      }
    } finally {
      if (mounted && epoch == _historyEpoch) {
        setState(() => _loadingOlder = false);
      }
    }
  }

  Future<void> _load({bool replace = false}) async {
    final version = ++_loadVersion;
    try {
      if (_preview) {
        final status = await CommunityApi.instance.request(
          '/circles/${widget.room!['_id']}/membership',
        );
        if (!mounted || version != _loadVersion) return;
        if (status is Map)
          setState(() {
            _roomInfo.addAll(Map<String, dynamic>.from(status));
            _permission = '${status['chatPermission'] ?? _permission}';
          });
        if (!_preview) {
          _socket?.emit('joinConversation', '${widget.room!['_id']}');
          unawaited(_loadChatOptions());
        }
      }
      final page = await CommunityApi.instance.list(_historyPath());
      final hasOlder = page.length >= _pageSize;
      final rows = page.skip(hasOlder ? page.length - _pageSize : 0).toList();
      // Catch up after reconnecting without leaving a gap before loaded history.
      final existingIds = _messages.map((message) => message['_id']).toSet();
      final oldestLoaded = _messages.isEmpty ? null : _messages.first['_id'];
      var nextPage = page;
      while (existingIds.isNotEmpty &&
          nextPage.length >= _pageSize &&
          (replace
              ? !rows.any((message) => message['_id'] == oldestLoaded)
              : !nextPage.any(
                  (message) => existingIds.contains(message['_id']),
                ))) {
        final oldest = rows.first;
        if (messageDate(oldest) == null || oldest['_id'] == null) break;
        nextPage = await CommunityApi.instance.list(
          _historyPath(before: oldest),
        );
        if (!mounted || version != _loadVersion) return;
        final earlier = nextPage
            .skip(nextPage.length > _pageSize ? nextPage.length - _pageSize : 0)
            .toList();
        if (earlier.isEmpty || earlier.first['_id'] == oldest['_id']) break;
        rows.insertAll(0, earlier);
      }
      rows.sort((first, second) {
        final firstDate = messageDate(first);
        final secondDate = messageDate(second);
        return firstDate != null && secondDate != null
            ? firstDate.compareTo(secondDate)
            : 0;
      });
      if (!mounted || version != _loadVersion) return;
      final wasLoading = _loading;
      final nearBottom = !_scroll.hasClients || _scroll.position.pixels < 80;
      final changed =
          rows.length != _messages.length ||
          (rows.isNotEmpty &&
              (_messages.isEmpty || rows.last['_id'] != _messages.last['_id']));
      setState(() {
        if (replace) {
          _messages = [];
          _hasOlder = nextPage.length >= _pageSize;
        } else if (_messages.isEmpty) {
          _hasOlder = hasOlder;
        }
        _mergeHistory(rows);
        _loading = false;
        _loadError = null;
      });
      _autoTranslateMessages();
      WidgetsBinding.instance.addPostFrameCallback((_) => _markRead());
      if (changed && !wasLoading && nearBottom) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scroll.hasClients) {
            _scroll.animateTo(
              0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
            );
          }
        });
      }
    } catch (error) {
      if (mounted && version == _loadVersion) {
        setState(() {
          _loading = false;
          _loadError = userFacingError(error);
        });
      }
    }
  }

  String get _carePath =>
      '/support-conversation?email=${Uri.encodeComponent(widget.recipientEmail!)}';

  Future<void> _loadCareStatus() async {
    try {
      final status = await CommunityApi.instance.request(
        widget.isCare
            ? _carePath
            : '/direct/status?email=${Uri.encodeComponent(widget.recipientEmail!)}',
      );
      if (mounted && status is Map)
        setState(() {
          _recipientUnavailable = false;
          _careBlocked = status['blocked'] == true;
          _blockedBy = status['blockedBy'] == true;
          _careCleared = status['cleared'] == true;
        });
    } catch (error) {
      if (mounted)
        setState(() {
          _loadError = userFacingError(error);
          _recipientUnavailable =
              !widget.isCare &&
              _loadError!.toLowerCase().contains('user not found');
        });
    }
  }

  Future<void> _refreshCare() async {
    await _load();
    await _loadCareStatus();
  }

  Future<void> _openSupportHub() async {
    if (_openingSupportHub) return;
    setState(() => _openingSupportHub = true);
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
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(AppSnackBar(content: Text(userFacingError(error))));
    } finally {
      if (mounted) setState(() => _openingSupportHub = false);
    }
  }

  Future<void> _exitCircle() async {
    if (_careBusy || widget.room == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave huddle?'),
        content: Text(
          'You will leave ${widget.title}. You can join again if the huddle is open.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave huddle', style: TextStyle(color: careRed)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _careBusy = true);
    try {
      await CommunityApi.instance.request(
        '/circles/${widget.room!['_id']}/leave',
        method: 'POST',
      );
      if (mounted) Navigator.of(context).pop();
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
      if (mounted) setState(() => _careBusy = false);
    }
  }

  Future<void> _careAction({required bool clear}) async {
    if (_careBusy || _sending || _uploadingAttachment) return;
    final contactName = widget.isCare
        ? SupportHubRepository.instance.name
        : widget.title;
    final action = clear
        ? 'Clear Chat'
        : _careBlocked
        ? 'Unblock'
        : 'Block';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(clear ? 'Clear Chat?' : '$action $contactName?'),
        content: Text(
          clear
              ? widget.isCare
                    ? 'Messages will be cleared only for you. $contactName will keep its copy.'
                    : 'Messages will be cleared only for you. $contactName will still have this chat.'
              : _careBlocked
              ? 'You can send and receive messages with $contactName again.'
              : 'You will stop receiving messages from $contactName. They will see that you blocked them. You can unblock them from this chat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action, style: const TextStyle(color: careRed)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _careBusy = true);
    try {
      final result = await CommunityApi.instance.request(
        widget.isCare
            ? _carePath
            : clear
            ? '/direct/messages?email=${Uri.encodeComponent(widget.recipientEmail!)}'
            : '/direct/block?email=${Uri.encodeComponent(widget.recipientEmail!)}',
        method: clear ? 'DELETE' : 'PUT',
        body: clear ? null : {'blocked': !_careBlocked},
      );
      if (!mounted) return;
      setState(() {
        if (clear) {
          ++_loadVersion;
          _messages = [];
          ++_historyEpoch;
          _hasOlder = false;
          _loadingOlder = false;
          _olderError = false;
          _careCleared = true;
        } else {
          _careBlocked = result['blocked'] == true;
          _blockedBy = result['blockedBy'] == true;
        }
      });
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBar(
            tone: AppSnackBarTone.error,
            content: Text(userFacingError(error)),
          ),
        );
    } finally {
      if (mounted) setState(() => _careBusy = false);
    }
  }

  Future<void> _confirmReplySupport(Map<String, dynamic>? reply) async {
    if (reply != null && !_replySupportConfirmed) {
      Object? features;
      try {
        features = await CommunityApi.instance.request('/message-features');
      } catch (_) {
        throw Exception(
          'Reply is currently unavailable. Your message has not been sent. Please try again later.',
        );
      }
      if (features is! Map || features['replies'] != true) {
        throw Exception(
          'Reply is currently unavailable. Your message has not been sent. Please try again later.',
        );
      }
      _replySupportConfirmed = true;
    }
  }

  Future<void> _send() async {
    if (_editingMessage != null) {
      await _saveInlineEdit();
      return;
    }
    final text = _text.text.trim();
    final attachment = _attachmentDraft;
    final reply = _replyTo;
    if ((text.isEmpty && attachment == null) ||
        _sending ||
        _uploadingAttachment ||
        !_canSend) {
      return;
    }
    setState(() => _sending = true);
    try {
      await _confirmReplySupport(reply);
      await CommunityApi.instance.request(
        _path,
        method: 'POST',
        body: {
          'content': text,
          if (reply != null) 'replyToId': '${reply['_id']}',
          if (_direct) 'email': widget.recipientEmail,
          if (attachment != null) ...{
            'attachmentUrl': attachment['url'],
            'attachmentName': attachment['name'],
            'attachmentType': attachment['type'],
            if (attachment['thumbnail'] != null)
              'attachmentThumbnail': attachment['thumbnail'],
            for (final field in [
              'attachmentWidth',
              'attachmentHeight',
              'attachmentPreview',
            ])
              if (attachment[field] != null) field: attachment[field],
          },
        },
      );
      if (mounted) {
        if (_text.text.trim() == text) _text.clear();
        if (_attachmentDraft == attachment) _attachmentDraft = null;
        if (identical(_replyTo, reply)) _replyTo = null;
        await _load();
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
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _uploadPicked(Map<String, dynamic> picked) async {
    final type = '${picked['type'] ?? ''}';
    if (type.startsWith('image/') || type.startsWith('video/')) {
      await _previewMedia([picked]);
      return;
    }
    setState(() => _uploadingAttachment = true);
    try {
      final uploaded = await CommunityApi.instance.uploadAttachment(picked);
      if (mounted) setState(() => _attachmentDraft = uploaded);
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
      if (mounted) setState(() => _uploadingAttachment = false);
    }
  }

  Future<List<Map<String, dynamic>>> _pickGalleryMedia({int limit = 30}) async {
    final files = await ImagePicker().pickMultipleMedia(limit: limit);
    const types = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'gif': 'image/gif',
      'heic': 'image/heic',
      'avif': 'image/avif',
      'mp4': 'video/mp4',
      'mov': 'video/quicktime',
      'webm': 'video/webm',
    };
    return files
        .map(
          (file) => <String, dynamic>{
            'path': file.path,
            'name': file.name,
            'type':
                file.mimeType ??
                types[file.name.split('.').last.toLowerCase()] ??
                'application/octet-stream',
          },
        )
        .toList();
  }

  Future<void> _previewMedia(List<Map<String, dynamic>> items) async {
    if (!mounted ||
        items.isEmpty ||
        _mediaPreviewOpen ||
        _editingMessage != null ||
        !_canSend)
      return;
    _mediaPreviewOpen = true;
    final reply = _replyTo;
    final draftText = _text.text;
    var replied = false;
    try {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => ChatMediaPreviewScreen(
            items: items,
            recipient: widget.title,
            initialCaption: draftText,
            addMedia: (limit) => _pickGalleryMedia(limit: limit),
            upload: CommunityApi.instance.uploadAttachment,
            deliver: (attachment, caption) async {
              if (!mounted || !_canSend)
                throw Exception(
                  'You cannot send to this conversation right now.',
                );
              final quote = replied ? null : reply;
              await _confirmReplySupport(quote);
              await CommunityApi.instance.request(
                _path,
                method: 'POST',
                body: {
                  'content': caption,
                  if (_direct) 'email': widget.recipientEmail,
                  if (quote != null) 'replyToId': '${quote['_id']}',
                  'attachmentUrl': attachment['url'],
                  'attachmentName': attachment['name'],
                  'attachmentType': attachment['type'],
                  if (attachment['thumbnail'] != null)
                    'attachmentThumbnail': attachment['thumbnail'],
                  for (final field in [
                    'attachmentWidth',
                    'attachmentHeight',
                    'attachmentPreview',
                  ])
                    if (attachment[field] != null) field: attachment[field],
                },
              );
              replied = true;
              if (mounted)
                setState(() {
                  if (_text.text == draftText) _text.clear();
                  if (identical(_replyTo, reply)) _replyTo = null;
                });
            },
          ),
        ),
      );
    } finally {
      _mediaPreviewOpen = false;
      if (mounted) await _load();
    }
  }

  Future<void> _pickCamera() async {
    if (_editingMessage != null) return;
    if (_uploadingAttachment || _sending) return;
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (file == null || !mounted) return;
      final extension = file.name.split('.').last.toLowerCase();
      const types = {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
      };
      await _uploadPicked({
        'path': file.path,
        'name': file.name,
        'type': types[extension] ?? 'image/jpeg',
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBar(
            tone: AppSnackBarTone.error,
            content: Text(userFacingError(error)),
          ),
        );
      }
    }
  }

  Future<void> _pickAttachment() async {
    if (_editingMessage != null) return;
    if (_uploadingAttachment || _sending) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final choice = await showModalBottomSheet<ChatAttachmentChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => ChatAttachmentSheet(
        onAction: (action) => Navigator.pop(sheetContext, action),
      ),
    );
    if (!mounted ||
        choice == null ||
        _editingMessage != null ||
        _sending ||
        _uploadingAttachment)
      return;
    if (choice == ChatAttachmentChoice.camera) return _pickCamera();
    try {
      if (choice == ChatAttachmentChoice.gallery) {
        final files = await _pickGalleryMedia();
        if (files.isNotEmpty && mounted) await _previewMedia(files);
        return;
      }
      if (choice == ChatAttachmentChoice.audio) {
        final picked = await _appLinks.invokeMapMethod<String, dynamic>(
          'pickChatAudio',
        );
        if (picked == null || !mounted) return;
        await _uploadPicked(picked);
        return;
      }
      final picked = await _appLinks.invokeMapMethod<String, dynamic>(
        'pickChatAttachment',
      );
      if (picked == null || !mounted) return;
      await _uploadPicked(picked);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBar(
            tone: AppSnackBarTone.error,
            content: Text(userFacingError(error)),
          ),
        );
      }
    }
  }

  void _insertEmoji(String emoji) {
    final selection = _text.selection;
    final start = selection.isValid ? selection.start : _text.text.length;
    final end = selection.isValid ? selection.end : start;
    final next = _text.text.replaceRange(start, end, emoji);
    _text.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
    setState(() {
      _recentEmojis.remove(emoji);
      _recentEmojis.insert(0, emoji);
      if (_recentEmojis.length > 24) _recentEmojis.removeLast();
    });
  }

  void _deleteEmojiCharacter() {
    final text = _text.text;
    var selection = _text.selection;
    if (!selection.isValid) {
      selection = TextSelection.collapsed(offset: text.length);
    }
    if (selection.start != selection.end) {
      _text.value = TextEditingValue(
        text: text.replaceRange(selection.start, selection.end, ''),
        selection: TextSelection.collapsed(offset: selection.start),
      );
      return;
    }

    var start = selection.start;
    if (start <= 0) return;

    var end = start;
    while (start > 0) {
      final previous = text.codeUnitAt(start - 1);
      if (previous >= 0xDC00 && previous <= 0xDFFF) {
        start--;
        if (start > 0) start--;
      } else if (previous == 0xFE0F ||
          previous == 0xFE0E ||
          (previous >= 0x1F3FB && previous <= 0x1F3FF)) {
        start--;
        if (start > 0 &&
            text.codeUnitAt(start - 1) >= 0xDC00 &&
            text.codeUnitAt(start - 1) <= 0xDFFF) {
          start--;
          if (start > 0) start--;
        }
      } else if (previous == 0x200D) {
        start--;
        if (start > 0) {
          final low = text.codeUnitAt(start - 1);
          if (low >= 0xDC00 && low <= 0xDFFF) {
            start--;
            if (start > 0) start--;
          } else {
            start--;
          }
        }
      } else {
        start--;
      }
      break;
    }

    _text.value = TextEditingValue(
      text: text.replaceRange(start, end, ''),
      selection: TextSelection.collapsed(offset: start),
    );
  }

  void _chooseEmoji() {
    if (_emojiPanelOpen) {
      setState(() => _emojiPanelOpen = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _textFocus.requestFocus();
      });
      return;
    }
    _textFocus.unfocus();
    setState(() => _emojiPanelOpen = true);
  }

  Widget _emojiPanel() {
    const categories = <IconData>[
      Icons.history_rounded,
      Icons.sentiment_satisfied_alt_outlined,
      Icons.campaign_outlined,
      Icons.grid_view_rounded,
      Icons.pets_outlined,
      Icons.directions_car_outlined,
      Icons.sports_soccer_outlined,
    ];
    const emojiGroups = <List<String>>[
      [],
      [
        '😀',
        '😂',
        '😍',
        '🥳',
        '😎',
        '🤩',
        '😊',
        '😉',
        '😁',
        '😄',
        '😅',
        '🤣',
        '🙂',
        '🙃',
        '🥰',
        '😘',
        '😗',
        '😙',
        '😚',
        '😋',
        '😛',
        '😝',
        '🤪',
        '🤑',
        '🤗',
        '🤭',
        '🤫',
        '🤔',
        '🤐',
        '🤨',
        '😐',
        '😑',
        '😶',
        '😏',
        '😬',
        '😮',
        '🥺',
        '😟',
        '🙁',
        '☹️',
        '😣',
        '😢',
        '😭',
        '😤',
        '😡',
        '🤬',
        '😠',
        '😳',
        '🥵',
        '🥶',
        '😱',
        '😨',
        '😰',
        '😥',
        '😓',
        '😴',
        '🤤',
        '😇',
        '🫠',
        '🤓',
        '🥸',
        '😈',
        '👿',
        '👻',
        '👽',
        '🤖',
      ],
      [
        '👍',
        '👎',
        '👏',
        '🙌',
        '🫶',
        '🤝',
        '🙏',
        '💪',
        '👋',
        '🤚',
        '✋',
        '🖐️',
        '👌',
        '🤌',
        '🤏',
        '✌️',
        '🤞',
        '🤟',
        '🫰',
        '🤘',
        '👈',
        '👉',
        '👆',
        '👇',
        '☝️',
        '✍️',
        '💃',
        '🕺',
        '🧑',
        '👩',
        '👨',
        '👶',
        '👦',
        '👧',
        '🧑‍🦰',
      ],
      [
        '❤️',
        '🧡',
        '💛',
        '💚',
        '💙',
        '💜',
        '🖤',
        '🤍',
        '💯',
        '✅',
        '⭐',
        '🔥',
        '💥',
        '💫',
        '✨',
        '⚡',
        '🎉',
        '🎊',
        '🎂',
        '🎁',
        '🎈',
        '🎆',
        '🎇',
        '💌',
        '💕',
        '💞',
        '💓',
        '💗',
        '💖',
        '💘',
        '💝',
        '☀️',
        '🌙',
        '🌟',
        '🌈',
        '☕',
        '🍀',
        '♻️',
        '©️',
        '™️',
        'ℹ️',
        '❗',
        '❓',
        '‼️',
        '⁉️',
        '⭕',
        '🔴',
        '🟠',
        '🟡',
        '🟢',
        '🔵',
        '🟣',
        '⚫',
        '⚪',
      ],
      [
        '🐶',
        '🐱',
        '🐭',
        '🐹',
        '🐰',
        '🦊',
        '🐻',
        '🐼',
        '🐨',
        '🐯',
        '🦁',
        '🐮',
        '🐸',
        '🐵',
        '🐔',
        '🐧',
        '🐦',
        '🐤',
        '🦆',
        '🦅',
        '🦉',
        '🦇',
        '🐺',
        '🐗',
        '🐴',
        '🦄',
        '🐝',
        '🐛',
        '🦋',
        '🐌',
        '🐞',
        '🐜',
        '🪲',
        '🪳',
        '🦟',
        '🦗',
        '🕷️',
        '🦂',
        '🐢',
        '🐍',
        '🦎',
        '🦖',
        '🦕',
        '🐙',
        '🦑',
        '🦐',
        '🦞',
        '🦀',
        '🐡',
        '🐠',
        '🐟',
        '🐬',
        '🐳',
        '🐋',
        '🦈',
        '🐊',
        '🐅',
        '🐆',
        '🦓',
        '🦒',
        '🦏',
        '🐘',
        '🦛',
        '🐪',
        '🐫',
      ],
      [
        '🚗',
        '🚕',
        '🚌',
        '🚓',
        '🚑',
        '🚒',
        '🚚',
        '🚛',
        '🚜',
        '🏎️',
        '🏍️',
        '🛵',
        '🚲',
        '🛴',
        '🛹',
        '🚂',
        '🚆',
        '🚇',
        '🚊',
        '🚉',
        '🚝',
        '🚄',
        '🚅',
        '🚈',
        '🚞',
        '🚁',
        '✈️',
        '🛫',
        '🛬',
        '🚀',
        '🛸',
        '⛵',
        '🚢',
        '⛴️',
        '🗺️',
        '🏠',
        '🏡',
        '🏢',
        '🏣',
        '🏨',
        '🏥',
        '🏦',
        '🏫',
        '🏰',
      ],
      [
        '⚽',
        '🏆',
        '🥇',
        '🥈',
        '🥉',
        '🏀',
        '🏈',
        '🏉',
        '🎾',
        '🏐',
        '🏓',
        '🏸',
        '🥊',
        '🥋',
        '🎯',
        '🏋️',
        '🏋️‍♀️',
        '🏋️‍♂️',
        '🤸',
        '🤼',
        '🤽',
        '🤾',
        '⛳',
        '🏌️',
        '🏄',
        '🏊',
        '🚴',
        '🚵',
        '🛹',
        '🎮',
        '🎲',
        '🧩',
        '♟️',
        '🎳',
        '⛸️',
        '🥌',
        '🏹',
        '🥏',
      ],
    ];
    final emojis = _emojiCategory == 0
        ? _recentEmojis
        : emojiGroups[_emojiCategory];

    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: Container(
        height: 272,
        width: double.infinity,
        decoration: const BoxDecoration(
          color: Color(0xFFF7F7F7),
          border: Border(top: BorderSide(color: Color(0xFFE5E5E5))),
        ),
        child: Column(
          children: [
            Container(
              height: 52,
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: Color(0xFFE5E5E5))),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 8),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (var index = 0; index < categories.length; index++)
                          InkWell(
                            key: ValueKey('emoji-category-$index'),
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => setState(() => _emojiCategory = index),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 10,
                              ),
                              child: Icon(
                                categories[index],
                                size: 24,
                                color: _emojiCategory == index
                                    ? authRed
                                    : const Color(0xFF69727D),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    onPressed: _deleteEmojiCharacter,
                    icon: const Icon(
                      Icons.backspace_outlined,
                      color: Color(0xFF69727D),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: emojis.isEmpty
                  ? const Center(
                      child: Text(
                        'No recent emojis',
                        style: TextStyle(
                          color: Color(0xFF69727D),
                          fontSize: 15,
                        ),
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 8,
                            mainAxisSpacing: 6,
                            crossAxisSpacing: 4,
                          ),
                      itemCount: emojis.length,
                      itemBuilder: (context, index) => InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _insertEmoji(emojis[index]),
                        child: Center(
                          child: Text(
                            emojis[index],
                            style: const TextStyle(
                              fontSize: 28,
                              fontFamilyFallback: [
                                'Noto Color Emoji',
                                'Apple Color Emoji',
                                'Segoe UI Emoji',
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _settings() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => ChatSettingsScreen(
          kind: widget.kind,
          room: widget.kind == 'groups' ? _roomInfo : widget.room,
        ),
      ),
    );
    if (mounted && result != null) {
      if (result['deleted'] == true) {
        Navigator.of(context).pop(result);
      } else {
        setState(() {
          _permission = '${result['chatPermission'] ?? 'all'}';
          _roomInfo.addAll(result);
          if (widget.kind == 'groups') {
            _roomInfo['canInvite'] =
                _roomInfo['canManage'] == true ||
                result['allowMemberInvites'] == true;
          }
        });
      }
    }
  }

  Future<void> _refreshGroupInfo() async {
    if (widget.kind != 'groups' || widget.room == null) return;
    try {
      final data = await CommunityApi.instance.request(
        '/groups/${widget.room!['_id']}/info',
      );
      if (mounted && data is Map)
        setState(() {
          _roomInfo = Map<String, dynamic>.from(data);
          _permission = '${data['chatPermission'] ?? _permission}';
        });
    } catch (_) {
      /* Existing message history can still render while info retries. */
    }
  }

  Future<void> _openContactInfo() async {
    final email = widget.recipientEmail;
    if (email == null || widget.isCare) return;
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => ContactInfoScreen(
          email: email,
          name: widget.title,
          image: widget.image,
          disappearSeconds:
              (_chatOptions['disappearSeconds'] as num?)?.toInt() ?? 0,
          blocked: _careBlocked,
        ),
      ),
    );
    if (!mounted) return;
    final action = result?['action'];
    if (action == 'block' || action == 'clear') {
      unawaited(_careAction(clear: action == 'clear'));
    } else if (action is String) {
      _chatMenuAction(action);
    }
  }

  // Tapping a sender's name in a group or huddle opens their profile.
  bool _openingSender = false;
  Future<void> _openSenderProfile(String email) async {
    if (_openingSender || email.isEmpty) return;
    _openingSender = true;
    try {
      final data = await CommunityApi.instance.request(
        '/direct/contact?${Uri(queryParameters: {'email': email}).query}',
      );
      final id = data is Map && data['person'] is Map
          ? '${(data['person'] as Map)['_id'] ?? ''}'
          : '';
      if (!mounted) return;
      if (id.isEmpty) throw StateError('missing id');
      await openUserProfile(context, id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            AppSnackBar(
              tone: AppSnackBarTone.info,
              content: const Text('This profile is not available.'),
            ),
          );
      }
    } finally {
      _openingSender = false;
    }
  }

  Future<void> _openGroupInfo() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) =>
            GroupInfoScreen(groupId: '${widget.room!['_id']}', fromChat: true),
      ),
    );
    if (!mounted) return;
    if (result?['left'] == true || result?['deleted'] == true) {
      Navigator.pop(context, result);
      return;
    }
    // Search, media, starred, theme and translate are chat features.
    final action = result?['action'];
    if (action is String) _chatMenuAction(action);
    await _refreshGroupInfo();
  }

  Widget? _attachment(Map<String, dynamic> message) {
    final sharedPostId = '${message['sharedPostId'] ?? ''}';
    if (sharedPostId.isNotEmpty) {
      return ChatPostPreview(
        key: ValueKey('shared-message-${message['_id']}'),
        postId: sharedPostId,
        preview: Map<String, dynamic>.from(message['sharedPost'] as Map? ?? {}),
      );
    }
    final raw = '${message['attachmentUrl'] ?? message['image'] ?? ''}';
    if (raw.isEmpty) return null;
    final url = raw.startsWith('/') ? '${OtpApi.apiBase}$raw' : raw;
    final type = '${message['attachmentType'] ?? ''}';
    final name = '${message['attachmentName'] ?? 'Attachment'}';
    final image =
        type.startsWith('image/') || (type.isEmpty && message['image'] != null);
    if (image) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: ChatMediaImage(
            url: url,
            thumbnail: '${message['attachmentThumbnail'] ?? ''}',
            mediaWidth: (message['attachmentWidth'] as num?)?.toDouble(),
            mediaHeight: (message['attachmentHeight'] as num?)?.toDouble(),
            preview: '${message['attachmentPreview'] ?? ''}',
            openOnTap: true,
          ),
        ),
      );
    }
    if (type == 'group_invite' || type == 'group_added') {
      final groupName = name.isNotEmpty ? name : 'Group';
      final groupId = raw.replaceFirst('/groups/', '');
      final own = message['senderEmail'] == Session.email;
      return Container(
        constraints: const BoxConstraints(maxWidth: 240),
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: own
              ? Colors.white.withValues(alpha: .9)
              : const Color(0xFFFFF1F0),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: authRed.withValues(alpha: .3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: authRed.withValues(alpha: .15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.group_add, color: authRed, size: 18),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    type == 'group_added'
                        ? 'Added to group'
                        : 'Group invitation',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: authRed,
                      letterSpacing: .3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              groupName,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF111827),
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            GroupInvitationActions(
              key: ValueKey('invite-actions-${message['_id']}'),
              groupId: groupId,
              groupName: groupName,
              sentByMe: own,
              wasAdded: type == 'group_added',
            ),
          ],
        ),
      );
    }
    return ChatFileAttachment(
      url: url,
      name: name,
      mime: type,
      thumbnail: '${message['attachmentThumbnail'] ?? ''}',
      mediaWidth: (message['attachmentWidth'] as num?)?.toDouble(),
      mediaHeight: (message['attachmentHeight'] as num?)?.toDouble(),
      preview: '${message['attachmentPreview'] ?? ''}',
    );
  }

  void _beginReply(Map<String, dynamic> message) {
    if (_editingMessage != null) return;
    if (!_canSend || message['_id'] == null) return;
    setState(() => _replyTo = message);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_replyTo, message) && _editingMessage == null) {
        _textFocus.requestFocus();
      }
    });
  }

  void _messageOptions(Map<String, dynamic> message) => _toggleMessage(message);

  Future<void> _jumpToOriginal(
    Map<String, dynamic> quote, {
    bool highlight = true,
  }) async {
    final id = '${quote['messageId'] ?? quote['_id'] ?? ''}';
    if (id.isEmpty) return;
    final navigation = ++_quoteNavigation;
    _textFocus.unfocus();
    bool current() => mounted && navigation == _quoteNavigation;
    bool hasMessage() =>
        _messages.any((message) => '${message['_id'] ?? message['id']}' == id);
    while (current() && !hasMessage() && _hasOlder) {
      final oldest = _messages.isEmpty ? null : _messages.first['_id'];
      await _loadOlder();
      if (!mounted || navigation != _quoteNavigation) return;
      if (_olderError) {
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBar(
            tone: AppSnackBarTone.error,
            content: const Text('Could not load the original message.'),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => _jumpToOriginal(quote),
            ),
          ),
        );
        return;
      }
      if (_messages.isEmpty || _messages.first['_id'] == oldest) break;
    }
    if (!mounted || navigation != _quoteNavigation) return;
    if (!hasMessage()) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppSnackBar(
          tone: AppSnackBarTone.info,
          content: Text('The original message is no longer available.'),
        ),
      );
      return;
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || navigation != _quoteNavigation || !_scroll.hasClients)
      return;
    // Messages are lazy and variable-height. Walk toward the target until its
    // row is built, then use its actual layout to center it precisely.
    for (
      var attempt = 0;
      current() && attempt < _messages.length + 4;
      attempt++
    ) {
      final anchor = _anchorFor(id)?.currentContext;
      if (anchor != null && anchor.mounted) {
        await Scrollable.ensureVisible(
          anchor,
          alignment: .5,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOut,
        );
        if (!mounted || navigation != _quoteNavigation) return;
        _highlightTimer?.cancel();
        setState(() => _highlightedMessage = highlight ? id : null);
        if (highlight)
          _highlightTimer = Timer(const Duration(milliseconds: 1400), () {
            if (mounted && _highlightedMessage == id) {
              setState(() => _highlightedMessage = null);
            }
          });
        return;
      }
      final targetIndex = _messages.indexWhere(
        (message) => '${message['_id'] ?? message['id']}' == id,
      );
      final builtIndices = <int>[
        for (var i = 0; i < _messages.length; i++)
          if (_anchorFor('${_messages[i]['_id'] ?? _messages[i]['id']}')
                  ?.currentContext !=
              null)
            i,
      ];
      final towardOlder =
          builtIndices.isEmpty || targetIndex < builtIndices.first;
      final position = _scroll.position;
      final step = position.viewportDimension * .8;
      final next = (position.pixels + (towardOlder ? step : -step)).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if ((next - position.pixels).abs() < .5) break;
      _scroll.jumpTo(next);
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  /// Album members share the anchor of the album's last photo.
  GlobalKey? _anchorFor(String id) => _messageAnchors[_anchorIds[id] ?? id];

  void _toggleGroup(List<Map<String, dynamic>> group) {
    if (group.length == 1) return _toggleMessage(group.single);
    if (_actionBusy || _editingMessage != null) return;
    final ids = [
      for (final message in group) '${message['_id'] ?? message['id'] ?? ''}',
    ].where((id) => id.isNotEmpty).toList();
    if (ids.isEmpty) return;
    _textFocus.unfocus();
    setState(() {
      if (ids.every(_selectedIds.contains)) {
        _selectedIds.removeAll(ids);
      } else {
        for (final id in ids) {
          if (_selectedIds.length >= 30) break;
          _selectedIds.add(id);
        }
      }
    });
  }

  Widget _replyGesture(
    Map<String, dynamic> message,
    Widget child, {
    List<Map<String, dynamic>>? group,
  }) {
    final id = '${message['_id'] ?? message['id']}';
    if (_preview)
      return KeyedSubtree(
        key: _messageAnchors.putIfAbsent(id, () => GlobalKey()),
        child: child,
      );
    final ids = group == null
        ? {id}
        : {for (final item in group) '${item['_id'] ?? item['id']}'};
    return KeyedSubtree(
      key: _messageAnchors.putIfAbsent(id, () => GlobalKey()),
      child: AnimatedContainer(
        key: ValueKey('message-highlight-$id'),
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color:
              ids.any(_selectedIds.contains) ||
                  ids.contains(_highlightedMessage)
              ? const Color(0x33900F32)
              : _searching && ids.contains(_currentSearchId)
              ? const Color(0x44F4C84B)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ChatReplyGesture(
          messageId: id,
          onTap: _selectedIds.isEmpty
              ? null
              : () => group == null
                    ? _toggleMessage(message)
                    : _toggleGroup(group),
          onReply:
              !_searching &&
                  _editingMessage == null &&
                  _selectedIds.isEmpty &&
                  _canSend &&
                  message['_id'] != null &&
                  message['deletedAt'] == null
              ? () => _beginReply(message)
              : null,
          onLongPress: () {
            if (_editingMessage != null) return;
            if (_searching) _closeChatSearch();
            if (group != null && group.length > 1) return _toggleGroup(group);
            _messageOptions(message);
          },
          child: AbsorbPointer(
            absorbing: _selectedIds.isNotEmpty || _editingMessage != null,
            child: Opacity(
              opacity:
                  _editingMessage != null && '${_editingMessage!['_id']}' != id
                  ? .35
                  : 1,
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  Widget? _attachmentsWithReply(Map<String, dynamic> message) {
    if (message['deletedAt'] != null) return null;
    final attachment = _attachment(message);
    final id = '${message['_id'] ?? message['id']}';
    final translated = _translations[id];
    final indicators =
        message['pinnedAt'] != null || message['forwarded'] == true;
    if (message['replyTo'] is! Map && translated == null && !indicators)
      return attachment;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (indicators)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (message['forwarded'] == true)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: Text(
                      '↪ Forwarded',
                      style: TextStyle(color: authMuted, fontSize: 11),
                    ),
                  ),
                if (message['pinnedAt'] != null)
                  const Icon(
                    Icons.push_pin_rounded,
                    size: 13,
                    color: authMuted,
                  ),
              ],
            ),
          ),
        if (message['replyTo'] is Map)
          ChatReplyPreview(
            message: Map<String, dynamic>.from(message['replyTo'] as Map),
            onTap: () => _jumpToOriginal(
              Map<String, dynamic>.from(message['replyTo'] as Map),
            ),
          ),
        if (attachment != null) attachment,
        if (translated != null)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F3F7),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Translation',
                      style: TextStyle(color: authMuted, fontSize: 11),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      key: ValueKey('hide-translation-$id'),
                      onPressed: () => _hideTranslation(id),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'Show original',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
                Text(translated, style: const TextStyle(fontSize: 14)),
              ],
            ),
          ),
      ],
    );
  }

  /// A single photo or an album drawn edge to edge in its bubble, or null when
  /// the message needs the regular layout (reply, forward, pin, translation).
  Widget? _mediaLeading(List<Map<String, dynamic>> group) {
    final first = group.first;
    final last = group.last;
    if (!chatMessageIsPhoto(last)) return null;
    if (group.length == 1 &&
        _translations.containsKey('${first['_id'] ?? first['id']}'))
      return null;
    final photos = ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: group.length == 1
          ? ChatMediaImage(
              url: chatPhotoUrl(first),
              thumbnail: '${first['attachmentThumbnail'] ?? ''}',
              mediaWidth: (first['attachmentWidth'] as num?)?.toDouble(),
              mediaHeight: (first['attachmentHeight'] as num?)?.toDouble(),
              preview: '${first['attachmentPreview'] ?? ''}',
              width: chatMediaWidth,
              openOnTap: true,
            )
          : ChatMediaGrid(messages: group),
    );
    final forwarded = first['forwarded'] == true;
    final pinned = last['pinnedAt'] != null;
    final quote = first['replyTo'] is Map
        ? Map<String, dynamic>.from(first['replyTo'] as Map)
        : null;
    if (!forwarded && !pinned && quote == null) return photos;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (forwarded || pinned)
          Padding(
            padding: const EdgeInsets.fromLTRB(7, 3, 7, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (forwarded) ...[
                  const Icon(
                    Icons.shortcut_rounded,
                    size: 15,
                    color: authMuted,
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'Forwarded',
                    style: TextStyle(
                      color: authMuted,
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                if (forwarded && pinned) const SizedBox(width: 8),
                if (pinned)
                  const Icon(
                    Icons.push_pin_rounded,
                    size: 13,
                    color: authMuted,
                  ),
              ],
            ),
          ),
        if (quote != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 2),
            child: ChatReplyPreview(
              message: quote,
              onTap: () => _jumpToOriginal(quote),
            ),
          ),
        photos,
      ],
    );
  }

  Widget _messageBubble(List<Map<String, dynamic>> group) {
    final message = group.last;
    final own = message['senderEmail'] == Session.email;
    final media = message['deletedAt'] == null ? _mediaLeading(group) : null;
    // Without a caption the ticks sit on the photo, so they are drawn white.
    final onPhoto =
        media != null && '${message['content'] ?? ''}'.trim().isEmpty;
    return _replyGesture(
      message,
      group: group.length > 1 ? group : null,
      _senderMessage(
        message,
        ChatMessageBubble(
          key: ValueKey('chat-message-${message['_id'] ?? message['id']}'),
          mediaWidth: media == null ? null : chatMediaWidth,
          own: own,
          deleted: message['deletedAt'] != null,
          starred: message['starred'] == true && message['deletedAt'] == null,
          edited: message['editedAt'] != null && message['deletedAt'] == null,
          searchQuery: _searching ? _searchText.text.trim() : '',
          text: message['deletedAt'] != null
              ? 'This message was deleted'
              : '${message['content'] ?? ''}',
          author: !_direct && !own
              ? '${message['senderName'] ?? 'Highlander'}'
              : null,
          onAuthorTap:
              !_direct &&
                  !own &&
                  _selectedIds.isEmpty &&
                  '${message['senderEmail'] ?? ''}'.isNotEmpty
              ? () => _openSenderProfile('${message['senderEmail']}')
              : null,
          leading: media ?? _attachmentsWithReply(message),
          time: messageTimeLabel(message),
          status: own && (_direct || message['recipientEmails'] is List)
              ? Icon(
                  message['read'] == true || message['delivered'] == true
                      ? Icons.done_all
                      : Icons.done,
                  key: ValueKey('message-status-${message['_id']}'),
                  semanticLabel: message['read'] == true
                      ? 'Read'
                      : message['delivered'] == true
                      ? 'Delivered'
                      : 'Sent',
                  size: 14,
                  color: message['read'] == true
                      ? const Color(0xFF168BD2)
                      : onPhoto
                      ? Colors.white
                      : const Color(0xFF83808A),
                  shadows: onPhoto
                      ? const [Shadow(color: Color(0x99000000), blurRadius: 3)]
                      : null,
                )
              : null,
        ),
      ),
    );
  }

  Widget _senderMessage(Map<String, dynamic> message, Widget bubble) {
    if (widget.kind != 'circles' || message['senderEmail'] == Session.email)
      return bubble;
    final email = '${message['senderEmail'] ?? ''}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5, right: 8),
          child: GestureDetector(
            onTap: email.isEmpty ? null : () => _openSenderProfile(email),
            child: UserAvatar(
              email: email,
              viewPhotoOnTap: false,
              userId: '${message['senderId'] ?? ''}',
              name: '${message['senderName'] ?? 'Highlander'}',
              image: '${message['senderImage'] ?? ''}',
              radius: 18,
              backgroundColor: clubCloud,
              foregroundColor: clubRed,
            ),
          ),
        ),
        Expanded(child: bubble),
      ],
    );
  }

  Future<void> _joinHuddle() async {
    if (_joiningHuddle || !_preview || _roomInfo['membership'] == 'pending')
      return;
    setState(() => _joiningHuddle = true);
    _loadVersion++;
    try {
      final result = await CommunityApi.instance.request(
        '/circles/${widget.room!['_id']}/join',
        method: 'POST',
      );
      if (!mounted) return;
      setState(
        () => _roomInfo['membership'] =
            result is Map && result['status'] == 'active'
            ? 'active'
            : 'pending',
      );
      if (!_preview) {
        _socket?.emit('joinConversation', '${widget.room!['_id']}');
        await _loadChatOptions();
      }
      await _load(replace: true);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBar(
            tone: AppSnackBarTone.error,
            content: Text(userFacingError(error)),
          ),
        );
    } finally {
      if (mounted) setState(() => _joiningHuddle = false);
    }
  }

  Future<void> _cancelHuddleRequest() async {
    if (_joiningHuddle || !_preview || _roomInfo['membership'] != 'pending') {
      return;
    }
    setState(() => _joiningHuddle = true);
    _loadVersion++;
    try {
      await CommunityApi.instance.request(
        '/circles/${widget.room!['_id']}/leave',
        method: 'POST',
      );
      if (!mounted) return;
      setState(() => _roomInfo['membership'] = null);
      await _load(replace: true);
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
      if (mounted) setState(() => _joiningHuddle = false);
    }
  }

  Widget _joinHuddlePanel() => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: FilledButton.icon(
        key: const ValueKey('huddle-join'),
        style: authButtonStyle(),
        onPressed: _joiningHuddle
            ? null
            : _roomInfo['membership'] == 'pending'
            ? _cancelHuddleRequest
            : _joinHuddle,
        icon: Icon(
          _joiningHuddle
              ? Icons.hourglass_top_rounded
              : _roomInfo['membership'] == 'pending'
              ? Icons.close_rounded
              : Icons.login_rounded,
        ),
        label: Text(
          _roomInfo['membership'] == 'pending'
              ? (_joiningHuddle ? 'Canceling request' : 'Cancel request')
              : (_joiningHuddle ? 'Joining' : 'Join huddle'),
        ),
      ),
    ),
  );

  PreferredSizeWidget _chatBar({
    required String image,
    required List<Widget> actions,
    String? subtitle,
  }) => _editingMessage != null
      ? _editAppBar()
      : _searching
      ? _searchAppBar()
      : _selectedIds.isNotEmpty
      ? _selectionBar()
      : ClubHeader(
          title: _recipientUnavailable ? 'Contact unavailable' : widget.title,
          toolbarContentOffset: Offset.zero,
          trailingPadding: 10,
          toolbarHeight: 50,
          background: const ChatHeaderBackground(),
          showSearch: false,
          showSupport: false,
          showNotifications: false,
          titleWidget: InkWell(
            borderRadius: BorderRadius.circular(14),
            key: widget.kind == 'groups'
                ? const ValueKey('group-info-open')
                : _direct && !_recipientUnavailable
                ? const ValueKey('contact-info-open')
                : null,
            onTap: _recipientUnavailable
                ? null
                : widget.kind == 'groups'
                ? _openGroupInfo
                : _direct
                ? _openContactInfo
                : null,
            child: Row(
              children: [
                if (_recipientUnavailable)
                  const CircleAvatar(
                    radius: 23,
                    backgroundColor: Colors.white24,
                    child: Icon(Icons.person_off_outlined, color: Colors.white),
                  )
                else
                  DisappearingAvatarBadge(
                    seconds: _chatOptions['disappearSeconds'] as num?,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .55),
                          width: 1.2,
                        ),
                      ),
                      child: UserAvatar(
                        email: widget.recipientEmail ?? '',
                        name: widget.title,
                        image: image,
                        radius: 21,
                        backgroundColor: const Color(0xFFFFF0EE),
                        foregroundColor: const Color(0xFF8C1E24),
                      ),
                    ),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.kind == 'groups'
                            ? '${_roomInfo['name'] ?? widget.title}'
                            : widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            if (_direct && subtitle == 'Online') ...[
                              const Icon(
                                Icons.circle,
                                color: Color(0xFF95E2B0),
                                size: 6,
                              ),
                              const SizedBox(width: 5),
                            ],
                            Flexible(
                              child: Text(
                                _headerSubtitle(subtitle),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: .78),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  height: 1.25,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          trailing: actions,
        );

  String _headerSubtitle(String? presence) {
    if (_direct) return presence ?? 'Direct message';
    final type = widget.kind == 'circles' ? 'Huddle' : 'Group';
    if (_preview)
      return _roomInfo['membership'] == 'pending'
          ? '$type · Request pending'
          : '$type · Preview';
    final count = _roomInfo['memberCount'];
    return count is num && count > 0 ? '$count members · $type' : type;
  }

  Widget _chatMenu({
    required String tooltip,
    required List<PopupMenuEntry<String>> items,
    required ValueChanged<String> onSelected,
  }) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white.withValues(alpha: .12)),
      ),
      child: AppPopupMenu<String>(
        tooltip: tooltip,
        onSelected: onSelected,
        itemBuilder: (context) => items,
        icon: const Icon(Icons.more_vert, color: Colors.white, size: 22),
      ),
    ),
  );

  AppMenuItem<String> _menuItem(
    String value,
    String label,
    IconData icon, {
    bool enabled = true,
    bool danger = false,
  }) => AppMenuItem<String>(
    value: value,
    label: label,
    icon: icon,
    enabled: enabled,
    danger: danger,
  );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _selectedIds.isEmpty && !_searching && _editingMessage == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _editingMessage != null) {
          if (!_savingEdit) _cancelInlineEdit();
        } else if (!didPop && _searching) {
          _closeChatSearch();
        } else if (!didPop && _selectedIds.isNotEmpty && !_actionBusy) {
          setState(() => _selectedIds.clear());
        }
      },
      child: _buildChat(context),
    );
  }

  Widget _buildChat(BuildContext context) {
    if (widget.isCare) {
      return HighlanderCareChat(
        appBarOverride: _editingMessage != null
            ? _editAppBar()
            : _searching
            ? _searchAppBar()
            : _selectedIds.isNotEmpty
            ? _selectionBar()
            : null,
        editing: _editingMessage != null,
        canSaveEdit: _canConfirmInlineEdit,
        composerNotice: _editingMessage != null ? _inlineEditNotice() : null,
        footerOverride: _searching ? _searchFooter() : null,
        searchQuery: _searching ? _searchText.text.trim() : '',
        menuItems: _commonChatItems,
        onMenuAction: _chatMenuAction,
        theme: '${_chatOptions['theme'] ?? 'default'}',
        notice:
            _chatOptions['pinned'] is Map ||
                (_chatOptions['disappearSeconds'] as num? ?? 0) > 0
            ? _conversationNotice()
            : null,
        messages: _messages,
        controller: _text,
        scrollController: _scroll,
        loading: _loading,
        busy: _editingMessage != null ? _savingEdit : _sending || _careBusy,
        uploading: _editingMessage == null && _uploadingAttachment,
        blocked: _careBlocked,
        blockedBy: _blockedBy,
        online: _careOnline,
        presenceLabel: _presenceSubtitle,
        cleared: _careCleared,
        error: _loadError,
        onSend: _send,
        onAttach: _pickAttachment,
        onCamera: _pickCamera,
        onEmoji: _chooseEmoji,
        onClear: () => _careAction(clear: true),
        onBlock: () => _careAction(clear: false),
        onRefresh: _refreshCare,
        onKeyboardSettled: _revealEditedMessage,
        earlierMessages: _hasOlder
            ? EarlierMessagesButton(
                loading: _loadingOlder,
                error: _olderError,
                onPressed: _loadOlder,
              )
            : null,
        attachmentBuilder: _attachmentsWithReply,
        messageWrapper: _replyGesture,
        replyBanner: ChatComposerReply(
          message: _replyTo,
          onCancel: () => setState(() => _replyTo = null),
        ),
        focusNode: _textFocus,
        attachmentName: _attachmentDraft?['name']?.toString(),
        onRemoveAttachment: () => setState(() => _attachmentDraft = null),
      );
    }

    final groups = groupChatMessages(
      _messages,
      canJoin: (message) =>
          !_translations.containsKey('${message['_id'] ?? message['id']}'),
    );
    final scheduled = _searching ? const <Map<String, dynamic>>[] : _scheduled;
    _anchorIds = {
      for (final group in groups)
        if (group.length > 1)
          for (final message in group)
            '${message['_id'] ?? message['id']}':
                '${group.last['_id'] ?? group.last['id']}',
    };
    final isGroup = widget.kind == 'groups';
    final hasNotice =
        _chatOptions['pinned'] is Map ||
        (_chatOptions['disappearSeconds'] as num? ?? 0) > 0;
    // A group's photo can change in Group info, so its fresh info wins.
    final photo = isGroup && _roomInfo.containsKey('iconImage')
        ? '${_roomInfo['iconImage'] ?? ''}'
        : widget.image.isNotEmpty
        ? widget.image
        : '${widget.room?['iconImage'] ?? widget.room?['profile_photo'] ?? widget.room?['profileImage'] ?? ''}';
    final PreferredSizeWidget appBar = _chatBar(
      image: photo,
      subtitle: _presenceSubtitle,
      // subtitle: _direct
      //     ? 'Direct message'
      //     : isCircle
      //     ? 'Huddle'
      //     : isGroup
      //     ? 'Group'
      //     : null,
      actions: [
        // Add members and group settings live in Group info.
        if (isGroup)
          _chatMenu(
            tooltip: 'Group options',
            onSelected: (value) => value == 'groupInfo'
                ? unawaited(_openGroupInfo())
                : _chatMenuAction(value),
            items: [
              _menuItem('groupInfo', 'Group info', Icons.info_outline),
              ..._commonChatItems,
            ],
          )
        else if (_direct)
          _chatMenu(
            tooltip: 'Chat options',
            onSelected: (value) {
              if (value == 'block' || value == 'clear') {
                _careAction(clear: value == 'clear');
              } else {
                _chatMenuAction(value);
              }
            },
            items: [
              ..._commonChatItems,
              _menuItem(
                'block',
                _careBlocked ? 'Unblock' : 'Block',
                _careBlocked ? Icons.lock_open_rounded : Icons.block,
                enabled: !_careBusy,
                danger: !_careBlocked,
              ),
              _menuItem(
                'clear',
                'Clear chat',
                Icons.chat_bubble_outline,
                enabled: !_careBusy,
              ),
            ],
          )
        else if (!_preview)
          _chatMenu(
            tooltip: 'Huddle options',
            onSelected: (value) {
              if (value == 'exit') _exitCircle();
              if (value == 'settings') _settings();
              if (value != 'exit' && value != 'settings')
                _chatMenuAction(value);
            },
            items: [
              ..._commonChatItems,
              _menuItem(
                'exit',
                'Leave huddle',
                Icons.logout_rounded,
                enabled: !_careBusy,
                danger: true,
              ),
              if (_roomInfo['canManage'] == true)
                _menuItem(
                  'settings',
                  'Huddle settings',
                  Icons.settings_outlined,
                ),
            ],
          ),
      ],
    );

    return ChatWallpaper(
      dimmed: _editingMessage != null,
      theme: '${_chatOptions['theme'] ?? 'default'}',
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        extendBodyBehindAppBar: true,
        appBar: appBar,
        body: ChatKeyboardInset(
          onSettled: _revealEditedMessage,
          child: Column(
            children: [
              if (hasNotice)
                Padding(
                  padding: EdgeInsets.only(
                    top:
                        MediaQuery.paddingOf(context).top +
                        appBar.preferredSize.height,
                  ),
                  child: _conversationNotice(),
                ),
              if (_loadError != null && !_recipientUnavailable)
                Padding(
                  padding: EdgeInsets.only(
                    top: hasNotice
                        ? 0
                        : MediaQuery.paddingOf(context).top +
                              appBar.preferredSize.height,
                  ),
                  child: MaterialBanner(
                    content: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [Text(_loadError!)],
                    ),
                    actions: [
                      TextButton(
                        onPressed: _refreshCare,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _messages.isEmpty && _scheduled.isEmpty
                    ? const Center(
                        child: Text(
                          'No messages yet.',
                          style: TextStyle(color: authMuted),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        edgeOffset: hasNotice || _loadError != null
                            ? 0
                            : MediaQuery.paddingOf(context).top +
                                  appBar.preferredSize.height,
                        child: ListView.builder(
                          reverse: true,
                          controller: _scroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            12,
                            _loadError == null && !hasNotice
                                ? MediaQuery.paddingOf(context).top +
                                      appBar.preferredSize.height +
                                      8
                                : 8,
                            12,
                            2,
                          ),
                          itemCount:
                              scheduled.length +
                              groups.length +
                              (_hasOlder ? 1 : 0),
                          itemBuilder: (context, listIndex) {
                            // Scheduled messages sit below the newest message.
                            if (listIndex < scheduled.length) {
                              final row =
                                  scheduled[scheduled.length - 1 - listIndex];
                              final bubble = ChatScheduledBubble(
                                key: ValueKey('scheduled-row-${row['_id']}'),
                                message: row,
                                busy: _scheduledBusy == row['_id'],
                                onTap: () => unawaited(_scheduledAction(row)),
                              );
                              // The first (oldest) one carries the header.
                              if (listIndex != scheduled.length - 1) {
                                return bubble;
                              }
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ChatScheduledHeader(count: scheduled.length),
                                  bubble,
                                ],
                              );
                            }
                            final reverseIndex = listIndex - scheduled.length;
                            if (reverseIndex == groups.length) {
                              return EarlierMessagesButton(
                                loading: _loadingOlder,
                                error: _olderError,
                                onPressed: _loadOlder,
                              );
                            }
                            final index = groups.length - 1 - reverseIndex;
                            final group = groups[index];
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (messageDate(group.first) case final date?)
                                  if (index == 0 ||
                                      !sameChatDay(
                                        date,
                                        messageDate(groups[index - 1].last),
                                      ))
                                    ChatDateChip(label: chatDateLabel(date)),
                                if (group.length == 1 &&
                                    chatMessageIsNotice(group.first))
                                  ChatSystemNotice(
                                    message: group.first,
                                    own:
                                        group.first['senderEmail'] ==
                                        Session.email,
                                    onTap:
                                        group.first['systemEvent'] ==
                                                'disappearing' &&
                                            _selectedIds.isEmpty &&
                                            !_searching &&
                                            _editingMessage == null
                                        ? () => unawaited(
                                            _openChatSettings(
                                              initial: 'disappear',
                                            ),
                                          )
                                        : null,
                                  )
                                else
                                  _messageBubble(group),
                              ],
                            );
                          },
                        ),
                      ),
              ),
              if (_preview)
                _joinHuddlePanel()
              else if (_searching)
                _searchFooter()
              else
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                    child: !_canSend && _editingMessage == null
                        ? Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_blockedBy || _careBlocked)
                                  Row(
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: authRed.withValues(alpha: .09),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.block_rounded, color: authRed, size: 21),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              _blockedBy ? "You can't reply here" : 'You blocked this person',
                                              style: const TextStyle(color: Color(0xFF30313A), fontSize: 14, fontWeight: FontWeight.w600),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              _blockedBy ? '${widget.title} has blocked you.' : 'Unblock ${widget.title} to send messages again.',
                                              style: const TextStyle(color: authMuted, fontSize: 12, height: 1.3),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  )
                                else
                                  Text(
                                    _permission == 'off'
                                        ? 'Chat is turned off.'
                                        : _recipientUnavailable
                                        ? 'This account is unavailable. You can view earlier messages, but cannot send new ones.'
                                        : 'Only the admin / creator can send messages.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: authMuted),
                                  ),
                            if (_recipientUnavailable) ...[
                                  const SizedBox(height: 2),
                                  TextButton(
                                    onPressed: _openingSupportHub
                                        ? null
                                        : _openSupportHub,
                                    child: const Text('Connect with Admin'),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_editingMessage != null) _inlineEditNotice(),
                              ChatComposerReply(
                                message: _replyTo,
                                onCancel: () => setState(() => _replyTo = null),
                              ),
                              if (_attachmentDraft != null)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    7,
                                    4,
                                    7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.attach_file,
                                        size: 19,
                                        color: authRed,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          '${_attachmentDraft!['name']}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        key: const ValueKey(
                                          'remove-chat-attachment',
                                        ),
                                        tooltip: 'Remove attachment',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => setState(
                                          () => _attachmentDraft = null,
                                        ),
                                        icon: const Icon(Icons.close, size: 18),
                                      ),
                                    ],
                                  ),
                                ),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(26),
                                      ),
                                      padding: const EdgeInsets.only(right: 4),
                                      child: Row(
                                        children: [
                                          IconButton(
                                            key: const ValueKey('chat-emoji'),
                                            tooltip: _emojiPanelOpen
                                                ? 'Open keyboard'
                                                : 'Add emoji',
                                            onPressed: _sending || _savingEdit
                                                ? null
                                                : _chooseEmoji,
                                            constraints:
                                                const BoxConstraints.tightFor(
                                                  width: 44,
                                                  height: 44,
                                                ),
                                            icon: Icon(
                                              _emojiPanelOpen
                                                  ? Icons.keyboard_rounded
                                                  : Icons
                                                        .sentiment_satisfied_alt_outlined,
                                              size: 26,
                                              color: authRed,
                                            ),
                                          ),
                                          Expanded(
                                            child: TextField(
                                              controller: _text,
                                              enabled: !_savingEdit,
                                              key: const ValueKey(
                                                'chat-message-input',
                                              ),
                                              style: const TextStyle(
                                                fontSize: 16,
                                                height: 1.3,
                                                color: Color(0xFF242127),
                                                fontFamilyFallback: [
                                                  'Noto Color Emoji',
                                                  'Apple Color Emoji',
                                                  'Segoe UI Emoji',
                                                ],
                                              ),
                                              focusNode: _textFocus,
                                              maxLength: 10000,
                                              minLines: 1,
                                              maxLines: 4,
                                              decoration: const InputDecoration(
                                                hintText: 'Message',
                                                counterText: '',
                                                filled: false,
                                                fillColor: Colors.white,
                                                isDense: true,
                                                contentPadding:
                                                    EdgeInsets.symmetric(
                                                      horizontal: 4,
                                                      vertical: 12,
                                                    ),
                                                border: InputBorder.none,
                                                enabledBorder: InputBorder.none,
                                                focusedBorder: InputBorder.none,
                                              ),
                                              onSubmitted: (_) => _send(),
                                            ),
                                          ),
                                          if (_editingMessage == null)
                                            IconButton(
                                              key: const ValueKey(
                                                'chat-attachment',
                                              ),
                                              tooltip: 'Attach file',
                                              visualDensity:
                                                  VisualDensity.compact,
                                              onPressed:
                                                  _sending ||
                                                      _uploadingAttachment
                                                  ? null
                                                  : _pickAttachment,
                                              constraints:
                                                  const BoxConstraints.tightFor(
                                                    width: 40,
                                                    height: 44,
                                                  ),
                                              icon: _uploadingAttachment
                                                  ? const SizedBox(
                                                      width: 20,
                                                      height: 20,
                                                      child:
                                                          CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                          ),
                                                    )
                                                  : const Icon(
                                                      Icons.attach_file_rounded,
                                                      size: 26,
                                                      color: authRed,
                                                    ),
                                            ),
                                          if (_editingMessage == null)
                                            IconButton(
                                              key: const ValueKey(
                                                'chat-camera',
                                              ),
                                              tooltip: 'Open camera',
                                              visualDensity:
                                                  VisualDensity.compact,
                                              onPressed:
                                                  _sending ||
                                                      _uploadingAttachment
                                                  ? null
                                                  : _pickCamera,
                                              constraints:
                                                  const BoxConstraints.tightFor(
                                                    width: 40,
                                                    height: 44,
                                                  ),
                                              padding: const EdgeInsets.only(
                                                right: 4,
                                              ),
                                              icon: const Icon(
                                                Icons.photo_camera_outlined,
                                                size: 26,
                                                color: authRed,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Padding(
                                    padding: EdgeInsets.zero,
                                    child: ValueListenableBuilder<TextEditingValue>(
                                      valueListenable: _text,
                                      builder: (context, value, child) =>
                                          GestureDetector(
                                            key: const ValueKey('chat-send'),
                                            // Long-press Send to schedule the text.
                                            onLongPress:
                                                _canSchedule &&
                                                    value.text.trim().isNotEmpty
                                                ? () => unawaited(
                                                    _scheduleDraft(),
                                                  )
                                                : null,
                                            child: IconButton.filled(
                                              // No tooltip on Send: its
                                              // long-press would show it
                                              // instead of scheduling.
                                              tooltip: _editingMessage != null
                                                  ? 'Save edit'
                                                  : null,
                                              style: IconButton.styleFrom(
                                                backgroundColor: authRed,
                                                foregroundColor: Colors.white,
                                                disabledBackgroundColor:
                                                    authRed,
                                                disabledForegroundColor:
                                                    Colors.white70,
                                                minimumSize: const Size(48, 48),
                                                maximumSize: const Size(48, 48),
                                                padding: EdgeInsets.zero,
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .shrinkWrap,
                                              ),
                                              onPressed: _editingMessage != null
                                                  ? (_canSaveInlineEdit
                                                        ? _saveInlineEdit
                                                        : null)
                                                  : (_sending ||
                                                            _uploadingAttachment
                                                        ? null
                                                        : _send),
                                              icon:
                                                  (_editingMessage != null
                                                      ? _savingEdit
                                                      : _sending)
                                                  ? const SizedBox(
                                                      width: 20,
                                                      height: 20,
                                                      child:
                                                          CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                            color: Colors.white,
                                                          ),
                                                    )
                                                  : Icon(
                                                      _editingMessage != null
                                                          ? Icons.check_rounded
                                                          : Icons.send,
                                                      color: Colors.white,
                                                    ),
                                            ),
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              if (_emojiPanelOpen) _emojiPanel(),
                            ],
                          ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
