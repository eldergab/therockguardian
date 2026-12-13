import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../theme.dart';
import 'memorials_tab.dart';
import 'request_page.dart';

/// Memorial digital: foto, QR Code, homenagem, galeria e atalhos (pedir serviço / como chegar).
class MemorialPage extends StatefulWidget {
  final String id;
  const MemorialPage({super.key, required this.id});
  @override
  State<MemorialPage> createState() => _MemorialPageState();
}

class _MemorialPageState extends State<MemorialPage> {
  Map<String, dynamic>? m;
  String? error;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      m = Map<String, dynamic>.from(await Api.get('/memorials/${widget.id}'));
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    if (mounted) setState(() {});
  }

  void _snack(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> run(Future<void> Function() f) async {
    setState(() => busy = true);
    try {
      await f();
      await load();
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> changePhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1600);
    if (x == null) return;
    await run(() => Api.multipart('/memorials/${widget.id}/update', {}, [MapEntry('photo', x.path)]));
  }

  Future<void> addPhotos() async {
    final xs = await ImagePicker().pickMultiImage(imageQuality: 85, maxWidth: 1600);
    if (xs.isEmpty) return;
    await run(() async {
      for (final x in xs.take(10)) {
        await Api.multipart('/memorials/${widget.id}/photos', {}, [MapEntry('photo', x.path)]);
      }
    });
  }

  Future<void> editTribute() async {
    final c = TextEditingController(text: '${m?['tribute'] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Histórico e memória viva'),
        content: TextField(controller: c, maxLines: 8, maxLength: 5000, decoration: const InputDecoration(hintText: 'Escreva uma homenagem, a história ou uma mensagem...', border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Salvar')),
        ],
      ),
    );
    if (ok == true) await run(() => Api.post('/memorials/${widget.id}/update', {'tribute': c.text}));
  }

  Future<void> openPhoto(Map p) async {
    final del = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        contentPadding: EdgeInsets.zero,
        content: Image.network(fileUrl(p['path']), fit: BoxFit.contain),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Excluir', style: TextStyle(color: Colors.redAccent))),
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Fechar')),
        ],
      ),
    );
    if (del == true) await run(() => Api.delete('/memorials/${widget.id}/photos/${p['id']}'));
  }

  Future<void> directions() async {
    final c = (m?['cemetery'] as Map?) ?? {};
    final lat = c['latitude'];
    final lon = c['longitude'];
    final dest = (lat != null && lon != null) ? '$lat,$lon' : Uri.encodeComponent('${c['name'] ?? ''} ${c['address'] ?? ''} ${c['city'] ?? ''}');
    final ok = await launchUrl(Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$dest'), mode: LaunchMode.externalApplication);
    if (!ok) _snack('Não foi possível abrir o mapa.');
  }

  @override
  Widget build(BuildContext context) {
    final mm = m;
    return Scaffold(
      appBar: AppBar(title: const Text('Memorial digital')),
      body: mm == null
          ? Center(child: error != null ? Padding(padding: const EdgeInsets.all(24), child: Text(error!)) : const CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Center(
                child: GestureDetector(
                  onTap: busy ? null : changePhoto,
                  child: Stack(alignment: Alignment.bottomRight, children: [
                    CircleAvatar(
                      radius: 62,
                      backgroundColor: kLine,
                      backgroundImage: mm['photo_path'] != null ? NetworkImage(fileUrl(mm['photo_path'])) : null,
                      child: mm['photo_path'] == null ? const Icon(Icons.person, size: 56, color: kMuted) : null,
                    ),
                    const CircleAvatar(radius: 16, backgroundColor: kGold, child: Icon(Icons.edit, size: 16, color: Colors.black)),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              Center(child: Text('${mm['deceased_name']}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
              if (mm['birth_date'] != null || mm['death_date'] != null)
                Center(child: Text('${dateBr(mm['birth_date'])} — ${dateBr(mm['death_date'])}', style: const TextStyle(color: kMuted))),
              Center(child: Text('${mm['cemetery']?['name'] ?? ''}', style: const TextStyle(color: kMuted))),
              const SizedBox(height: 8),
              Center(child: Pill(locationLabels[mm['location_status']] ?? '${mm['location_status']}', color: locationColor('${mm['location_status']}'))),
              const SizedBox(height: 16),
              if (mm['location_status'] == 'validated')
                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.add_task),
                    label: const Text('Solicitar serviço neste jazigo', style: TextStyle(fontWeight: FontWeight.w800)),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RequestPage(memorialId: '${mm['id']}'))),
                  ),
                )
              else
                const AppCard(child: Text('O cemitério ainda vai confirmar a localização. Depois disso você poderá solicitar serviços.', style: TextStyle(color: kMuted))),
              const SizedBox(height: 4),
              OutlinedButton.icon(onPressed: directions, icon: const Icon(Icons.directions), label: const Text('Como chegar ao cemitério')),
              const SizedBox(height: 12),
              AppCard(
                child: Column(children: [
                  const Align(alignment: Alignment.centerLeft, child: Text('Memorial com QR Code', style: TextStyle(fontWeight: FontWeight.w800))),
                  const SizedBox(height: 12),
                  if (mm['public_url'] != null)
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(8),
                      child: QrImageView(data: '${mm['public_url']}', size: 170, backgroundColor: Colors.white),
                    ),
                  const SizedBox(height: 6),
                  const Text('Escaneie no jazigo para abrir a página do memorial.', style: TextStyle(color: kMuted, fontSize: 12), textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => Share.share('Memorial de ${mm['deceased_name']}: ${mm['public_url']}'),
                    icon: const Icon(Icons.share),
                    label: const Text('Compartilhar memorial'),
                  ),
                ]),
              ),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Expanded(child: Text('Histórico e memória viva', style: TextStyle(fontWeight: FontWeight.w800))),
                    IconButton(onPressed: busy ? null : editTribute, icon: const Icon(Icons.edit)),
                  ]),
                  Text((mm['tribute'] ?? '').toString().trim().isEmpty ? 'Toque no lápis para escrever uma homenagem. Ela aparece na página do memorial.' : '${mm['tribute']}',
                      style: TextStyle(color: (mm['tribute'] ?? '').toString().trim().isEmpty ? kMuted : null)),
                ]),
              ),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Expanded(child: Text('Galeria de fotos', style: TextStyle(fontWeight: FontWeight.w800))),
                    TextButton.icon(onPressed: busy ? null : addPhotos, icon: const Icon(Icons.add_a_photo), label: const Text('Adicionar')),
                  ]),
                  if (((mm['photos'] as List?) ?? []).isEmpty)
                    const Text('Ainda não há fotos.', style: TextStyle(color: kMuted))
                  else
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final p in (mm['photos'] as List))
                        GestureDetector(
                          onTap: () => openPhoto(p as Map),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(fileUrl(p['path']), width: 96, height: 96, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(width: 96, height: 96, color: kLine, child: const Icon(Icons.image_not_supported))),
                          ),
                        ),
                    ]),
                ]),
              ),
              if (busy) const LinearProgressIndicator(),
            ]),
    );
  }
}
