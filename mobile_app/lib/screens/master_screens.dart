// Екрани майстра: нові заявки за навичками й районом, мої роботи.
import 'package:flutter/material.dart';

import '../api.dart';
import 'common_screens.dart';

class NewRequestsScreen extends StatelessWidget {
  const NewRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ApiList(
      title: 'Нові заявки',
      path: '/api/masters/requests/new',
      empty: 'Нових заявок за вашими навичками й районами немає.\n'
          'Перевірте профіль: навички, райони й верифікацію.',
      itemBuilder: (c, r, reload) => RequestCard(r, reload),
    );
  }
}

class MyJobsScreen extends StatelessWidget {
  const MyJobsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ApiList(
      title: 'Мої роботи',
      path: '/api/requests',
      empty: 'Клієнти ще не обрали вас. Відгукуйтеся на нові заявки!',
      itemBuilder: (c, r, reload) => RequestCard(r, reload),
    );
  }
}
