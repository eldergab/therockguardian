import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../api.dart';
import '../theme.dart';
import '../updater.dart';
import 'login_page.dart';

class ProfileTab extends StatefulWidget {
  final Map<String, dynamic> user;
  const ProfileTab({super.key, required this.user});
  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  String version = '';
  Map<String, dynamic> me = {};

  @override
  void initState() {
    super.initState();
    me = widget.user;
    PackageInfo.fromPlatform().then((i) {
      if (mounted) setState(() => version = '${i.version} (${i.buildNumber})');
    });
    Api.get('/me').then((r) {
      if (mounted) setState(() => me = Map<String, dynamic>.from(r));
    }).catchError((_) {});
  }

  Future<void> checkUpdate() async {
    final u = await Updater.check();
    if (!mounted) return;
    if (u == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Você já está com a versão mais recente.')));
      return;
    }
    final go = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Nova versão disponível'),
        content: const Text('Toque em Atualizar, baixe o arquivo e confirme a instalação. Seus dados são mantidos.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Depois')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Atualizar')),
        ],
      ),
    );
    if (go == true) await Updater.install(u);
  }

  Future<void> logout() async {
    try {
      await Api.post('/logout');
    } catch (_) {}
    await Api.clearToken();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginPage()), (r) => false);
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Perfil', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        AppCard(
          child: Row(children: [
            Image.asset('assets/mascote.png', width: 56, height: 56),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${me['name'] ?? ''}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text('${me['email'] ?? ''}', style: const TextStyle(color: kMuted)),
              if ((me['phone'] ?? '').toString().isNotEmpty) Text('${me['phone']}', style: const TextStyle(color: kMuted)),
            ])),
          ]),
        ),
        AppCard(onTap: checkUpdate, child: Row(children: [const Icon(Icons.system_update, color: kGold), const SizedBox(width: 12), Expanded(child: Text('Verificar atualização${version.isEmpty ? '' : ' (versão $version)'}')), const Icon(Icons.chevron_right)])),
        AppCard(onTap: logout, child: const Row(children: [Icon(Icons.logout, color: Colors.redAccent), SizedBox(width: 12), Expanded(child: Text('Sair da conta'))])),
        const SizedBox(height: 12),
        const Center(child: Text('The Rock Guardian — Por que cada história merece ser cuidada.', style: TextStyle(color: kMuted, fontSize: 12), textAlign: TextAlign.center)),
      ]);
}
