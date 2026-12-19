import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Uma versão publicada no GitHub do DrogaBit.
class VersaoPublicada {
  const VersaoPublicada({
    required this.versao,
    required this.pagina,
    this.apk,
  });

  /// Número da versão, sem o "v" (ex.: "1.5.2").
  final String versao;

  /// Página da versão no GitHub.
  final String pagina;

  /// Endereço direto do arquivo .apk (baixa no navegador).
  final String? apk;

  String get endereco => apk ?? pagina;
}

/// Procura versão nova do DrogaBit nas Releases públicas do GitHub.
///
/// Consulta no máximo 1 vez a cada 20 horas ao abrir o app (ou quando o
/// usuário toca em "Procurar atualização"). Nenhum dado pessoal ou de saúde
/// é enviado na consulta.
class Atualizacao extends ChangeNotifier {
  Atualizacao._();
  static final instancia = Atualizacao._();

  static const _channel = MethodChannel('br.com.antigravity.drogabit/native');
  static const _endereco =
      'https://api.github.com/repos/dr-ozzy/drogabit/releases/latest';
  static const _intervalo = Duration(hours: 20);
  static const _versaoFallback = '1.5.3';

  String? instalada;
  VersaoPublicada? nova;
  String? _dispensada;

  /// Versão nova que ainda não foi dispensada pelo usuário.
  VersaoPublicada? get aviso =>
      nova != null && nova!.versao != _dispensada ? nova : null;

  Future<String> versaoInstalada() async {
    if (instalada != null) return instalada!;
    try {
      final v = await _channel.invokeMethod<String>('getAppVersion');
      instalada =
          (v != null && v.trim().isNotEmpty) ? v.trim() : _versaoFallback;
    } catch (_) {
      instalada = _versaoFallback;
    }
    return instalada!;
  }

  Future<bool> abrirDownload(VersaoPublicada versao) async {
    final url = versao.endereco;
    if (!_doGitHub(url)) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('openUrl', {'url': url});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Consulta o GitHub. Sem [forcar], respeita o intervalo de 20 horas.
  Future<VersaoPublicada?> verificar({bool forcar = false}) async {
    HttpClient? client;
    try {
      int ultimaMs = 0;
      try {
        final rawPrefs = await _channel.invokeMethod<Map>('getUpdatePrefs');
        if (rawPrefs != null) {
          final ts = rawPrefs['lastCheckMs'];
          if (ts is int) ultimaMs = ts;
          final disp = rawPrefs['dismissedVersion']?.toString() ?? '';
          _dispensada = disp.isEmpty ? null : disp;
        }
      } catch (_) {}

      final atual = await versaoInstalada();
      final ultima = DateTime.fromMillisecondsSinceEpoch(ultimaMs);
      if (!forcar && DateTime.now().difference(ultima) < _intervalo) {
        return nova;
      }

      client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
      final req = await client.getUrl(Uri.parse(_endereco));
      req.headers.set('User-Agent', 'DrogaBit (app livre; Android)');
      req.headers.set('Accept', 'application/vnd.github+json');

      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode}');
      }

      final body = await res.transform(utf8.decoder).join();
      final agoraMs = DateTime.now().millisecondsSinceEpoch;
      try {
        await _channel.invokeMethod('saveUpdatePrefs', {'lastCheckMs': agoraMs});
      } catch (_) {}

      final publicada = lerVersaoPublicada(jsonDecode(body));
      nova = publicada != null && versaoMaior(publicada.versao, atual)
          ? publicada
          : null;
      notifyListeners();
      return nova;
    } catch (_) {
      if (forcar) rethrow;
      return nova;
    } finally {
      client?.close(force: true);
    }
  }

  /// "Agora não": esconde o aviso desta versão (volta na próxima versão).
  Future<void> dispensar() async {
    final v = nova?.versao;
    if (v == null) return;
    _dispensada = v;
    notifyListeners();
    try {
      await _channel.invokeMethod('saveUpdatePrefs', {'dismissedVersion': v});
    } catch (_) {}
  }
}

/// Lê a resposta de "releases/latest" do GitHub.
VersaoPublicada? lerVersaoPublicada(Object? j) {
  if (j is! Map) return null;
  final tag = j['tag_name'];
  final pagina = j['html_url'];
  if (tag is! String || pagina is! String || !_doGitHub(pagina)) return null;
  if (j['draft'] == true || j['prerelease'] == true) return null;

  String? apk;
  final arquivos = j['assets'];
  if (arquivos is List) {
    for (final a in arquivos) {
      if (a is Map &&
          a['name'] is String &&
          (a['name'] as String).endsWith('.apk') &&
          a['browser_download_url'] is String &&
          _doGitHub(a['browser_download_url'] as String)) {
        apk = a['browser_download_url'] as String;
        break;
      }
    }
  }
  return VersaoPublicada(
    versao: tag.replaceFirst(RegExp('^[vV]'), ''),
    pagina: pagina,
    apk: apk,
  );
}

/// Só abre endereços do repositório oficial do DrogaBit no GitHub.
bool _doGitHub(String url) =>
    url.startsWith('https://github.com/dr-ozzy/drogabit/');

/// Verdadeiro se a versão [a] é mais nova que [b] ("1.10.0" > "1.9.2").
bool versaoMaior(String a, String b) {
  List<int> partes(String v) => [
        for (final p in v.split('+').first.split('.')) int.tryParse(p) ?? 0,
      ];
  final x = partes(a);
  final y = partes(b);
  for (var i = 0; i < 3; i++) {
    final m = i < x.length ? x[i] : 0;
    final n = i < y.length ? y[i] : 0;
    if (m != n) return m > n;
  }
  return false;
}
