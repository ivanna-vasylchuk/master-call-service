// Екрани клієнта: мої заявки (історія), створення заявки з фото.
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import 'common_screens.dart';

class MyRequestsScreen extends StatelessWidget {
  const MyRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final key = GlobalKey<ApiListState>();
    return ApiList(
      key: key,
      title: 'Мої заявки',
      path: '/api/requests',
      empty: 'Заявок ще немає. Створіть першу!',
      floating: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Нова заявка'),
        onPressed: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CreateRequestScreen()));
          key.currentState?.reload();
        },
      ),
      itemBuilder: (c, r, reload) => RequestCard(r, reload),
    );
  }
}

class CreateRequestScreen extends StatefulWidget {
  const CreateRequestScreen({super.key});

  @override
  State<CreateRequestScreen> createState() => _CreateRequestScreenState();
}

class _CreateRequestScreenState extends State<CreateRequestScreen> {
  Map<String, dynamic>? catalog;
  Map<String, dynamic>? category;
  int? cityIndex;
  int? districtId;
  final address = TextEditingController();
  final description = TextEditingController();
  final List<XFile> photos = [];
  bool busy = false;

  @override
  void initState() {
    super.initState();
    Api.get('/api/requests/catalog').then((c) {
      if (!mounted) return;
      setState(() {
        catalog = Map<String, dynamic>.from(c as Map);
        if ((catalog!['cities'] as List).isNotEmpty) cityIndex = 0;
      });
    });
  }

  Future<void> addPhoto() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 75, maxWidth: 1600);
    if (f != null) setState(() => photos.add(f));
  }

  Future<void> submit() async {
    if (category == null) {
      showError(context, 'Оберіть категорію');
      return;
    }
    setState(() => busy = true);
    await runAction(context, () async {
      final r = await Api.post('/api/requests', {
        'category_id': category!['id'],
        'address': address.text,
        'description': description.text,
        'district_id': districtId,
      });
      final id = r['id'];
      for (final p in photos) {
        final ct = contentTypeFor(p.name);
        final up = await Api.post('/api/requests/$id/photos/upload-url', {'filename': p.name, 'content_type': ct});
        await Api.uploadToStorage(up['upload_url'] as String, await p.readAsBytes(), ct);
        await Api.post('/api/requests/$id/photos', {'file_key': up['file_key']});
      }
      if (mounted) Navigator.of(context).pop();
    }, done: 'Заявку створено. Майстри району отримали сповіщення.');
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = catalog;
    final cities = (c?['cities'] as List?) ?? [];
    final districts = cityIndex == null || cities.isEmpty ? [] : cities[cityIndex!]['districts'] as List;
    return Scaffold(
      appBar: AppBar(title: const Text('Нова заявка')),
      body: c == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              DropdownButtonFormField<int>(
                decoration: const InputDecoration(labelText: 'Категорія'),
                items: [
                  for (final cat in c['categories'] as List)
                    DropdownMenuItem(value: cat['id'] as int, child: Text(cat['name'] as String)),
                ],
                onChanged: (v) => setState(() => category = Map<String, dynamic>.from(
                    (c['categories'] as List).firstWhere((x) => x['id'] == v) as Map)),
              ),
              if (category != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text('Діапазон цін: ${money(category!['min_price'])}–${money(category!['max_price'])}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              DropdownButtonFormField<int>(
                decoration: const InputDecoration(labelText: 'Місто'),
                value: cityIndex,
                items: [
                  for (var i = 0; i < cities.length; i++)
                    DropdownMenuItem(value: i, child: Text(cities[i]['name'] as String)),
                ],
                onChanged: (v) => setState(() {
                  cityIndex = v;
                  districtId = null;
                }),
              ),
              DropdownButtonFormField<int>(
                key: ValueKey(cityIndex),
                decoration: const InputDecoration(
                    labelText: 'Район', helperText: 'Якщо адресу знайдено на мапі, район визначиться автоматично'),
                items: [
                  for (final d in districts) DropdownMenuItem(value: d['id'] as int, child: Text(d['name'] as String)),
                ],
                onChanged: (v) => setState(() => districtId = v),
              ),
              TextField(controller: address, decoration: const InputDecoration(labelText: 'Адреса')),
              TextField(
                  controller: description,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Опис несправності')),
              const SizedBox(height: 12),
              Row(children: [
                OutlinedButton.icon(onPressed: addPhoto, icon: const Icon(Icons.photo_camera), label: const Text('Фото')),
                const SizedBox(width: 12),
                Text('Додано фото: ${photos.length}'),
              ]),
              const SizedBox(height: 20),
              FilledButton(onPressed: busy ? null : submit, child: const Text('Створити заявку')),
            ]),
    );
  }
}
