import 'package:flutter/material.dart';
import '../api.dart';

/// Pedido aberto para propostas: o prestador vê a lista do que fazer e informa mão de obra + material.
class RequestPage extends StatefulWidget {
  final Map<String, dynamic> order;
  const RequestPage({super.key, required this.order});
  @override
  State<RequestPage> createState() => _RequestPageState();
}

class _RequestPageState extends State<RequestPage> {
  final labor = TextEditingController();
  final material = TextEditingController();
  final days = TextEditingController();
  final notes = TextEditingController();
  bool busy = false;

  Map<String, dynamic> get o => widget.order;
  Map? get mine => o['my_proposal'] as Map?;
  List get items => (o['items'] as List?) ?? [];
  List get photos => ((o['photos'] as List?) ?? []).where((p) => p['phase'] == 'request').toList();

  @override
  void initState() {
    super.initState();
    final m = mine;
    if (m != null) {
      labor.text = _fmt(m['labor_amount']);
      material.text = _fmt(m['material_amount']);
      days.text = m['estimated_days']?.toString() ?? '';
      notes.text = m['notes']?.toString() ?? '';
    }
    labor.addListener(() => setState(() {}));
    material.addListener(() => setState(() {}));
  }

  String _fmt(dynamic v) {
    final n = double.tryParse('$v') ?? 0;
    return n == 0 ? '' : n.toStringAsFixed(2).replaceAll('.', ',');
  }

  /// Aceita "1.234,56" (vírgula decimal) e "100.50" (ponto decimal).
  double _num(String t) {
    var s = t.trim();
    if (s.contains(',')) s = s.replaceAll('.', '').replaceAll(',', '.');
    return double.tryParse(s) ?? 0;
  }

  double get travel => double.tryParse('${o['cemetery']?['travel_fee'] ?? 0}') ?? 0;
  double get youReceive => _num(labor.text) + _num(material.text) + travel;

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> send() async {
    final l = _num(labor.text);
    final m = _num(material.text);
    if (l <= 0 && m <= 0) {
      _snack('Informe o valor da mão de obra e/ou do material.');
      return;
    }
    setState(() => busy = true);
    try {
      await Api.post('/provider/orders/${o['id']}/proposal', {
        'labor_amount': l,
        'material_amount': m,
        if (days.text.trim().isNotEmpty) 'estimated_days': int.tryParse(days.text.trim()),
        'notes': notes.text.trim(),
      });
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Proposta enviada! Você será avisado se a família escolher.')));
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> withdraw() async {
    setState(() => busy = true);
    try {
      await Api.delete('/provider/orders/${o['id']}/proposal');
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Proposta retirada.')));
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        child: Text(t, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      );

  @override
  Widget build(BuildContext context) {
    final memorial = (o['memorial'] as Map?) ?? {};
    final cem = (o['cemetery'] as Map?) ?? {};
    return Scaffold(
      appBar: AppBar(title: const Text('Pedido de serviço')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('O que a família quer fazer', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        for (final i in items)
          Card(
            child: ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: Text('${i['name']}'),
              subtitle: (i['details'] == null || '${i['details']}'.trim().isEmpty) ? null : Text('${i['details']}'),
            ),
          ),
        if ((o['customer_notes'] ?? '').toString().trim().isNotEmpty) ...[
          _label('Observações da família'),
          Text('${o['customer_notes']}'),
        ],
        _label('Local'),
        Text('${cem['name'] ?? ''}\n${cem['address'] ?? ''} — ${cem['city'] ?? ''}\n${o['distance_km']} km de você'),
        _label('Jazigo'),
        Text('${memorial['deceased_name'] ?? ''}\nQuadra: ${memorial['block_reference'] ?? '—'} · Jazigo: ${memorial['lot_reference'] ?? '—'}'
            '${(memorial['location_notes'] ?? '').toString().trim().isEmpty ? '' : '\n${memorial['location_notes']}'}'),
        if (photos.isNotEmpty) ...[
          _label('Fotos enviadas pela família'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in photos)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network('$serverOrigin/storage/${p['path']}', width: 110, height: 110, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(width: 110, height: 110, color: Colors.black26, child: const Icon(Icons.image_not_supported))),
              ),
          ]),
        ],
        _label('${o['proposals_count'] ?? 0} proposta(s) já recebida(s) de outros prestadores'),
        const Divider(height: 32),
        Text(mine == null ? 'Sua proposta' : 'Sua proposta (pode alterar até a família escolher)',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        TextField(
          controller: labor,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Mão de obra (R\$)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: material,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Material (R\$)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: days,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Prazo para executar (dias, opcional)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: notes,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Observações para a família (opcional)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Você receberá ${brl(youReceive)}${travel > 0 ? ' (inclui ${brl(travel)} de deslocamento do cemitério)' : ''}.\n'
              'A taxa da plataforma é somada ao valor que a família paga; não sai do seu valor.',
              style: const TextStyle(color: Color(0xffe8bd43)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: busy ? null : send,
          icon: const Icon(Icons.send),
          label: Text(mine == null ? 'Enviar proposta' : 'Atualizar proposta'),
        ),
        if (mine != null) ...[
          const SizedBox(height: 8),
          OutlinedButton(onPressed: busy ? null : withdraw, child: const Text('Retirar minha proposta')),
        ],
      ]),
    );
  }
}
