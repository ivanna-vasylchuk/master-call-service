// Дизайн застосунку за прототипами практичної роботи 3:
// палітра Lightsteel Blue / Chocolate / Ink, шрифт Montserrat, екран телефона 390 px.
import 'package:flutter/material.dart';

const ls = Color(0xFFB0C4DE); // Lightsteel Blue — фони, неактивні кнопки, бейдж «Нова»
const choc = Color(0xFFD2691E); // Chocolate — основні кнопки, активна вкладка, акценти
const chocDark = Color(0xFFB8571A);
const ink = Color(0xFF2F4858); // шапка, нижня навігація, текст, контурні кнопки
const bg = Color(0xFFF5F8FC); // фон екранів
const line = Color(0xFFD5E0EE);
const muted = Color(0xFF587081); // підказки, другорядний текст
const err = Color(0xFFC62828);
const errBg = Color(0xFFFDEEEE);
const ok = Color(0xFF2E7D32);
const okBg = Color(0xFFE7F4E8);
const infoBg = Color(0xFFE1EAF5);
const pressed = Color(0xFFEAF0F8);

// Сумісність зі старими назвами.
const orange = choc;

ThemeData buildTheme() {
  const font = 'Montserrat';
  final input = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: ls, width: 2),
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: font,
    scaffoldBackgroundColor: bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: choc,
      primary: choc,
      onPrimary: Colors.white,
      secondary: ink,
      surface: Colors.white,
      onSurface: ink,
      error: err,
    ),
    textTheme: ThemeData.light().textTheme.apply(fontFamily: font, bodyColor: ink, displayColor: ink),
    appBarTheme: const AppBarTheme(
      backgroundColor: ink,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 60,
      titleSpacing: 4,
      titleTextStyle: TextStyle(fontFamily: font, fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: choc,
        foregroundColor: Colors.white,
        disabledBackgroundColor: ls,
        disabledForegroundColor: const Color(0xFF5A7083),
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontFamily: font, fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        side: const BorderSide(color: ink, width: 2),
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontFamily: font, fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ink,
        textStyle: const TextStyle(fontFamily: font, fontSize: 14, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: const TextStyle(color: Color(0xFF8296A6), fontWeight: FontWeight.w400),
      labelStyle: const TextStyle(color: muted, fontWeight: FontWeight.w600),
      border: input,
      enabledBorder: input,
      focusedBorder: input.copyWith(borderSide: const BorderSide(color: ink, width: 2)),
      errorBorder: input.copyWith(borderSide: const BorderSide(color: err, width: 2)),
      focusedErrorBorder: input.copyWith(borderSide: const BorderSide(color: err, width: 2)),
      errorStyle: const TextStyle(color: err, fontWeight: FontWeight.w600, fontSize: 13),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ink,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentTextStyle: const TextStyle(fontFamily: font, color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: choc),
    dividerColor: line,
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: choc,
      foregroundColor: Colors.white,
      shape: StadiumBorder(),
    ),
  );
}

// ---------- Текст ----------

const h2 = TextStyle(fontSize: 21, fontWeight: FontWeight.w700, height: 1.25, color: ink);
const h3 = TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink);
const mutedText = TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: muted);
const smallMuted = TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: muted);
const labelText = TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink);

// ---------- Іконки категорій ----------

IconData categoryIcon(String name) {
  final n = name.toLowerCase();
  if (n.contains('сантех')) return Icons.plumbing;
  if (n.contains('електр')) return Icons.electrical_services;
  if (n.contains('технік')) return Icons.local_laundry_service_outlined;
  if (n.contains('дрібн')) return Icons.handyman_outlined;
  if (n.contains('клін') || n.contains('приби')) return Icons.cleaning_services_outlined;
  if (n.contains('оздоб')) return Icons.format_paint_outlined;
  if (n.contains('вікн')) return Icons.window_outlined;
  if (n.contains('кондиц') || n.contains('опален')) return Icons.ac_unit;
  if (n.contains('меблі')) return Icons.chair_outlined;
  if (n.contains('двер') || n.contains('замк')) return Icons.door_front_door_outlined;
  return Icons.handyman_outlined;
}

class CategoryIcon extends StatelessWidget {
  final String name;
  final double size;
  const CategoryIcon(this.name, {super.key, this.size = 46});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: infoBg, borderRadius: BorderRadius.circular(size * 0.3)),
        child: Icon(categoryIcon(name), color: ink, size: size * 0.58),
      );
}

// ---------- Картки, бейджі, кнопки ----------

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;
  final double radius;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.only(bottom: 12),
    this.onTap,
    this.color = Colors.white,
    this.borderColor = line,
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor, width: 2),
    );
    return Padding(
      padding: margin,
      child: Material(
        color: color,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          highlightColor: pressed,
          splashColor: pressed,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  final String status;
  final String? label;
  const StatusBadge(this.status, {super.key, this.label});

  static (Color, Color) colors(String s) {
    switch (s) {
      case 'Майстра обрано':
      case 'Підтверджена':
      case 'Очікує вибору':
        return (const Color(0xFFF6DFCB), const Color(0xFF8A4210));
      case 'Виконано':
        return (const Color(0xFFD9E8F7), const Color(0xFF1F4E79));
      case 'Оплачено':
      case 'Обраний':
        return (okBg, ok);
      case 'Скасовано':
      case 'Не обраний':
      case 'Відхилив':
      case 'Помилка':
        return (const Color(0xFFE6E9ED), const Color(0xFF55646F));
      default:
        return (ls, ink);
    }
  }

  /// Назви статусів як у use-case’ах ПР 2 і прототипах ПР 3: Нова → Підтверджена → Виконано → Оплачено.
  static String display(String s) => const {
        'Є кандидати': 'Нова',
        'Майстра обрано': 'Підтверджена',
        'Скасовано': 'Скасована',
      }[s] ??
      s;

  @override
  Widget build(BuildContext context) {
    final (b, f) = colors(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(color: b, borderRadius: BorderRadius.circular(999)),
      child: Text(label ?? display(status), style: TextStyle(color: f, fontSize: 13, fontWeight: FontWeight.w700)),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool small;
  const PrimaryButton(this.text, {super.key, this.onPressed, this.icon, this.small = false});

  @override
  Widget build(BuildContext context) {
    final style = small
        ? FilledButton.styleFrom(minimumSize: const Size.fromHeight(44), textStyle: const TextStyle(fontFamily: 'Montserrat', fontSize: 15, fontWeight: FontWeight.w700))
        : FilledButton.styleFrom(minimumSize: const Size.fromHeight(56), textStyle: const TextStyle(fontFamily: 'Montserrat', fontSize: 17, fontWeight: FontWeight.w700));
    return icon == null
        ? FilledButton(style: style, onPressed: onPressed, child: Text(text))
        : FilledButton.icon(style: style, onPressed: onPressed, icon: Icon(icon, size: 20), label: Text(text));
  }
}

class SecondaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool small;
  final Color color;
  const SecondaryButton(this.text, {super.key, this.onPressed, this.icon, this.small = false, this.color = ink});

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButton.styleFrom(
      foregroundColor: color,
      side: BorderSide(color: color, width: 2),
      minimumSize: Size.fromHeight(small ? 44 : 52),
    );
    return icon == null
        ? OutlinedButton(style: style, onPressed: onPressed, child: Text(text))
        : OutlinedButton.icon(style: style, onPressed: onPressed, icon: Icon(icon, size: 20), label: Text(text));
  }
}

/// Нижня панель екрана з основними кнопками (як футер у прототипах).
class Footer extends StatelessWidget {
  final List<Widget> children;
  final Widget? summary;
  const Footer({super.key, required this.children, this.summary});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: bg, border: Border(top: BorderSide(color: line))),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (summary != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: summary),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            children[i],
          ],
        ]),
      ),
    );
  }
}

class InfoNote extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;
  final Color background;
  const InfoNote(this.text, {super.key, this.icon = Icons.info_outline, this.color = ink, this.background = infoBg});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 4, bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(16)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w600))),
        ]),
      );
}

class SectionHead extends StatelessWidget {
  final String title;
  final String? hint;
  final String? action;
  final VoidCallback? onAction;
  const SectionHead(this.title, {super.key, this.hint, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
          if (hint != null) Text(hint!, style: smallMuted),
          if (action != null)
            InkWell(
              onTap: onAction,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(action!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: choc)),
                  const Icon(Icons.chevron_right, size: 18, color: choc),
                ]),
              ),
            ),
        ]),
      );
}

class Avatar extends StatelessWidget {
  final String name;
  final double size;
  final Color color;
  const Avatar(this.name, {super.key, this.size = 48, this.color = ls});

  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Text(initials(name),
            style: TextStyle(fontSize: size * 0.32, fontWeight: FontWeight.w700, color: ink)),
      );
}

/// Рядок «іконка + жирний текст + підпис» у картках деталей.
class InfoRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  const InfoRow(this.icon, this.title, {super.key, this.subtitle});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 22, color: ink),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              if (subtitle != null) Text(subtitle!, style: smallMuted),
            ]),
          ),
        ]),
      );
}

/// Рядок «назва ..... значення» (оплата, квитанція).
class KeyValue extends StatelessWidget {
  final String k;
  final String v;
  final Color? valueColor;
  final bool bold;
  const KeyValue(this.k, this.v, {super.key, this.valueColor, this.bold = true});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(child: Text(k, style: const TextStyle(fontSize: 13, color: muted, fontWeight: FontWeight.w500))),
          const SizedBox(width: 12),
          Flexible(
            child: Text(v,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: 13, fontWeight: bold ? FontWeight.w700 : FontWeight.w500, color: valueColor ?? ink)),
          ),
        ]),
      );
}

/// Лоадер-шестерня кольору Chocolate, як у прототипі.
class GearLoader extends StatefulWidget {
  final double size;
  final String? text;
  const GearLoader({super.key, this.size = 88, this.text});

  @override
  State<GearLoader> createState() => _GearLoaderState();
}

class _GearLoaderState extends State<GearLoader> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        RotationTransition(turns: c, child: Icon(Icons.settings, size: widget.size, color: choc)),
        if (widget.text != null) ...[
          const SizedBox(height: 14),
          Text(widget.text!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ],
      ]);
}

class Loading extends StatelessWidget {
  const Loading({super.key});

  @override
  Widget build(BuildContext context) => const Center(child: GearLoader(size: 52));
}

/// Кругла позначка результату: успіх (галочка), помилка, очікування, інфо.
class ResultMark extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color background;
  final double size;
  const ResultMark({super.key, this.icon = Icons.check_rounded, this.color = ok, this.background = okBg, this.size = 88});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Icon(icon, color: color, size: size * 0.5),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? text;
  final Widget? action;
  const EmptyState({super.key, this.icon = Icons.inbox_outlined, required this.title, this.text, this.action});

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 48),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ResultMark(icon: icon, color: ink, background: infoBg, size: 64),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            if (text != null) ...[
              const SizedBox(height: 6),
              Text(text!, textAlign: TextAlign.center, style: mutedText),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ]),
        ),
      );
}

/// Вкладки з підкресленням (Активні / Виконані / Оплачені).
class UnderlineTabs extends StatelessWidget {
  final List<String> tabs;
  final int index;
  final ValueChanged<int> onChanged;
  const UnderlineTabs({super.key, required this.tabs, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: bg, border: Border(bottom: BorderSide(color: line))),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(children: [
          for (var i = 0; i < tabs.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => onChanged(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: i == index ? choc : Colors.transparent, width: 3)),
                  ),
                  child: Text(tabs[i],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: i == index ? FontWeight.w700 : FontWeight.w600,
                          color: i == index ? ink : muted)),
                ),
              ),
            ),
        ]),
      );
}

/// Сіра «таблетка» з іконкою (навичка, район, місто).
class Pill extends StatelessWidget {
  final IconData? icon;
  final String text;
  final Color color;
  final Color textColor;
  const Pill(this.text, {super.key, this.icon, this.color = ls, this.textColor = ink});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 15, color: textColor), const SizedBox(width: 5)],
          Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: textColor)),
        ]),
      );
}

/// Поле з підписом над ним, як у прототипі.
class LabeledField extends StatelessWidget {
  final String label;
  final Widget child;
  const LabeledField(this.label, this.child, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: labelText),
          const SizedBox(height: 7),
          child,
        ]),
      );
}

/// Нижня панель, що виїжджає знизу.
Future<T?> showSheet<T>(BuildContext context, Widget Function(BuildContext, StateSetter) builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: bg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) => Padding(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 24 + MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(color: ls, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            builder(c, set),
          ]),
        ),
      ),
    ),
  );
}

/// Модальне вікно підтвердження (по центру екрана).
Future<bool> confirmDialog(BuildContext context,
    {required String title, String? text, required String yes, String no = 'Ні', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, textAlign: TextAlign.center, style: h2),
          if (text != null) ...[
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center, style: mutedText),
          ],
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: danger ? err : choc, minimumSize: const Size.fromHeight(50)),
            onPressed: () => Navigator.pop(c, true),
            child: Text(yes),
          ),
          const SizedBox(height: 10),
          SecondaryButton(no, onPressed: () => Navigator.pop(c, false)),
        ]),
      ),
    ),
  );
  return r == true;
}

/// Українська форма слова за числом: 1 майстер, 2 майстри, 5 майстрів.
String plural(int n, String one, String few, String many) {
  final m10 = n % 10, m100 = n % 100;
  if (m10 == 1 && m100 != 11) return one;
  if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return few;
  return many;
}

String firstName(String? full) {
  final p = (full ?? '').trim().split(RegExp(r'\s+'));
  return p.isEmpty || p.first.isEmpty ? 'друже' : p.first;
}
