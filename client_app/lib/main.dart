import 'package:flutter/material.dart';
import 'api.dart';
import 'theme.dart';
import 'screens/login_page.dart';
import 'screens/shell.dart';

void main() => runApp(const ClientApp());

class ClientApp extends StatelessWidget {
  const ClientApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'The Rock Guardian',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const Splash(),
      );
}

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> {
  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    Widget next = const LoginPage();
    if (await Api.token() != null) {
      try {
        final me = await Api.get('/me');
        if (me['role'] == 'client') {
          next = Shell(user: Map<String, dynamic>.from(me));
        } else {
          await Api.clearToken();
        }
      } on ApiException catch (e) {
        if (e.status == 401 || e.status == 403) {
          await Api.clearToken();
        } else {
          // sem internet: entra assim mesmo, com dados mínimos
          next = Shell(user: const {'name': ''});
        }
      }
    }
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => next));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/mascote.png', width: 120, height: 120),
          const SizedBox(height: 16),
          const CircularProgressIndicator(),
        ])),
      );
}
