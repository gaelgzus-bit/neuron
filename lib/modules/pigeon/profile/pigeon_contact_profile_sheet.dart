import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../../actionhash/media/pixel_image.dart';
import '../models/pigeon_models.dart';
import '../widgets/pigeon_avatar.dart';
import '../widgets/verified_badge.dart';

class PigeonContactProfileSheet extends StatelessWidget {
  const PigeonContactProfileSheet({
    required this.profile,
    required this.primary,
    required this.palette,
    super.key,
  });

  final PigeonProfile profile;
  final Color primary;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    final lastSeen = profile.isOnline
        ? 'Online agora'
        : (profile.lastSeen ?? 'Status indisponível');

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.84,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: palette.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                _cover(),
                Transform.translate(
                  offset: const Offset(0, -34),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: palette.modal,
                          shape: BoxShape.circle,
                        ),
                        child: PigeonAvatar(
                          profile: profile,
                          primary: primary,
                          palette: palette,
                          radius: 42,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: _PresencePill(
                            online: profile.isOnline,
                            value: lastSeen,
                            palette: palette,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Transform.translate(
                  offset: const Offset(0, -24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              profile.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          VerifiedBadge(
                            verification: profile.verification,
                            size: 19,
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: palette.input,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Pigeon ID  ${profile.id}',
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      _BioCard(
                        profile: profile,
                        primary: primary,
                        palette: palette,
                      ),
                      if (profile.showBadges) ...[
                        const SizedBox(height: 14),
                        _BadgeCover(profile: profile, palette: palette),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cover() => Container(
    height: 126,
    width: double.infinity,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [primary.withOpacity(0.9), primary.withOpacity(0.48)],
      ),
    ),
    child: Stack(
      children: [
        Positioned(
          right: -14,
          top: -34,
          child: Icon(
            Icons.forum_rounded,
            size: 156,
            color: Colors.white.withOpacity(0.12),
          ),
        ),
        Positioned(
          left: 18,
          top: 18,
          child: Text(
            'PIGEON',
            style: TextStyle(
              color: Colors.white.withOpacity(0.82),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.2,
            ),
          ),
        ),
      ],
    ),
  );
}

class _PresencePill extends StatelessWidget {
  const _PresencePill({
    required this.online,
    required this.value,
    required this.palette,
  });

  final bool online;
  final String value;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: palette.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: palette.border),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.08),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.circle,
          size: 9,
          color: online ? const Color(0xFF22C55E) : palette.textMuted,
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                online ? 'Status' : 'Visto por último',
                style: TextStyle(color: palette.textMuted, fontSize: 9),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _BioCard extends StatelessWidget {
  const _BioCard({
    required this.profile,
    required this.primary,
    required this.palette,
  });

  final PigeonProfile profile;
  final Color primary;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    final bio = profile.bio.trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_outlined, size: 17, color: primary),
              const SizedBox(width: 8),
              Text(
                'Sobre',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            bio.isEmpty ? 'Ainda não adicionou uma biografia.' : bio,
            style: TextStyle(
              color: bio.isEmpty ? palette.textMuted : palette.textSecondary,
              fontSize: 14,
              height: 1.5,
              fontStyle: bio.isEmpty ? FontStyle.italic : FontStyle.normal,
            ),
          ),
        ],
      ),
    );
  }
}

class _BadgeCover extends StatelessWidget {
  const _BadgeCover({required this.profile, required this.palette});

  final PigeonProfile profile;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: palette.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: palette.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.workspace_premium_outlined, color: palette.textPrimary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Coleção pública',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: palette.input,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${profile.badges.length}',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (profile.badges.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: Text(
                'Nenhum emblema público por enquanto.',
                style: TextStyle(color: palette.textMuted, fontSize: 12),
              ),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: profile.badges.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 0.9,
            ),
            itemBuilder: (context, index) {
              final badge = profile.badges[index];
              return Tooltip(
                message: badge.description,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: palette.input,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: PixelImage(imagePixel: badge.imagePixel),
                      ),
                      if (badge.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          badge.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    ),
  );
}
