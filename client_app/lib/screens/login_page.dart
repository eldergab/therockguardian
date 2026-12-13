import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import 'shell.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  final password = TextEditingController();
  final password2 = TextEditingController();
  bool register = false;
  bool hide = true;
  bool busy = false;
  String? error;

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = register
          ? await Api.post('/register', {
              'name': name.text.trim(),
              'email': email.text.trim(),
              'phone': phone.text.trim(),
              'password': password.text,
              'password_confirmation': password2.text,
            })
          : await Api.post('/login', {'email': email.text.trim(), 'password': password.text, 'device_name': 'android-client'});
      if (data['user']['role'] != 'client') {
        throw ApiException('Este aplicativo é para famílias. Prestadores usam o app do prestador.');
      }
      await Api.saveToken(data['token']);
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => Shell(user: Map<String, dynamic>.from(data['user']))));
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _field(TextEditingController c, String label, {bool pass = false, TextInputType? type}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          keyboardType: type,
          obscureText: pass && hide,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            suffixIcon: pass
                ? IconButton(
                    tooltip: 'Mostrar ou ocultar a senha',
                    icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => hide = !hide),
                  )
                : null,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset('assets/mascote.png', width: 150, height: 150),
                  const SizedBox(height: 8),
                  const Text('THE ROCK GUARDIAN', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
                  const Text('O Guardião da Rocha — Aplicativo para Famílias', textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
                  const SizedBox(height: 26),
                  if (register) _field(name, 'Seu nome completo'),
                  _field(email, 'E-mail', type: TextInputType.emailAddress),
                  if (register) _field(phone, 'Telefone / WhatsApp', type: TextInputType.phone),
                  _field(password, register ? 'Senha (mínimo 8 caracteres)' : 'Senha', pass: true),
                  if (register) _field(password2, 'Repetir a senha', pass: true),
                  if (error != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Aguarde...' : (register ? 'Criar minha conta' : 'Entrar'))),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      register = !register;
                      error = null;
                    }),
                    child: Text(register ? 'Já tenho conta — entrar' : 'Não tenho conta — cadastrar'),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}
