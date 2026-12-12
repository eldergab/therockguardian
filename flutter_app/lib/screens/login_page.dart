import 'package:flutter/material.dart';
import '../api.dart';
import 'home_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String? error;

  Future<void> login() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = await Api.post('/login', {
        'email': email.text.trim(),
        'password': password.text,
        'device_name': 'android-provider',
      });
      if (data['user']['role'] != 'provider_a') {
        throw ApiException('Este aplicativo é exclusivo para prestadores. Clientes acessam pelo site.');
      }
      await Api.saveToken(data['token']);
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomePage()));
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.shield_outlined, size: 64, color: Color(0xffe8bd43)),
                  const SizedBox(height: 12),
                  const Text('THE ROCK GUARDIAN', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const Text('Área do prestador'),
                  const SizedBox(height: 28),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.username],
                    decoration: const InputDecoration(labelText: 'E-mail', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: password,
                    obscureText: true,
                    onSubmitted: (_) => busy ? null : login(),
                    decoration: const InputDecoration(labelText: 'Senha', border: OutlineInputBorder()),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(error!, style: const TextStyle(color: Colors.redAccent)),
                    ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(onPressed: busy ? null : login, child: Text(busy ? 'Entrando...' : 'Entrar')),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}
