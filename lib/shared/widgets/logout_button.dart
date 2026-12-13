import 'package:flutter/material.dart';

import 'package:Highlanders/core/theme/theme.dart';

/// Card-style log out action shared by the Explore and Settings screens.
class LogoutButton extends StatelessWidget {
  const LogoutButton({
    super.key,
    required this.onTap,
    this.label = 'Log out',
    this.busy = false,
    this.enabled = true,
    this.accent = const Color(0xFFC92B20),
    this.tint = const Color(0xFFFBECEC),
  });

  final VoidCallback onTap;
  final String label;
  final bool busy;
  final bool enabled;
  final Color accent;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final active = enabled && !busy;
    return Semantics(
      button: true,
      enabled: active,
      label: label,
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: accent.withValues(alpha: 0.18)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: active ? onTap : null,
          splashColor: tint,
          highlightColor: tint.withValues(alpha: 0.5),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: tint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: busy
                      ? Padding(
                          padding: const EdgeInsets.all(11),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: accent,
                          ),
                        )
                      : Icon(Icons.logout_rounded, size: 20, color: accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        busy ? 'Logging out…' : label,
                        style: TextStyle(
                          color: accent,
                          fontFamily: clubFontFamily,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Sign out of this device',
                        style: TextStyle(
                          color: Color(0xFF8A8590),
                          fontFamily: clubFontFamily,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: accent.withValues(alpha: 0.6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
