import 'package:flutter/material.dart';
import 'api.dart';
import 'screens/login_page.dart';
import 'screens/home_page.dart';

void main() => runApp(const RockProviderApp());

class RockProviderApp extends StatelessWidget {
  const RockProviderApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'The Rock Guardian',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff173b67), brightness: Brightness.dark),
          useMaterial3: true,
        ),
        home: const Splash(),
      );
}

/// Decide a tela inicial conforme exista token salvo.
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
        next = me['role'] == 'provider_a' ? const HomePage() : const LoginPage();
        if (me['role'] != 'provider_a') await Api.clearToken();
      } on ApiException catch (e) {
        if (e.status == 401) await Api.clearToken();
        next = e.status == 401 ? const LoginPage() : const HomePage();
      }
    }
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => next));
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}
