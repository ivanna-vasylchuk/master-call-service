// Екрани клієнта: головна, створення заявки за 4 кроки (use-case 1), мої заявки.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../main.dart';
import '../widgets_map.dart';
import 'common_screens.dart';

/// Головна клієнта: привітання, банер «Майстер до вас — сьогодні», переваги, категорії, промокод.
class ClientHomeScreen extends StatefulWidget {
  final VoidCallback onOpenRequests;
  const ClientHomeScreen({super.key, required this.onOpenRequests});

  @override
  State<ClientHomeScreen> createState() => _ClientHomeScreenState();
}

class _ClientHomeScreenState extends State<ClientHomeScreen> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? catalog;
  late final AnimationController spin = AnimationController(vsync: this, duration: const Duration(seconds: 40))..repeat();

  @override
  void initState() {
    super.initState();
    Api.get('/api/requests/catalog').then((c) {
      if (mounted) setState(() => catalog = Map<String, dynamic>.from(c as Map));
    }).catchError((_) {});
  }

  @override
  void dispose() {
    spin.dispose();
    super.dispose();
  }

  Future<void> create([Map<String, dynamic>? category]) async {
    final r = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => CreateRequestScreen(initialCategory: category)));
    if (r == true) widget.onOpenRequests();
  }

  @override
  Widget build(BuildContext context) {
    final cats = (catalog?['categories'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final city = (catalog?['cities'] as List? ?? []).isEmpty ? 'Київ' : catalog!['cities'][0]['name'] as String;
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        Container(
          color: ink,
          padding: const EdgeInsets.fromLTRB(20, 40, 12, 18),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Доброго дня,', style: TextStyle(color: ls, fontSize: 14, fontWeight: FontWeight.w600)),
                Text('${firstName(Api.me?['name'] as String?)}!',
                    style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700, height: 1.15)),
              ]),
            ),
            Pill(city, icon: Icons.place_outlined, color: const Color(0xFF41596A), textColor: ls),
            IconButton(
              tooltip: 'Сповіщення',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
              icon: const Icon(Icons.notifications_none, color: Colors.white),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: Container(
                color: ink,
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned(
                    right: -110,
                    top: -96,
                    child: RotationTransition(turns: spin, child: const Icon(Icons.settings, size: 200, color: choc)),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Майстер до вас —\nсьогодні',
                        style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700, height: 1.15)),
                    const SizedBox(height: 10),
                    const SizedBox(
                      width: 250,
                      child: Text('Опишіть проблему, побачте ціну наперед і самі оберіть перевіреного майстра.',
                          style: TextStyle(color: ls, fontSize: 14, fontWeight: FontWeight.w500)),
                    ),
                    const SizedBox(height: 18),
                    FilledButton(onPressed: () => create(), child: const Text('Створити заявку')),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              for (final t in const [
                (Icons.verified_user_outlined, 'Верифіковані майстри'),
                (Icons.sell_outlined, 'Ціна наперед'),
                (Icons.star_outline_rounded, 'Гарантія на роботи'),
              ]) ...[
                Expanded(
                  child: AppCard(
                    margin: EdgeInsets.zero,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                    radius: 16,
                    child: Column(children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(color: ls, shape: BoxShape.circle),
                        child: Icon(t.$1, size: 20, color: ink),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 32,
                        child: Text(t.$2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, height: 1.25)),
                      ),
                    ]),
                  ),
                ),
                if (t.$2 != 'Гарантія на роботи') const SizedBox(width: 8),
              ],
            ]),
            SectionHead('Категорії', action: 'Усі ${cats.length}', onAction: () => create()),
            SizedBox(
              height: 140,
              child: cats.isEmpty
                  ? const Loading()
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: cats.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, i) => SizedBox(
                        width: 116,
                        child: AppCard(
                          margin: EdgeInsets.zero,
                          padding: const EdgeInsets.all(12),
                          onTap: () => create(cats[i]),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Icon(categoryIcon(cats[i]['name'] as String), size: 36, color: ink),
                            const SizedBox(height: 8),
                            Expanded(
                              child: Text(cats[i]['name'] as String,
                                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.2)),
                            ),
                            Text('від ${money(cats[i]['min_price'])}', style: smallMuted),
                          ]),
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: ls, borderRadius: BorderRadius.circular(20), border: Border.all(color: ink, width: 2)),
              child: Row(children: [
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: choc, shape: BoxShape.circle),
                  child: const Text('−10%', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Знижка 10% на замовлення', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    SizedBox(height: 3),
                    Text('Введіть промокод під час оплати', style: TextStyle(fontSize: 12, color: Color(0xFF3B5568), fontWeight: FontWeight.w500)),
                  ]),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                  child: const Text('MASTER10', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: .5, fontSize: 13)),
                ),
              ]),
            ),
            const SectionHead('Як це працює'),
            for (final s in const [
              ('Опишіть проблему', 'Категорія, фото й адреса — до 5 кроків'),
              ('Отримайте відгуки майстрів', 'Майстри району бачать заявку одразу'),
              ('Оберіть виконавця', 'За рейтингом, відгуками й часом робіт'),
              ('Оплатіть онлайн', 'Через LiqPay після виконання робіт'),
            ].indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ink, width: 2)),
                    child: Text('${s.$1 + 1}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.$2.$1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      Text(s.$2.$2, style: const TextStyle(fontSize: 13, color: muted, fontWeight: FontWeight.w500)),
                    ]),
                  ),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _Photo {
  final XFile file;
  final Uint8List bytes;
  _Photo(this.file, this.bytes);
}

/// Створення заявки: Категорія → Ціни → Опис і фото → Адреса → Відправлення → Заявку створено.
class CreateRequestScreen extends StatefulWidget {
  final Map<String, dynamic>? initialCategory;
  const CreateRequestScreen({super.key, this.initialCategory});

  @override
  State<CreateRequestScreen> createState() => _CreateRequestScreenState();
}

class _CreateRequestScreenState extends State<CreateRequestScreen> {
  static const stepNames = ['Категорія', 'Ціни', 'Опис і фото', 'Адреса'];
  static const maxDesc = 300;

  Map<String, dynamic>? catalog;
  Map<String, dynamic>? category;
  int step = 0; // 0..3 — кроки форми, 4 — відправлення, 5 — заявку створено
  int? districtId;
  final street = TextEditingController();
  final flat = TextEditingController();
  final description = TextEditingController();
  final List<_Photo> photos = [];
  String? descError;
  String? addressError;
  String? districtError;
  Map<String, dynamic>? created;

  @override
  void initState() {
    super.initState();
    if (widget.initialCategory != null) {
      category = widget.initialCategory;
      step = 1;
    }
    Api.get('/api/requests/catalog').then((c) {
      if (mounted) setState(() => catalog = Map<String, dynamic>.from(c as Map));
    }).catchError((e) {
      if (mounted) showError(context, e.toString());
    });
  }

  List get districts {
    final cities = (catalog?['cities'] as List?) ?? [];
    return cities.isEmpty ? [] : cities[0]['districts'] as List;
  }

  Future<void> addPhoto() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 75, maxWidth: 1600);
    if (f == null) return;
    final bytes = await f.readAsBytes();
    // розширення 4б: непідтримуваний формат або завеликий розмір — можна обрати інше фото або продовжити без фото
    final name = f.name.toLowerCase();
    final okType = ['.jpg', '.jpeg', '.png', '.webp', '.heic'].any(name.endsWith) || (f.mimeType ?? '').startsWith('image/');
    if (!okType || bytes.length > 10 * 1024 * 1024) {
      if (mounted) showError(context, 'Фото має бути JPG, PNG, WEBP або HEIC до 10 МБ. Оберіть інше або продовжте без фото.');
      return;
    }
    if (mounted) setState(() => photos.add(_Photo(f, bytes)));
  }

  void back() {
    if (step > 0 && step < 4) {
      setState(() => step -= 1);
    } else {
      Navigator.of(context).pop();
    }
  }

  void next() {
    if (step == 2 && description.text.trim().isEmpty) {
      setState(() => descError = 'Опишіть проблему, щоб майстер зрозумів задачу');
      return;
    }
    setState(() => step += 1);
  }

  Future<void> submit() async {
    setState(() {
      addressError = street.text.trim().isEmpty ? 'Вкажіть адресу' : null;
      districtError = districtId == null ? 'Оберіть район' : null;
    });
    if (addressError != null || districtError != null) return;
    final address = street.text.trim() + (flat.text.trim().isEmpty ? '' : ', кв. ${flat.text.trim()}');
    setState(() => step = 4);
    try {
      final results = await Future.wait([
        Api.post('/api/requests', {
          'category_id': category!['id'],
          'address': address,
          'description': description.text.trim(),
          'district_id': districtId,
        }),
        Future<void>.delayed(const Duration(milliseconds: 1500)),
      ]);
      final r = Map<String, dynamic>.from(results[0] as Map);
      final id = r['id'];
      var failed = 0;
      for (final p in photos) {
        try {
          final ct = contentTypeFor(p.file.name);
          final up = await Api.post('/api/requests/$id/photos/upload-url', {'filename': p.file.name, 'content_type': ct});
          await Api.uploadToStorage(up['upload_url'] as String, p.bytes, ct);
          await Api.post('/api/requests/$id/photos', {'file_key': up['file_key']});
        } catch (_) {
          failed++; // заявка вже створена: фото не блокує її (4б)
        }
      }
      if (failed > 0 && mounted) showInfo(context, 'Заявку створено, але $failed фото не завантажилось');
      if (mounted) {
        setState(() {
          created = r;
          step = 5;
        });
      }
    } catch (e) {
      if (!mounted) return;
      // 4в — адреса поза зоною обслуговування або інша помилка перевірки
      setState(() {
        step = 3;
        addressError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (step == 4) return const Scaffold(backgroundColor: Colors.white, body: Center(child: GearLoader(text: 'Відправляємо заявку…')));
    if (step == 5) return _created();
    final c = catalog;
    return PopScope(
      canPop: step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, size: 20), onPressed: back),
          title: const Text('Нова заявка'),
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Крок ${step + 1} з 4 · ${stepNames[step]}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: muted)),
              const SizedBox(height: 8),
              Row(children: [
                for (var i = 0; i < 4; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      height: 5,
                      decoration: BoxDecoration(color: i <= step ? choc : line, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                ],
              ]),
            ]),
          ),
          Expanded(
            child: c == null
                ? const Loading()
                : AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: KeyedSubtree(key: ValueKey(step), child: _step(c)),
                  ),
          ),
        ]),
        bottomNavigationBar: c == null || step == 0 ? null : _footer(),
      ),
    );
  }

  Widget _step(Map<String, dynamic> c) {
    switch (step) {
      case 0:
        final cats = (c['categories'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        return ListView(padding: const EdgeInsets.fromLTRB(20, 18, 20, 24), children: [
          const Text('Оберіть потрібну категорію', style: h2),
          const SizedBox(height: 14),
          for (final cat in cats)
            AppCard(
              radius: 18,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: () => setState(() {
                category = cat;
                step = 1;
              }),
              child: Row(children: [
                CategoryIcon(cat['name'] as String),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(cat['name'] as String, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text('від ${money(cat['min_price'])}', style: const TextStyle(fontSize: 13, color: muted, fontWeight: FontWeight.w500)),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: muted),
              ]),
            ),
        ]);
      case 1:
        final cat = category!;
        return ListView(padding: const EdgeInsets.fromLTRB(20, 18, 20, 24), children: [
          Row(children: [
            CategoryIcon(cat['name'] as String),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(cat['name'] as String, style: h2),
                const Text('Діапазон цін на роботи', style: mutedText),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          AppCard(
            radius: 18,
            borderColor: ink,
            color: pressed,
            child: Row(children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: choc, width: 2)),
                child: Container(width: 12, height: 12, decoration: const BoxDecoration(color: choc, shape: BoxShape.circle)),
              ),
              const SizedBox(width: 14),
              const Expanded(child: Text('Роботи цієї категорії', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
              Text(priceRange(cat), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ]),
          ),
          const InfoNote('Остаточна ціна не вийде за межі діапазону, який ви бачите тут.'),
        ]);
      case 2:
        return ListView(padding: const EdgeInsets.fromLTRB(20, 18, 20, 24), children: [
          const Text('Опишіть проблему', style: h2),
          const SizedBox(height: 10),
          const Text('Що сталося?', style: labelText),
          const SizedBox(height: 7),
          TextField(
            controller: description,
            maxLines: 5,
            minLines: 4,
            maxLength: maxDesc,
            onChanged: (_) => setState(() => descError = null),
            decoration: InputDecoration(
              hintText: 'Наприклад: тече змішувач на кухні, вода капає постійно',
              errorText: descError,
              fillColor: descError != null ? errBg : Colors.white,
            ),
          ),
          const SizedBox(height: 14),
          const Text('Фото несправності', style: h3),
          const SizedBox(height: 4),
          const Text('Фото необов’язкові — можна продовжити без них.', style: mutedText),
          const SizedBox(height: 12),
          SecondaryButton('Додати фото', icon: Icons.photo_camera_outlined, onPressed: addPhoto),
          if (photos.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final p in photos)
                Stack(children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: ls, width: 2),
                      image: DecorationImage(image: MemoryImage(p.bytes), fit: BoxFit.cover),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: InkWell(
                      onTap: () => setState(() => photos.remove(p)),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: const BoxDecoration(color: ink, shape: BoxShape.circle),
                        child: const Icon(Icons.close, size: 15, color: Colors.white),
                      ),
                    ),
                  ),
                ]),
            ]),
          ],
        ]);
      default:
        return ListView(padding: const EdgeInsets.fromLTRB(20, 18, 20, 24), children: [
          const Text('Куди приїхати?', style: h2),
          const SizedBox(height: 14),
          LabeledField(
            'Вулиця і будинок',
            TextField(
              controller: street,
              onChanged: (_) => setState(() => addressError = null),
              decoration: InputDecoration(
                hintText: 'вул. Богатирська, 12',
                errorText: addressError,
                errorMaxLines: 3,
                fillColor: addressError != null ? errBg : Colors.white,
              ),
            ),
          ),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 112, child: LabeledField('Квартира', TextField(controller: flat, decoration: const InputDecoration(hintText: '34')))),
            const SizedBox(width: 12),
            Expanded(
              child: LabeledField(
                'Район',
                DropdownButtonFormField<int>(
                  key: ValueKey(districtId),
                  initialValue: districtId,
                  isExpanded: true,
                  borderRadius: BorderRadius.circular(14),
                  icon: const Icon(Icons.keyboard_arrow_down, color: ink),
                  decoration: InputDecoration(errorText: districtError, hintText: 'Оберіть'),
                  items: [
                    for (final d in districts)
                      DropdownMenuItem(value: d['id'] as int, child: Text(d['name'] as String, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setState(() {
                    districtId = v;
                    districtError = null;
                  }),
                ),
              ),
            ),
          ]),
          KyivMap(
            selected: districts.where((d) => d['id'] == districtId).map((d) => d['name'] as String).firstOrNull,
            error: districtError != null,
            onSelect: (name) {
              String n(String s) => s.replaceAll('’', "'").toLowerCase();
              final match = districts.where((d) => n(d['name'] as String) == n(name));
              if (match.isEmpty) return;
              setState(() {
                districtId = match.first['id'] as int;
                districtError = null;
              });
            },
          ),
          const SizedBox(height: 10),
          const Text('Торкніться району на карті або оберіть його зі списку. Обслуговуємо всі 10 районів Києва.', style: smallMuted),
        ]);
    }
  }

  Widget _footer() {
    final cat = category;
    if (step == 1) {
      return Footer(
        summary: Text.rich(
          TextSpan(text: 'Орієнтовно: ', children: [
            TextSpan(text: cat == null ? '' : priceRange(cat), style: const TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w700)),
          ]),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: muted),
        ),
        children: [PrimaryButton('Далі', onPressed: next)],
      );
    }
    if (step == 2) return Footer(children: [PrimaryButton('Далі', onPressed: next)]);
    return Footer(children: [PrimaryButton('Створити заявку', onPressed: submit)]);
  }

  Widget _created() {
    final r = created!;
    return SuccessScreen(
      title: 'Заявка №${r['id']} створена',
      badge: StatusBadge(r['status'] as String),
      text: 'Майстри у вашому районі отримали сповіщення.',
      button: 'До моїх заявок',
      card: AppCard(
        radius: 18,
        child: Row(children: [
          CategoryIcon(r['category']['name'] as String),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r['category']['name'] as String, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text('${r['district']['name']} · ${priceRange(r)}', style: const TextStyle(fontSize: 13, color: muted, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Мої заявки клієнта з вкладками Активні / Виконані / Оплачені (2.5).
class MyRequestsScreen extends StatefulWidget {
  const MyRequestsScreen({super.key});

  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  int tab = 0;
  late Future<dynamic> future = Api.get('/api/requests');

  void reload() => setState(() => future = Api.get('/api/requests'));

  static const groups = [
    ['Нова', 'Є кандидати', 'Майстра обрано', 'Скасовано'],
    ['Виконано'],
    ['Оплачено'],
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Padding(padding: EdgeInsets.only(left: 16), child: Text('Мої заявки')),
        actions: [IconButton(onPressed: reload, icon: const Icon(Icons.refresh))],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final r = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const CreateRequestScreen()));
          if (r == true || mounted) reload();
        },
        icon: const Icon(Icons.add),
        label: const Text('Нова заявка', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Column(children: [
        UnderlineTabs(tabs: const ['Активні', 'Виконані', 'Оплачені'], index: tab, onChanged: (i) => setState(() => tab = i)),
        Expanded(
          child: FutureBuilder<dynamic>(
            future: future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Loading();
              if (snap.hasError) return EmptyState(icon: Icons.wifi_off, title: 'Не вдалося завантажити', text: '${snap.error}');
              final all = (snap.data as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
              final items = all.where((r) => groups[tab].contains(r['status'])).toList()
                ..sort((a, b) => (a['status'] == 'Скасовано' ? 1 : 0).compareTo(b['status'] == 'Скасовано' ? 1 : 0));
              if (items.isEmpty) {
                return EmptyState(
                  icon: Icons.assignment_outlined,
                  title: const ['Активних заявок немає', 'Виконаних заявок немає', 'Оплачених заявок немає'][tab],
                  text: tab == 0 ? 'Створіть заявку — майстри вашого району отримають сповіщення.' : null,
                );
              }
              return RefreshIndicator(
                onRefresh: () async => reload(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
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
