import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const apiBase = String.fromEnvironment('API_BASE_URL', defaultValue: 'https://apps.therockguardian.com.br/api');

String get serverOrigin => apiBase.replaceFirst(RegExp(r'/api/?$'), '');

/// URL pública de um arquivo salvo no servidor (fotos).
String fileUrl(dynamic path) => (path == null || '$path'.isEmpty) ? '' : '$serverOrigin/storage/$path';

class ApiException implements Exception {
  final String message;
  final int? status;
  ApiException(this.message, [this.status]);
  @override
  String toString() => message;
}

class Api {
  static Future<String?> token() async => (await SharedPreferences.getInstance()).getString('token');
  static Future<void> saveToken(String t) async => (await SharedPreferences.getInstance()).setString('token', t);
  static Future<void> clearToken() async => (await SharedPreferences.getInstance()).remove('token');

  static Future<Map<String, String>> _headers({bool json = true}) async {
    final t = await token();
    return {
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
      if (t != null) 'Authorization': 'Bearer $t',
    };
  }

  static dynamic _decode(http.Response res) {
    dynamic body;
    try {
      body = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
    } catch (_) {
      throw ApiException('Resposta inválida do servidor (${res.statusCode}).', res.statusCode);
    }
    if (res.statusCode >= 400) {
      var msg = 'Falha na comunicação (${res.statusCode}).';
      if (body is Map) {
        if (body['errors'] is Map && (body['errors'] as Map).isNotEmpty) {
          final first = (body['errors'] as Map).values.first;
          msg = first is List && first.isNotEmpty ? first.first.toString() : first.toString();
        } else if (body['message'] != null) {
          msg = body['message'].toString();
        }
      }
      throw ApiException(msg, res.statusCode);
    }
    return body;
  }

  static Future<T> _guard<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on SocketException {
      throw ApiException('Sem conexão com o servidor.');
    } on http.ClientException {
      throw ApiException('Sem conexão com o servidor.');
    }
  }

  static Future<dynamic> get(String path) => _guard(() async =>
      _decode(await http.get(Uri.parse('$apiBase$path'), headers: await _headers()).timeout(const Duration(seconds: 20))));

  static Future<dynamic> post(String path, [Map<String, dynamic>? data]) => _guard(() async => _decode(await http
      .post(Uri.parse('$apiBase$path'), headers: await _headers(), body: jsonEncode(data ?? {}))
      .timeout(const Duration(seconds: 20))));

  static Future<dynamic> delete(String path) => _guard(() async =>
      _decode(await http.delete(Uri.parse('$apiBase$path'), headers: await _headers()).timeout(const Duration(seconds: 20))));

  /// Envio com arquivos. [files] = lista de (nome do campo, caminho do arquivo).
  static Future<dynamic> multipart(String path, Map<String, String> fields, List<MapEntry<String, String>> files) =>
      _guard(() async {
        final req = http.MultipartRequest('POST', Uri.parse('$apiBase$path'));
        req.headers.addAll(await _headers(json: false));
        req.fields.addAll(fields);
        for (final f in files) {
          req.files.add(await http.MultipartFile.fromPath(f.key, f.value));
        }
        return _decode(await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 90))));
      });
}

String brl(dynamic v) {
  final n = double.tryParse(v.toString()) ?? 0;
  final parts = n.toStringAsFixed(2).split('.');
  final intPart = parts[0].replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');
  return 'R\$ $intPart,${parts[1]}';
}

String dateBr(dynamic v) {
  if (v == null || '$v'.isEmpty) return '';
  final d = DateTime.tryParse('$v');
  if (d == null) return '$v';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

const orderStatusLabels = {
  'quoting': 'Recebendo propostas',
  'pending_payment': 'Aguardando pagamento',
  'provider_assigned': 'Prestador confirmado',
  'en_route': 'Prestador a caminho',
  'arrived': 'Prestador no local',
  'in_progress': 'Serviço em andamento',
  'pending_approval': 'Aguardando sua aprovação',
  'completed': 'Concluído',
  'cancelled': 'Cancelado',
  'disputed': 'Ajuste solicitado (em análise)',
};
