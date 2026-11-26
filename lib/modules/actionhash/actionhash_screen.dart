import 'package:flutter/material.dart';

import '../../core/enxos/enx_module.dart';
import '../../core/enxos/enxos_shell.dart';
import 'screens/actionhash_body.dart';

class ActionHashScreen extends StatelessWidget {
  const ActionHashScreen({required this.onLauncherTap, super.key});

  final EnxosLauncherCallback onLauncherTap;

  @override
  Widget build(BuildContext context) => EnxosShell(
    module: EnxModule.actionHash,
    onLauncherTap: onLauncherTap,
    child: ActionHashBody(onLauncherTap: onLauncherTap),
  );
}
