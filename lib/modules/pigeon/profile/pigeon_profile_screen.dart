import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../../actionhash/media/pixel_image.dart';
import '../../actionhash/models/obj_ah_item.dart';
import '../models/pigeon_models.dart';
import '../services/pigeon_api.dart';
import '../services/pigeon_image_picker.dart';
import '../services/pigeon_profile_preferences.dart';
import '../widgets/verified_badge.dart';

class PigeonProfileScreen extends StatefulWidget {
  const PigeonProfileScreen({
    required this.profile,
    required this.api,
    required this.badges,
    required this.feedScope,
    required this.showBadges,
    required this.onFeedScopeChanged,
    required this.onShowBadgesChanged,
    super.key,
  });

  final PigeonProfile profile;
  final PigeonApi api;
  final List<ObjAhItem> badges;
  final PigeonFeedScope feedScope;
  final bool showBadges;
  final Future<void> Function(PigeonFeedScope) onFeedScopeChanged;
  final ValueChanged<bool> onShowBadgesChanged;

  @override
  State<PigeonProfileScreen> createState() => _PigeonProfileScreenState();
}

class _PigeonProfileScreenState extends State<PigeonProfileScreen> {
  late final TextEditingController _bioController;
  bool _saving = false;
  String? _error;
  late PigeonFeedScope _feedScope;
  late bool _showBadges;
  Uint8List? _selectedPhotoBytes;
  String? _selectedPhotoDataUri;

  @override
  void initState() {
    super.initState();
    _bioController = TextEditingController(text: widget.profile.bio);
    _feedScope = widget.feedScope;
    _showBadges = widget.showBadges;
  }

  @override
  void dispose() {
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final image = await pickPigeonImage();
      if (image == null || !mounted) return;
      setState(() {
        _selectedPhotoBytes = image.bytes;
        _selectedPhotoDataUri = image.dataUri;
        _error = null;
      });
    } on PigeonImageException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Não foi possível abrir a galeria.');
    }
  }

  Future<void> _setFeedScope(PigeonFeedScope scope) async {
    try {
      await PigeonProfilePreferences.setFeedScope(scope);
      if (!mounted) return;
      setState(() => _feedScope = scope);
      await widget.onFeedScopeChanged(scope);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Não foi possível salvar a opção do feed.');
      }
    }
  }

  Future<void> _setShowBadges(bool show) async {
    try {
      await PigeonProfilePreferences.setShowBadges(show);
      if (!mounted) return;
      setState(() => _showBadges = show);
      widget.onShowBadgesChanged(show);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Não foi possível salvar a opção de badges.');
      }
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await widget.api.updateProfile(
        bio: _bioController.text.trim(),
        photoDataUri: _selectedPhotoDataUri,
      );
      if (mounted) Navigator.of(context).pop(updated);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Não foi possível atualizar o perfil no servidor.';
        });
      }
    }
  }

  Widget _avatar(EnxosPalette palette) {
    final photoUrl = widget.profile.avatarUrl;
    return CircleAvatar(
      radius: 48,
      backgroundColor: palette.borderAvatar,
      child: ClipOval(
        child: _selectedPhotoBytes != null
            ? Image.memory(
                _selectedPhotoBytes!,
                width: 96,
                height: 96,
                fit: BoxFit.cover,
              )
            : photoUrl != null
            ? Image.network(
                photoUrl,
                width: 96,
                height: 96,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _initialAvatar(palette),
              )
            : _initialAvatar(palette),
      ),
    );
  }

  Widget _initialAvatar(EnxosPalette palette) => Container(
    width: 96,
    height: 96,
    alignment: Alignment.center,
    color: palette.borderAvatar,
    child: Text(
      widget.profile.initial,
      style: TextStyle(
        color: palette.textPrimary,
        fontSize: 34,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _profileCover(EnxosPalette palette) {
    final visibleBadges = widget.badges
        .where(
          (item) =>
              item.typeobj.toLowerCase() == 'badge' &&
              (item.imagePixel?.trim().isNotEmpty ?? false),
        )
        .toList(growable: false);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 54),
          decoration: BoxDecoration(
            color: palette.card,
            border: Border.all(color: palette.border),
            borderRadius: BorderRadius.circular(14),
          ),
          child: !_showBadges
              ? const SizedBox(height: 80)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Capa de badges',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (visibleBadges.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Center(
                          child: Text(
                            'Nenhuma badge com imagepixel no inventário.',
                            style: TextStyle(
                              color: palette.textMuted,
                              fontSize: 12,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: visibleBadges.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                              childAspectRatio: 0.75,
                            ),
                        itemBuilder: (context, index) {
                          final badge = visibleBadges[index];
                          return Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: palette.input,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: palette.border),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 42,
                                  height: 42,
                                  child: PixelImage(
                                    imagePixel: badge.imagePixel,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  badge.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (badge.description.isNotEmpty)
                                  Text(
                                    badge.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: palette.textSecondary,
                                      fontSize: 9,
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
        ),
        Positioned(left: 16, bottom: 0, child: _avatar(palette)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);

    return Scaffold(
      backgroundColor: palette.page,
      appBar: AppBar(
        backgroundColor: palette.card,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        title: Text(
          'Editar perfil',
          style: TextStyle(color: palette.textPrimary),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          children: [
            _profileCover(palette),
            const SizedBox(height: 48),
            const SizedBox(height: 12),
            Center(
              child: OutlinedButton.icon(
                onPressed: _saving ? null : _pickPhoto,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Escolher foto da galeria'),
              ),
            ),
            Row(
              children: [
                Text(
                  'Nome de perfil:',
                  style: TextStyle(color: palette.textSecondary, fontSize: 12),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          widget.profile.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      VerifiedBadge(
                        verification: widget.profile.verification,
                        size: 15,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: _feedScope == PigeonFeedScope.global
                      ? 'Feed global'
                      : 'Feed de contatos',
                  visualDensity: VisualDensity.compact,
                  onPressed: _saving
                      ? null
                      : () => _setFeedScope(
                          _feedScope == PigeonFeedScope.global
                              ? PigeonFeedScope.contacts
                              : PigeonFeedScope.global,
                        ),
                  icon: Icon(
                    _feedScope == PigeonFeedScope.global
                        ? Icons.public
                        : Icons.contacts_outlined,
                    color: palette.textPrimary,
                  ),
                ),
                IconButton(
                  tooltip: _showBadges ? 'Ocultar badges' : 'Mostrar badges',
                  visualDensity: VisualDensity.compact,
                  onPressed: _saving
                      ? null
                      : () => _setShowBadges(!_showBadges),
                  icon: Icon(
                    _showBadges
                        ? Icons.workspace_premium
                        : Icons.workspace_premium_outlined,
                    color: _showBadges ? Colors.amber : palette.textMuted,
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Pigeon ID: ${widget.profile.id}',
                style: TextStyle(color: palette.textSecondary, fontSize: 13),
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _bioController,
              minLines: 3,
              maxLines: 5,
              maxLength: 240,
              decoration: InputDecoration(
                labelText: 'Biografia',
                hintText: 'Escreva aqui a sua biografia...',
                alignLabelWithHint: true,
                filled: true,
                fillColor: palette.input,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: Color(0xFF1D9BF0),
                    width: 2,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: Color(0xFF1D9BF0),
                    width: 2,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: Color(0xFF0C85D0),
                    width: 2,
                  ),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFEF4444)),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Guardando...' : 'Guardar perfil'),
            ),
            const SizedBox(height: 12),
            Text(
              'Biografia e foto são atualizadas no servidor Pigeon. O nome público é o seu ID.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
