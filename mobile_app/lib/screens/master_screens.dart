// Екрани майстра: нові заявки за навичками й районом (use-case 2), мої роботи.
import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import 'common_screens.dart';

class MasterRequestsScreen extends StatefulWidget {
  const MasterRequestsScreen({super.key});

  @override
  State<MasterRequestsScreen> createState() => _MasterRequestsScreenState();
}

class _MasterRequestsScreenState extends State<MasterRequestsScreen> {
  late Future<dynamic> future = Api.get('/api/masters/requests/new');

  void reload() => setState(() => future = Api.get('/api/masters/requests/new'));

  @override
  Widget build(BuildContext context) {
    final me = Api.me ?? {};
    final skills = (me['skills'] as List? ?? []).map((e) => e['name'] as String).toList();
    final districts = (me['districts'] as List? ?? []).map((e) => e['name'] as String).toList();
    final verified = me['verified'] == true;
    return Scaffold(
      body: Column(children: [
        Container(
          color: ink,
          padding: const EdgeInsets.fromLTRB(20, 40, 8, 18),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Доброго дня,', style: TextStyle(color: ls, fontSize: 14, fontWeight: FontWeight.w600)),
                Text('${firstName(me['name'] as String?)}!',
                    style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700, height: 1.15)),
              ]),
            ),
            IconButton(onPressed: reload, icon: const Icon(Icons.refresh, color: Colors.white)),
            IconButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
              icon: const Icon(Icons.notifications_none, color: Colors.white),
            ),
          ]),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => reload(),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in skills) Pill(s, icon: categoryIcon(s)),
                for (final d in districts) Pill(d, icon: Icons.place_outlined),
              ]),
              const SizedBox(height: 8),
              const Row(children: [
                Icon(Icons.filter_alt_outlined, size: 16, color: muted),
                SizedBox(width: 4),
                Expanded(child: Text('Показуємо заявки за вашими навичками й районами', style: smallMuted)),
              ]),
              const SizedBox(height: 12),
              if (!verified)
                const InfoNote('Ваш профіль ще не верифіковано. Нові заявки з’являться після перевірки анкети: Профіль → Верифікація.',
                    icon: Icons.hourglass_top_rounded, color: Color(0xFF8A4210), background: Color(0xFFF6DFCB)),
              FutureBuilder<dynamic>(
                future: future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Padding(padding: EdgeInsets.only(top: 60), child: Loading());
                  }
                  if (snap.hasError) return EmptyState(icon: Icons.wifi_off, title: 'Не вдалося завантажити', text: '${snap.error}');
                  final items = (snap.data as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                  if (items.isEmpty) {
                    return EmptyState(
                      title: 'Нових заявок поки немає',
                      text: 'Ми надішлемо сповіщення, щойно з’явиться заявка за вашими навичками в районах: '
                          '${districts.isEmpty ? '—' : districts.join(', ')}.',
                    );
                  }
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(children: [
                        const Text('Нові заявки', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: choc, borderRadius: BorderRadius.circular(999)),
                          child: Text('${items.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                        ),
                      ]),
                    ),
                    for (final r in items) RequestCard(r, reload),
                  ]);
                },
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Мої роботи: заявки, де клієнт обрав цього майстра (Активні / Виконані / Оплачені).
class MyJobsScreen extends StatefulWidget {
  const MyJobsScreen({super.key});

  @override
  State<MyJobsScreen> createState() => _MyJobsScreenState();
}

class _MyJobsScreenState extends State<MyJobsScreen> {
  int tab = 0;
  late Future<dynamic> future = Api.get('/api/requests');

  void reload() => setState(() => future = Api.get('/api/requests'));

  static const groups = [
    ['Майстра обрано'],
    ['Виконано'],
    ['Оплачено'],
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Padding(padding: EdgeInsets.only(left: 16), child: Text('Мої роботи')),
        actions: [IconButton(onPressed: reload, icon: const Icon(Icons.refresh))],
      ),
      body: Column(children: [
        UnderlineTabs(tabs: const ['Активні', 'Виконані', 'Оплачені'], index: tab, onChanged: (i) => setState(() => tab = i)),
        Expanded(
          child: FutureBuilder<dynamic>(
            future: future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Loading();
              if (snap.hasError) return EmptyState(icon: Icons.wifi_off, title: 'Не вдалося завантажити', text: '${snap.error}');
              final items = (snap.data as List? ?? [])
                  .map((e) => Map<String, dynamic>.from(e as Map))
                  .where((r) => groups[tab].contains(r['status']))
                  .toList();
              if (items.isEmpty) {
                return EmptyState(
                  icon: Icons.work_outline,
                  title: const ['Активних робіт немає', 'Виконаних робіт немає', 'Оплачених робіт немає'][tab],
                  text: tab == 0 ? 'Відгукуйтеся на нові заявки — тут з’являться ті, де клієнт обрав вас.' : null,
                );
              }
              return RefreshIndicator(
                onRefresh: () async => reload(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [for (final r in items) RequestCard(r, reload)],
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
