import 'package:flutter/material.dart';
import 'package:Highlanders/core/theme/theme.dart';

class ChatHeaderBackground extends StatelessWidget {
  const ChatHeaderBackground({super.key});

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [clubBlood, clubRed],
      ),
      boxShadow: [
        BoxShadow(
          color: Color(0x18710021),
          blurRadius: 14,
          offset: Offset(0, 4),
        ),
      ],
    ),
  );
}
