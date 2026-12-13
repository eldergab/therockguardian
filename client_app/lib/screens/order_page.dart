import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import 'orders_tab.dart';

const eventLabels = {
  'created': 'Pedido enviado',
  'proposal_sent': 'Prestador enviou proposta',
  'proposal_withdrawn': 'Proposta retirada',
  'proposal_accepted': 'Você escolheu uma proposta',
  'reopened': 'Pedido reaberto para propostas',
  'payment_confirmed': 'Pagamento confirmado',
  'en_route': 'Prestador a caminho',
  'checkin': 'Prestador chegou ao cemitério',
  'photo_before': 'Foto "antes" enviada',
  'photo_after': 'Foto "depois" enviada',
  'started': 'Serviço iniciado',
  'finished': 'Serviço concluído pelo prestador',
  'approved': 'Você aprovou o serviço',
  'auto_approved': 'Aprovado automaticamente (48 h)',
  'disputed': 'Ajuste solicitado',
  'dispute_resolved': 'Ajuste analisado pela equipe',
  'cancelled': 'Pedido cancelado',
};

class OrderPage extends StatefulWidget {
  final String orderId;
  final bool justCreated;
  const OrderPage({super.key, required this.orderId, this.justCreated = false});
  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  Map<String, dynamic>? o;
  String? error;
  bool busy = false;
  int rating = 5;
  Timer? timer;

  String get status => '${o?['status'] ?? ''}';
  List get photos => (o?['photos'] as List?) ?? [];
  List get proposals => (o?['proposals'] as List?) ?? [];

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 20), (_) => load());
    if (widget.justCreated) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _snack('Pedido enviado! Os prestadores da região já podem enviar propostas.'));
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    try {
      o = Map<String, dynamic>.from(await Api.get('/orders/${widget.orderId}'));
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    if (mounted) setState(() {});
  }

  void _snack(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<bool> _confirm(String title, String text, {String ok = 'Confirmar'}) async =>
      (await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Voltar')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(ok)),
          ],
        ),
      )) ==
      true;

  Future<String?> _askReason(String title, String hint) async {
    final c = TextEditingController();
    final r = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, maxLines: 4, decoration: InputDecoration(hintText: hint, border: const OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(context, c.text.trim()), child: const Text('Enviar')),
        ],
      ),
    );
    return (r == null || r.isEmpty) ? null : r;
  }

  Future<void> run(Future<dynamic> Function() f, [String? okMsg]) async {
    setState(() => busy = true);
    try {
      await f();
      await load();
      if (okMsg != null) _snack(okMsg);
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> choose(Map p) async {
    final q = (p['quote'] as Map?) ?? {};
    if (await _confirm('Escolher esta proposta?', '${p['provider']?['name']} por ${brl(q['total'])}.\nDepois falta só o pagamento para liberar o prestador.', ok: 'Escolher')) {
      await run(() => Api.post('/orders/${widget.orderId}/proposals/${p['id']}/accept'), 'Proposta escolhida!');
    }
  }

  Future<void> approve() async {
    if (await _confirm('Aprovar o serviço?', 'Ao aprovar, o pagamento é liberado ao prestador.', ok: 'Aprovar')) {
      await run(() => Api.post('/orders/${widget.orderId}/approve', {'rating': rating}), 'Serviço aprovado. Obrigado!');
    }
  }

  Future<void> adjust() async {
    final r = await _askReason('Solicitar ajuste', 'Conte o que não ficou como esperado');
    if (r != null) await run(() => Api.post('/orders/${widget.orderId}/dispute', {'reason': r}), 'Ajuste solicitado. Nossa equipe vai analisar.');
  }

  Future<void> cancel() async {
    final r = await _askReason('Cancelar pedido', 'Motivo do cancelamento');
    if (r != null) await run(() => Api.post('/orders/${widget.orderId}/cancel', {'reason': r}), 'Pedido cancelado.');
  }

  String _stars(dynamic v) => List.filled(int.tryParse('$v') ?? 0, '★').join();

  Widget _h(String t) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 4), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, color: kGold)));

  Widget _photoRow(String phase, String label) {
    final ps = photos.where((p) => p['phase'] == phase).toList();
    if (ps.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(top: 6, bottom: 4), child: Text(label, style: const TextStyle(color: kMuted, fontWeight: FontWeight.w700))),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final p in ps)
          GestureDetector(
            onTap: () => showDialog(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: Image.network(fileUrl(p['path']))))),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(fileUrl(p['path']), width: 150, height: 130, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(width: 150, height: 130, color: kLine, child: const Icon(Icons.image_not_supported))),
            ),
          ),
      ]),
    ]);
  }

  Widget _proposalCard(Map p) {
    final q = (p['quote'] as Map?) ?? {};
    final st = (p['provider_stats'] as Map?) ?? {};
    final done = int.tryParse('${st['done']}') ?? 0;
    final avg = st['avg_rating'];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${p['provider']?['name'] ?? 'Prestador'}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
          Text(brl(q['total']), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: kGold)),
        ]),
        Text(done == 0 ? 'Novo na plataforma' : '$done serviço(s) concluído(s)${avg != null ? ' · ★ $avg' : ''}', style: const TextStyle(color: kMuted, fontSize: 12)),
        const SizedBox(height: 6),
        Text('Mão de obra ${brl(q['labor'])} · Material ${brl(q['material'])}'
            '${(double.tryParse('${q['travel']}') ?? 0) > 0 ? ' · Deslocamento ${brl(q['travel'])}' : ''} · Taxa da plataforma ${brl(q['platform_fee'])}'
            '${p['estimated_days'] != null ? ' · Prazo: ${p['estimated_days']} dia(s)' : ''}', style: const TextStyle(color: kMuted, fontSize: 13)),
        if ((p['notes'] ?? '').toString().trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${p['notes']}')),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : () => choose(p), child: const Text('Escolher esta proposta'))),
      ]),
    );
  }

  List<Widget> _body() {
    final w = <Widget>[];
    final provider = o?['provider'];
    final total = brl(o?['total_amount']);
    final String chosen = proposals.isNotEmpty ? '${(proposals.first as Map)['provider']?['name']}' : 'o prestador';
    if (status == 'quoting') {
      w.add(_h('Propostas recebidas (${proposals.length})'));
      if (proposals.isEmpty) {
        w.add(const AppCard(child: Text('Ainda não chegou nenhuma proposta. Os prestadores da região foram avisados — você recebe um aviso aqui no app quando chegar.', style: TextStyle(color: kMuted))));
      }
      for (final p in proposals) {
        w.add(_proposalCard(p as Map));
      }
    }
    if (status == 'pending_payment') {
      w.add(_h('Falta o pagamento'));
      w.add(AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Você escolheu $chosen por $total.', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('${o?['payment_instructions'] ?? ''}', style: const TextStyle(color: kMuted)),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: busy ? null : () async {
            if (await _confirm('Escolher outro prestador?', 'O pedido volta a receber propostas.')) {
              await run(() => Api.post('/orders/${widget.orderId}/reopen'), 'Pedido reaberto.');
            }
          }, child: const Text('Escolher outro prestador')),
        ]),
      ));
    }
    if (['provider_assigned', 'en_route', 'arrived', 'in_progress'].contains(status)) {
      w.add(_h('Acompanhamento'));
      w.add(AppCard(child: Row(children: [
        const Icon(Icons.engineering, color: kGold, size: 30),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(orderStatusLabels[status] ?? status, style: const TextStyle(fontWeight: FontWeight.w800)),
          if (provider != null) Text('Prestador: ${provider['name']}', style: const TextStyle(color: kMuted)),
        ])),
      ])));
    }
    if (status == 'pending_approval' || status == 'completed') {
      w.add(_h(status == 'completed' ? 'Resultado do serviço' : 'Aprovação do serviço'));
      w.add(AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _photoRow('before', 'ANTES'),
          _photoRow('after', 'DEPOIS'),
          if ((o?['provider_notes'] ?? '').toString().trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Nota do prestador: ${o?['provider_notes']}')),
          if (status == 'pending_approval') ...[
            const SizedBox(height: 10),
            const Row(children: [Icon(Icons.check_circle, color: Colors.greenAccent, size: 18), SizedBox(width: 6), Expanded(child: Text('Serviço concluído — aguardando sua aprovação'))]),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 1; i <= 5; i++) IconButton(onPressed: () => setState(() => rating = i), icon: Icon(i <= rating ? Icons.star : Icons.star_border, color: kGold, size: 32)),
            ]),
            SizedBox(width: double.infinity, height: 52, child: FilledButton.icon(onPressed: busy ? null : approve, icon: const Icon(Icons.verified), label: const Text('APROVAR SERVIÇO', style: TextStyle(fontWeight: FontWeight.w900)))),
            Center(child: TextButton(onPressed: busy ? null : adjust, child: const Text('Solicitar ajuste'))),
            const Center(child: Text('O pagamento só é liberado ao prestador após a sua aprovação.', style: TextStyle(color: kMuted, fontSize: 12), textAlign: TextAlign.center)),
            if (o?['approval_due_at'] != null) Center(child: Text('Sem resposta, o serviço é aprovado automaticamente em ${dateBr(o?['approval_due_at'])}.', style: const TextStyle(color: kMuted, fontSize: 12), textAlign: TextAlign.center)),
          ],
          if (status == 'completed' && o?['rating'] != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Sua avaliação: ${_stars(o?['rating'])}')),
        ]),
      ));
    }
    if (status == 'disputed') {
      w.add(AppCard(child: Text('Você solicitou um ajuste: ${o?['dispute_reason'] ?? ''}\nNossa equipe está analisando.', style: const TextStyle(color: kMuted))));
    }
    if (status == 'cancelled' && (o?['cancel_reason'] ?? '').toString().isNotEmpty) {
      w.add(AppCard(child: Text('Motivo do cancelamento: ${o?['cancel_reason']}', style: const TextStyle(color: kMuted))));
    }
    return w;
  }

  @override
  Widget build(BuildContext context) {
    final order = o;
    return Scaffold(
      appBar: AppBar(title: const Text('Pedido'), actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))]),
      body: order == null
          ? Center(child: error != null ? Padding(padding: const EdgeInsets.all(24), child: Text(error!)) : const CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text(((order['items'] as List?) ?? []).map((e) => '${e['name']}').join(', '), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text('${order['memorial']?['deceased_name'] ?? ''} · ${order['cemetery']?['name'] ?? ''}', style: const TextStyle(color: kMuted)),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: Pill(orderStatusLabels[status] ?? status, color: statusColor(status))),
              if ((double.tryParse('${order['total_amount']}') ?? 0) > 0)
                Padding(padding: const EdgeInsets.only(top: 8), child: Text('Total: ${brl(order['total_amount'])}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
              _h('O que será feito'),
              for (final i in ((order['items'] as List?) ?? []))
                AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${i['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  if ((i['details'] ?? '').toString().trim().isNotEmpty) Text('${i['details']}', style: const TextStyle(color: kMuted)),
                ])),
              if ((order['customer_notes'] ?? '').toString().trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Observações: ${order['customer_notes']}', style: const TextStyle(color: kMuted))),
              if (photos.any((p) => p['phase'] == 'request')) _photoRow('request', 'Fotos enviadas por você'),
              ..._body(),
              if (['quoting', 'pending_payment', 'provider_assigned'].contains(status)) ...[
                const SizedBox(height: 10),
                Center(child: TextButton(onPressed: busy ? null : cancel, child: const Text('Cancelar pedido', style: TextStyle(color: Colors.redAccent)))),
              ],
              _h('Histórico'),
              for (final e in ((order['events'] as List?) ?? []))
                Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('• ${eventLabels['${e['event']}'] ?? e['event']} — ${dateBr(e['created_at'])}', style: const TextStyle(color: kMuted, fontSize: 13))),
              if (busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
            ]),
    );
  }
}
