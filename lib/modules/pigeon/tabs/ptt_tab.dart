import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../models/pigeon_models.dart';
import '../services/pigeon_audio_platform.dart';

class PttTab extends StatefulWidget {
  const PttTab({
    required this.contacts,
    required this.primary,
    required this.palette,
    required this.active,
    required this.onLoadGroups,
    required this.onCreateGroup,
    required this.onAddMembers,
    required this.onLeaveGroup,
    required this.onBlockGroup,
    required this.onSendPtt,
    required this.onGetNextPtt,
    required this.onAcknowledgePtt,
    super.key,
  });

  final List<PigeonProfile> contacts;
  final Color primary;
  final EnxosPalette palette;
  final bool active;
  final Future<List<PigeonPttGroup>> Function() onLoadGroups;
  final Future<void> Function(String name, List<String> memberIds)
  onCreateGroup;
  final Future<void> Function(int groupId, List<String> memberIds) onAddMembers;
  final Future<void> Function(int groupId) onLeaveGroup;
  final Future<void> Function(int groupId, bool blocked) onBlockGroup;
  final Future<void> Function(int groupId, String filePath) onSendPtt;
  final Future<PigeonGroupBeep?> Function(int groupId) onGetNextPtt;
  final Future<void> Function(int groupId, int beepId) onAcknowledgePtt;

  @override
  State<PttTab> createState() => _PttTabState();
}

class _PttTabState extends State<PttTab> {
  static const _maximumGroupMembers = 20;
  static const _maximumTalkDuration = Duration(seconds: 10);
  final List<PigeonPttGroup> _groups = [];
  PigeonPttGroup? _selected;
  Timer? _talkLimit;
  Timer? _pollTimer;
  bool _loading = false;
  bool _recording = false;
  bool _startingRecording = false;
  bool _stopAfterStart = false;
  bool _polling = false;
  bool _blocked = false;
  String? _error;
  String _status = 'Crie um grupo e adicione contatos para começar.';

  @override
  void initState() {
    super.initState();
    _refreshGroups();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _pollSelectedGroup(),
    );
  }

  @override
  void didUpdateWidget(covariant PttTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active && widget.active) {
      _refreshGroups();
    }
  }

  @override
  void dispose() {
    _talkLimit?.cancel();
    _pollTimer?.cancel();
    if (_recording) unawaited(_discardRecording());
    unawaited(PigeonAudioPlatform.stopPlayback());
    super.dispose();
  }

  Future<void> _discardRecording() async {
    try {
      final path = await PigeonAudioPlatform.stopRecording();
      await File(path).delete();
    } catch (_) {}
  }

  Future<void> _refreshGroups() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final groups = await widget.onLoadGroups();
      if (!mounted) return;
      setState(() {
        _groups
          ..clear()
          ..addAll(groups);
        final selectedId = _selected?.id;
        PigeonPttGroup? refreshedSelection;
        if (selectedId != null) {
          for (final group in groups) {
            if (group.id == selectedId) {
              refreshedSelection = group;
              break;
            }
          }
        }
        _selected = refreshedSelection;
        if (_selected == null && groups.isNotEmpty) _selected = groups.first;
        _blocked = _selected?.blocked ?? false;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Não foi possível carregar os grupos: $error');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createGroup() async {
    final nameController = TextEditingController();
    final selectedIds = <String>{};
    final details = await showDialog<({String name, List<String> members})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: widget.palette.modal,
          title: Text(
            'Criar grupo PTT',
            style: TextStyle(color: widget.palette.textPrimary),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  maxLength: 40,
                  decoration: const InputDecoration(labelText: 'Nome do grupo'),
                  onChanged: (_) => setDialogState(() {}),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${selectedIds.length + 1}/$_maximumGroupMembers participantes (inclui você)',
                    style: TextStyle(
                      color: widget.palette.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final contact in widget.contacts)
                        CheckboxListTile(
                          dense: true,
                          value: selectedIds.contains(contact.id),
                          title: Text(
                            contact.name,
                            style: TextStyle(color: widget.palette.textPrimary),
                          ),
                          subtitle: Text(contact.id),
                          onChanged: selectedIds.length >=
                                      _maximumGroupMembers - 1 &&
                                  !selectedIds.contains(contact.id)
                              ? null
                              : (selected) => setDialogState(() {
                                  if (selected == true) {
                                    selectedIds.add(contact.id);
                                  } else {
                                    selectedIds.remove(contact.id);
                                  }
                                }),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: nameController.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, (
                      name: nameController.text.trim(),
                      members: selectedIds.toList(),
                    )),
              child: const Text('Criar'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    if (details == null) return;
    try {
      await widget.onCreateGroup(details.name, details.members);
      await _refreshGroups();
    } catch (error) {
      if (mounted) setState(() => _error = 'Não foi possível criar o grupo: $error');
    }
  }

  Future<void> _addMembers() async {
    final group = _selected;
    if (group == null) return;
    final selectedIds = <String>{};
    final availableSlots = _maximumGroupMembers - group.memberCount;
    final memberIds = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: widget.palette.modal,
          title: Text(
            'Adicionar contatos',
            style: TextStyle(color: widget.palette.textPrimary),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    availableSlots <= 0
                        ? 'Este grupo já atingiu o limite de $_maximumGroupMembers participantes.'
                        : 'Você pode adicionar até $availableSlots participantes.',
                    style: TextStyle(
                      color: widget.palette.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
                for (final contact in widget.contacts)
                  CheckboxListTile(
                    dense: true,
                    value: selectedIds.contains(contact.id),
                    title: Text(contact.name),
                    subtitle: Text(contact.id),
                    onChanged: availableSlots <= 0 ||
                            (selectedIds.length >= availableSlots &&
                                !selectedIds.contains(contact.id))
                        ? null
                        : (selected) => setDialogState(() {
                            if (selected == true) {
                              selectedIds.add(contact.id);
                            } else {
                              selectedIds.remove(contact.id);
                            }
                          }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: selectedIds.isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, selectedIds.toList()),
              child: const Text('Adicionar'),
            ),
          ],
        ),
      ),
    );
    if (memberIds == null || memberIds.isEmpty) return;
    try {
      await widget.onAddMembers(group.id, memberIds);
      await _refreshGroups();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = 'Não foi possível adicionar contatos: $error',
        );
      }
    }
  }

  Future<void> _leaveGroup() async {
    final group = _selected;
    if (group == null) return;
    try {
      await widget.onLeaveGroup(group.id);
      setState(() => _selected = null);
      await _refreshGroups();
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Não foi possível sair do grupo: $error');
      }
    }
  }

  Future<void> _toggleBlocked() async {
    final group = _selected;
    if (group == null) return;
    try {
      await widget.onBlockGroup(group.id, !_blocked);
      if (mounted) setState(() => _blocked = !_blocked);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Não foi possível bloquear o grupo: $error');
      }
    }
  }

  Future<void> _startTalking() async {
    final group = _selected;
    if (group == null || _blocked || _recording || _startingRecording) return;
    _startingRecording = true;
    _stopAfterStart = false;
    _talkLimit?.cancel();
    try {
      await PigeonAudioPlatform.startRecording();
      _startingRecording = false;
      _recording = true;
      if (!mounted || _stopAfterStart) {
        await _finishTalking(group);
        return;
      }
      setState(() => _status = 'Transmitindo para ${group.name}...');
      _talkLimit = Timer(_maximumTalkDuration, _stopTalking);
    } catch (error) {
      _startingRecording = false;
      if (mounted) setState(() => _status = 'Não foi possível iniciar o PTT: $error');
    }
  }

  Future<void> _stopTalking() async {
    _talkLimit?.cancel();
    if (_startingRecording) {
      _stopAfterStart = true;
      return;
    }
    final group = _selected;
    if (!_recording || group == null) return;
    await _finishTalking(group);
  }

  Future<void> _finishTalking(PigeonPttGroup group) async {
    if (!_recording) return;
    _recording = false;
    try {
      final path = await PigeonAudioPlatform.stopRecording();
      await widget.onSendPtt(group.id, path);
      await File(path).delete().catchError((_) => File(path));
      if (mounted) setState(() => _status = 'PTT enviado ao grupo.');
    } catch (error) {
      if (mounted) setState(() => _status = 'Falha ao enviar PTT: $error');
    } finally {
      if (mounted) setState(() {});
    }
  }

  Future<void> _pollSelectedGroup() async {
    final group = _selected;
    if (!widget.active || group == null || _blocked || _polling || !mounted) {
      return;
    }
    _polling = true;
    try {
      final beep = await widget.onGetNextPtt(group.id);
      if (beep == null || !mounted) return;
      setState(() => _status = 'Reproduzindo PTT de ${beep.senderName}...');
      await PigeonAudioPlatform.play(beep.fileUrl);
      await widget.onAcknowledgePtt(group.id, beep.id);
      if (mounted) setState(() => _status = 'PTT recebido e reproduzido.');
    } catch (error) {
      if (mounted) setState(() => _error = 'Não foi possível reproduzir o PTT: $error');
    } finally {
      _polling = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  selected?.name ?? 'Grupos PTT',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: widget.palette.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Adicionar membros',
                onPressed: selected == null ? null : _addMembers,
                icon: const Icon(Icons.person_add_alt_1_outlined),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'leave') _leaveGroup();
                  if (value == 'block') _toggleBlocked();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'block',
                    child: Text(_blocked ? 'Desbloquear grupo' : 'Bloquear grupo'),
                  ),
                  const PopupMenuItem(
                    value: 'leave',
                    child: Text('Sair do grupo'),
                  ),
                ],
              ),
              IconButton(
                tooltip: 'Criar grupo',
                onPressed: _createGroup,
                icon: Icon(Icons.group_add_outlined, color: widget.primary),
              ),
            ],
          ),
        ),
        if (selected != null)
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                for (final group in _groups)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('${group.name} · ${group.memberCount}'),
                      selected: group.id == selected.id,
                      onSelected: (_) => setState(() {
                        _selected = group;
                        _blocked = group.blocked;
                      }),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: selected == null
              ? _groupList()
              : _groupConsole(selected),
        ),
      ],
    );
  }

  Widget _groupList() {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: widget.primary));
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            TextButton(onPressed: _refreshGroups, child: const Text('Tentar novamente')),
          ],
        ),
      );
    }
    if (_groups.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Você ainda não participa de grupos PTT.'),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _createGroup,
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Criar grupo'),
            ),
          ],
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        for (final group in _groups)
          Card(
            color: widget.palette.card,
            child: ListTile(
              leading: Icon(Icons.groups_outlined, color: widget.primary),
              title: Text(group.name),
              subtitle: Text('${group.memberCount} participantes'),
              trailing: group.blocked
                  ? const Icon(Icons.block, color: Colors.red)
                  : null,
              onTap: () => setState(() {
                _selected = group;
                _blocked = group.blocked;
              }),
            ),
          ),
      ],
    );
  }

  Widget _groupConsole(PigeonPttGroup group) {
    final blocked = _blocked;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            blocked ? Icons.volume_off_outlined : Icons.groups_2_outlined,
            size: 46,
            color: blocked ? widget.palette.textMuted : widget.primary,
          ),
          const SizedBox(height: 14),
          Text(
            blocked ? 'Grupo bloqueado' : 'PTT de grupo',
            style: TextStyle(
              color: widget.palette.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${group.memberCount} participantes · até 10 segundos',
            style: TextStyle(color: widget.palette.textSecondary),
          ),
          const SizedBox(height: 18),
          GestureDetector(
            onLongPressStart: blocked ? null : (_) => _startTalking(),
            onLongPressEnd: blocked ? null : (_) => _stopTalking(),
            onLongPressCancel: blocked ? null : _stopTalking,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: _recording ? 104 : 88,
              height: _recording ? 104 : 88,
              decoration: BoxDecoration(
                color: _recording
                    ? Colors.red
                    : widget.primary.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _recording ? Icons.mic : Icons.mic_none,
                color: _recording ? Colors.white : widget.primary,
                size: 42,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            _status,
            textAlign: TextAlign.center,
            style: TextStyle(color: widget.palette.textSecondary),
          ),
          const SizedBox(height: 8),
          Text(
            'Os PTT ficam na fila até cada participante ouvir.',
            style: TextStyle(color: widget.palette.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
