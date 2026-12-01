// OMNIA: lê as pastas compartilhadas deste Windows direto do registro
// (HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer\Shares), sem abrir
// processo nenhum, para não piscar janela no servidor. Só no Windows.

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart';
import 'package:win32/win32.dart' as w;

const String _kChaveShares =
    r'SYSTEM\CurrentControlSet\Services\LanmanServer\Shares';

/// Nomes das pastas compartilhadas por este computador (sem as
/// administrativas, que terminam em $). Vazio fora do Windows ou sem acesso.
List<String> compartilhamentosDoWindows() {
  if (!Platform.isWindows) return const [];
  final chave = calloc<IntPtr>();
  final caminho = _kChaveShares.toNativeUtf16();
  final nome = w.wsalloc(260);
  final tamanho = calloc<Uint32>();
  final nomes = <String>[];
  try {
    if (w.RegOpenKeyEx(w.HKEY_LOCAL_MACHINE, caminho, 0, w.REG_SAM_FLAGS.KEY_READ, chave) !=
        w.WIN32_ERROR.ERROR_SUCCESS) {
      return const [];
    }
    for (var i = 0; i < 500; i++) {
      tamanho.value = 260;
      final r = w.RegEnumValue(
          chave.value, i, nome, tamanho, nullptr, nullptr, nullptr, nullptr);
      if (r == w.WIN32_ERROR.ERROR_NO_MORE_ITEMS) break;
      if (r == w.WIN32_ERROR.ERROR_SUCCESS) {
        nomes.add(nome.toDartString(length: tamanho.value));
      } else if (r != w.WIN32_ERROR.ERROR_MORE_DATA) {
        break;
      }
    }
    w.RegCloseKey(chave.value);
  } finally {
    malloc.free(caminho);
    calloc.free(nome);
    calloc.free(chave);
    calloc.free(tamanho);
  }
  return lerCompartilhamentos(nomes.join('\n'));
}

/// IP deste computador na rede local (192.168, 10 ou 172.16–31).
Future<String> meuIpLan() async {
  final ips = <String>[];
  try {
    for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
      for (final a in i.addresses) {
        ips.add(a.address);
      }
    }
  } catch (_) {}
  return ipLanPreferido(ips);
}
