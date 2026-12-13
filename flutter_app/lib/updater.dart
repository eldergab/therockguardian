import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateInfo {
  final int build;
  final String url;
  UpdateInfo(this.build, this.url);
}

/// Verifica no GitHub se há versão mais nova deste app e leva o usuário ao download.
/// A atualização é instalada POR CIMA do app atual (os dados são mantidos).
class Updater {
  static const repo = 'eldergab/therockguardian';
  static const tagPrefix = 'prestador-v';

  static Future<UpdateInfo?> check() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final current = int.tryParse(info.buildNumber) ?? 0;
      final res = await http
          .get(Uri.parse('https://api.github.com/repos/$repo/releases?per_page=30'), headers: {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final list = jsonDecode(res.body) as List;
      var best = 0;
      Map? bestRelease;
      for (final r in list) {
        final tag = '${r['tag_name']}';
        if (!tag.startsWith(tagPrefix)) continue;
        final n = int.tryParse(tag.substring(tagPrefix.length)) ?? 0;
        if (n > best) {
          best = n;
          bestRelease = r as Map;
        }
      }
      if (bestRelease == null || best <= current) return null;
      final apks = ((bestRelease['assets'] as List?) ?? []).cast<Map>().where((a) => '${a['name']}'.endsWith('.apk')).toList();
      if (apks.isEmpty) return null;
      return UpdateInfo(best, '${apks.first['browser_download_url']}');
    } catch (_) {
      return null;
    }
  }

  static Future<void> install(UpdateInfo u) => launchUrl(Uri.parse(u.url), mode: LaunchMode.externalApplication);
}

/// Faixa "Nova versão disponível" com botão Atualizar.
class UpdateBanner extends StatefulWidget {
  const UpdateBanner({super.key});
  @override
  State<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends State<UpdateBanner> {
  UpdateInfo? info;

  @override
  void initState() {
    super.initState();
    Updater.check().then((u) {
      if (mounted) setState(() => info = u);
    });
  }

  @override
  Widget build(BuildContext context) {
    final u = info;
    if (u == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: const Color(0xFF1F3A5F), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        const Icon(Icons.system_update, color: Color(0xFFF2C52D)),
        const SizedBox(width: 10),
        const Expanded(child: Text('Nova versão do app disponível.')),
        FilledButton(onPressed: () => Updater.install(u), child: const Text('Atualizar')),
      ]),
    );
  }
}
