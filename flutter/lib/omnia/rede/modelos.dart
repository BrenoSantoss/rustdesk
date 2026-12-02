// OMNIA: dados da rede intranet, como chegam do cadastro (Supabase).
// Sem dependência do app, para testar com `flutter test`.

DateTime? _data(dynamic v) =>
    v is String && v.isNotEmpty ? DateTime.parse(v).toLocal() : null;

String _texto(dynamic v) => v is String ? v : '';

String? _textoOuNulo(dynamic v) => v is String && v.isNotEmpty ? v : null;

bool _sim(dynamic v) => v == true;

List<Map<String, dynamic>> _lista(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : const [];

/// Convite que chegou para este computador.
class Convite {
  const Convite({
    required this.id,
    required this.redeNome,
    required this.convidadoPor,
    required this.usuario,
    required this.compartilhaPastas,
    required this.expiraEm,
  });

  final String id;
  final String redeNome;
  final String convidadoPor;

  /// Com qual usuário o computador entra; null = sem pessoa.
  final String? usuario;
  final bool compartilhaPastas;
  final DateTime? expiraEm;

  factory Convite.fromJson(Map<String, dynamic> j) => Convite(
        id: _texto(j['id']),
        redeNome: _texto(j['rede_nome']),
        convidadoPor: _texto(j['convidado_por']),
        usuario: _textoOuNulo(j['usuario']),
        compartilhaPastas: _sim(j['compartilha_pastas']),
        expiraEm: _data(j['expira_em']),
      );
}

/// O que o cadastro sabe deste computador.
class EstadoAparelho {
  const EstadoAparelho({
    required this.registrado,
    this.redeId,
    this.redeNome,
    this.usuario,
    this.nomeMembro,
    this.nivel,
    this.compartilhaPastas = false,
    this.convites = const [],
  });

  final bool registrado;
  final String? redeId;
  final String? redeNome;
  final String? usuario;
  final String? nomeMembro;
  final String? nivel;
  final bool compartilhaPastas;
  final List<Convite> convites;

  bool get naRede => redeId != null;
  bool get souMaster => nivel == 'master';

  factory EstadoAparelho.fromJson(Map<String, dynamic> j) {
    final rede = j['rede'] is Map ? Map<String, dynamic>.from(j['rede']) : null;
    final membro =
        j['membro'] is Map ? Map<String, dynamic>.from(j['membro']) : null;
    return EstadoAparelho(
      registrado: _sim(j['registrado']),
      redeId: _textoOuNulo(rede?['id']),
      redeNome: _textoOuNulo(rede?['nome']),
      usuario: _textoOuNulo(membro?['usuario']),
      nomeMembro: _textoOuNulo(membro?['nome']),
      nivel: _textoOuNulo(membro?['nivel']),
      compartilhaPastas: _sim(j['compartilha_pastas']),
      convites: _lista(j['convites']).map(Convite.fromJson).toList(),
    );
  }
}

class Membro {
  const Membro({
    required this.id,
    required this.usuario,
    required this.nome,
    required this.nivel,
    required this.ativo,
  });

  final String id;
  final String usuario;
  final String nome;
  final String nivel;
  final bool ativo;

  factory Membro.fromJson(Map<String, dynamic> j) => Membro(
        id: _texto(j['id']),
        usuario: _texto(j['usuario']),
        nome: _texto(j['nome']),
        nivel: _texto(j['nivel']),
        ativo: _sim(j['ativo']),
      );
}

/// Computador que está na rede.
class DispositivoRede {
  const DispositivoRede({
    required this.id,
    required this.rustdeskId,
    required this.apelido,
    required this.nomeOriginal,
    required this.tipo,
    required this.membroId,
    required this.membroUsuario,
    required this.compartilhaPastas,
    required this.vistoEm,
    this.acessoMaster = false,
    this.servicoAtivo = false,
  });

  final String id;
  final String rustdeskId;
  final String apelido;
  final String nomeOriginal;
  final String tipo;
  final String? membroId;
  final String? membroUsuario;
  final bool compartilhaPastas;
  final DateTime? vistoEm;

  /// O computador já gerou e guardou a senha que o master usa para entrar.
  final bool acessoMaster;

  /// O OMNIA dele roda como serviço (acesso de administrador e tela de login).
  final bool servicoAtivo;

  /// Apelido do master; senão o nome do Windows; senão o ID.
  String get nomeMostrado => apelido.isNotEmpty
      ? apelido
      : (nomeOriginal.isNotEmpty ? nomeOriginal : rustdeskId);

  factory DispositivoRede.fromJson(Map<String, dynamic> j) => DispositivoRede(
        id: _texto(j['id']),
        rustdeskId: _texto(j['rustdesk_id']),
        apelido: _texto(j['apelido']),
        nomeOriginal: _texto(j['nome_original']),
        tipo: _texto(j['tipo']),
        membroId: _textoOuNulo(j['membro_id']),
        membroUsuario: _textoOuNulo(j['membro_usuario']),
        compartilhaPastas: _sim(j['compartilha_pastas']),
        vistoEm: _data(j['visto_em']),
        acessoMaster: _sim(j['acesso_master']),
        servicoAtivo: _sim(j['servico_ativo']),
      );
}

/// Convite enviado pelo master.
class ConviteEnviado {
  const ConviteEnviado({
    required this.id,
    required this.rustdeskIdDestino,
    required this.situacao,
    required this.membroId,
    required this.usuario,
    required this.compartilhaPastas,
    required this.destinoRegistrado,
    required this.criadoEm,
    required this.expiraEm,
  });

  final String id;
  final String rustdeskIdDestino;

  /// pendente, aceito, recusado, cancelado ou expirado.
  final String situacao;
  final String? membroId;
  final String? usuario;
  final bool compartilhaPastas;

  /// False: o computador ainda não abriu o OMNIA novo.
  final bool destinoRegistrado;
  final DateTime? criadoEm;
  final DateTime? expiraEm;

  bool get pendente => situacao == 'pendente';

  factory ConviteEnviado.fromJson(Map<String, dynamic> j) => ConviteEnviado(
        id: _texto(j['id']),
        rustdeskIdDestino: _texto(j['rustdesk_id_destino']),
        situacao: _texto(j['situacao']),
        membroId: _textoOuNulo(j['membro_id']),
        usuario: _textoOuNulo(j['usuario']),
        compartilhaPastas: _sim(j['compartilha_pastas']),
        destinoRegistrado: _sim(j['destino_registrado']),
        criadoEm: _data(j['criado_em']),
        expiraEm: _data(j['expira_em']),
      );
}

/// O computador que compartilha as pastas da rede, como os outros o veem.
class PastasDaRede {
  const PastasDaRede({
    required this.servidorId,
    required this.servidorNome,
    required this.ipLan,
    required this.pastas,
    this.atualizadoEm,
    this.host = '',
  });

  final String servidorId;
  final String servidorNome;

  /// Nome do Windows do servidor (ex.: SVC-SERVIDOR), para \\SVC-SERVIDOR\pasta.
  final String host;

  /// IP do servidor na rede da empresa (vazio até ele publicar).
  final String ipLan;
  final List<String> pastas;
  final DateTime? atualizadoEm;

  /// null quando ninguém da rede compartilha pastas.
  static PastasDaRede? fromJson(Map<String, dynamic> j) {
    final s = j['servidor'];
    if (s is! Map) return null;
    final m = Map<String, dynamic>.from(s);
    final pastas = m['pastas'];
    return PastasDaRede(
      servidorId: _texto(m['rustdesk_id']),
      servidorNome: _texto(m['nome']),
      ipLan: _texto(m['ip_lan']),
      pastas: pastas is List ? pastas.whereType<String>().toList() : const [],
      atualizadoEm: _data(m['atualizado_em']),
      host: _texto(m['host']),
    );
  }
}

/// O que o servidor publica sobre si: IP da rede local e pastas.
class MinhasPastas {
  const MinhasPastas({required this.ip, required this.pastas});

  final String ip;
  final List<String> pastas;
}

/// Tudo o que o master vê em "Pessoas e computadores".
class Painel {
  const Painel({
    required this.redeId,
    required this.redeNome,
    required this.euId,
    required this.membros,
    required this.dispositivos,
    required this.convites,
  });

  final String redeId;
  final String redeNome;
  final String euId;
  final List<Membro> membros;
  final List<DispositivoRede> dispositivos;
  final List<ConviteEnviado> convites;

  DispositivoRede? noId(String rustdeskId) {
    for (final d in dispositivos) {
      if (d.rustdeskId == rustdeskId) return d;
    }
    return null;
  }

  ConviteEnviado? pendentePara(String rustdeskId) {
    for (final c in convites) {
      if (c.pendente && c.rustdeskIdDestino == rustdeskId) return c;
    }
    return null;
  }

  DispositivoRede? get servidorDasPastas {
    for (final d in dispositivos) {
      if (d.compartilhaPastas) return d;
    }
    return null;
  }

  factory Painel.fromJson(Map<String, dynamic> j) {
    final rede = j['rede'] is Map ? Map<String, dynamic>.from(j['rede']) : {};
    final eu = j['eu'] is Map ? Map<String, dynamic>.from(j['eu']) : {};
    return Painel(
      redeId: _texto(rede['id']),
      redeNome: _texto(rede['nome']),
      euId: _texto(eu['id']),
      membros: _lista(j['membros']).map(Membro.fromJson).toList(),
      dispositivos:
          _lista(j['dispositivos']).map(DispositivoRede.fromJson).toList(),
      convites: _lista(j['convites']).map(ConviteEnviado.fromJson).toList(),
    );
  }
}
