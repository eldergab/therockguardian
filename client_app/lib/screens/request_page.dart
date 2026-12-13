import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../theme.dart';
import 'order_page.dart';

/// O cliente monta a lista do que quer fazer no jazigo; prestadores enviam propostas depois.
class RequestPage extends StatefulWidget {
  final String? memorialId;
  const RequestPage({super.key, this.memorialId});
  @override
  State<RequestPage> createState() => _RequestPageState();
}

class _RequestPageState extends State<RequestPage> {
  List memorials = [];
  List services = [];
  String? memorialId;
  final Set<String> checked = {};
  final Map<String, TextEditingController> details = {};
  final notes = TextEditingController();
  final List<String> photos = [];
  bool loading = true;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final m = await Api.get('/memorials');
      final s = await Api.get('/services');
      memorials = ((m['data'] as List?) ?? []).where((x) => x['location_status'] == 'validated').toList();
      services = s is List ? s : [];
      memorialId = memorials.any((x) => '${x['id']}' == widget.memorialId) ? widget.memorialId : (memorials.isNotEmpty ? '${memorials.first['id']}' : null);
    } on ApiException catch (e) {
      error = e.message;
    }
    if (mounted) setState(() => loading = false);
  }

  TextEditingController _ctl(String id) => details.putIfAbsent(id, () => TextEditingController());

  Future<void> pickPhotos() async {
    final xs = await ImagePicker().pickMultiImage(imageQuality: 85, maxWidth: 1600);
    if (xs.isEmpty) return;
    setState(() {
      photos.addAll(xs.map((x) => x.path));
      if (photos.length > 5) photos.removeRange(5, photos.length);
    });
  }

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> send() async {
    if (memorialId == null) return _snack('Escolha o jazigo.');
    if (checked.isEmpty) return _snack('Marque ao menos um serviço da lista.');
    setState(() => busy = true);
    try {
      final fields = <String, String>{'memorial_id': memorialId!};
      if (notes.text.trim().isNotEmpty) fields['customer_notes'] = notes.text.trim();
      var i = 0;
      for (final s in services) {
        final id = '${s['id']}';
        if (!checked.contains(id)) continue;
        fields['items[$i][service_id]'] = id;
        final d = details[id]?.text.trim() ?? '';
        if (d.isNotEmpty) fields['items[$i][details]'] = d;
        i++;
      }
      final o = await Api.multipart('/orders', fields, [for (final p in photos) MapEntry('photos[]', p)]);
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => OrderPage(orderId: '${o['id']}', justCreated: true)));
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _empty(String title, String text) => Padding(padding: const EdgeInsets.all(24), child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(text, style: const TextStyle(color: kMuted)),
      ])));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Solicitar serviço')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
                ? _empty('Não foi possível carregar', error!)
                : memorials.isEmpty
                    ? _empty('Nenhum jazigo com localização validada', 'Cadastre o jazigo e aguarde o cemitério confirmar a localização. Depois você poderá pedir serviços.')
                    : services.isEmpty
                        ? _empty('Nenhum serviço disponível', 'Tente novamente mais tarde.')
                        : ListView(padding: const EdgeInsets.all(16), children: [
                            const Text('Monte a lista do que precisa ser feito. Prestadores da região enviam propostas e você escolhe a melhor antes de pagar.', style: TextStyle(color: kMuted)),
                            const SizedBox(height: 14),
                            const Text('1. Jazigo', style: TextStyle(fontWeight: FontWeight.w800, color: kGold)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: memorialId,
                              isExpanded: true,
                              decoration: const InputDecoration(border: OutlineInputBorder()),
                              items: [for (final m in memorials) DropdownMenuItem(value: '${m['id']}', child: Text('${m['deceased_name']} — ${m['cemetery']?['name'] ?? ''}', overflow: TextOverflow.ellipsis))],
                              onChanged: (v) => setState(() => memorialId = v),
                            ),
                            const SizedBox(height: 18),
                            const Text('2. O que precisa ser feito', style: TextStyle(fontWeight: FontWeight.w800, color: kGold)),
                            for (final s in services)
                              AppCard(
                                padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                                child: Column(children: [
                                  CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    controlAffinity: ListTileControlAffinity.leading,
                                    value: checked.contains('${s['id']}'),
                                    onChanged: (v) => setState(() => v == true ? checked.add('${s['id']}') : checked.remove('${s['id']}')),
                                    title: Text('${s['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                    subtitle: (s['description'] == null || '${s['description']}'.isEmpty) ? null : Text('${s['description']}', style: const TextStyle(color: kMuted)),
                                  ),
                                  if (checked.contains('${s['id']}'))
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8, bottom: 6),
                                      child: TextField(
                                        controller: _ctl('${s['id']}'),
                                        maxLines: 2,
                                        maxLength: 1000,
                                        decoration: const InputDecoration(labelText: 'Detalhe o que deseja neste item (opcional)', border: OutlineInputBorder()),
                                      ),
                                    ),
                                ]),
                              ),
                            const SizedBox(height: 14),
                            const Text('3. Informações adicionais', style: TextStyle(fontWeight: FontWeight.w800, color: kGold)),
                            const SizedBox(height: 6),
                            TextField(controller: notes, maxLines: 3, maxLength: 2000, decoration: const InputDecoration(labelText: 'Observações gerais (opcional)', border: OutlineInputBorder())),
                            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                              OutlinedButton.icon(onPressed: photos.length >= 5 ? null : pickPhotos, icon: const Icon(Icons.add_a_photo), label: Text('Fotos do jazigo (${photos.length}/5)')),
                              for (final p in photos)
                                Stack(children: [
                                  ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(File(p), width: 64, height: 64, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: 64, height: 64, color: kLine))),
                                  Positioned(right: 0, top: 0, child: GestureDetector(onTap: () => setState(() => photos.remove(p)), child: const CircleAvatar(radius: 10, backgroundColor: Colors.black87, child: Icon(Icons.close, size: 14)))),
                                ]),
                            ]),
                            const SizedBox(height: 18),
                            SizedBox(height: 54, child: FilledButton(onPressed: busy ? null : send, child: Text(busy ? 'Enviando...' : 'Enviar pedido para propostas', style: const TextStyle(fontWeight: FontWeight.w800)))),
                          ]),
      );
}
