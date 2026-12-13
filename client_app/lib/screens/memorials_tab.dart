import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import 'memorial_form.dart';
import 'memorial_page.dart';

const locationLabels = {
  'pending': 'Aguardando validação',
  'validated': 'Localização validada',
  'incorrect': 'Dados incorretos',
  'not_found': 'Não encontrado',
};

Color locationColor(String? s) => s == 'validated' ? Colors.greenAccent : (s == 'pending' ? kGold : Colors.redAccent);

class MemorialsTab extends StatefulWidget {
  final Future<void> Function() reload;
  const MemorialsTab({super.key, required this.reload});
  @override
  State<MemorialsTab> createState() => _MemorialsTabState();
}

class _MemorialsTabState extends State<MemorialsTab> {
  List items = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = await Api.get('/memorials');
      items = (r['data'] as List?) ?? [];
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> add() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const MemorialForm()));
    load();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: load,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            const Expanded(child: Text('Meus memoriais', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
            FilledButton.icon(onPressed: add, icon: const Icon(Icons.add), label: const Text('Cadastrar')),
          ]),
          const SizedBox(height: 8),
          if (loading) const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
          if (error != null) Padding(padding: const EdgeInsets.all(16), child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
          if (!loading && items.isEmpty && error == null)
            const AppCard(child: Text('Você ainda não cadastrou nenhum jazigo. Toque em "Cadastrar" para começar: o cemitério confirma a localização e você já pode pedir serviços.')),
          for (final m in items)
            AppCard(
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => MemorialPage(id: '${m['id']}')));
                load();
                widget.reload();
              },
              child: Row(children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: kLine,
                  backgroundImage: (m['photo_path'] != null) ? NetworkImage(fileUrl(m['photo_path'])) : null,
                  child: m['photo_path'] == null ? const Icon(Icons.person, color: kMuted) : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${m['deceased_name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    Text('${m['cemetery']?['name'] ?? ''}', style: const TextStyle(color: kMuted)),
                    const SizedBox(height: 4),
                    Pill(locationLabels[m['location_status']] ?? '${m['location_status']}', color: locationColor('${m['location_status']}')),
                  ]),
                ),
                const Icon(Icons.chevron_right),
              ]),
            ),
        ]),
      );
}
