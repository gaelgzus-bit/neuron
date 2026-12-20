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
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.82,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PigeonAvatar(
                  profile: profile,
                  primary: primary,
                  palette: palette,
                  radius: 42,
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        profile.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    VerifiedBadge(verification: profile.verification, size: 18),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Pigeon ID: ${profile.id}',
                  style: TextStyle(color: palette.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 14),
                _InfoCard(
                  label: 'Visto por último',
                  value: profile.isOnline
                      ? 'Online'
                      : (profile.lastSeen ?? 'Status indisponível'),
                  palette: palette,
                ),
                const SizedBox(height: 8),
                _InfoCard(
                  label: 'Biografia',
                  value: profile.bio.isEmpty
                      ? 'Sem biografia disponível.'
                      : profile.bio,
                  palette: palette,
                ),
                if (profile.showBadges) ...[
                  const SizedBox(height: 8),
                  _BadgeCover(profile: profile, palette: palette),
                ],
              ],
            ),
          ),
        ),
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
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: palette.card,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: palette.border),
    ),
    child: profile.badges.isEmpty
        ? Text(
            'Nenhum emblema público.',
            style: TextStyle(color: palette.textMuted, fontSize: 12),
          )
        : GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: profile.badges.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 4,
              mainAxisSpacing: 4,
              childAspectRatio: 0.95,
            ),
            itemBuilder: (context, index) {
              final badge = profile.badges[index];
              return Tooltip(
                message: badge.description,
                child: Column(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: PixelImage(imagePixel: badge.imagePixel),
                      ),
                    ),
                    if (badge.description.isNotEmpty)
                      Text(
                        badge.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 8,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: palette.input,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: palette.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: palette.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(color: palette.textPrimary, fontSize: 14)),
      ],
    ),
  );
}
