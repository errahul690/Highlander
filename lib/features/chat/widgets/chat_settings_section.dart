import 'package:flutter/material.dart';
import 'package:Highlanders/core/theme/theme.dart';

class ChatSettingsSection extends StatelessWidget {
  const ChatSettingsSection({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.subtitle,
    this.footer,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final String? subtitle, footer;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: Color(0xFFEAE7E9)),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFFBEAF0),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 21, color: clubRed),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: clubInk,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 12),
            Text(
              subtitle!,
              style: const TextStyle(
                color: authMuted,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 8),
          child,
          if (footer != null) ...[
            const Divider(height: 24, color: Color(0xFFF0EDEF)),
            Text(
              footer!,
              style: const TextStyle(
                color: authMuted,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class ChatSettingsToggle extends StatelessWidget {
  const ChatSettingsToggle({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.tileKey,
  });

  final String title, subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Key? tileKey;

  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
    key: tileKey,
    contentPadding: const EdgeInsets.symmetric(vertical: 4),
    activeThumbColor: Colors.white,
    activeTrackColor: clubRed,
    title: Text(
      title,
      style: const TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        color: clubInk,
      ),
    ),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        subtitle,
        style: const TextStyle(fontSize: 12.5, height: 1.4, color: authMuted),
      ),
    ),
    value: value,
    onChanged: onChanged,
  );
}
