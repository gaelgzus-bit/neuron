import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../models/pigeon_models.dart';
import '../services/pigeon_api.dart';
import '../services/pigeon_image_picker.dart';
import '../widgets/verified_badge.dart';

class PigeonProfileScreen extends StatefulWidget {
  const PigeonProfileScreen({
    required this.profile,
    required this.api,
    super.key,
  });

  final PigeonProfile profile;
  final PigeonApi api;

  @override
  State<PigeonProfileScreen> createState() => _PigeonProfileScreenState();
}

class _PigeonProfileScreenState extends State<PigeonProfileScreen> {
  late final TextEditingController _bioController;
  bool _saving = false;
  String? _error;
  Uint8List? _selectedPhotoBytes;
  String? _selectedPhotoDataUri;

  @override
  void initState() {
    super.initState();
    _bioController = TextEditingController(text: widget.profile.bio);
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
            Center(child: _avatar(palette)),
            const SizedBox(height: 12),
            Center(
              child: OutlinedButton.icon(
                onPressed: _saving ? null : _pickPhoto,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Escolher foto da galeria'),
              ),
            ),
            Center(
              child: Text(
                'Nome de perfil: ${widget.profile.id}',
                style: TextStyle(color: palette.textSecondary, fontSize: 13),
              ),
            ),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.profile.id,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  VerifiedBadge(
                    verification: widget.profile.verification,
                    size: 16,
                  ),
                ],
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
