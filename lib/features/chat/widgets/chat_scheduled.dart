import 'dart:ui' show PathMetric;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:Highlanders/core/theme/theme.dart';
import 'package:Highlanders/features/chat/utils/chat_dates.dart';

/// When a scheduled message goes out, e.g. "Today, 9:00 PM",
/// "Tomorrow, 8:00 AM" or "14 Dec 2026, 7:30 PM".
String chatScheduleLabel(DateTime when, {DateTime? now}) {
  final date = when.toLocal();
  final today = (now ?? DateTime.now()).toLocal();
  final day = sameChatDay(date, today)
      ? 'Today'
      : sameChatDay(date, DateTime(today.year, today.month, today.day + 1))
      ? 'Tomorrow'
      : chatDateLabel(date, now: today);
  return '$day, ${messageTimeLabel({'createdAt': date})}';
}

DateTime? chatScheduledAt(Map<String, dynamic> row) =>
    DateTime.tryParse('${row['sendAt'] ?? ''}')?.toLocal();

/// The quick choices offered before "Pick date & time". Each is in the
/// future relative to [now] and at least a few minutes ahead.
List<(String, DateTime)> chatScheduleSuggestions(DateTime now) {
  final local = now.toLocal();
  DateTime at(int dayOffset, int hour) =>
      DateTime(local.year, local.month, local.day + dayOffset, hour);
  final options = <(String, DateTime)>[
    ('In 1 hour', local.add(const Duration(hours: 1))),
  ];
  final tonight = at(0, 21);
  if (tonight.difference(local) > const Duration(minutes: 70)) {
    options.add(('Tonight', tonight));
  }
  options.add(('Morning', at(1, 8)));
  options.add(('Evening', at(1, 18)));
  return options;
}

const _minimumLead = Duration(minutes: 1);
const _ink = Color(0xFF242127);
const _soft = Color(0xFF79737B);
const _danger = Color(0xFFD0283A);
const _tint = Color(0xFFF7E8ED);

IconData _suggestionIcon(String label) => switch (label) {
  'In 1 hour' => Icons.hourglass_bottom_rounded,
  'Tonight' => Icons.nights_stay_outlined,
  'Morning' => Icons.wb_sunny_outlined,
  _ => Icons.wb_twilight_rounded,
};

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Today", "Tomorrow" or e.g. "Tue, 15 Dec".
String chatScheduleDayLabel(DateTime day, {DateTime? now}) {
  final today = (now ?? DateTime.now()).toLocal();
  if (sameChatDay(day, today)) return 'Today';
  if (sameChatDay(day, DateTime(today.year, today.month, today.day + 1))) {
    return 'Tomorrow';
  }
  return '${_weekdays[day.weekday - 1]}, ${day.day} ${_months[day.month - 1]}';
}

/// The calendar in brand colours: a filled maroon circle for the chosen day
/// and a maroon ring for today.
ThemeData _calendarTheme(BuildContext context) {
  final base = Theme.of(context);
  WidgetStateProperty<Color?> pick({
    Color? selected,
    Color? disabled,
    Color? normal,
  }) => WidgetStateProperty.resolveWith((states) {
    if (states.contains(WidgetState.selected)) return selected;
    if (states.contains(WidgetState.disabled)) return disabled;
    return normal;
  });
  return base.copyWith(
    colorScheme: base.colorScheme.copyWith(
      primary: authRed,
      onPrimary: Colors.white,
      surface: Colors.white,
      onSurface: _ink,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      dayShape: const WidgetStatePropertyAll(CircleBorder()),
      dayStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
      weekdayStyle: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: _soft,
      ),
      dayForegroundColor: pick(
        selected: Colors.white,
        disabled: const Color(0xFFCAC4CC),
        normal: _ink,
      ),
      dayBackgroundColor: pick(selected: authRed),
      dayOverlayColor: WidgetStatePropertyAll(authRed.withValues(alpha: .08)),
      todayForegroundColor: pick(selected: Colors.white, normal: authRed),
      todayBackgroundColor: pick(selected: authRed),
      todayBorder: const BorderSide(color: authRed, width: 1.4),
      yearForegroundColor: pick(selected: Colors.white, normal: _ink),
      yearBackgroundColor: pick(selected: authRed),
    ),
    textTheme: base.textTheme.copyWith(
      titleSmall: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: _ink,
      ),
    ),
    iconTheme: const IconThemeData(color: authRed),
  );
}

Widget _sheetHandle() => Center(
  child: Container(
    margin: const EdgeInsets.only(top: 10, bottom: 14),
    width: 38,
    height: 4,
    decoration: BoxDecoration(
      color: const Color(0xFFDCD6DE),
      borderRadius: BorderRadius.circular(2),
    ),
  ),
);

Widget _sheet({required List<Widget> children}) => Container(
  decoration: const BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
  ),
  child: SafeArea(
    top: false,
    child: Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [_sheetHandle(), ...children],
        ),
      ),
    ),
  ),
);

/// The message being scheduled, quoted with a brand bar on the left.
Widget _messageQuote(String text, {Widget? footer}) => Container(
  padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
  decoration: BoxDecoration(
    color: const Color(0xFFFAF6F8),
    borderRadius: BorderRadius.circular(14),
    border: const Border(left: BorderSide(color: authRed, width: 3)),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        text,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 15, height: 1.35, color: _ink),
      ),
      if (footer != null) ...[const SizedBox(height: 8), footer],
    ],
  ),
);

/// Asks when to send. Returns a local time at least a minute ahead, or null.
Future<DateTime?> showChatSchedulePicker(
  BuildContext context, {
  DateTime? initial,
  String title = 'Schedule message',
  String preview = '',
}) => showModalBottomSheet<DateTime>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) =>
      _SchedulePicker(initial: initial, title: title, preview: preview),
);

class _SchedulePicker extends StatelessWidget {
  const _SchedulePicker({
    this.initial,
    required this.title,
    required this.preview,
  });

  final DateTime? initial;
  final String title, preview;

  Future<void> _pickCustom(BuildContext context) async {
    final now = DateTime.now();
    final start = initial != null && initial!.isAfter(now)
        ? initial!
        : now.add(const Duration(hours: 1));
    final when = await showModalBottomSheet<DateTime>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DateTimeSheet(initial: start),
    );
    if (when != null && context.mounted) Navigator.pop(context, when);
  }

  Widget _option(
    BuildContext context,
    String label,
    DateTime time,
    DateTime now,
  ) => Material(
    color: const Color(0xFFFBF8FA),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: Color(0xFFEDE4E9)),
    ),
    child: InkWell(
      key: ValueKey('schedule-$label'),
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.pop(context, time),
      // Icon above the text, so the full day and time fit on small phones.
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: _tint,
                shape: BoxShape.circle,
              ),
              child: Icon(_suggestionIcon(label), color: authRed, size: 18),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: _ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              chatScheduleLabel(time, now: now),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: _soft),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final options = chatScheduleSuggestions(now);
    return _sheet(
      children: [
        Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [authRed, Color(0xFF5E0B22)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.schedule_send_rounded,
                color: Colors.white,
                size: 23,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Sent automatically, even if your phone is off',
                    style: TextStyle(fontSize: 13, color: _soft),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (preview.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          _messageQuote(preview.trim()),
        ],
        const SizedBox(height: 18),
        const Text(
          'QUICK PICKS',
          style: TextStyle(
            fontSize: 11.5,
            letterSpacing: .8,
            fontWeight: FontWeight.w700,
            color: _soft,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final (label, time) in options)
                  SizedBox(
                    width: width,
                    child: _option(context, label, time, now),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const ValueKey('schedule-custom'),
          onPressed: () => _pickCustom(context),
          icon: const Icon(Icons.edit_calendar_outlined, size: 20),
          label: const Text('Pick date & time'),
          style: OutlinedButton.styleFrom(
            foregroundColor: authRed,
            minimumSize: const Size.fromHeight(50),
            side: const BorderSide(color: authRed, width: 1.2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// A rounded-rectangle outline drawn in dashes.
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final outline = Path()
      ..addRRect(radius.toRRect(Offset.zero & size).deflate(.6));
    for (final PathMetric metric in outline.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += 9) {
        canvas.drawPath(metric.extractPath(start, start + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color || old.radius != radius;
}

Widget _statusPill({required bool failed}) => Container(
  padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
  decoration: BoxDecoration(
    color: failed ? const Color(0xFFFFDDE1) : const Color(0xFFF1D9E2),
    borderRadius: BorderRadius.circular(20),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        failed ? Icons.error_outline_rounded : Icons.schedule_rounded,
        size: 13,
        color: failed ? _danger : authRed,
      ),
      const SizedBox(width: 4),
      Text(
        failed ? 'Not sent' : 'Scheduled',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: failed ? _danger : authRed,
        ),
      ),
    ],
  ),
);

/// A centred chip above the scheduled messages, like the date chips.
class ChatScheduledHeader extends StatelessWidget {
  const ChatScheduledHeader({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: const EdgeInsets.only(top: 10, bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xF2F6F3F1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFEAE5E1), width: .6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.schedule_send_rounded, size: 13, color: _soft),
          const SizedBox(width: 5),
          Text(
            count == 1 ? '1 scheduled message' : '$count scheduled messages',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _soft,
            ),
          ),
        ],
      ),
    ),
  );
}

/// A scheduled message as the sender sees it at the end of the chat: an
/// outgoing bubble with a dashed outline (not sent yet), its send time where
/// a sent message shows its time, and a red note when it failed.
class ChatScheduledBubble extends StatelessWidget {
  const ChatScheduledBubble({
    super.key,
    required this.message,
    this.onTap,
    this.busy = false,
  });

  final Map<String, dynamic> message;
  final VoidCallback? onTap;
  final bool busy;

  static const _radius = BorderRadius.only(
    topLeft: Radius.circular(14),
    topRight: Radius.circular(5),
    bottomLeft: Radius.circular(14),
    bottomRight: Radius.circular(14),
  );

  @override
  Widget build(BuildContext context) {
    final failed = message['status'] == 'failed';
    final when = chatScheduledAt(message);
    final error = '${message['error'] ?? ''}'.trim();
    final accent = failed ? _danger : authRed;
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .78,
          minWidth: 150,
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: 3, bottom: 3),
          child: CustomPaint(
            foregroundPainter: _DashedBorderPainter(
              color: accent.withValues(alpha: .45),
              radius: _radius,
            ),
            child: Material(
              color: failed ? const Color(0xFFFFF4F5) : const Color(0xFFFCF4F7),
              borderRadius: _radius,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('scheduled-${message['_id']}'),
                onTap: busy ? null : onTap,
                // Shrinks to the text like a sent bubble, instead of the
                // time row stretching it to full width.
                child: IntrinsicWidth(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(11, 8, 10, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _statusPill(failed: failed),
                        const SizedBox(height: 6),
                        Text(
                          '${message['content'] ?? ''}',
                          style: const TextStyle(
                            fontSize: 15.5,
                            height: 1.3,
                            color: Color(0xFF4A4550),
                          ),
                        ),
                        if (failed && error.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(
                            error,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.3,
                              color: _danger,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (busy)
                                const SizedBox(
                                  width: 11,
                                  height: 11,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.5,
                                    color: authRed,
                                  ),
                                )
                              else if (failed)
                                const Text(
                                  'Tap to retry',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: _danger,
                                  ),
                                )
                              else if (when != null) ...[
                                const Icon(
                                  Icons.access_time_rounded,
                                  size: 12,
                                  color: Color(0xFF83808A),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  chatScheduleLabel(when),
                                  key: ValueKey(
                                    'scheduled-time-${message['_id']}',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF83808A),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _actionRow({
  required Key key,
  required IconData icon,
  required String title,
  String? subtitle,
  required VoidCallback onTap,
  Color color = authRed,
}) => InkWell(
  key: key,
  borderRadius: BorderRadius.circular(14),
  onTap: onTap,
  child: Padding(
    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
    child: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 21),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: color == authRed ? _ink : color,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12.5, color: _soft),
                ),
            ],
          ),
        ),
      ],
    ),
  ),
);

/// What to do with a scheduled message: 'send', 'reschedule' or 'delete'.
Future<String?> showChatScheduledActions(
  BuildContext context,
  Map<String, dynamic> message,
) => showModalBottomSheet<String>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (context) {
    final failed = message['status'] == 'failed';
    final when = chatScheduledAt(message);
    final error = '${message['error'] ?? ''}'.trim();
    return _sheet(
      children: [
        Text(
          failed ? 'Message not sent' : 'Scheduled message',
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
        const SizedBox(height: 12),
        _messageQuote(
          '${message['content'] ?? ''}',
          footer: Row(
            children: [
              Icon(
                failed ? Icons.error_outline_rounded : Icons.schedule_rounded,
                size: 15,
                color: failed ? _danger : authRed,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  failed
                      ? (error.isEmpty ? 'Could not be sent' : error)
                      : when == null
                      ? 'Waiting to send'
                      : 'Sends ${chatScheduleLabel(when)}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: failed ? _danger : authRed,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _actionRow(
          key: const ValueKey('scheduled-send-now'),
          icon: Icons.send_rounded,
          title: failed ? 'Try again now' : 'Send now',
          subtitle: 'Send it right away',
          onTap: () => Navigator.pop(context, 'send'),
        ),
        _actionRow(
          key: const ValueKey('scheduled-reschedule'),
          icon: Icons.edit_calendar_outlined,
          title: failed ? 'Schedule again' : 'Change time',
          subtitle: 'Pick a new date and time',
          onTap: () => Navigator.pop(context, 'reschedule'),
        ),
        const Divider(height: 14, color: Color(0xFFF0EBEE)),
        _actionRow(
          key: const ValueKey('scheduled-delete'),
          icon: Icons.delete_outline_rounded,
          title: 'Delete',
          subtitle: 'It won’t be sent',
          color: _danger,
          onTap: () => Navigator.pop(context, 'delete'),
        ),
      ],
    );
  },
);

/// "Pick date & time": a calendar and a time wheel in one sheet, switched
/// by two pills that show the chosen day and time, with the result spelled
/// out above the Schedule button.
class _DateTimeSheet extends StatefulWidget {
  const _DateTimeSheet({required this.initial});

  final DateTime initial;

  @override
  State<_DateTimeSheet> createState() => _DateTimeSheetState();
}

class _DateTimeSheetState extends State<_DateTimeSheet> {
  late DateTime _day = DateUtils.dateOnly(widget.initial);
  late int _hour = widget.initial.hour, _minute = widget.initial.minute;
  bool _showTime = false;

  DateTime get _when =>
      DateTime(_day.year, _day.month, _day.day, _hour, _minute);
  bool get _valid => _when.difference(DateTime.now()) >= _minimumLead;

  Widget _tab({
    required Key key,
    required IconData icon,
    required String caption,
    required String value,
    required bool active,
    required VoidCallback onTap,
  }) => Expanded(
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: active ? authRed : const Color(0xFFFBF8FA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: active ? authRed : const Color(0xFFEDE4E9)),
        boxShadow: active
            ? [
                BoxShadow(
                  color: authRed.withValues(alpha: .22),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(icon, size: 20, color: active ? Colors.white : authRed),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        caption,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: active ? Colors.white70 : _soft,
                        ),
                      ),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: active ? Colors.white : _ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _calendar() {
    final today = DateUtils.dateOnly(DateTime.now());
    return Theme(
      data: _calendarTheme(context),
      child: SizedBox(
        height: 318,
        child: CalendarDatePicker(
          key: const ValueKey('schedule-calendar'),
          initialDate: _day.isBefore(today) ? today : _day,
          firstDate: today,
          lastDate: today.add(const Duration(days: 364)),
          onDateChanged: (day) => setState(() {
            _day = DateUtils.dateOnly(day);
            // Next step: the time.
            _showTime = true;
          }),
        ),
      ),
    );
  }

  Widget _timeWheel() => Container(
    key: const ValueKey('schedule-time-wheel'),
    height: 220,
    margin: const EdgeInsets.only(top: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFFBF8FA),
      borderRadius: BorderRadius.circular(20),
    ),
    child: CupertinoTheme(
      data: const CupertinoThemeData(
        primaryColor: authRed,
        textTheme: CupertinoTextThemeData(
          dateTimePickerTextStyle: TextStyle(
            fontSize: 22,
            color: _ink,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      child: CupertinoDatePicker(
        mode: CupertinoDatePickerMode.time,
        initialDateTime: DateTime(2000, 1, 1, _hour, _minute),
        use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
        // One soft maroon band across all columns, rounded at its ends.
        selectionOverlayBuilder:
            (context, {required columnCount, required selectedIndex}) {
              const end = Radius.circular(12);
              return Container(
                margin: EdgeInsets.only(
                  left: selectedIndex == 0 ? 10 : 0,
                  right: selectedIndex == columnCount - 1 ? 10 : 0,
                ),
                decoration: BoxDecoration(
                  color: authRed.withValues(alpha: .09),
                  borderRadius: BorderRadius.horizontal(
                    left: selectedIndex == 0 ? end : Radius.zero,
                    right: selectedIndex == columnCount - 1 ? end : Radius.zero,
                  ),
                ),
              );
            },
        onDateTimeChanged: (time) => setState(() {
          _hour = time.hour;
          _minute = time.minute;
        }),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final time = messageTimeLabel({'createdAt': _when});
    final day = chatScheduleDayLabel(_day);
    final dayText = day == 'Today' || day == 'Tomorrow'
        ? day.toLowerCase()
        : 'on $day';
    return _sheet(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back_rounded, color: _ink),
            ),
            const SizedBox(width: 2),
            const Expanded(
              child: Text(
                'Pick date & time',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _tab(
              key: const ValueKey('schedule-date-tab'),
              icon: Icons.calendar_month_rounded,
              caption: 'Date',
              value: chatScheduleDayLabel(_day),
              active: !_showTime,
              onTap: () => setState(() => _showTime = false),
            ),
            const SizedBox(width: 10),
            _tab(
              key: const ValueKey('schedule-time-tab'),
              icon: Icons.access_time_rounded,
              caption: 'Time',
              value: time,
              active: _showTime,
              onTap: () => setState(() => _showTime = true),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Grow or shrink smoothly between the calendar and the wheel.
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: _showTime ? _timeWheel() : _calendar(),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: _valid ? _tint : const Color(0xFFFFEDEF),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(
                _valid ? Icons.schedule_send_rounded : Icons.error_outline,
                size: 18,
                color: _valid ? authRed : _danger,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  _valid
                      ? 'Sends $dayText at $time'
                      : 'Choose a time at least one minute from now',
                  key: const ValueKey('schedule-summary'),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _valid ? authRed : _danger,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const ValueKey('schedule-confirm'),
          onPressed: _valid ? () => Navigator.pop(context, _when) : null,
          icon: const Icon(Icons.schedule_send_rounded, size: 20),
          label: const Text('Schedule'),
          style: FilledButton.styleFrom(
            backgroundColor: authRed,
            disabledBackgroundColor: const Color(0xFFE6D3DA),
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
