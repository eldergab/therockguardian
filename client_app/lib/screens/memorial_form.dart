import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../theme.dart';

class MemorialForm extends StatefulWidget {
  const MemorialForm({super.key});
  @override
  State<MemorialForm> createState() => _MemorialFormState();
}

class _MemorialFormState extends State<MemorialForm> {
  final name = TextEditingController();
  final block = TextEditingController();
  final lot = TextEditingController();
  final notes = TextEditingController();
  List cemeteries = [];
  String? cemeteryId;
  DateTime? birth;
  DateTime? death;
  String? photoPath;
  bool busy = false;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    Api.get('/cemeteries').then((r) {
      if (mounted) {
        setState(() {
          cemeteries = r is List ? r : [];
          loading = false;
        });
      }
    }).catchError((_) {
      if (mounted) setState(() => loading = false);
    });
  }

  String _iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> pickDate(bool isBirth) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: (isBirth ? birth : death) ?? DateTime(now.year - 40),
      firstDate: DateTime(1850),
      lastDate: now,
      helpText: isBirth ? 'Data de nascimento' : 'Data de falecimento',
    );
    if (d != null) setState(() => isBirth ? birth = d : death = d);
  }

  Future<void> pickPhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1600);
    if (x != null) setState(() => photoPath = x.path);
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> save() async {
    if (cemeteryId == null) return _snack('Escolha o cemitério.');
    if (name.text.trim().isEmpty) return _snack('Informe o nome do falecido(a).');
    setState(() => busy = true);
    try {
      await Api.multipart(
        '/memorials',
        {
          'cemetery_id': cemeteryId!,
          'deceased_name': name.text.trim(),
          if (birth != null) 'birth_date': _iso(birth!),
          if (death != null) 'death_date': _iso(death!),
          if (block.text.trim().isNotEmpty) 'block_reference': block.text.trim(),
          if (lot.text.trim().isNotEmpty) 'lot_reference': lot.text.trim(),
          if (notes.text.trim().isNotEmpty) 'location_notes': notes.text.trim(),
        },
        [if (photoPath != null) MapEntry('photo', photoPath!)],
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Jazigo cadastrado! O cemitério vai confirmar a localização.')));
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _gap(Widget w) => Padding(padding: const EdgeInsets.only(bottom: 12), child: w);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Localizar túmulo')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(16), children: [
                const Text('Conte onde está o jazigo. O cemitério confirma a localização e depois você pode pedir serviços.', style: TextStyle(color: kMuted)),
                const SizedBox(height: 16),
                _gap(DropdownButtonFormField<String>(
                  value: cemeteryId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Cemitério', border: OutlineInputBorder()),
                  items: [for (final c in cemeteries) DropdownMenuItem(value: '${c['id']}', child: Text('${c['name']} — ${c['city']}/${c['state']}', overflow: TextOverflow.ellipsis))],
                  onChanged: (v) => setState(() => cemeteryId = v),
                )),
                _gap(TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Nome completo do falecido(a)', border: OutlineInputBorder()))),
                Row(children: [
                  Expanded(child: _gap(OutlinedButton(onPressed: () => pickDate(true), child: Text(birth == null ? 'Nascimento' : 'Nasc.: ${dateBr(birth!.toIso8601String())}')))),
                  const SizedBox(width: 10),
                  Expanded(child: _gap(OutlinedButton(onPressed: () => pickDate(false), child: Text(death == null ? 'Falecimento' : 'Falec.: ${dateBr(death!.toIso8601String())}')))),
                ]),
                Row(children: [
                  Expanded(child: _gap(TextField(controller: block, decoration: const InputDecoration(labelText: 'Quadra', border: OutlineInputBorder())))),
                  const SizedBox(width: 10),
                  Expanded(child: _gap(TextField(controller: lot, decoration: const InputDecoration(labelText: 'Jazigo / número', border: OutlineInputBorder())))),
                ]),
                _gap(TextField(controller: notes, maxLines: 3, decoration: const InputDecoration(labelText: 'Como chegar ao local (referências)', border: OutlineInputBorder()))),
                _gap(Row(children: [
                  OutlinedButton.icon(onPressed: pickPhoto, icon: const Icon(Icons.photo), label: Text(photoPath == null ? 'Adicionar foto' : 'Trocar foto')),
                  const SizedBox(width: 12),
                  if (photoPath != null) const Text('Foto selecionada ✓'),
                ])),
                SizedBox(height: 50, child: FilledButton(onPressed: busy ? null : save, child: Text(busy ? 'Enviando...' : 'Buscar / cadastrar jazigo'))),
              ]),
      );
}
