// OMNIA: qualidade da imagem nas conexões.
//
// A "Ótima" do RustDesk começa com mais nitidez e se adapta sozinha quando a
// internet aperta (baixa a taxa e os quadros, depois sobe de novo). O padrão
// novo só valia para computadores nunca acessados; quem já estava salvo
// (como o servidor) ficava em "Balanceada". Aqui ela é aplicada uma vez por
// computador acessado; depois vale o que a pessoa escolher na barra.

import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';

const String kOmniaQualidadePeer = 'omnia-qualidade-v2';

Future<void> omniaQualidadeNaSessao(SessionID sessionId, String peerId) async {
  try {
    if (bind.mainGetPeerFlutterOptionSync(id: peerId, k: kOmniaQualidadePeer) ==
        'Y') {
      return;
    }
    await bind.sessionSetImageQuality(
        sessionId: sessionId, value: kRemoteImageQualityBest);
    await bind.sessionSetFlutterOption(
        sessionId: sessionId, k: kOmniaQualidadePeer, v: 'Y');
  } catch (_) {
    // Sem efeito na conexão: fica a qualidade que já estava.
  }
}
