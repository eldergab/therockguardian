import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const apiBase = String.fromEnvironment('API_BASE_URL', defaultValue: 'https://apps.therockguardian.com.br/api');

/// Origem do servidor (para montar URLs de fotos em /storage/...).
String get serverOrigin => apiBase.replaceFirst(RegExp(r'/api/?$'), '');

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

  static Future<dynamic> get(String path) async {
    try {
      final res = await http.get(Uri.parse('$apiBase$path'), headers: await _headers()).timeout(const Duration(seconds: 20));
      return _decode(res);
    } on SocketException {
      throw ApiException('Sem conexão com o servidor.');
    }
  }

  static Future<dynamic> post(String path, [Map<String, dynamic>? data]) async {
    try {
      final res = await http
          .post(Uri.parse('$apiBase$path'), headers: await _headers(), body: jsonEncode(data ?? {}))
          .timeout(const Duration(seconds: 20));
      return _decode(res);
    } on SocketException {
      throw ApiException('Sem conexão com o servidor.');
    }
  }

  static Future<dynamic> delete(String path) async {
    try {
      final res = await http.delete(Uri.parse('$apiBase$path'), headers: await _headers()).timeout(const Duration(seconds: 20));
      return _decode(res);
    } on SocketException {
      throw ApiException('Sem conexão com o servidor.');
    }
  }

  /// Envio de foto (multipart).
  static Future<dynamic> upload(String path, Map<String, String> fields, String fileField, String filePath) async {
    try {
      final req = http.MultipartRequest('POST', Uri.parse('$apiBase$path'));
      req.headers.addAll(await _headers(json: false));
      req.fields.addAll(fields);
      req.files.add(await http.MultipartFile.fromPath(fileField, filePath));
      final res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 60)));
      return _decode(res);
    } on SocketException {
      throw ApiException('Sem conexão com o servidor.');
    }
  }
}

String brl(dynamic v) {
  final n = double.tryParse(v.toString()) ?? 0;
  final s = n.toStringAsFixed(2).replaceAll('.', ',');
  return 'R\$ $s';
}

const orderStatusLabels = {
  'quoting': 'Recebendo propostas',
  'pending_payment': 'Aguardando pagamento da família',
  'searching_provider': 'Aguardando prestador',
  'provider_assigned': 'Aceita — saia para o local',
  'en_route': 'A caminho',
  'arrived': 'No local',
  'in_progress': 'Em execução',
  'pending_approval': 'Aguardando aprovação da família',
  'completed': 'Concluída',
  'cancelled': 'Cancelada',
  'disputed': 'Em disputa',
};
