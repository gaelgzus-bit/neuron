import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'auth_state.dart';
import 'enxos_watercolor_state.dart';

/// Entrega o id_pub da sessão logada ao [EnxosWatercolorState].
///
/// Sem isso o heartbeat nunca sai: o estado só tem o dtts (que ele mesmo
/// busca a cada 12s), mas o id_pub fica nulo e o envio é pulado em silêncio
/// ("pop pulado: id_pub=null").
///
/// Coloque UMA vez dentro do Stack do EnxosShell:
///   const WatercolorSessionSync(),
class WatercolorSessionSync extends StatelessWidget {
  const WatercolorSessionSync({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final watercolor = context.read<EnxosWatercolorState>();

    // AJUSTE AQUI: use o getter do AuthState que guarda o id público logado.
    final String? idPub = auth.isAuthenticated ? auth.idPub : null;

    if (idPub != null && idPub.isNotEmpty && idPub != watercolor.idPub) {
      // Depois do frame, para não mexer no estado durante o build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        watercolor.updateSession(idPub: idPub, triggerPopNow: true);
      });
    }

    return const SizedBox.shrink();
  }
}