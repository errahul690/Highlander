import 'dart:async';

import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:Highlanders/core/theme/theme.dart';
import 'package:Highlanders/features/chat/utils/chat_dates.dart';
import 'package:Highlanders/shared/widgets/user_avatar.dart';

class MessageInfoSheet extends StatefulWidget {
  const MessageInfoSheet({
    super.key,
    required this.data,
    required this.load,
    this.socket,
  });
  final Map<String, dynamic> data;
  final Future<dynamic> Function() load;
  final io.Socket? socket;
  @override
  State<MessageInfoSheet> createState() => _MessageInfoSheetState();
}

class _MessageInfoSheetState extends State<MessageInfoSheet>
    with WidgetsBindingObserver {
  static const _events = [
    'messageReceiptUpdated',
    'messagesDelivered',
    'messageRead',
    'allMessagesRead',
  ];
  static const _blue = Color(0xFF168BD2);
  late Map<String, dynamic> _data;
  bool _loading = false, _failed = false;
  Timer? _timer, _debounce;

  @override
  void initState() {
    super.initState();
    _data = {...widget.data};
    WidgetsBinding.instance.addObserver(this);
    for (final event in _events) {
      widget.socket?.on(event, _receipt);
    }
    widget.socket?.on('connect', _connected);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state == null || state == AppLifecycleState.resumed) _refresh();
    });
  }

  void _connected(dynamic _) => _refresh();
  void _receipt(dynamic event) {
    if (event is! Map) return;
    final ids = event['messageIds'];
    if (event['messageId'] != _data['messageId'] &&
        !(ids is List && ids.contains(_data['messageId'])))
      return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _refresh);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    if (_loading || !mounted) return;
    setState(() => _loading = true);
    try {
      final value = await widget.load();
      if (value is! Map) throw StateError('Missing message info');
      if (mounted)
        setState(() {
          _data = Map<String, dynamic>.from(value);
          _failed = false;
        });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _debounce?.cancel();
    for (final event in _events) {
      widget.socket?.off(event, _receipt);
    }
    widget.socket?.off('connect', _connected);
    super.dispose();
  }

  String _time(dynamic value) {
    final date = DateTime.tryParse('$value')?.toLocal();
    return date == null
        ? 'Time not recorded'
        : '${chatDateLabel(date)}, ${messageTimeLabel({'createdAt': date})}';
  }

  Widget _status(String title, String detail, IconData icon, Color color) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color.withValues(alpha: .09),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: clubInk,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    style: const TextStyle(
                      fontSize: 12,
                      color: authMuted,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
  Widget _count(String label, int count, Color color) {
    final total = _data['totalRecipients'];
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .07),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                total is num ? '$count / $total' : '$count',
                style: TextStyle(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 11, color: authMuted)),
          ],
        ),
      ),
    );
  }

  Widget _members(
    String title,
    List<Map<String, dynamic>> people,
    String status,
    Color color,
  ) {
    final field = status == 'read' ? 'readAt' : 'deliveredAt';
    final rows = [...people]
      ..sort((a, b) => '${b[field] ?? ''}'.compareTo('${a[field] ?? ''}'));
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                status == 'pending'
                    ? Icons.schedule_rounded
                    : Icons.done_all_rounded,
                size: 18,
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: clubInk,
                  ),
                ),
              ),
              Text(
                '${rows.length}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                status == 'read'
                    ? 'No recorded reads yet.'
                    : 'No other deliveries yet.',
                style: const TextStyle(color: authMuted, fontSize: 12),
              ),
            ),
          for (final person in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  UserAvatar(
                    email: '${person['email'] ?? ''}',
                    name: '${person['name'] ?? 'Member'}',
                    image: '${person['image'] ?? ''}',
                    radius: 19,
                    viewPhotoOnTap: false,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${person['name'] ?? 'Member'}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: clubInk,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          status == 'pending'
                              ? 'Waiting for delivery'
                              : _time(person[field]),
                          style: const TextStyle(
                            fontSize: 12,
                            color: authMuted,
                            height: 1.4,
                          ),
                        ),
                        if (status == 'read' && person['deliveredAt'] != null)
                          Text(
                            'Delivered ${_time(person['deliveredAt'])}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: authMuted,
                              height: 1.4,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final direct = _data['direct'] == true;
    final recipients = (_data['recipients'] as List? ?? [])
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
    final read = recipients.where((row) => row['read'] == true).toList();
    final delivered = recipients
        .where((row) => row['delivered'] == true && row['read'] != true)
        .toList();
    final pending = recipients
        .where((row) => row['delivered'] != true)
        .toList();
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .82,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: clubRed,
                  size: 22,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Message info',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: clubInk,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh receipts',
                  onPressed: _loading ? null : _refresh,
                  icon: const Icon(
                    Icons.refresh_rounded,
                    size: 21,
                    color: authMuted,
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 21,
                    color: authMuted,
                  ),
                ),
              ],
            ),
          ),
          if (_loading)
            const LinearProgressIndicator(minHeight: 2, color: clubRed),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_failed)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Could not refresh receipts. Tap refresh to retry.',
                        style: TextStyle(fontSize: 12, color: clubRed),
                      ),
                    ),
                  if ('${_data['preview'] ?? ''}'.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F5F6),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '${_data['preview']}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: authMuted,
                          height: 1.45,
                        ),
                      ),
                    ),
                  _status(
                    'Sent',
                    _time(_data['sentAt']),
                    Icons.check_rounded,
                    clubRed,
                  ),
                  if (direct) ...[
                    const Divider(height: 1, color: Color(0xFFF0EDEF)),
                    _status(
                      'Delivered',
                      _data['delivered'] == true
                          ? _time(_data['deliveredAt'])
                          : 'Not delivered yet',
                      Icons.done_all_rounded,
                      authMuted,
                    ),
                    const Divider(height: 1, color: Color(0xFFF0EDEF)),
                    _status(
                      'Read',
                      _data['read'] == true
                          ? _time(_data['readAt'])
                          : 'Not read yet',
                      Icons.done_all_rounded,
                      _blue,
                    ),
                  ] else ...[
                    Row(
                      children: [
                        _count(
                          'Read',
                          (_data['readCount'] as num? ?? 0).toInt(),
                          _blue,
                        ),
                        const SizedBox(width: 8),
                        _count(
                          'Delivered',
                          (_data['deliveredCount'] as num? ?? 0).toInt(),
                          clubRed,
                        ),
                        if (_data['trackingComplete'] == true) ...[
                          const SizedBox(width: 8),
                          _count('Pending', pending.length, authMuted),
                        ],
                      ],
                    ),
                    _members('Read by', read, 'read', _blue),
                    _members(
                      'Delivered · not read',
                      delivered,
                      'delivered',
                      authMuted,
                    ),
                    if (pending.isNotEmpty)
                      _members(
                        'Pending delivery',
                        pending,
                        'pending',
                        authMuted,
                      ),
                    if (_data['trackingComplete'] != true)
                      const Padding(
                        padding: EdgeInsets.only(top: 18),
                        child: Text(
                          'Earlier receipts for this message may be missing.',
                          style: TextStyle(
                            fontSize: 12,
                            color: authMuted,
                            height: 1.4,
                          ),
                        ),
                      ),
                  ],
                  if (_data['expiresAt'] != null)
                    _status(
                      'Disappears',
                      _time(_data['expiresAt']),
                      Icons.timer_outlined,
                      authMuted,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
