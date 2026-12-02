// OMNIA: o que o cartão do servidor mostra, decidido sem tocar no sistema.
//
// Recebe uma foto da situação (configurado? na rede da empresa? túnel
// aberto? pasta ligada?) e devolve os três pontos do anel, o título e as
// linhas de apoio. Fica separado de intranet.dart para ser testável sem a
// ponte do Rust.

import 'dart:async';

/// Estado de cada ponto do anel: servidor, rede e pasta, nesta ordem.
enum DotState { ok, warn, off, idle }

/// O botão principal do cartão.
enum IntranetAction { configure, connectFolder, openFolder, none }

const String kOmniaDefaultShares = 'Documentos=A:';
const String kOmniaLegacyShares = 'Documentos=A:;Fortes=F:';

class IntranetCheck {
  const IntranetCheck(this.state, this.label);
  final DotState state;
  final String label;
}

class IntranetSnapshot {
  const IntranetSnapshot({
    required this.configured,
    required this.onLan,
    required this.tunnelOpen,
    required this.folderMapped,
    required this.folderSupported,
    this.inNetwork = false,
  });

  /// Este computador está numa rede OMNIA: o servidor das pastas vem dela,
  /// sem configuração manual.
  final bool inNetwork;

  final bool configured;
  final bool onLan;
  final bool tunnelOpen;
  final bool folderMapped;

  /// Só o Windows liga a pasta como unidade (A:).
  final bool folderSupported;
}

class IntranetView {
  const IntranetView({
    required this.headline,
    required this.tone,
    required this.checks,
    required this.primaryAction,
  });

  final String headline;
  final DotState tone;
  final List<IntranetCheck> checks;
  final IntranetAction primaryAction;

  /// Os três pontos do anel, na ordem das linhas de apoio.
  List<DotState> get dots {
    if (checks.length == 3) return checks.map((c) => c.state).toList();
    return const [DotState.idle, DotState.idle, DotState.idle];
  }
}

/// A lista de pastas salva, sem o Fortes do padrão antigo.
String normalizeShares(String stored) {
  final v = stored.trim();
  if (v.isEmpty || v == kOmniaLegacyShares) return kOmniaDefaultShares;
  return v;
}

/// Uma checagem de pasta que demora demais conta como "não conectada".
/// Confere a pasta com limite de tempo. Pelo túnel o Windows às vezes demora
/// mais que o limite: aí vale a última situação conhecida ([previous]), para
/// o cartão não piscar entre "conectada" e "não conectada".
Future<bool> folderCheckWithTimeout(Future<bool> check, Duration limit,
    {bool? previous}) {
  // Unidade de rede perdida (ex.: o servidor caiu) faz o Windows responder
  // com erro (errno 53) em vez de "não existe": conta como não conectada.
  return check
      .timeout(limit, onTimeout: () => previous ?? false)
      .catchError((Object _) => false);
}

IntranetView describeIntranet(IntranetSnapshot s) {
  if (!s.configured && s.inNetwork) {
    return const IntranetView(
      headline: 'Aguardando o servidor das pastas',
      tone: DotState.idle,
      checks: [
        IntranetCheck(DotState.idle,
            'O master marca qual computador compartilha as pastas'),
      ],
      primaryAction: IntranetAction.none,
    );
  }
  if (!s.configured) {
    return const IntranetView(
      headline: 'Servidor não configurado',
      tone: DotState.idle,
      checks: [
        IntranetCheck(
            DotState.idle, 'Informe o ID e o IP do servidor em Configurar'),
      ],
      primaryAction: IntranetAction.configure,
    );
  }

  final connected = s.onLan || s.tunnelOpen;
  final IntranetCheck folder;
  if (!s.folderSupported) {
    folder = const IntranetCheck(
        DotState.idle, 'Pastas pelo botão Arquivos do servidor');
  } else if (connected && s.folderMapped) {
    folder = const IntranetCheck(DotState.ok, 'Pastas da rede conectadas');
  } else {
    folder = IntranetCheck(connected ? DotState.warn : DotState.idle,
        'Pastas da rede não conectadas');
  }

  final IntranetAction action;
  if (!s.folderSupported) {
    action = IntranetAction.none;
  } else if (connected && s.folderMapped) {
    action = IntranetAction.openFolder;
  } else {
    action = IntranetAction.connectFolder;
  }

  if (connected) {
    return IntranetView(
      headline: s.onLan
          ? 'Conectado pela rede da empresa'
          : 'Conectado à empresa pela intranet',
      tone: DotState.ok,
      checks: [
        const IntranetCheck(DotState.ok, 'Servidor ligado'),
        s.onLan
            ? const IntranetCheck(DotState.ok, 'Você está na empresa')
            : const IntranetCheck(
                DotState.ok, 'Fora da empresa, pela intranet OMNIA'),
        folder,
      ],
      primaryAction: action,
    );
  }

  return IntranetView(
    headline: 'Fora da empresa',
    tone: DotState.warn,
    checks: [
      const IntranetCheck(DotState.idle,
          'Se você está na empresa, o servidor pode estar desligado'),
      const IntranetCheck(DotState.warn, 'Você está fora da empresa'),
      folder,
    ],
    primaryAction: action,
  );
}
