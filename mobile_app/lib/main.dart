// Мобільний застосунок [Контейнер: Flutter, Dart] — екрани клієнта і майстра.
import 'package:flutter/material.dart';

import 'api.dart';
import 'screens/client_screens.dart';
import 'screens/common_screens.dart';
import 'screens/master_screens.dart';

const ink = Color(0xFF2F4858);
const orange = Color(0xFFD2691E);

void main() => runApp(const MasterServiceApp());

class MasterServiceApp extends StatelessWidget {
  const MasterServiceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Сервіс виклику майстрів',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: orange, primary: orange, secondary: ink),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(backgroundColor: ink, foregroundColor: Colors.white),
      ),
      home: const LoginScreen(),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController(text: 'client@test.ua');
  final password = TextEditingController(text: 'client123');
  final name = TextEditingController();
  final phone = TextEditingController();
  bool registerMode = false;
  String role = 'client';
  bool busy = false;

  Future<void> submit() async {
    setState(() => busy = true);
    try {
      if (registerMode) {
        await Api.register(email.text.trim(), password.text, name.text.trim(), phone.text.trim(), role);
      } else {
        await Api.login(email.text.trim(), password.text);
      }
      if (!mounted) return;
      final r = Api.me!['role'];
      if (r != 'client' && r != 'master') {
        Api.logout();
        showError(context, 'Персонал працює у веб-панелі персоналу');
        return;
      }
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
    } catch (e) {
      if (mounted) showError(context, e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              const Icon(Icons.handyman, size: 56, color: orange),
              const SizedBox(height: 8),
              const Text('Сервіс виклику побутових майстрів',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: ink)),
              const SizedBox(height: 24),
              if (registerMode) ...[
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'client', label: Text('Я клієнт')),
                    ButtonSegment(value: 'master', label: Text('Я майстер')),
                  ],
                  selected: {role},
                  onSelectionChanged: (s) => setState(() => role = s.first),
                ),
                const SizedBox(height: 12),
                TextField(controller: name, decoration: const InputDecoration(labelText: "Ім'я")),
                TextField(controller: phone, decoration: const InputDecoration(labelText: 'Телефон')),
              ],
              TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')),
              TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Пароль')),
              const SizedBox(height: 20),
              FilledButton(onPressed: busy ? null : submit, child: Text(registerMode ? 'Зареєструватися' : 'Увійти')),
              TextButton(
                onPressed: () => setState(() => registerMode = !registerMode),
                child: Text(registerMode ? 'Вже є акаунт? Увійти' : 'Немає акаунта? Реєстрація'),
              ),
              if (!registerMode)
                const Text('Демо: client@test.ua / client123 · master1@test.ua / master123',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final isMaster = Api.me?['role'] == 'master';
    final pages = isMaster
        ? const [NewRequestsScreen(), MyJobsScreen(), NotificationsScreen(), SupportScreen(), ProfileScreen()]
        : const [MyRequestsScreen(), NotificationsScreen(), SupportScreen(), ProfileScreen()];
    final items = isMaster
        ? const [
            NavigationDestination(icon: Icon(Icons.inbox), label: 'Нові'),
            NavigationDestination(icon: Icon(Icons.build), label: 'Мої роботи'),
            NavigationDestination(icon: Icon(Icons.notifications), label: 'Сповіщення'),
            NavigationDestination(icon: Icon(Icons.support_agent), label: 'Підтримка'),
            NavigationDestination(icon: Icon(Icons.person), label: 'Профіль'),
          ]
        : const [
            NavigationDestination(icon: Icon(Icons.list_alt), label: 'Заявки'),
            NavigationDestination(icon: Icon(Icons.notifications), label: 'Сповіщення'),
            NavigationDestination(icon: Icon(Icons.support_agent), label: 'Підтримка'),
            NavigationDestination(icon: Icon(Icons.person), label: 'Профіль'),
          ];
    return Scaffold(
      body: Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: pages[index]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: items,
      ),
    );
  }
}
