part of 'chat_screen.dart';

/// Scheduled messages: typed now, sent by the server at a chosen time.
/// Only the sender sees them, as faded bubbles at the end of the chat.
extension _ChatScheduling on _ChatScreenState {
  String get _scheduledQuery => _direct
      ? 'email=${Uri.encodeQueryComponent(widget.recipientEmail ?? '')}'
      : 'kind=${widget.kind}&id=${widget.room!['_id']}';

  bool get _canSchedule =>
      _canSend && _editingMessage == null && !_sending && !_scheduling;

  void _scheduleSnack(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      AppSnackBar(
        tone: error ? AppSnackBarTone.error : AppSnackBarTone.success,
        content: Text(text),
      ),
    );
  }

  void _sortScheduled() => _scheduled.sort(
    (a, b) => (chatScheduledAt(a) ?? DateTime(9999)).compareTo(
      chatScheduledAt(b) ?? DateTime(9999),
    ),
  );

  Future<void> _loadScheduled() async {
    try {
      final rows = await CommunityApi.instance.request(
        '/scheduled?$_scheduledQuery',
      );
      if (!mounted || rows is! List) return;
      _update(() {
        _scheduled = rows
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
        _sortScheduled();
      });
    } catch (_) {
      // Older servers have no scheduling; the chat works without it.
    }
  }

  Future<void> _scheduleDraft() async {
    if (!_canSchedule) return;
    final text = _text.text.trim();
    if (_attachmentDraft != null) {
      _scheduleSnack(
        'Only text messages can be scheduled for now.',
        error: true,
      );
      return;
    }
    if (_replyTo != null) {
      _scheduleSnack('Replies can’t be scheduled yet.', error: true);
      return;
    }
    if (text.isEmpty) {
      _scheduleSnack('Type a message, then schedule it.', error: true);
      return;
    }
    final when = await showChatSchedulePicker(context, preview: text);
    if (when == null || !mounted) return;
    _update(() => _scheduling = true);
    try {
      final row = await CommunityApi.instance.request(
        _direct
            ? '/direct/scheduled'
            : '/${widget.kind}/${widget.room!['_id']}/scheduled',
        method: 'POST',
        body: {
          'content': text,
          'sendAt': when.toUtc().toIso8601String(),
          if (_direct) 'email': widget.recipientEmail,
        },
      );
      if (!mounted) return;
      _update(() {
        if (_text.text.trim() == text) _text.clear();
        if (row is Map) {
          _scheduled.add(Map<String, dynamic>.from(row));
          _sortScheduled();
        }
      });
      _scheduleSnack('Message scheduled for ${chatScheduleLabel(when)}');
    } catch (error) {
      if (mounted) _scheduleSnack(userFacingError(error), error: true);
    } finally {
      if (mounted) _update(() => _scheduling = false);
    }
  }

  void _replaceScheduled(Map<String, dynamic> row) {
    final index = _scheduled.indexWhere((item) => item['_id'] == row['_id']);
    if (index < 0) return;
    _update(() {
      _scheduled[index] = row;
      _sortScheduled();
    });
  }

  void _removeScheduled(String id) =>
      _update(() => _scheduled.removeWhere((row) => row['_id'] == id));

  Future<void> _scheduledAction(Map<String, dynamic> row) async {
    final id = '${row['_id']}';
    final action = await showChatScheduledActions(context, row);
    if (action == null || !mounted) return;
    DateTime? when;
    if (action == 'reschedule') {
      when = await showChatSchedulePicker(
        context,
        initial: chatScheduledAt(row),
        preview: '${row['content'] ?? ''}',
        title: 'Change time',
      );
      if (when == null || !mounted) return;
    }
    _update(() => _scheduledBusy = id);
    try {
      switch (action) {
        case 'send':
          await CommunityApi.instance.request(
            '/scheduled/$id/send',
            method: 'POST',
          );
          if (!mounted) return;
          _removeScheduled(id);
          await _load();
        case 'reschedule':
          final updated = await CommunityApi.instance.request(
            '/scheduled/$id',
            method: 'PUT',
            body: {'sendAt': when!.toUtc().toIso8601String()},
          );
          if (mounted && updated is Map) {
            _replaceScheduled(Map<String, dynamic>.from(updated));
            _scheduleSnack('Rescheduled for ${chatScheduleLabel(when)}');
          }
        case 'delete':
          await CommunityApi.instance.request(
            '/scheduled/$id',
            method: 'DELETE',
          );
          if (mounted) _removeScheduled(id);
      }
    } catch (error) {
      if (mounted) {
        _scheduleSnack(userFacingError(error), error: true);
        unawaited(_loadScheduled());
      }
    } finally {
      if (mounted) _update(() => _scheduledBusy = null);
    }
  }

  void _listenForScheduled(io.Socket socket) {
    socket.on('scheduledMessageSent', (dynamic event) {
      if (!mounted || event is! Map) return;
      final id = '${event['_id']}';
      if (!_scheduled.any((row) => row['_id'] == id)) return;
      _removeScheduled(id);
      unawaited(_load());
    });
    socket.on('scheduledMessageFailed', (dynamic event) {
      if (mounted && event is Map) {
        _replaceScheduled(Map<String, dynamic>.from(event));
      }
    });
  }
}
