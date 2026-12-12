import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';

class OrderPage extends StatefulWidget {
  final String orderId;
  const OrderPage({super.key, required this.orderId});
  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  Map<String, dynamic>? order;
  bool loading = true;
  bool busy = false;
  String? error;
  final notes = TextEditingController();
  final picker = ImagePicker();

  String get status => order?['status'] ?? '';
  List get photos => (order?['photos'] as List?) ?? [];
  int count(String phase) => photos.where((p) => p['phase'] == phase).length;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      order = Map<String, dynamic>.from(await Api.get('/provider/orders/${widget.orderId}'));
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _run(Future<dynamic> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
      await load();
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> enRoute() => _run(() => Api.post('/provider/orders/${widget.orderId}/en-route'));

  Future<void> openMaps() async {
    final c = order?['cemetery'];
    if (c?['latitude'] == null) return _snack('Cemitério sem coordenadas cadastradas.');
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${c['latitude']},${c['longitude']}');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) _snack('Não foi possível abrir o mapa.');
  }

  Future<void> checkin() => _run(() async {
        if (!await Geolocator.isLocationServiceEnabled()) throw ApiException('Ative o GPS do aparelho.');
        var p = await Geolocator.checkPermission();
        if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
        if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
          throw ApiException('Permissão de localização não concedida.');
        }
        final pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.best));
        await Api.post('/provider/orders/${widget.orderId}/checkin', {
          'latitude': pos.latitude,
          'longitude': pos.longitude,
          'accuracy': pos.accuracy,
        });
      });

  Future<void> addPhoto(String phase) async {
    final x = await picker.pickImage(source: ImageSource.camera, imageQuality: 80, maxWidth: 2000);
    if (x == null) return;
    await _run(() async {
      final fields = {'phase': phase};
      try {
        final pos = await Geolocator.getLastKnownPosition();
        if (pos != null) {
          fields['latitude'] = pos.latitude.toString();
          fields['longitude'] = pos.longitude.toString();
        }
      } catch (_) {}
      await Api.upload('/provider/orders/${widget.orderId}/photos', fields, 'photo', x.path);
    });
  }

  Future<void> start() => _run(() => Api.post('/provider/orders/${widget.orderId}/start'));

  Future<void> finish() => _run(() => Api.post('/provider/orders/${widget.orderId}/finish', {'notes': notes.text.trim()}));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ordem de serviço'), actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))]),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error!)))
                : ListView(padding: const EdgeInsets.all(16), children: [
                    Text(((order?['items'] as List?) ?? []).map((e) => e['name'].toString()).join(', '), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Chip(label: Text(orderStatusLabels[status] ?? status)),
                    const SizedBox(height: 8),
                    for (final i in ((order?['items'] as List?) ?? []))
                      _info(i['name'].toString(), i['details']),
                    _info('Memorial', order?['memorial']?['deceased_name']),
                    _info('Quadra / jazigo', '${order?['memorial']?['block_reference'] ?? '—'} / ${order?['memorial']?['lot_reference'] ?? '—'}'),
                    _info('Referências', order?['memorial']?['location_notes']),
                    _info('Cemitério', '${order?['cemetery']?['name'] ?? ''}\n${order?['cemetery']?['address'] ?? ''}'),
                    _info('Observações da família', order?['customer_notes']),
                    _info('Você recebe', brl(order?['provider_amount'] ?? 0)),
                    const Divider(height: 32),
                    ..._actions(),
                    if (photos.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const Text('Fotos enviadas', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final p in photos)
                          Stack(children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network('$serverOrigin/storage/${p['path']}', width: 100, height: 100, fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(width: 100, height: 100, color: Colors.black26, child: const Icon(Icons.image_not_supported))),
                            ),
                            Positioned(left: 4, top: 4, child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
                              child: Text(p['phase'] == 'before' ? 'Antes' : 'Depois', style: const TextStyle(fontSize: 11)),
                            )),
                          ]),
                      ]),
                    ],
                  ]),
      );

  Widget _info(String label, dynamic v) => (v == null || v.toString().trim().isEmpty)
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
            Text(v.toString()),
          ]),
        );

  Widget _btn(String label, IconData icon, VoidCallback onTap, {bool outlined = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SizedBox(
          width: double.infinity,
          child: outlined
              ? OutlinedButton.icon(onPressed: busy ? null : onTap, icon: Icon(icon), label: Text(label))
              : FilledButton.icon(onPressed: busy ? null : onTap, icon: Icon(icon), label: Text(label)),
        ),
      );

  List<Widget> _actions() {
    switch (status) {
      case 'provider_assigned':
        return [
          _btn('Abrir rota no mapa', Icons.directions, openMaps, outlined: true),
          _btn('Estou a caminho', Icons.directions_car, enRoute),
          _btn('Cheguei — fazer check-in', Icons.location_on, checkin, outlined: true),
        ];
      case 'en_route':
        return [
          _btn('Abrir rota no mapa', Icons.directions, openMaps, outlined: true),
          _btn('Cheguei — fazer check-in', Icons.location_on, checkin),
          const Text('O check-in só é aceito dentro da área do cemitério e com GPS preciso (até 50 m).', style: TextStyle(color: Colors.white54)),
        ];
      case 'arrived':
        return [
          Text('Fotos "antes": ${count('before')}'),
          const SizedBox(height: 8),
          _btn('Tirar foto "antes"', Icons.photo_camera, () => addPhoto('before'), outlined: true),
          _btn('Iniciar serviço', Icons.play_arrow, start),
          if (count('before') == 0) const Text('Envie ao menos uma foto "antes" para iniciar.', style: TextStyle(color: Colors.amber)),
        ];
      case 'in_progress':
        return [
          Text('Fotos "antes": ${count('before')} · "depois": ${count('after')}'),
          const SizedBox(height: 8),
          _btn('Tirar foto "depois"', Icons.photo_camera, () => addPhoto('after'), outlined: true),
          TextField(controller: notes, maxLines: 3, decoration: const InputDecoration(labelText: 'Observações para a família (opcional)', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          _btn('Concluir serviço', Icons.check_circle, finish),
          if (count('after') == 0) const Text('Envie ao menos uma foto "depois" para concluir.', style: TextStyle(color: Colors.amber)),
        ];
      case 'pending_approval':
        return [const Text('Serviço enviado. Aguardando a aprovação da família (aprovação automática em 48h).')];
      case 'completed':
        return [const Text('Serviço concluído e aprovado. O repasse é registrado pela equipe.')];
      case 'disputed':
        return [const Text('A família abriu uma disputa. A equipe entrará em contato.')];
      default:
        return [Text(orderStatusLabels[status] ?? status)];
    }
  }
}
