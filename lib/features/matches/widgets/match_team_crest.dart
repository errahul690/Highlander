import 'package:flutter/material.dart';

import 'package:Highlanders/shared/branding/club_identity.dart';
import 'package:Highlanders/shared/widgets/club_crest.dart';

/// Equal crest frames, including when a team has no configured logo.
class MatchTeamCrest extends StatelessWidget {
  const MatchTeamCrest({
    super.key,
    required this.team,
    this.logo = '',
    this.size = 58,
    this.showDisc = true,
  });

  final String team, logo;
  final double size;
  final bool showDisc;

  @override
  Widget build(BuildContext context) {
    final asset = isNorthEastClub(team)
        ? 'assets/images/club-logo.png'
        : team.toLowerCase().contains('kerala')
        ? 'assets/images/kerala-blasters-logo.png'
        : null;
    final content = logo.trim().isEmpty && asset != null
        ? Image.asset(asset, fit: BoxFit.contain)
        : logo.trim().isNotEmpty || showDisc
        ? ClubCrest(
            team: team,
            logo: logo.trim(),
            size: showDisc ? size * .8 : size,
            disc: false,
          )
        : Text(
            _teamInitials(team),
            style: TextStyle(
              color: const Color(0xFF20202A),
              fontWeight: FontWeight.w800,
              fontSize: size * .28,
            ),
          );

    if (!showDisc) {
      return SizedBox(width: size, height: size, child: content);
    }

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .1),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFE3DFE8)),
      ),
      child: content,
    );
  }
}

String _teamInitials(String team) {
  final words = team
      .split(' ')
      .where((word) => word.isNotEmpty && word.toLowerCase() != 'fc')
      .toList();
  return words.take(2).map((word) => word[0]).join().toUpperCase();
}
