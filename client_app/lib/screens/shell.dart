import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api.dart';
import '../updater.dart';
import 'home_tab.dart';
import 'memorials_tab.dart';
import 'orders_tab.dart';
import 'profile_tab.dart';

/// Estrutura principal: abas inferiores + atualização periódica dos pedidos (com aviso sonoro).
class Shell extends StatefulWidget {
  final Map<String, dynamic> user;
  const Shell({super.key, required this.user});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int index = 0;
  final orders = ValueNotifier<List>([]);
  final AudioPlayer _player = AudioPlayer();
  Timer? _timer;
  Map<String, String> _sig = {};
  bool _first = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadOrders();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => loadOrders());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _player.dispose();
    orders.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) loadOrders();
  }

  Future<void> loadOrders() async {
    try {
      final r = await Api.get('/orders');
      final list = (r['data'] as List?) ?? [];
      // detecta novidades: nova proposta ou serviço aguardando aprovação
      String? alert;
      final next = <String, String>{};
      for (final o in list) {
        final id = '${o['id']}';
        final sig = '${o['status']}|${o['proposals_count'] ?? 0}';
        next[id] = sig;
        final old = _sig[id];
        if (!_first && old != sig) {
          if (o['status'] == 'quoting' && (int.tryParse('${o['proposals_count']}') ?? 0) > (int.tryParse(old?.split('|').last ?? '0') ?? 0)) {
            alert = 'Você recebeu uma nova proposta!';
          } else if (o['status'] == 'pending_approval') {
            alert = 'Serviço concluído! Confira as fotos e aprove.';
          } else if (o['status'] == 'en_route') {
            alert = 'O prestador está a caminho do cemitério.';
          }
        }
      }
      _sig = next;
      _first = false;
      orders.value = list;
      if (alert != null) _alert(alert);
    } on ApiException catch (e) {
      if (e.status == 401 && mounted) {
        await Api.clearToken();
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      }
    }
  }

  Future<void> _alert(String msg) async {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    try {
      await HapticFeedback.vibrate();
      await _player.stop();
      await _player.play(AssetSource('alert.wav'));
    } catch (_) {}
  }

  void goTo(int i) => setState(() => index = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeTab(user: widget.user, orders: orders, goTo: goTo, reload: loadOrders),
      MemorialsTab(reload: loadOrders),
      OrdersTab(orders: orders, reload: loadOrders),
      ProfileTab(user: widget.user),
    ];
    return Scaffold(
      body: SafeArea(child: Column(children: [const UpdateBanner(), Expanded(child: IndexedStack(index: index, children: pages))])),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: goTo,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Início'),
          NavigationDestination(icon: Icon(Icons.account_balance_outlined), selectedIcon: Icon(Icons.account_balance), label: 'Memoriais'),
          NavigationDestination(icon: Icon(Icons.assignment_outlined), selectedIcon: Icon(Icons.assignment), label: 'Pedidos'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Perfil'),
        ],
      ),
    );
  }
}
