// Мобільний застосунок [Контейнер: Flutter, Dart] — екрани клієнта і майстра.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'screens/client_screens.dart';
import 'screens/common_screens.dart';
import 'screens/master_screens.dart';
import 'theme.dart';

export 'theme.dart';

void main() => runApp(const MasterServiceApp());

class MasterServiceApp extends StatelessWidget {
  const MasterServiceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Сервіс виклику майстрів',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // На компʼютері стрічки (категорії, фото) гортаються й мишкою, не лише пальцем.
      scrollBehavior: const MaterialScrollBehavior().copyWith(dragDevices: {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      }),
      // На широкому екрані застосунок показується у ширині телефона, як прототип 390 px.
      builder: (context, child) => ColoredBox(
        color: const Color(0xFFE4EAF2),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: ClipRect(child: child ?? const SizedBox()),
          ),
        ),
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

  void demo(String e, String p) => setState(() {
        registerMode = false;
        email.text = e;
        password.text = p;
      });

  Widget roleToggle(String value, String text, IconData icon) {
    final selected = role == value;
    return Expanded(
      child: AppCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.symmetric(vertical: 14),
        radius: 16,
        borderColor: selected ? ink : line,
        color: selected ? pressed : Colors.white,
        onTap: () => setState(() => role = value),
        child: Column(children: [
          Icon(icon, color: selected ? choc : ink),
          const SizedBox(height: 6),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        Container(
          color: ink,
          padding: const EdgeInsets.fromLTRB(24, 56, 24, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: const Color(0xFF3B5568), borderRadius: BorderRadius.circular(18)),
              child: const Icon(Icons.settings, color: choc, size: 40),
            ),
            const SizedBox(height: 18),
            const Text('Майстри', style: TextStyle(color: ls, fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            const Text('Сервіс виклику\nпобутових майстрів',
                style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700, height: 1.15)),
            const SizedBox(height: 10),
            const Text('Ціна наперед, верифіковані майстри та онлайн-оплата.',
                style: TextStyle(color: ls, fontSize: 14, fontWeight: FontWeight.w500)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(registerMode ? 'Реєстрація' : 'Вхід', style: h2),
            const SizedBox(height: 16),
            if (registerMode) ...[
              Row(children: [
                roleToggle('client', 'Я клієнт', Icons.person_outline),
                const SizedBox(width: 10),
                roleToggle('master', 'Я майстер', Icons.handyman_outlined),
              ]),
              const SizedBox(height: 16),
              LabeledField("Ім'я та прізвище", TextField(controller: name, decoration: const InputDecoration(hintText: 'Олексій Коваленко'))),
              LabeledField('Телефон', TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(hintText: '+380 67 000 00 00'))),
            ],
            LabeledField('Email', TextField(controller: email, keyboardType: TextInputType.emailAddress)),
            LabeledField('Пароль', TextField(controller: password, obscureText: true, onSubmitted: (_) => submit())),
            const SizedBox(height: 4),
            PrimaryButton(registerMode ? 'Зареєструватися' : 'Увійти', onPressed: busy ? null : submit),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => setState(() => registerMode = !registerMode),
              child: Text(registerMode ? 'Вже є акаунт? Увійти' : 'Немає акаунта? Зареєструватися'),
            ),
            if (!registerMode) ...[
              const SizedBox(height: 14),
              const Text('Демо-акаунти', textAlign: TextAlign.center, style: smallMuted),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: SecondaryButton('Клієнт', small: true, icon: Icons.person_outline, onPressed: () => demo('client@test.ua', 'client123'))),
                const SizedBox(width: 10),
                Expanded(child: SecondaryButton('Майстер', small: true, icon: Icons.handyman_outlined, onPressed: () => demo('master1@test.ua', 'master123'))),
              ]),
            ],
          ]),
        ),
      ]),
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

  void go(int i) => setState(() => index = i);

  @override
  Widget build(BuildContext context) {
    final isMaster = Api.me?['role'] == 'master';
    final List<Widget> pages = isMaster
        ? [const MasterRequestsScreen(), const MyJobsScreen(), const ProfileScreen()]
        : [ClientHomeScreen(onOpenRequests: () => go(1)), const MyRequestsScreen(), const ProfileScreen()];
    final items = isMaster
        ? const [
            (Icons.assignment_outlined, 'Заявки'),
            (Icons.work_outline, 'Мої роботи'),
            (Icons.person_outline, 'Профіль'),
          ]
        : const [
            (Icons.home_outlined, 'Головна'),
            (Icons.assignment_outlined, 'Мої заявки'),
            (Icons.person_outline, 'Профіль'),
          ];
    return Scaffold(
      body: pages[index],
      bottomNavigationBar: Container(
        color: ink,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
        child: SafeArea(
          top: false,
          child: Row(children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: InkWell(
                  onTap: () => go(i),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(items[i].$1, size: 26, color: i == index ? choc : ls),
                      const SizedBox(height: 4),
                      Text(items[i].$2,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: i == index ? FontWeight.w700 : FontWeight.w600,
                              color: i == index ? choc : ls)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
