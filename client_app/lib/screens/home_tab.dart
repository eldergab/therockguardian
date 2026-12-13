import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import 'memorial_form.dart';
import 'order_page.dart';
import 'request_page.dart';

class HomeTab extends StatelessWidget {
  final Map<String, dynamic> user;
  final ValueNotifier<List> orders;
  final void Function(int) goTo;
  final Future<void> Function() reload;
  const HomeTab({super.key, required this.user, required this.orders, required this.goTo, required this.reload});

  String get firstName {
    final n = '${user['name'] ?? ''}'.trim();
    return n.isEmpty ? '' : n.split(' ').first;
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: reload,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            Image.asset('assets/mascote.png', width: 64, height: 64),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(firstName.isEmpty ? 'Olá!' : 'Olá, $firstName', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const Text('Por que cada história merece ser cuidada.', style: TextStyle(color: kMuted)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          ValueListenableBuilder<List>(
            valueListenable: orders,
            builder: (_, list, __) {
              final toApprove = list.where((o) => o['status'] == 'pending_approval').toList();
              final withProposals = list.where((o) => o['status'] == 'quoting' && (int.tryParse('${o['proposals_count']}') ?? 0) > 0).toList();
              final pay = list.where((o) => o['status'] == 'pending_payment').toList();
              final cards = <Widget>[];
              Widget alert(String text, Map o, IconData icon) => AppCard(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => OrderPage(orderId: '${o['id']}'))),
                    child: Row(children: [
                      Icon(icon, color: kGold),
                      const SizedBox(width: 12),
                      Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600))),
                      const Icon(Icons.chevron_right),
                    ]),
                  );
              for (final o in toApprove) {
                cards.add(alert('Serviço concluído de ${o['memorial']?['deceased_name'] ?? ''}: aprove para liberar o pagamento ao prestador.', o, Icons.verified));
              }
              for (final o in withProposals) {
                cards.add(alert('${o['proposals_count']} proposta(s) para avaliar — ${o['memorial']?['deceased_name'] ?? ''}', o, Icons.local_offer));
              }
              for (final o in pay) {
                cards.add(alert('Proposta escolhida: falta o pagamento (${o['memorial']?['deceased_name'] ?? ''}).', o, Icons.payments));
              }
              if (cards.isEmpty) return const SizedBox.shrink();
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Precisa da sua atenção', style: TextStyle(fontWeight: FontWeight.w800, color: kGold)),
                ...cards,
                const SizedBox(height: 8),
              ]);
            },
          ),
          SizedBox(
            height: 56,
            child: FilledButton.icon(
              icon: const Icon(Icons.add_task),
              label: const Text('Solicitar serviço no jazigo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const RequestPage()));
                reload();
              },
            ),
          ),
          const SizedBox(height: 8),
          AppCard(
            onTap: () => goTo(1),
            child: const Row(children: [Icon(Icons.account_balance, color: kGold), SizedBox(width: 12), Expanded(child: Text('Meus memoriais')), Icon(Icons.chevron_right)]),
          ),
          AppCard(
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const MemorialForm()));
              reload();
              goTo(1);
            },
            child: const Row(children: [Icon(Icons.add_location_alt, color: kGold), SizedBox(width: 12), Expanded(child: Text('Cadastrar um jazigo (localizar túmulo)')), Icon(Icons.chevron_right)]),
          ),
          AppCard(
            onTap: () => goTo(2),
            child: const Row(children: [Icon(Icons.assignment, color: kGold), SizedBox(width: 12), Expanded(child: Text('Acompanhar meus pedidos')), Icon(Icons.chevron_right)]),
          ),
        ]),
      );
}
