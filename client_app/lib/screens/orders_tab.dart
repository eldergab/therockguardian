import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import 'order_page.dart';
import 'request_page.dart';

Color statusColor(String? s) {
  switch (s) {
    case 'completed':
      return Colors.greenAccent;
    case 'cancelled':
    case 'disputed':
      return Colors.redAccent;
    case 'pending_approval':
    case 'pending_payment':
    case 'quoting':
      return kGold;
    default:
      return Colors.lightBlueAccent;
  }
}

class OrdersTab extends StatelessWidget {
  final ValueNotifier<List> orders;
  final Future<void> Function() reload;
  const OrdersTab({super.key, required this.orders, required this.reload});

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: reload,
        child: ValueListenableBuilder<List>(
          valueListenable: orders,
          builder: (_, list, __) => ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              const Expanded(child: Text('Meus pedidos', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
              FilledButton.icon(
                onPressed: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const RequestPage()));
                  reload();
                },
                icon: const Icon(Icons.add),
                label: const Text('Novo'),
              ),
            ]),
            const SizedBox(height: 8),
            if (list.isEmpty) const AppCard(child: Text('Nenhum pedido ainda. Toque em "Novo" para solicitar um serviço.')),
            for (final o in list)
              AppCard(
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderPage(orderId: '${o['id']}')));
                  reload();
                },
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(((o['items'] as List?) ?? []).map((e) => '${e['name']}').join(', '), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text('${o['memorial']?['deceased_name'] ?? ''} · ${o['cemetery']?['name'] ?? ''}', style: const TextStyle(color: kMuted)),
                  const SizedBox(height: 6),
                  Row(children: [
                    Pill(orderStatusLabels[o['status']] ?? '${o['status']}', color: statusColor('${o['status']}')),
                    const Spacer(),
                    if (o['status'] == 'quoting') Text('${o['proposals_count'] ?? 0} proposta(s)', style: const TextStyle(color: kMuted)),
                    if (o['status'] != 'quoting' && (double.tryParse('${o['total_amount']}') ?? 0) > 0) Text(brl(o['total_amount']), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ]),
                ]),
              ),
          ]),
        ),
      );
}
