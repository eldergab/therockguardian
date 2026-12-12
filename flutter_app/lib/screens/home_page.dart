import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../api.dart';
import 'login_page.dart';
import 'order_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  late final TabController tabs = TabController(length: 3, vsync: this);
  Map<String, dynamic>? profile;
  Map<String, dynamic>? earnings;
  List offers = [];
  List orders = [];
  bool loading = true;
  String? error;
  Timer? timer;

  bool get available => profile?['available'] == true;
  bool get approved => profile?['approval_status'] == 'approved';

  @override
  void initState() {
    super.initState();
    refresh();
    // Atualiza ofertas a cada 30s enquanto o app está aberto (sem push ainda).
    // O servidor só considera a posição válida por 5 minutos: renova a cada 30 s.
    timer = Timer.periodic(const Duration(seconds: 30), (_) async {
      if (!mounted || !available) return;
      await updateLocation(silent: true);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    tabs.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      profile = Map<String, dynamic>.from(await Api.get('/provider/profile'));
      final o = await Api.get('/provider/orders');
      orders = (o['data'] as List?) ?? [];
      earnings = Map<String, dynamic>.from(await Api.get('/provider/earnings'));
      await _loadOffers(silent: true);
    } on ApiException catch (e) {
      if (e.status == 401) return _logout();
      error = e.message;
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _loadOffers({bool silent = false}) async {
    if (!available) {
      offers = [];
      return;
    }
    try {
      final r = await Api.get('/provider/offers');
      offers = r is List ? r : [];
    } on ApiException catch (e) {
      if (!silent) _snack(e.message);
    }
    if (mounted) setState(() {});
  }

  Future<Position?> _position() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      _snack('Ative o GPS do aparelho.');
      return null;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
      _snack('Permissão de localização não concedida.');
      return null;
    }
    return Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high));
  }

  Future<void> setAvailability(bool value) async {
    try {
      final body = <String, dynamic>{'available': value};
      if (value) {
        final pos = await _position();
        if (pos == null) return;
        body['latitude'] = pos.latitude;
        body['longitude'] = pos.longitude;
        body['accuracy'] = pos.accuracy;
      }
      profile = Map<String, dynamic>.from(await Api.post('/provider/availability', body));
      await _loadOffers();
      if (mounted) setState(() {});
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  /// Atualiza a posição usada para filtrar ofertas por raio.
  Future<void> updateLocation({bool silent = false}) async {
    final pos = await _position();
    if (pos == null) return;
    try {
      profile = Map<String, dynamic>.from(await Api.post('/provider/availability',
          {'available': available, 'latitude': pos.latitude, 'longitude': pos.longitude, 'accuracy': pos.accuracy}));
      await _loadOffers();
      if (!silent) _snack('Localização atualizada.');
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> accept(Map o) async {
    try {
      final pos = await _position();
      if (pos == null) return;
      await Api.post('/provider/availability',
          {'available': true, 'latitude': pos.latitude, 'longitude': pos.longitude, 'accuracy': pos.accuracy});
      await Api.post('/provider/orders/${o['id']}/accept');
      await refresh();
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderPage(orderId: o['id'])));
      refresh();
    } on ApiException catch (e) {
      _snack(e.message);
      _loadOffers(silent: true);
    }
  }

  Future<void> _logout() async {
    try {
      await Api.post('/logout');
    } catch (_) {}
    await Api.clearToken();
    if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage()));
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Área do prestador'),
          actions: [
            IconButton(onPressed: refresh, icon: const Icon(Icons.refresh)),
            IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
          ],
          bottom: TabBar(controller: tabs, tabs: const [Tab(text: 'Ofertas'), Tab(text: 'Minhas ordens'), Tab(text: 'Ganhos')]),
        ),
        body: loading && profile == null
            ? const Center(child: CircularProgressIndicator())
            : error != null && profile == null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: refresh, child: const Text('Tentar novamente')),
                  ])))
                : Column(children: [
                    _statusCard(),
                    Expanded(child: TabBarView(controller: tabs, children: [_offersTab(), _ordersTab(), _earningsTab()])),
                  ]),
      );

  Widget _statusCard() => Card(
        margin: const EdgeInsets.all(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(children: [
            if (!approved)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Seu cadastro ainda não foi aprovado pela equipe. Você poderá receber ofertas após a aprovação.',
                    style: TextStyle(color: Colors.amber)),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(available ? 'Disponível para ofertas' : 'Indisponível'),
              subtitle: Text(profile?['last_latitude'] != null ? 'Raio de atuação: ${profile?['coverage_radius_km']} km' : 'Localização ainda não enviada'),
              value: available,
              onChanged: approved ? setAvailability : null,
            ),
            if (available)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(onPressed: updateLocation, icon: const Icon(Icons.my_location), label: const Text('Atualizar minha localização')),
              ),
          ]),
        ),
      );

  Widget _offersTab() {
    if (!available) return const Center(child: Text('Fique disponível para ver ofertas.'));
    return RefreshIndicator(
      onRefresh: () => _loadOffers(),
      child: offers.isEmpty
          ? ListView(children: const [Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Nenhuma oferta na sua região no momento.')))])
          : ListView.builder(
              itemCount: offers.length,
              itemBuilder: (_, i) {
                final o = offers[i] as Map;
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(o['service']?['name'] ?? 'Serviço', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text('${o['cemetery']?['name'] ?? ''} — ${o['cemetery']?['city'] ?? ''}'),
                      Text('${o['distance_km']} km de você'),
                      const SizedBox(height: 4),
                      Text('Você recebe ${brl(o['provider_amount'])}', style: const TextStyle(color: Color(0xffe8bd43), fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Align(alignment: Alignment.centerRight, child: FilledButton(onPressed: () => accept(o), child: const Text('Aceitar'))),
                    ]),
                  ),
                );
              }),
    );
  }

  Widget _ordersTab() => RefreshIndicator(
        onRefresh: refresh,
        child: orders.isEmpty
            ? ListView(children: const [Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Você ainda não aceitou nenhuma ordem.')))])
            : ListView.builder(
                itemCount: orders.length,
                itemBuilder: (_, i) {
                  final o = orders[i] as Map;
                  return ListTile(
                    title: Text('${o['service']?['name'] ?? 'Serviço'} — ${o['memorial']?['deceased_name'] ?? ''}'),
                    subtitle: Text('${o['cemetery']?['name'] ?? ''}\n${orderStatusLabels[o['status']] ?? o['status']}'),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderPage(orderId: o['id'])));
                      refresh();
                    },
                  );
                }),
      );

  Widget _earningsTab() => ListView(padding: const EdgeInsets.all(16), children: [
        _earn('Aguardando aprovação da família', earnings?['awaiting_approval']),
        _earn('Aprovado — repasse pendente', earnings?['release_pending']),
        _earn('Repassado', earnings?['released']),
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text('Valores informativos. O repasse é registrado pela equipe The Rock Guardian.', style: TextStyle(color: Colors.white54)),
        ),
      ]);

  Widget _earn(String label, dynamic v) => Card(child: ListTile(title: Text(label), trailing: Text(brl(v ?? 0), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))));
}
