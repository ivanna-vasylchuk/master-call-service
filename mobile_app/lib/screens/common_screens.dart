// Спільні екрани: картка й деталі заявки, кандидати, оплата, квитанція, чат, сповіщення, підтримка, профіль.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../main.dart';

void showError(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: err));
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

String priceRange(Map r) => '${money(r['min_price'])}–${money(r['max_price'])}'.replaceFirst(' грн–', '–');

Future<void> callPhone(BuildContext context, String? phone) async {
  if (phone == null || phone.isEmpty) return showInfo(context, 'Телефон не вказано');
  await launchUrl(Uri.parse('tel:${phone.replaceAll(' ', '')}'));
}

/// Список, що завантажується з API, з оновленням жестом.
class ApiList extends StatefulWidget {
  final String title;
  final String path;
  final Widget Function(BuildContext, Map<String, dynamic>, VoidCallback reload) itemBuilder;
  final String empty;
  final String? emptyText;
  final IconData emptyIcon;
  final Widget? floating;
  final List<Widget>? actions;

  const ApiList(
      {super.key,
      required this.title,
      required this.path,
      required this.itemBuilder,
      required this.empty,
      this.emptyText,
      this.emptyIcon = Icons.inbox_outlined,
      this.floating,
      this.actions});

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
          if (snap.connectionState != ConnectionState.done) return const Loading();
          if (snap.hasError) return EmptyState(icon: Icons.wifi_off, title: 'Не вдалося завантажити', text: '${snap.error}');
          final items = (snap.data as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          if (items.isEmpty) return EmptyState(icon: widget.emptyIcon, title: widget.empty, text: widget.emptyText);
          return RefreshIndicator(
            onRefresh: () async => reload(),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: items.length,
              itemBuilder: (c, i) => widget.itemBuilder(c, items[i], reload),
            ),
          );
        },
      ),
    );
  }
}

/// Картка заявки (Мої заявки клієнта, Нові заявки та Мої роботи майстра).
class RequestCard extends StatelessWidget {
  final Map<String, dynamic> r;
  final VoidCallback onReturn;
  const RequestCard(this.r, this.onReturn, {super.key});

  bool get isClient => Api.me?['role'] == 'client';

  Future<void> open(BuildContext context, [Widget? screen]) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen ?? RequestDetailScreen(requestId: r['id'] as int)));
    onReturn();
  }

  @override
  Widget build(BuildContext context) {
    final status = r['status'] as String;
    final cat = r['category']['name'] as String;
    final count = (r['candidates_count'] as num?)?.toInt() ?? 0;
    final cancelled = status == 'Скасовано';
    final cancellable = isClient && ['Нова', 'Є кандидати'].contains(status);
    return Opacity(
      opacity: cancelled ? 0.7 : 1,
      child: AppCard(
        onTap: () => open(context),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('Заявка №${r['id']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: muted))),
            StatusBadge(status),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            CategoryIcon(cat),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(cat, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                Text('${r['district']['name']} · ${r['description']}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedText),
              ]),
            ),
          ]),
          const SizedBox(height: 8),
          Text(
              r['final_price'] != null ? 'Остаточна вартість: ${money(r['final_price'])}' : priceRange(r),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(fmtDate(r['created_at']), style: smallMuted),
          if (isClient && status == 'Є кандидати') ...[
            const SizedBox(height: 10),
            Row(children: [
              const Icon(Icons.groups_2_outlined, size: 20, color: choc),
              const SizedBox(width: 8),
              Text('$count ${plural(count, 'майстер готовий', 'майстри готові', 'майстрів готові')} приїхати',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 12),
            PrimaryButton('Переглянути кандидатів', small: true, onPressed: () => open(context)),
          ],
          if (isClient && status == 'Виконано') ...[
            const SizedBox(height: 12),
            PrimaryButton('Оплатити', small: true, onPressed: () => open(context, PaymentScreen(request: r))),
          ],
          if (cancellable) ...[
            const SizedBox(height: 10),
            SecondaryButton('Скасувати', small: true, onPressed: () async {
              final yes = await confirmDialog(context,
                  title: 'Скасувати заявку?',
                  text: 'Заявка №${r['id']} стане неактивною, майстри її більше не побачать.',
                  yes: 'Так, скасувати',
                  danger: true);
              if (!yes || !context.mounted) return;
              await runAction(context, () => Api.post('/api/requests/${r['id']}/cancel'), done: 'Заявку скасовано');
              onReturn();
            }),
          ],
        ]),
      ),
    );
  }
}

/// Деталі заявки: статус, фото, адреса, ціни, кандидати, дії майстра й клієнта, історія.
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
      if (!mounted) return;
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
          ? const Loading()
          : RefreshIndicator(
              onRefresh: load,
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 18, 20, 24), children: [
                ..._banner(r),
                if ((r['photos'] as List).isNotEmpty) _photos(r['photos'] as List),
                Row(children: [
                  CategoryIcon(r['category']['name'] as String),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r['category']['name'] as String, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      Text('Створено ${fmtDate(r['created_at'])}', style: smallMuted),
                    ]),
                  ),
                  StatusBadge(r['status'] as String),
                ]),
                const SizedBox(height: 16),
                const Text('ЩО СТАЛОСЯ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: muted, letterSpacing: .6)),
                const SizedBox(height: 4),
                Text(r['description'] as String, style: const TextStyle(fontSize: 15, height: 1.45)),
                const SizedBox(height: 14),
                AppCard(child: Column(children: _infoRows(r))),
                ..._contactBox(r),
                ..._body(r),
                const SectionHead('Історія статусів'),
                ..._history(r['history'] as List),
              ]),
            ),
      bottomNavigationBar: r == null ? null : _footer(r),
    );
  }

  Widget _photos(List photos) => Container(
        height: 190,
        margin: const EdgeInsets.only(bottom: 16),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: photos.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, i) => ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.network(photos[i] as String,
                width: photos.length == 1 ? 350 : 260,
                height: 190,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    Container(width: 260, color: infoBg, child: const Icon(Icons.image_outlined, color: ink, size: 40))),
          ),
        ),
      );

  List<Widget> _infoRows(Map<String, dynamic> r) {
    final chosenMe = r['chosen_master']?['id'] == myId;
    final hasContacts = isClient || chosenMe;
    final m = r['chosen_master'] as Map?;
    return [
      InfoRow(Icons.place_outlined, hasContacts ? r['address'] as String : 'Район: ${r['district']['name']}',
          subtitle: hasContacts ? r['district']['name'] as String : 'Точна адреса — після вибору клієнтом'),
      InfoRow(Icons.payments_outlined,
          r['final_price'] != null ? 'Остаточно: ${money(r['final_price'])}' : priceRange(r),
          subtitle: r['final_price'] != null
              ? 'Діапазон категорії: ${priceRange(r)}'
              : 'Остаточна ціна не вийде за межі діапазону'),
      if (m != null)
        InfoRow(Icons.engineering_outlined, 'Майстер: ${m['name']}',
            subtitle: '★ ${(m['rating'] as num).toStringAsFixed(1)}'
                '${r['assigned_by_operator'] == true ? ' · призначив оператор' : ''}'),
    ];
  }

  /// Контакти: клієнт бачить телефон обраного майстра, майстер — клієнта (3.8).
  List<Widget> _contactBox(Map<String, dynamic> r) {
    final chosenMe = r['chosen_master']?['id'] == myId;
    final Map? other = isClient ? r['chosen_master'] as Map? : (chosenMe ? r['client'] as Map? : null);
    if (other == null || other['phone'] == null || r['status'] == 'Скасовано') {
      if (!isClient && !chosenMe) {
        return const [InfoNote('Телефон клієнта і точну адресу ви побачите, коли клієнт обере вас виконавцем.', icon: Icons.lock_outline)];
      }
      return const [];
    }
    return [
      AppCard(
        color: okBg,
        borderColor: okBg,
        child: Row(children: [
          Avatar(other['name'] as String, size: 46, color: Colors.white),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(isClient ? 'Телефон майстра' : 'Телефон клієнта', style: smallMuted),
              Text(other['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(other['phone'] as String, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ]),
          ),
          IconButton(
            onPressed: () => callPhone(context, other['phone'] as String?),
            icon: const Icon(Icons.call_outlined, color: ok),
          ),
        ]),
      ),
    ];
  }

  List<Widget> _banner(Map<String, dynamic> r) {
    final status = r['status'] as String;
    final chosenMe = r['chosen_master']?['id'] == myId;
    Widget b(String badge, String title, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(children: [
            StatusBadge(status, label: badge),
            const SizedBox(height: 8),
            Text(title, textAlign: TextAlign.center, style: h2),
            Text(text, textAlign: TextAlign.center, style: mutedText),
          ]),
        );
    if (isClient && status == 'Майстра обрано') {
      return [b('Підтверджена', 'Майстра обрано!', 'Він уже отримав вашу адресу й номер телефону.')];
    }
    if (!isClient && chosenMe && status == 'Майстра обрано') {
      return [b('Підтверджена', 'Клієнт обрав вас!', 'Тепер вам доступні контакти й точна адреса.')];
    }
    if (!isClient && !chosenMe && r['my_candidate_status'] == 'Не обраний') {
      return [b('Не обраний', 'Клієнт обрав іншого майстра', 'Заявка більше неактивна. Нові заявки чекають у розділі «Заявки».')];
    }
    return const [];
  }

  List<Widget> _body(Map<String, dynamic> r) {
    final status = r['status'] as String;
    final w = <Widget>[];
    final chosenMe = r['chosen_master']?['id'] == myId;
    if (isClient) {
      if (status == 'Нова') {
        w.add(const InfoNote('Майстри у вашому районі отримали сповіщення. Якщо за 30 хв ніхто не відгукнеться, '
            'заявку побачить оператор і допоможе з вибором.'));
      }
      if (status == 'Є кандидати') {
        w.add(const SectionHead('Кандидати'));
        w.add(const InfoNote('Ваш телефон і точну адресу побачить лише обраний майстер.', icon: Icons.lock_outline));
        for (final c in candidates) {
          w.add(_candidate(r, c));
        }
      }
      if (status == 'Виконано') {
        w.add(AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Замовлення виконано', style: TextStyle(fontWeight: FontWeight.w700, color: ok)),
            const SizedBox(height: 4),
            const Text('Оплата: не оплачено', style: mutedText),
            const SizedBox(height: 8),
            Text(money(r['final_price']), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          ]),
        ));
      }
      if (status == 'Оплачено') {
        final paid = payments.where((p) => p['status'] == 'Оплачено' || p['status'] == 'Повернено').toList();
        if (paid.isNotEmpty) {
          w.add(AppCard(
            child: Column(children: [
              KeyValue('Статус оплати', paid.last['status'] as String, valueColor: ok),
              KeyValue('Сплачено', money(paid.last['amount'])),
              if ((paid.last['discount'] as num) > 0) KeyValue('Знижка (${paid.last['promo_code']})', '−${money(paid.last['discount'])}'),
            ]),
          ));
        }
      }
    } else {
      final my = r['my_candidate_status'];
      if (my == 'Відгукнувся') {
        w.add(AppCard(
          child: Row(children: [
            const Icon(Icons.hourglass_top_rounded, color: choc),
            const SizedBox(width: 12),
            const Expanded(child: Text('Вас додано до кандидатів. Чекайте, поки клієнт обере виконавця.', style: TextStyle(fontWeight: FontWeight.w600))),
            const SizedBox(width: 8),
            const StatusBadge('Очікує вибору'),
          ]),
        ));
      }
      if (chosenMe && status == 'Оплачено' && payments.isNotEmpty) {
        w.add(InfoNote('Клієнт оплатив замовлення. Виплата: ${payments.last['payout_status']}.',
            icon: Icons.check_circle_outline, color: ok, background: okBg));
      }
    }
    return w;
  }

  Widget _candidate(Map<String, dynamic> r, Map<String, dynamic> c) {
    final m = c['master'] as Map;
    final name = m['name'] as String;
    return AppCard(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MasterReviewsScreen(masterId: m['id'] as int))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Avatar(name, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Row(children: [
                const Icon(Icons.star_rounded, color: choc, size: 18),
                Text(' ${(m['rating'] as num).toStringAsFixed(1)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(' · ${m['rating_count']} ${plural((m['rating_count'] as num).toInt(), 'відгук', 'відгуки', 'відгуків')}', style: mutedText),
              ]),
            ]),
          ),
          if (m['verified'] == true) const Icon(Icons.verified, color: ok, size: 22),
        ]),
        const SizedBox(height: 10),
        Text('Орієнтовний час робіт: ~${_hours(c['eta_hours'])}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: muted)),
        const SizedBox(height: 12),
        PrimaryButton('Обрати', small: true, onPressed: () async {
          final yes = await confirmDialog(context,
              title: 'Обрати майстра $name?',
              text: 'Майстер отримає ваш телефон і точну адресу. Інші кандидати отримають сповіщення.',
              yes: 'Обрати');
          if (!yes || !mounted) return;
          await runAction(context, () async {
            await Api.post('/api/masters/requests/${r['id']}/choose/${m['id']}');
            await load();
          }, done: 'Майстра обрано');
        }),
      ]),
    );
  }

  String _hours(dynamic v) {
    final h = (v as num?) ?? 1;
    final n = h == h.roundToDouble() ? h.toInt().toString() : h.toString().replaceAll('.', ',');
    return '$n год';
  }

  List<Widget> _history(List history) => [
        for (var i = 0; i < history.length; i++)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Column(children: [
              Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(color: i == history.length - 1 ? choc : ls, shape: BoxShape.circle)),
              if (i < history.length - 1) Container(width: 2, height: 30, color: line),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(history[i]['status'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(fmtDate(history[i]['at']), style: smallMuted),
              ]),
            ),
          ]),
      ];

  Widget? _footer(Map<String, dynamic> r) {
    final status = r['status'] as String;
    final chosenMe = r['chosen_master']?['id'] == myId;
    final hasChat = r['chosen_master'] != null && status != 'Скасовано' && (isClient || chosenMe);
    final buttons = <Widget>[];
    Widget chatRow() => Row(children: [
          Expanded(
            child: SecondaryButton('Подзвонити', icon: Icons.call_outlined, onPressed: () {
              final Map? other = isClient ? r['chosen_master'] as Map? : r['client'] as Map?;
              callPhone(context, other?['phone'] as String?);
            }),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: PrimaryButton('Чат', icon: Icons.chat_bubble_outline, onPressed: () {
              final Map? other = isClient ? r['chosen_master'] as Map? : r['client'] as Map?;
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ChatScreen(requestId: r['id'] as int, title: other?['name'] as String?)));
            }),
          ),
        ]);
    if (isClient) {
      if (status == 'Виконано') {
        buttons.add(PrimaryButton('Оплатити', onPressed: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PaymentScreen(request: r)));
          load();
        }));
      }
      if (status == 'Оплачено') {
        final paid = payments.where((p) => p['status'] == 'Оплачено' || p['status'] == 'Повернено').toList();
        buttons.add(Row(children: [
          Expanded(child: PrimaryButton('Відгук', icon: Icons.star_outline, onPressed: () => reviewSheet(context, r['id'] as int))),
          const SizedBox(width: 10),
          Expanded(
            child: SecondaryButton('Квитанція', icon: Icons.receipt_long_outlined, onPressed: paid.isEmpty
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReceiptScreen(paymentId: paid.last['id'] as int)))),
          ),
        ]));
        buttons.add(TextButton.icon(
          onPressed: () => openTicketDialog(context, requestId: r['id'] as int, kind: 'Гарантія'),
          icon: const Icon(Icons.verified_user_outlined, size: 20),
          label: const Text('Гарантійне звернення'),
        ));
      }
      if (hasChat && status == 'Майстра обрано') buttons.add(chatRow());
      if (['Нова', 'Є кандидати'].contains(status)) {
        buttons.add(SecondaryButton('Скасувати заявку', small: true, color: err, onPressed: () async {
          final yes = await confirmDialog(context,
              title: 'Скасувати заявку?', text: 'Майстри більше не бачитимуть її.', yes: 'Так, скасувати', danger: true);
          if (!yes || !mounted) return;
          await runAction(context, () async {
            await Api.post('/api/requests/${r['id']}/cancel');
            await load();
          }, done: 'Заявку скасовано');
        }));
      }
    } else {
      final my = r['my_candidate_status'];
      if ((status == 'Нова' || status == 'Є кандидати') && my == null) {
        buttons.add(PrimaryButton('Прийняти', onPressed: () => _accept(r['id'] as int)));
        buttons.add(SecondaryButton('Ігнорувати', onPressed: () => runAction(context, () async {
              await Api.post('/api/masters/requests/${r['id']}/decline');
              if (mounted) Navigator.of(context).pop();
            }, done: 'Заявку приховано')));
      }
      if (chosenMe && status == 'Майстра обрано') {
        buttons.add(chatRow());
        buttons.add(PrimaryButton('Роботу виконано', icon: Icons.task_alt, onPressed: () => _complete(r)));
      }
      if (chosenMe && (status == 'Виконано' || status == 'Оплачено')) buttons.add(chatRow());
    }
    if (buttons.isEmpty) return null;
    return Footer(children: buttons);
  }

  Future<void> _accept(int id) async {
    double? eta;
    final confirmed = await showSheet<bool>(context, (c, set) {
      Widget chip(double h, String t) => Padding(
            padding: const EdgeInsets.only(right: 8, bottom: 8),
            child: ChoiceChip(
              label: Text(t),
              selected: eta == h,
              onSelected: (_) => set(() => eta = h),
              selectedColor: ink,
              backgroundColor: Colors.white,
              showCheckmark: false,
              labelStyle: TextStyle(fontWeight: FontWeight.w700, color: eta == h ? Colors.white : ink),
              side: BorderSide(color: eta == h ? ink : line, width: 2),
              shape: const StadiumBorder(),
            ),
          );
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Скільки часу займе робота?', style: h2),
        const SizedBox(height: 4),
        const Text('Клієнт побачить цю оцінку серед кандидатів і зможе узгодити час візиту в чаті.', style: mutedText),
        const SizedBox(height: 16),
        Wrap(children: [chip(0.5, '~30 хв'), chip(1, '~1 год'), chip(2, '~2 год'), chip(3, '~3 год'), chip(4, '4+ год')]),
        const SizedBox(height: 12),
        PrimaryButton('Підтвердити', onPressed: eta == null ? null : () => Navigator.pop(c, true)),
      ]);
    });
    if (confirmed != true || eta == null || !mounted) return;
    try {
      await Api.post('/api/masters/requests/$id/accept', {'eta_hours': eta});
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => const SuccessScreen(
                title: 'Вас додано до кандидатів',
                text: 'Клієнт отримав сповіщення. Чекайте, поки він обере виконавця.',
                button: 'До заявки',
              )));
      await load();
    } catch (e) {
      if (mounted) showError(context, e.toString());
      await load();
    }
  }

  Future<void> _complete(Map<String, dynamic> r) async {
    final price = TextEditingController(text: (r['min_price'] as num).toStringAsFixed(0));
    final ok = await showSheet<bool>(
        context,
        (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Роботу виконано', style: h2),
              const SizedBox(height: 4),
              Text('Вкажіть остаточну ціну. Вона має бути в межах ${priceRange(r)}.', style: mutedText),
              const SizedBox(height: 16),
              LabeledField('Остаточна ціна, грн',
                  TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(suffixText: 'грн'))),
              PrimaryButton('Підтвердити', onPressed: () => Navigator.pop(c, true)),
            ]));
    if (ok != true || !mounted) return;
    await runAction(context, () async {
      await Api.post('/api/requests/${r['id']}/complete', {'final_price': double.tryParse(price.text.replaceAll(',', '.')) ?? 0});
      await load();
    }, done: 'Клієнт отримав сповіщення про оплату');
  }
}

/// Екран результату з великою галочкою (заявку створено, вас додано до кандидатів тощо).
class SuccessScreen extends StatelessWidget {
  final String title;
  final String text;
  final String button;
  final Widget? card;
  final Widget? badge;
  const SuccessScreen({super.key, required this.title, required this.text, required this.button, this.card, this.badge});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
              child: Column(children: [
                const ResultMark(),
                const SizedBox(height: 20),
                Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.2)),
                if (badge != null) ...[const SizedBox(height: 10), badge!],
                const SizedBox(height: 10),
                Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: muted, fontWeight: FontWeight.w500)),
                if (card != null) ...[const SizedBox(height: 18), card!],
              ]),
            ),
          ),
        ),
        bottomNavigationBar: Footer(children: [PrimaryButton(button, onPressed: () => Navigator.of(context).pop(true))]),
      );
}

// ---------------- Оплата (use-case 3) ----------------

/// Деталі оплати: остаточна вартість, промокод, сума до сплати, перехід до LiqPay.
class PaymentScreen extends StatefulWidget {
  final Map<String, dynamic> request;
  const PaymentScreen({super.key, required this.request});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final promo = TextEditingController();
  Map<String, dynamic>? quote;
  String? promoError;
  bool busy = false;

  Map<String, dynamic> get r => widget.request;
  int get id => r['id'] as int;

  @override
  void initState() {
    super.initState();
    loadQuote(null);
  }

  Future<void> loadQuote(String? code) async {
    try {
      final q = await Api.get('/api/payments/requests/$id/quote${code == null ? '' : '?promo_code=${Uri.encodeQueryComponent(code)}'}');
      if (mounted) setState(() => quote = Map<String, dynamic>.from(q as Map));
    } catch (e) {
      if (!mounted) return;
      if (code != null) {
        setState(() => promoError = e.toString());
      } else {
        showError(context, e.toString());
      }
    }
  }

  Future<void> apply() async {
    final code = promo.text.trim();
    setState(() => promoError = null);
    if (code.isEmpty) return setState(() => promoError = 'Введіть промокод');
    await loadQuote(code);
  }

  Future<void> pay() async {
    setState(() => busy = true);
    try {
      final code = quote?['promo_code'] as String?;
      final co = await Api.post('/api/payments/requests/$id/checkout', {'promo_code': code});
      final url = co['checkout_url'] as String;
      await launchUrl(Uri.parse(url), webOnlyWindowName: '_blank');
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ProcessingScreen(requestId: id, amount: co['amount'], checkoutUrl: url, request: r)));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showError(context, e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = quote;
    final m = r['chosen_master'] as Map?;
    return Scaffold(
      appBar: AppBar(title: const Text('Деталі оплати')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Заявка №$id', style: smallMuted)),
              const StatusBadge('Виконано'),
            ]),
            const SizedBox(height: 6),
            Text(r['category']['name'] as String, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            if (m != null) ...[const SizedBox(height: 4), Text('Майстер: ${m['name']}', style: mutedText)],
            const Divider(height: 24),
            KeyValue('Початковий діапазон', priceRange(r)),
            KeyValue('Остаточна вартість', money(r['final_price'])),
          ]),
        ),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Промокод', style: h3),
            const SizedBox(height: 12),
            TextField(
              controller: promo,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(hintText: 'Введіть промокод', errorText: promoError),
              onChanged: (_) => setState(() => promoError = null),
            ),
            const SizedBox(height: 10),
            SecondaryButton('Застосувати', small: true, onPressed: apply),
            const SizedBox(height: 8),
            if (q != null && q['promo_code'] != null)
              Text('Промокод ${q['promo_code']} застосовано: −${money(q['discount'])}',
                  style: const TextStyle(color: ok, fontWeight: FontWeight.w700, fontSize: 13))
            else
              const Text('Промокод можна застосувати перед оплатою.', style: smallMuted),
          ]),
        ),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('До сплати', style: mutedText),
            const SizedBox(height: 4),
            Text(q == null ? '…' : money(q['amount']), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text('Оплата здійснюється лише карткою через LiqPay.', style: smallMuted),
          ]),
        ),
      ]),
      bottomNavigationBar: Footer(children: [PrimaryButton('Оплатити карткою', icon: Icons.credit_card, onPressed: busy || q == null ? null : pay)]),
    );
  }
}

/// Обробка платежу: клієнт платить на сторінці LiqPay, застосунок перевіряє статус.
class ProcessingScreen extends StatefulWidget {
  final int requestId;
  final dynamic amount;
  final String checkoutUrl;
  final Map<String, dynamic> request;
  const ProcessingScreen({super.key, required this.requestId, required this.amount, required this.checkoutUrl, required this.request});

  @override
  State<ProcessingScreen> createState() => _ProcessingScreenState();
}

class _ProcessingScreenState extends State<ProcessingScreen> {
  String state = 'wait'; // wait / pending / failed
  bool busy = false;

  Future<void> check() async {
    setState(() => busy = true);
    try {
      final pays = (await Api.get('/api/payments/requests/${widget.requestId}')) as List;
      if (pays.isEmpty) throw ApiError('Платіж не знайдено');
      final p = Map<String, dynamic>.from(await Api.post('/api/payments/${pays.last['id']}/check-status') as Map);
      if (!mounted) return;
      if (p['status'] == 'Оплачено') {
        await Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => PaymentSuccessScreen(payment: p, request: widget.request)));
        return;
      }
      setState(() => state = p['status'] == 'Помилка' ? 'failed' : 'pending');
    } catch (e) {
      if (mounted) showError(context, e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final failed = state == 'failed';
    final pending = state == 'pending';
    return Scaffold(
      appBar: AppBar(title: Text(failed ? 'Результат оплати' : 'Обробка платежу')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(children: [
            if (failed)
              const ResultMark(icon: Icons.close_rounded, color: err, background: errBg, size: 64)
            else if (pending)
              const ResultMark(icon: Icons.more_horiz_rounded, color: Color(0xFFB8860B), background: Color(0xFFFFF3DC), size: 64)
            else
              const ResultMark(icon: Icons.refresh_rounded, color: ink, background: infoBg, size: 64),
            const SizedBox(height: 14),
            Text(failed ? 'Платіж відхилено' : (pending ? 'Очікуємо підтвердження' : 'Оплатіть на сторінці LiqPay'),
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(
                failed
                    ? 'Платіж не було завершено. Спробуйте повторити оплату.'
                    : (pending
                        ? 'Платіж надіслано на обробку, але остаточне підтвердження ще не отримано.'
                        : 'Сторінка оплати відкрилася в новій вкладці. Після оплати поверніться сюди й натисніть «Перевірити оплату».'),
                textAlign: TextAlign.center,
                style: mutedText),
            const SizedBox(height: 14),
            Text(money(widget.amount), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
          ]),
        ),
        if (pending)
          const InfoNote('Не повторюйте оплату, поки її статус не визначено.',
              icon: Icons.warning_amber_rounded, color: Color(0xFF8A5A00), background: Color(0xFFFFF3DC)),
      ]),
      bottomNavigationBar: Footer(children: [
        PrimaryButton(busy ? 'Перевіряємо…' : 'Перевірити оплату', onPressed: busy ? null : check),
        SecondaryButton(failed ? 'Повторити оплату' : 'Відкрити LiqPay ще раз',
            onPressed: () => launchUrl(Uri.parse(widget.checkoutUrl), webOnlyWindowName: '_blank')),
      ]),
    );
  }
}

/// Оплата успішна + оцінка майстра (зірки обов’язкові, коментар — за бажанням).
class PaymentSuccessScreen extends StatefulWidget {
  final Map<String, dynamic> payment;
  final Map<String, dynamic> request;
  const PaymentSuccessScreen({super.key, required this.payment, required this.request});

  @override
  State<PaymentSuccessScreen> createState() => _PaymentSuccessScreenState();
}

class _PaymentSuccessScreenState extends State<PaymentSuccessScreen> {
  int score = 0;
  bool sent = false;
  final comment = TextEditingController();

  Future<void> send() async {
    await runAction(context, () async {
      await Api.post('/api/reviews/requests/${widget.request['id']}', {'score': score, 'text': comment.text});
      if (mounted) setState(() => sent = true);
    }, done: 'Дякуємо! Рейтинг майстра оновлено.');
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.payment;
    return Scaffold(
      appBar: AppBar(title: const Text('Результат оплати'), automaticallyImplyLeading: false),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(children: [
            const ResultMark(size: 64),
            const SizedBox(height: 12),
            const Text('Оплата успішна!', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text('Отримано підтвердження успішного платежу.', textAlign: TextAlign.center, style: mutedText),
            const SizedBox(height: 12),
            Text(money(p['amount']), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
            const Divider(height: 28),
            KeyValue('Замовлення', '№${widget.request['id']}'),
            const KeyValue('Статус замовлення', 'Оплачено'),
            const KeyValue('Статус оплати', 'Оплачено', valueColor: ok),
          ]),
        ),
        AppCard(
          borderColor: sent ? line : const Color(0xFFF0C9A8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Оцініть роботу майстра', style: h3),
            const SizedBox(height: 4),
            const Text('Поставте від 1 до 5 зірок. Коментар — за бажанням.', style: mutedText),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  iconSize: 38,
                  onPressed: sent ? null : () => setState(() => score = i),
                  icon: Icon(i <= score ? Icons.star_rounded : Icons.star_outline_rounded, color: i <= score ? choc : ls),
                ),
            ]),
            if (!sent) ...[
              LabeledField('Коментар (необов’язково)',
                  TextField(controller: comment, maxLines: 3, decoration: const InputDecoration(hintText: 'Що вам сподобалося в роботі майстра?'))),
              PrimaryButton(score == 0 ? 'Оберіть оцінку' : 'Надіслати оцінку', small: true, onPressed: score == 0 ? null : send),
            ] else
              const Text('Оцінку збережено. Дякуємо!', textAlign: TextAlign.center, style: TextStyle(color: ok, fontWeight: FontWeight.w700)),
          ]),
        ),
      ]),
      bottomNavigationBar: Footer(children: [
        PrimaryButton('Отримати квитанцію',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReceiptScreen(paymentId: p['id'] as int)))),
        SecondaryButton('До моїх заявок', onPressed: () => Navigator.of(context).pop()),
      ]),
    );
  }
}

class ReceiptScreen extends StatelessWidget {
  final int paymentId;
  const ReceiptScreen({super.key, required this.paymentId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Квитанція')),
      body: FutureBuilder<dynamic>(
        future: Api.get('/api/payments/$paymentId/receipt'),
        builder: (context, snap) {
          if (snap.hasError) return EmptyState(icon: Icons.receipt_long_outlined, title: 'Квитанцію не знайдено', text: '${snap.error}');
          if (!snap.hasData) return const Loading();
          final q = Map<String, dynamic>.from(snap.data as Map);
          final discount = (q['discount'] as num?) ?? 0;
          return ListView(padding: const EdgeInsets.all(16), children: [
            AppCard(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
              child: Column(children: [
                const ResultMark(size: 56),
                const SizedBox(height: 12),
                const Text('ТЕСТОВИЙ РЕЖИМ LIQPAY', style: TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w700, color: choc)),
                const SizedBox(height: 4),
                const Text('Оплату підтверджено', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const Text('Сервіс виклику побутових майстрів', style: smallMuted),
                const SizedBox(height: 12),
                Text(money(q['amount']), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                const Divider(height: 28),
                KeyValue('Номер замовлення', '${q['order_id']}'),
                KeyValue('Заявка', '№${q['request_id']}'),
                KeyValue('Послуга', '${q['category']}'),
                KeyValue('Майстер', '${q['master']}'),
                KeyValue('Дата і час', fmtDate(q['paid_at'])),
                KeyValue('Вартість послуги', money(q['base_price'])),
                if (discount > 0) KeyValue('Знижка ${q['promo_code'] ?? ''}', '−${money(discount)}'),
                const KeyValue('Спосіб оплати', 'Картка (LiqPay)'),
                KeyValue('Статус', '${q['status']}', valueColor: q['status'] == 'Оплачено' ? ok : null),
                const SizedBox(height: 12),
                const InfoNote('Це квитанція тестового платежу: реальні кошти не списувалися.',
                    icon: Icons.info_outline, color: Color(0xFF8A5A00), background: Color(0xFFFFF3DC)),
              ]),
            ),
          ]);
        },
      ),
      bottomNavigationBar: Footer(children: [SecondaryButton('Готово', onPressed: () => Navigator.of(context).pop())]),
    );
  }
}

Future<void> reviewSheet(BuildContext context, int requestId) async {
  int score = 0;
  final text = TextEditingController();
  final ok = await showSheet<bool>(
      context,
      (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Оцініть роботу майстра', style: h2),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  iconSize: 40,
                  onPressed: () => set(() => score = i),
                  icon: Icon(i <= score ? Icons.star_rounded : Icons.star_outline_rounded, color: i <= score ? choc : ls),
                ),
            ]),
            LabeledField('Коментар (необов’язково)', TextField(controller: text, maxLines: 3)),
            PrimaryButton(score == 0 ? 'Оберіть оцінку' : 'Надіслати', onPressed: score == 0 ? null : () => Navigator.pop(c, true)),
          ]));
  if (ok != true || !context.mounted) return;
  await runAction(context, () => Api.post('/api/reviews/requests/$requestId', {'score': score, 'text': text.text}),
      done: 'Дякуємо! Рейтинг майстра оновлено.');
}

class MasterReviewsScreen extends StatelessWidget {
  final int masterId;
  const MasterReviewsScreen({super.key, required this.masterId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Профіль майстра')),
      body: FutureBuilder<dynamic>(
        future: Api.get('/api/reviews/masters/$masterId'),
        builder: (context, snap) {
          if (snap.hasError) return EmptyState(title: 'Не вдалося завантажити', text: '${snap.error}');
          if (!snap.hasData) return const Loading();
          final d = snap.data as Map;
          final m = d['master'] as Map;
          final reviews = d['reviews'] as List;
          return ListView(padding: const EdgeInsets.all(20), children: [
            Row(children: [
              Avatar(m['name'] as String, size: 64),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m['name'] as String, style: h2),
                  if (m['verified'] == true)
                    const Row(children: [
                      Icon(Icons.verified, color: ok, size: 18),
                      SizedBox(width: 4),
                      Text('Верифікований майстер', style: TextStyle(color: ok, fontWeight: FontWeight.w700, fontSize: 13)),
                    ]),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _stat('★ ${(m['rating'] as num).toStringAsFixed(1)}', 'рейтинг')),
              const SizedBox(width: 10),
              Expanded(child: _stat('${m['rating_count']}', plural((m['rating_count'] as num).toInt(), 'відгук', 'відгуки', 'відгуків'))),
            ]),
            const SectionHead('Відгуки клієнтів'),
            if (reviews.isEmpty) const Text('Відгуків ще немає.', style: mutedText),
            for (final rv in reviews)
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    for (var i = 1; i <= 5; i++)
                      Icon(i <= (rv['score'] as num) ? Icons.star_rounded : Icons.star_outline_rounded, size: 18, color: choc),
                    const Spacer(),
                    Text(fmtDate(rv['at']), style: smallMuted),
                  ]),
                  const SizedBox(height: 6),
                  Text((rv['text'] as String).isEmpty ? 'Без коментаря' : rv['text'] as String,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('${rv['client']}', style: smallMuted),
                ]),
              ),
          ]);
        },
      ),
    );
  }

  Widget _stat(String v, String label) => AppCard(
        margin: EdgeInsets.zero,
        child: Column(children: [
          Text(v, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          Text(label, style: smallMuted),
        ]),
      );
}

class ChatScreen extends StatefulWidget {
  final int requestId;
  final String? title;
  const ChatScreen({super.key, required this.requestId, this.title});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  List<Map<String, dynamic>> messages = [];
  final input = TextEditingController();
  Timer? timer;

  static const quick = ['Добрий день!', 'Коли вам зручно?', 'Буду вчасно', 'Дякую!'];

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

  Future<void> send(String text) async {
    if (text.trim().isEmpty) return;
    await runAction(context, () async {
      await Api.post('/api/requests/${widget.requestId}/messages', {'text': text.trim()});
      input.clear();
      await load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final me = Api.me?['id'];
    final title = widget.title ?? 'Чат';
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          Avatar(title, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              Text('Заявка №${widget.requestId} · узгодження часу', style: const TextStyle(fontSize: 12, color: ls, fontWeight: FontWeight.w500)),
            ]),
          ),
        ]),
      ),
      body: Column(children: [
        Expanded(
          child: messages.isEmpty
              ? const EmptyState(icon: Icons.chat_bubble_outline, title: 'Повідомлень ще немає', text: 'Узгодьте зручний час візиту майстра.')
              : ListView(padding: const EdgeInsets.all(14), children: [
                  for (final m in messages)
                    Align(
                      alignment: m['sender_id'] == me ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        constraints: const BoxConstraints(maxWidth: 290),
                        decoration: BoxDecoration(
                          color: m['sender_id'] == me ? choc : Colors.white,
                          border: m['sender_id'] == me ? null : Border.all(color: line, width: 2),
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(18),
                            topRight: const Radius.circular(18),
                            bottomLeft: Radius.circular(m['sender_id'] == me ? 18 : 4),
                            bottomRight: Radius.circular(m['sender_id'] == me ? 4 : 18),
                          ),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(m['text'] as String,
                              style: TextStyle(color: m['sender_id'] == me ? Colors.white : ink, fontWeight: FontWeight.w500)),
                          const SizedBox(height: 2),
                          Text(fmtDate(m['at']).split(' ').last,
                              style: TextStyle(fontSize: 11, color: m['sender_id'] == me ? const Color(0xFFFBE3D2) : muted)),
                        ]),
                      ),
                    ),
                ]),
        ),
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final q in quick)
              Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 6),
                child: ActionChip(
                  label: Text(q, style: const TextStyle(fontWeight: FontWeight.w600, color: ink)),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: line, width: 2),
                  shape: const StadiumBorder(),
                  onPressed: () => send(q),
                ),
              ),
          ]),
        ),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: SafeArea(
            top: false,
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: input,
                  onSubmitted: send,
                  decoration: InputDecoration(
                    hintText: 'Повідомлення…',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: ls, width: 2)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: ls, width: 2)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: ink, width: 2)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: choc,
                shape: const CircleBorder(),
                child: IconButton(onPressed: () => send(input.text), icon: const Icon(Icons.send_rounded, color: Colors.white)),
              ),
            ]),
          ),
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
      emptyText: 'Тут з’являться нові заявки, відгуки майстрів і статуси оплат.',
      emptyIcon: Icons.notifications_none,
      itemBuilder: (c, n, _) {
        final m = RegExp(r'№(\d+)').firstMatch('${n['title']} ${n['body']}');
        final id = m == null ? null : int.parse(m.group(1)!);
        return GestureDetector(
          onTap: id == null
              ? null
              : () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => RequestDetailScreen(requestId: id))),
          child: _notificationCard(n, id != null),
        );
      },
    );
  }

  Widget _notificationCard(Map<String, dynamic> n, bool tappable) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: ls, width: 2),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.notifications_active_outlined, color: choc, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(n['title'] as String, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(n['body'] as String, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(fmtDate(n['at']), style: smallMuted),
            ]),
          ),
          if (tappable) const Icon(Icons.chevron_right, color: muted),
        ]),
      );
}

Future<void> openTicketDialog(BuildContext context, {int? requestId, String kind = 'Питання'}) async {
  final text = TextEditingController();
  final reqId = TextEditingController(text: requestId?.toString() ?? '');
  String k = kind;
  final ok = await showSheet<bool>(
      context,
      (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Звернення в підтримку', style: h2),
            const SizedBox(height: 14),
            Wrap(spacing: 8, children: [
              for (final t in const ['Питання', 'Скарга', 'Гарантія'])
                ChoiceChip(
                  label: Text(t),
                  selected: k == t,
                  onSelected: (_) => set(() => k = t),
                  selectedColor: ink,
                  backgroundColor: Colors.white,
                  showCheckmark: false,
                  labelStyle: TextStyle(fontWeight: FontWeight.w700, color: k == t ? Colors.white : ink),
                  side: BorderSide(color: k == t ? ink : line, width: 2),
                  shape: const StadiumBorder(),
                ),
            ]),
            const SizedBox(height: 14),
            LabeledField('Номер заявки (необов’язково)', TextField(controller: reqId, keyboardType: TextInputType.number)),
            LabeledField('Опис', TextField(controller: text, maxLines: 4, decoration: const InputDecoration(hintText: 'Опишіть, що сталося'))),
            PrimaryButton('Надіслати', onPressed: () => Navigator.pop(c, true)),
          ]));
  if (ok != true || !context.mounted) return;
  await runAction(context, () async {
    final t = await Api.post('/api/support/tickets', {'kind': k, 'text': text.text, 'request_id': int.tryParse(reqId.text)});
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
      emptyText: 'Поставте питання, залиште скаргу або гарантійне звернення.',
      emptyIcon: Icons.support_agent,
      floating: FloatingActionButton.extended(
        onPressed: () async {
          await openTicketDialog(context);
          key.currentState?.reload();
        },
        icon: const Icon(Icons.add),
        label: const Text('Звернення', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      itemBuilder: (c, t, _) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Pill(t['kind'] as String, color: infoBg),
            const Spacer(),
            StatusBadge(t['status'] as String),
          ]),
          const SizedBox(height: 10),
          Text('${t['text']}', style: const TextStyle(fontWeight: FontWeight.w600)),
          if ((t['warranty_decision'] as String).isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Гарантія: ${t['warranty_decision']}', style: mutedText),
          ],
          if ((t['reply'] as String).isNotEmpty) ...[
            const SizedBox(height: 8),
            InfoNote('Відповідь: ${t['reply']}', icon: Icons.support_agent),
          ],
        ]),
      ),
    );
  }
}

// ---------------- Профіль ----------------

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool get isMaster => Api.me?['role'] == 'master';

  @override
  void initState() {
    super.initState();
    Api.refreshMe().then((_) {
      if (mounted) setState(() {});
    }).catchError((_) {});
  }

  Future<void> open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    await Api.refreshMe();
    if (mounted) setState(() {});
  }

  Widget item(IconData icon, String text, VoidCallback onTap, {Color color = ink, Widget? trailing}) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 4),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: line))),
          child: Row(children: [
            Icon(icon, color: color),
            const SizedBox(width: 14),
            Expanded(child: Text(text, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: color))),
            trailing ?? const Icon(Icons.chevron_right, color: muted),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final me = Api.me;
    if (me == null) return const Scaffold(body: Loading());
    final verified = me['verified'] == true;
    return Scaffold(
      appBar: AppBar(title: const Padding(padding: EdgeInsets.only(left: 16), child: Text('Профіль'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), children: [
        Row(children: [
          Avatar(me['name'] as String, size: 64),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(me['name'] as String, style: h2),
              Text('${me['phone'] ?? me['email']}', style: mutedText),
              if (isMaster) ...[
                const SizedBox(height: 4),
                Row(children: [
                  Icon(verified ? Icons.verified : Icons.hourglass_top_rounded, size: 16, color: verified ? ok : choc),
                  const SizedBox(width: 4),
                  Text(verified ? 'Верифікований · ★ ${(me['rating'] as num).toStringAsFixed(1)}' : 'Ще не верифікований',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: verified ? ok : choc)),
                ]),
              ],
            ]),
          ),
        ]),
        const SizedBox(height: 20),
        item(Icons.person_outline, 'Особисті дані', () => open(const PersonalDataScreen())),
        if (isMaster) ...[
          item(Icons.handyman_outlined, 'Навички й райони', () => open(const SkillsScreen())),
          item(Icons.verified_user_outlined, 'Верифікація', () => open(const VerificationScreen()),
              trailing: verified ? const StatusBadge('Оплачено', label: 'Пройдено') : null),
        ],
        item(Icons.notifications_none, 'Сповіщення', () => open(const NotificationsScreen())),
        item(Icons.support_agent, 'Підтримка', () => open(const SupportScreen())),
        item(Icons.logout, 'Вийти', () {
          Api.logout();
          Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
        }, color: err, trailing: const SizedBox()),
      ]),
    );
  }
}

class PersonalDataScreen extends StatefulWidget {
  const PersonalDataScreen({super.key});

  @override
  State<PersonalDataScreen> createState() => _PersonalDataScreenState();
}

class _PersonalDataScreenState extends State<PersonalDataScreen> {
  final name = TextEditingController(text: Api.me?['name'] as String? ?? '');
  final phone = TextEditingController(text: Api.me?['phone'] as String? ?? '');
  final password = TextEditingController();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Особисті дані')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          LabeledField('Email', TextField(controller: TextEditingController(text: '${Api.me?['email']}'), enabled: false)),
          LabeledField("Ім'я та прізвище", TextField(controller: name)),
          LabeledField('Телефон', TextField(controller: phone, keyboardType: TextInputType.phone)),
          LabeledField('Новий пароль (необов’язково)', TextField(controller: password, obscureText: true)),
        ]),
        bottomNavigationBar: Footer(children: [
          PrimaryButton('Зберегти', onPressed: () => runAction(context, () async {
                await Api.put('/api/auth/me', {
                  'name': name.text,
                  'phone': phone.text,
                  if (password.text.isNotEmpty) 'password': password.text,
                });
                password.clear();
                await Api.refreshMe();
              }, done: 'Профіль збережено')),
        ]),
      );
}

/// Навички й райони майстра (1.4): від них залежить, які нові заявки він бачить.
class SkillsScreen extends StatefulWidget {
  const SkillsScreen({super.key});

  @override
  State<SkillsScreen> createState() => _SkillsScreenState();
}

class _SkillsScreenState extends State<SkillsScreen> {
  Map<String, dynamic>? catalog;
  Set<int> skills = {for (final s in (Api.me?['skills'] as List? ?? [])) s['id'] as int};
  Set<int> districts = {for (final d in (Api.me?['districts'] as List? ?? [])) d['id'] as int};

  @override
  void initState() {
    super.initState();
    Api.get('/api/requests/catalog').then((c) {
      if (mounted) setState(() => catalog = Map<String, dynamic>.from(c as Map));
    });
  }

  Widget chip(String text, bool selected, VoidCallback onTap, {IconData? icon}) => Padding(
        padding: const EdgeInsets.only(right: 8, bottom: 8),
        child: FilterChip(
          avatar: icon == null ? null : Icon(icon, size: 18, color: selected ? Colors.white : ink),
          label: Text(text),
          selected: selected,
          onSelected: (_) => setState(onTap),
          selectedColor: ink,
          backgroundColor: Colors.white,
          showCheckmark: false,
          labelStyle: TextStyle(fontWeight: FontWeight.w700, color: selected ? Colors.white : ink),
          side: BorderSide(color: selected ? ink : line, width: 2),
          shape: const StadiumBorder(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = catalog;
    return Scaffold(
      appBar: AppBar(title: const Text('Навички й райони')),
      body: c == null
          ? const Loading()
          : ListView(padding: const EdgeInsets.all(20), children: [
              const InfoNote('Нові заявки приходять лише за вашими навичками й районами.'),
              const SectionHead('Навички'),
              Wrap(children: [
                for (final cat in c['categories'] as List)
                  chip(cat['name'] as String, skills.contains(cat['id']), () {
                    final id = cat['id'] as int;
                    skills.contains(id) ? skills.remove(id) : skills.add(id);
                  }, icon: categoryIcon(cat['name'] as String)),
              ]),
              for (final city in c['cities'] as List) ...[
                SectionHead('Райони · ${city['name']}'),
                Wrap(children: [
                  for (final d in city['districts'] as List)
                    chip(d['name'] as String, districts.contains(d['id']), () {
                      final id = d['id'] as int;
                      districts.contains(id) ? districts.remove(id) : districts.add(id);
                    }),
                ]),
              ],
            ]),
      bottomNavigationBar: Footer(children: [
        PrimaryButton('Зберегти', onPressed: () => runAction(context, () async {
              await Api.put('/api/auth/me/master-profile', {'category_ids': skills.toList(), 'district_ids': districts.toList()});
              await Api.refreshMe();
            }, done: 'Навички й райони збережено')),
      ]),
    );
  }
}

/// Анкета для верифікації майстра (4.1) з документами у файловому сховищі.
class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  Map<String, dynamic>? application;
  bool loaded = false;
  final about = TextEditingController();
  final List<String> docKeys = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final a = await Api.get('/api/masters/application');
      application = a == null ? null : Map<String, dynamic>.from(a as Map);
    } catch (_) {}
    if (mounted) setState(() => loaded = true);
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
    final verified = Api.me?['verified'] == true;
    final a = application;
    final canSubmit = !verified && a?['status'] != 'На розгляді';
    return Scaffold(
      appBar: AppBar(title: const Text('Верифікація')),
      body: !loaded
          ? const Loading()
          : ListView(padding: const EdgeInsets.all(20), children: [
              if (verified)
                const InfoNote('Ваш профіль верифіковано. Клієнти бачать позначку біля вашого імені.',
                    icon: Icons.verified, color: ok, background: okBg),
              if (a != null)
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Expanded(child: Text('Остання анкета', style: h3)),
                      StatusBadge(a['status'] as String),
                    ]),
                    if ((a['admin_comment'] as String? ?? '').isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('Коментар адміністратора: ${a['admin_comment']}', style: mutedText),
                    ],
                  ]),
                ),
              if (canSubmit) ...[
                const Text('Анкета майстра', style: h2),
                const SizedBox(height: 4),
                const Text('Адміністратор перевірить документи й підтвердить ваш профіль.', style: mutedText),
                const SizedBox(height: 16),
                LabeledField('Про себе, досвід',
                    TextField(controller: about, maxLines: 4, decoration: const InputDecoration(hintText: 'Наприклад: 8 років досвіду, сантехніка й опалення'))),
                SecondaryButton('Додати документ', icon: Icons.upload_file, onPressed: pickDocument),
                const SizedBox(height: 8),
                Text('Документів додано: ${docKeys.length}', style: smallMuted, textAlign: TextAlign.center),
              ],
            ]),
      bottomNavigationBar: canSubmit && loaded
          ? Footer(children: [
              PrimaryButton('Подати анкету', onPressed: () => runAction(context, () async {
                    await Api.post('/api/masters/application', {'about': about.text, 'document_keys': docKeys});
                    docKeys.clear();
                    await load();
                  }, done: 'Анкету надіслано адміністратору')),
            ])
          : null,
    );
  }
}
