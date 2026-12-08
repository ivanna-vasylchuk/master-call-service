// Спільні екрани: деталі заявки, чат, сповіщення, підтримка, профіль.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../main.dart';

void showError(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: Colors.red.shade700));
}

void showInfo(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

Future<void> runAction(BuildContext context, Future<void> Function() fn, {String? done}) async {
  try {
    await fn();
    if (done != null && context.mounted) showInfo(context, done);
  } catch (e) {
    if (context.mounted) showError(context, e.toString());
  }
}

/// Список, що завантажується з API, з оновленням жестом.
class ApiList extends StatefulWidget {
  final String title;
  final String path;
  final Widget Function(BuildContext, Map<String, dynamic>, VoidCallback reload) itemBuilder;
  final String empty;
  final Widget? floating;
  final List<Widget>? actions;

  const ApiList(
      {super.key, required this.title, required this.path, required this.itemBuilder, required this.empty,
      this.floating, this.actions});

  @override
  State<ApiList> createState() => ApiListState();
}

class ApiListState extends State<ApiList> {
  late Future<dynamic> future;

  @override
  void initState() {
    super.initState();
    future = Api.get(widget.path);
  }

  void reload() => setState(() => future = Api.get(widget.path));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), actions: [
        ...?widget.actions,
        IconButton(onPressed: reload, icon: const Icon(Icons.refresh)),
      ]),
      floatingActionButton: widget.floating,
      body: FutureBuilder<dynamic>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Text(snap.error.toString()));
          final items = (snap.data as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          if (items.isEmpty) return Center(child: Text(widget.empty, style: const TextStyle(color: Colors.black54)));
          return RefreshIndicator(
            onRefresh: () async => reload(),
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              itemBuilder: (c, i) => widget.itemBuilder(c, items[i], reload),
            ),
          );
        },
      ),
    );
  }
}

Color statusColor(String s) {
  switch (s) {
    case 'Оплачено':
      return Colors.green.shade700;
    case 'Скасовано':
      return Colors.grey;
    case 'Виконано':
      return Colors.blue.shade700;
    default:
      return orange;
  }
}

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) => Chip(
        label: Text(status, style: const TextStyle(color: Colors.white, fontSize: 12)),
        backgroundColor: statusColor(status),
        visualDensity: VisualDensity.compact,
      );
}

class RequestCard extends StatelessWidget {
  final Map<String, dynamic> r;
  final VoidCallback onReturn;
  const RequestCard(this.r, this.onReturn, {super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text('№${r['id']} · ${r['category']['name']}'),
        subtitle: Text('${r['district']['name']} · ${money(r['min_price'])}–${money(r['max_price'])}\n${r['description']}',
            maxLines: 3, overflow: TextOverflow.ellipsis),
        isThreeLine: true,
        trailing: StatusChip(r['status'] as String),
        onTap: () async {
          await Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => RequestDetailScreen(requestId: r['id'] as int)));
          onReturn();
        },
      ),
    );
  }
}

/// Деталі заявки: статус, історія, ціни, фото, кандидати, чат, оплата, відгук, гарантія.
class RequestDetailScreen extends StatefulWidget {
  final int requestId;
  const RequestDetailScreen({super.key, required this.requestId});

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
  Map<String, dynamic>? r;
  List<Map<String, dynamic>> candidates = [];
  List<Map<String, dynamic>> payments = [];
  final promo = TextEditingController();

  bool get isClient => Api.me?['role'] == 'client';
  int get myId => Api.me?['id'] as int;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final data = Map<String, dynamic>.from(await Api.get('/api/requests/${widget.requestId}') as Map);
      List<Map<String, dynamic>> cands = [];
      List<Map<String, dynamic>> pays = [];
      if (isClient && (data['status'] == 'Нова' || data['status'] == 'Є кандидати')) {
        cands = ((await Api.get('/api/masters/requests/${widget.requestId}/candidates')) as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
      final isParticipant = isClient || data['chosen_master']?['id'] == myId;
      if (isParticipant && (data['status'] == 'Виконано' || data['status'] == 'Оплачено')) {
        pays = ((await Api.get('/api/payments/requests/${widget.requestId}')) as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
      setState(() {
        r = data;
        candidates = cands;
        payments = pays;
      });
    } catch (e) {
      if (mounted) showError(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = this.r;
    return Scaffold(
      appBar: AppBar(title: Text('Заявка №${widget.requestId}'), actions: [
        IconButton(onPressed: load, icon: const Icon(Icons.refresh)),
      ]),
      body: r == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Expanded(
                    child: Text(r['category']['name'] as String,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
                StatusChip(r['status'] as String),
              ]),
              const SizedBox(height: 8),
              Text(r['description'] as String),
              const SizedBox(height: 8),
              _line(Icons.place, '${r['address']} (${r['district']['name']})'),
              _line(Icons.payments, 'Діапазон цін: ${money(r['min_price'])}–${money(r['max_price'])}'
                  '${r['final_price'] != null ? ' · остаточна: ${money(r['final_price'])}' : ''}'),
              if (r['client']['phone'] != null && !isClient)
                _line(Icons.phone, 'Клієнт: ${r['client']['name']}, ${r['client']['phone']}'),
              if (r['chosen_master'] != null)
                _line(Icons.engineering,
                    'Майстер: ${r['chosen_master']['name']} ★${(r['chosen_master']['rating'] as num).toStringAsFixed(1)}'
                    '${r['chosen_master']['phone'] != null ? ', ${r['chosen_master']['phone']}' : ''}'
                    '${r['assigned_by_operator'] == true ? ' (призначив оператор)' : ''}'),
              if ((r['photos'] as List).isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 110,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final url in r['photos'] as List)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(url as String, width: 110, height: 110, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const SizedBox(width: 110, child: Icon(Icons.image)))),
                      ),
                  ]),
                ),
              ],
              const Divider(height: 32),
              ..._actions(r),
              const Divider(height: 32),
              const Text('Історія статусів', style: TextStyle(fontWeight: FontWeight.bold)),
              for (final h in r['history'] as List) Text('${fmtDate(h['at'])} — ${h['status']}'),
            ]),
    );
  }

  Widget _line(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: ink),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ]),
      );

  List<Widget> _actions(Map<String, dynamic> r) {
    final status = r['status'] as String;
    final w = <Widget>[];
    final chosenMe = r['chosen_master']?['id'] == myId;
    if (isClient) {
      if (status == 'Нова') {
        w.add(const Text('Чекаємо, поки майстри району відгукнуться. Якщо за 30 хв ніхто не відгукнеться, '
            'заявку отримає оператор.'));
      }
      if (status == 'Є кандидати') {
        w.add(const Text('Кандидати', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)));
        for (final c in candidates) {
          final m = c['master'] as Map;
          w.add(Card(
            child: ListTile(
              leading: CircleAvatar(child: Text((m['name'] as String).substring(0, 1))),
              title: Text(m['name'] as String),
              subtitle: Text('★ ${(m['rating'] as num).toStringAsFixed(1)} (${m['rating_count']} відгуків) · '
                  'орієнтовно ${c['eta_hours']} год'),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => MasterReviewsScreen(masterId: m['id'] as int))),
              trailing: FilledButton(
                onPressed: () => runAction(context, () async {
                  await Api.post('/api/masters/requests/${r['id']}/choose/${m['id']}');
                  await load();
                }, done: 'Майстра обрано'),
                child: const Text('Обрати'),
              ),
            ),
          ));
        }
      }
      if (status == 'Виконано') w.addAll(_payBlock(r));
      if (status == 'Оплачено') w.addAll(_paidBlock(r));
      if (['Нова', 'Є кандидати', 'Майстра обрано'].contains(status)) {
        w.add(OutlinedButton.icon(
          icon: const Icon(Icons.cancel),
          label: const Text('Скасувати заявку'),
          onPressed: () => runAction(context, () async {
            await Api.post('/api/requests/${r['id']}/cancel');
            await load();
          }, done: 'Заявку скасовано'),
        ));
      }
    } else {
      final my = r['my_candidate_status'];
      if ((status == 'Нова' || status == 'Є кандидати') && my == null) {
        w.add(FilledButton.icon(
            icon: const Icon(Icons.check),
            label: const Text('Прийняти заявку'),
            onPressed: () => _accept(r['id'] as int)));
        w.add(TextButton(
            onPressed: () => runAction(context, () async {
                  await Api.post('/api/masters/requests/${r['id']}/decline');
                  if (mounted) Navigator.of(context).pop();
                }, done: 'Заявку відхилено'),
            child: const Text('Відхилити')));
      } else if (my != null && !chosenMe) {
        w.add(Text('Ваш статус: $my'));
      }
      if (chosenMe && status == 'Майстра обрано') {
        w.add(FilledButton.icon(
            icon: const Icon(Icons.task_alt), label: const Text('Позначити «Виконано»'), onPressed: () => _complete(r)));
      }
      if (chosenMe && status == 'Оплачено' && payments.isNotEmpty) {
        w.add(Text('Оплачено клієнтом. Виплата: ${payments.last['payout_status']}'));
      }
    }
    if (r['chosen_master'] != null && status != 'Скасовано') {
      w.add(const SizedBox(height: 8));
      w.add(OutlinedButton.icon(
        icon: const Icon(Icons.chat),
        label: const Text('Чат з узгодження часу'),
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => ChatScreen(requestId: r['id'] as int))),
      ));
    }
    return w;
  }

  Future<void> _accept(int id) async {
    final eta = TextEditingController(text: '2');
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Прийняти заявку'),
              content: TextField(
                  controller: eta,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Орієнтовний час робіт, год')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Скасувати')),
                FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Прийняти')),
              ],
            ));
    if (ok != true || !mounted) return;
    await runAction(context, () async {
      await Api.post('/api/masters/requests/$id/accept', {'eta_hours': double.tryParse(eta.text) ?? 1});
      await load();
    }, done: 'Ви відгукнулися. Клієнт побачить вас серед кандидатів.');
  }

  Future<void> _complete(Map<String, dynamic> r) async {
    final price = TextEditingController(text: (r['min_price'] as num).toStringAsFixed(0));
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Роботу виконано'),
              content: TextField(
                  controller: price,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                      labelText: 'Остаточна ціна, грн',
                      helperText: 'У межах ${money(r['min_price'])}–${money(r['max_price'])}')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Скасувати')),
                FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Підтвердити')),
              ],
            ));
    if (ok != true || !mounted) return;
    await runAction(context, () async {
      await Api.post('/api/requests/${r['id']}/complete', {'final_price': double.tryParse(price.text) ?? 0});
      await load();
    }, done: 'Клієнт отримав сповіщення про оплату');
  }

  List<Widget> _payBlock(Map<String, dynamic> r) {
    return [
      const Text('Оплата', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      Text('До сплати: ${money(r['final_price'])}. Картка вводиться лише на сторінці LiqPay.'),
      TextField(controller: promo, decoration: const InputDecoration(labelText: 'Промокод (необов’язково)')),
      const SizedBox(height: 8),
      Row(children: [
        FilledButton.icon(
          icon: const Icon(Icons.credit_card),
          label: const Text('Оплатити через LiqPay'),
          onPressed: () => runAction(context, () async {
            final co = await Api.post('/api/payments/requests/${r['id']}/checkout',
                {'promo_code': promo.text.trim().isEmpty ? null : promo.text.trim()});
            await launchUrl(Uri.parse(co['checkout_url'] as String), webOnlyWindowName: '_blank');
            if (mounted) {
              showInfo(context, 'До сплати ${money(co['amount'])}. Після оплати натисніть «Перевірити оплату».');
            }
          }),
        ),
        const SizedBox(width: 8),
        TextButton(
            onPressed: () => runAction(context, () async {
                  final pays = (await Api.get('/api/payments/requests/${r['id']}')) as List;
                  if (pays.isNotEmpty) await Api.post('/api/payments/${pays.last['id']}/check-status');
                  await load();
                }),
            child: const Text('Перевірити оплату')),
      ]),
    ];
  }

  List<Widget> _paidBlock(Map<String, dynamic> r) {
    final paid = payments.where((p) => p['status'] == 'Оплачено' || p['status'] == 'Повернено').toList();
    return [
      if (paid.isNotEmpty)
        OutlinedButton.icon(
          icon: const Icon(Icons.receipt_long),
          label: const Text('Квитанція'),
          onPressed: () => _receipt(paid.last['id'] as int),
        ),
      const SizedBox(height: 8),
      FilledButton.icon(icon: const Icon(Icons.star), label: const Text('Залишити відгук'), onPressed: () => _review(r)),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        icon: const Icon(Icons.verified_user),
        label: const Text('Гарантійне звернення'),
        onPressed: () => openTicketDialog(context, requestId: r['id'] as int, kind: 'Гарантія'),
      ),
    ];
  }

  Future<void> _receipt(int paymentId) async {
    await runAction(context, () async {
      final q = Map<String, dynamic>.from(await Api.get('/api/payments/$paymentId/receipt') as Map);
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
                title: const Text('Квитанція про оплату'),
                content: Text('Замовлення: ${q['order_id']}\nЗаявка №${q['request_id']} · ${q['category']}\n'
                    'Майстер: ${q['master']}\nВартість робіт: ${money(q['base_price'])}\n'
                    'Знижка: ${money(q['discount'])}${q['promo_code'] != null ? ' (${q['promo_code']})' : ''}\n'
                    'Сплачено: ${money(q['amount'])}\nДата: ${fmtDate(q['paid_at'])}\nСтатус: ${q['status']}'),
                actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Закрити'))],
              ));
    });
  }

  Future<void> _review(Map<String, dynamic> r) async {
    int score = 5;
    final text = TextEditingController();
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => StatefulBuilder(
              builder: (c, set) => AlertDialog(
                title: const Text('Відгук про майстра'),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 1; i <= 5; i++)
                      IconButton(
                          onPressed: () => set(() => score = i),
                          icon: Icon(i <= score ? Icons.star : Icons.star_border, color: orange)),
                  ]),
                  TextField(controller: text, decoration: const InputDecoration(labelText: 'Коментар')),
                ]),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Скасувати')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Надіслати')),
                ],
              ),
            ));
    if (ok != true || !mounted) return;
    await runAction(context, () async {
      await Api.post('/api/reviews/requests/${r['id']}', {'score': score, 'text': text.text});
    }, done: 'Дякуємо! Рейтинг майстра оновлено.');
  }
}

class MasterReviewsScreen extends StatelessWidget {
  final int masterId;
  const MasterReviewsScreen({super.key, required this.masterId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Рейтинг майстра')),
      body: FutureBuilder<dynamic>(
        future: Api.get('/api/reviews/masters/$masterId'),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final d = snap.data as Map;
          final m = d['master'] as Map;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(m['name'] as String, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            Text('★ ${(m['rating'] as num).toStringAsFixed(1)} · ${m['rating_count']} відгуків'),
            const Divider(),
            for (final rv in d['reviews'] as List)
              ListTile(
                leading: Text('★${rv['score']}', style: const TextStyle(color: orange, fontWeight: FontWeight.bold)),
                title: Text((rv['text'] as String).isEmpty ? 'Без коментаря' : rv['text'] as String),
                subtitle: Text('${rv['client']} · ${fmtDate(rv['at'])}'),
              ),
          ]);
        },
      ),
    );
  }
}

class ChatScreen extends StatefulWidget {
  final int requestId;
  const ChatScreen({super.key, required this.requestId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  List<Map<String, dynamic>> messages = [];
  final input = TextEditingController();
  Timer? timer;

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 5), (_) => load());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final data = await Api.get('/api/requests/${widget.requestId}/messages') as List;
      if (mounted) setState(() => messages = data.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final me = Api.me?['id'];
    return Scaffold(
      appBar: AppBar(title: Text('Чат · заявка №${widget.requestId}')),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.all(12), children: [
            for (final m in messages)
              Align(
                alignment: m['sender_id'] == me ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(10),
                  constraints: const BoxConstraints(maxWidth: 320),
                  decoration: BoxDecoration(
                      color: m['sender_id'] == me ? const Color(0xFFFFE9D9) : const Color(0xFFF0F4F8),
                      borderRadius: BorderRadius.circular(12)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m['sender'] as String, style: const TextStyle(fontSize: 11, color: Colors.black54)),
                    Text(m['text'] as String),
                  ]),
                ),
              ),
          ]),
        ),
        SafeArea(
          child: Row(children: [
            Expanded(
                child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: TextField(controller: input, decoration: const InputDecoration(hintText: 'Повідомлення')))),
            IconButton(
              icon: const Icon(Icons.send, color: orange),
              onPressed: () => runAction(context, () async {
                await Api.post('/api/requests/${widget.requestId}/messages', {'text': input.text});
                input.clear();
                await load();
              }),
            ),
          ]),
        ),
      ]),
    );
  }
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ApiList(
      title: 'Сповіщення',
      path: '/api/auth/me/notifications',
      empty: 'Сповіщень поки немає',
      itemBuilder: (c, n, _) => Card(
        child: ListTile(
          leading: const Icon(Icons.notifications_active, color: orange),
          title: Text(n['title'] as String),
          subtitle: Text('${n['body']}\n${fmtDate(n['at'])}'),
          isThreeLine: true,
        ),
      ),
    );
  }
}

Future<void> openTicketDialog(BuildContext context, {int? requestId, String kind = 'Питання'}) async {
  final text = TextEditingController();
  final reqId = TextEditingController(text: requestId?.toString() ?? '');
  String k = kind;
  final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
            builder: (c, set) => AlertDialog(
              title: const Text('Звернення в підтримку'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                DropdownButtonFormField<String>(
                  value: k,
                  items: const ['Питання', 'Скарга', 'Гарантія']
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => set(() => k = v ?? k),
                  decoration: const InputDecoration(labelText: 'Тип'),
                ),
                TextField(
                    controller: reqId,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Номер заявки (необов’язково)')),
                TextField(controller: text, maxLines: 3, decoration: const InputDecoration(labelText: 'Опис')),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Скасувати')),
                FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Надіслати')),
              ],
            ),
          ));
  if (ok != true || !context.mounted) return;
  await runAction(context, () async {
    final t = await Api.post('/api/support/tickets',
        {'kind': k, 'text': text.text, 'request_id': int.tryParse(reqId.text)});
    if (context.mounted && (t['warranty_decision'] as String).isNotEmpty) {
      showInfo(context, t['warranty_decision'] as String);
    }
  }, done: 'Звернення надіслано');
}

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final key = GlobalKey<ApiListState>();
    return ApiList(
      key: key,
      title: 'Підтримка',
      path: '/api/support/tickets',
      empty: 'Звернень немає',
      floating: FloatingActionButton.extended(
        onPressed: () async {
          await openTicketDialog(context);
          key.currentState?.reload();
        },
        icon: const Icon(Icons.add),
        label: const Text('Звернення'),
      ),
      itemBuilder: (c, t, _) => Card(
        child: ListTile(
          title: Text('${t['kind']} · ${t['status']}'),
          subtitle: Text('${t['text']}'
              '${(t['warranty_decision'] as String).isNotEmpty ? '\nГарантія: ${t['warranty_decision']}' : ''}'
              '${(t['reply'] as String).isNotEmpty ? '\nВідповідь: ${t['reply']}' : ''}'),
        ),
      ),
    );
  }
}

/// Профіль: ім'я, телефон, пароль; для майстра — навички, райони й анкета верифікації.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final password = TextEditingController();
  Map<String, dynamic>? catalog;
  Set<int> skills = {};
  Set<int> districts = {};
  Map<String, dynamic>? application;
  final about = TextEditingController();
  final List<String> docKeys = [];

  bool get isMaster => Api.me?['role'] == 'master';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    await Api.refreshMe();
    final me = Api.me!;
    name.text = me['name'] as String;
    phone.text = (me['phone'] ?? '') as String;
    if (isMaster) {
      catalog = Map<String, dynamic>.from(await Api.get('/api/requests/catalog') as Map);
      skills = {for (final s in me['skills'] as List) s['id'] as int};
      districts = {for (final d in me['districts'] as List) d['id'] as int};
      final a = await Api.get('/api/masters/application');
      application = a == null ? null : Map<String, dynamic>.from(a as Map);
    }
    if (mounted) setState(() {});
  }

  Future<void> pickDocument() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (file == null || !mounted) return;
    await runAction(context, () async {
      final ct = contentTypeFor(file.name);
      final up = await Api.post('/api/masters/application/upload-url', {'filename': file.name, 'content_type': ct});
      await Api.uploadToStorage(up['upload_url'] as String, await file.readAsBytes(), ct);
      setState(() => docKeys.add(up['file_key'] as String));
    }, done: 'Документ завантажено');
  }

  @override
  Widget build(BuildContext context) {
    final me = Api.me;
    return Scaffold(
      appBar: AppBar(title: const Text('Профіль'), actions: [
        IconButton(
          icon: const Icon(Icons.logout),
          onPressed: () {
            Api.logout();
            Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
          },
        ),
      ]),
      body: me == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('${me['email']} · ${isMaster ? 'майстер' : 'клієнт'}', style: const TextStyle(color: Colors.black54)),
              if (isMaster)
                Text(me['verified'] == true ? '✓ Верифікований майстер · ★${(me['rating'] as num).toStringAsFixed(1)}' : 'Не верифікований',
                    style: TextStyle(color: me['verified'] == true ? Colors.green.shade700 : orange)),
              TextField(controller: name, decoration: const InputDecoration(labelText: "Ім'я")),
              TextField(controller: phone, decoration: const InputDecoration(labelText: 'Телефон')),
              TextField(
                  controller: password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Новий пароль (необов’язково)')),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => runAction(context, () async {
                  await Api.put('/api/auth/me', {
                    'name': name.text,
                    'phone': phone.text,
                    if (password.text.isNotEmpty) 'password': password.text,
                  });
                  password.clear();
                }, done: 'Профіль збережено'),
                child: const Text('Зберегти профіль'),
              ),
              if (isMaster && catalog != null) ..._masterSection(),
            ]),
    );
  }

  List<Widget> _masterSection() {
    final cats = catalog!['categories'] as List;
    final cities = catalog!['cities'] as List;
    return [
      const Divider(height: 32),
      const Text('Навички', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      Wrap(spacing: 6, children: [
        for (final c in cats)
          FilterChip(
            label: Text(c['name'] as String),
            selected: skills.contains(c['id']),
            onSelected: (v) => setState(() => v ? skills.add(c['id'] as int) : skills.remove(c['id'])),
          ),
      ]),
      const SizedBox(height: 12),
      const Text('Райони роботи', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      for (final city in cities) ...[
        Text(city['name'] as String),
        Wrap(spacing: 6, children: [
          for (final d in city['districts'] as List)
            FilterChip(
              label: Text(d['name'] as String),
              selected: districts.contains(d['id']),
              onSelected: (v) => setState(() => v ? districts.add(d['id'] as int) : districts.remove(d['id'])),
            ),
        ]),
      ],
      const SizedBox(height: 8),
      FilledButton(
        onPressed: () => runAction(context, () async {
          await Api.put('/api/auth/me/master-profile',
              {'category_ids': skills.toList(), 'district_ids': districts.toList()});
          await Api.refreshMe();
        }, done: 'Навички й райони збережено'),
        child: const Text('Зберегти навички й райони'),
      ),
      const Divider(height: 32),
      const Text('Анкета для верифікації', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      if (application != null)
        Text('Остання анкета: ${application!['status']}'
            '${(application!['admin_comment'] as String).isNotEmpty ? ' · ${application!['admin_comment']}' : ''}'),
      if (Api.me?['verified'] != true && application?['status'] != 'На розгляді') ...[
        TextField(controller: about, maxLines: 3, decoration: const InputDecoration(labelText: 'Про себе, досвід')),
        const SizedBox(height: 8),
        Row(children: [
          OutlinedButton.icon(
              onPressed: pickDocument, icon: const Icon(Icons.upload_file), label: const Text('Додати документ')),
          const SizedBox(width: 8),
          Text('Документів: ${docKeys.length}'),
        ]),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () => runAction(context, () async {
            await Api.post('/api/masters/application', {'about': about.text, 'document_keys': docKeys});
            docKeys.clear();
            await load();
          }, done: 'Анкету надіслано адміністратору'),
          child: const Text('Подати анкету'),
        ),
      ],
    ];
  }
}
