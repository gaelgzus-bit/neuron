import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'auth_state.dart';
import 'enxos_watercolor_state.dart';

/// Entrega o id_pub da sessão logada ao [EnxosWatercolorState].
///
/// Sem isso o heartbeat nunca sai: o estado só tem o watercolor (que ele mesmo
/// busca a cada 12s), mas o id_pub fica nulo e o envio é pulado em silêncio
/// ("pop pulado: id_pub=null"). Ao sair da conta, limpa o id_pub para o PoP
/// parar de ser creditado.
///
/// Coloque UMA vez dentro do Stack do EnxosShell:
///   const WatercolorSessionSync(),
class WatercolorSessionSync extends StatelessWidget {
  const WatercolorSessionSync({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final watercolor = context.read<EnxosWatercolorState>();

    final String? idPub = auth.isAuthenticated ? auth.publicId : null;

    if (idPub != null && idPub.isNotEmpty) {
      if (idPub != watercolor.idPub) {
        // Depois do frame, para não mexer no estado durante o build.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          watercolor.updateSession(idPub: idPub, triggerPopNow: true);
        });
      }
    } else if (watercolor.idPub != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        watercolor.clearSession();
      });
    }

    return const SizedBox.shrink();
  }
}