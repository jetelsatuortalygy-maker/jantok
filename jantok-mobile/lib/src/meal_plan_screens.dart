import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'app.dart' as legacy;
import 'design_system.dart';
import 'onboarding_flow.dart' show FamilySetupFlow, flowError, flowText;
import 'stage8_app.dart' as stage;

const _cream = JantokColors.ivory;
const _peach = JantokColors.peach;
const _blue = JantokColors.sky;
const _lavender = JantokColors.lavender;
const _green = JantokColors.forest;
const _ink = JantokColors.forest;
Map<String, dynamic> _map(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
List<Map<String, dynamic>> _rows(Object? value) => value is List
    ? value.whereType<Map>().map((v) => Map<String, dynamic>.from(v)).toList()
    : [];
String _text(BuildContext c, String ru, String kk, String en) =>
    flowText(c, ru, kk, en);
String _localized(BuildContext c, Map<String, dynamic> value, String prefix) {
  final lang = Localizations.localeOf(c).languageCode;
  final key =
      '$prefix${lang == 'kk'
          ? 'Kk'
          : lang == 'en'
          ? 'En'
          : 'Ru'}';
  return '${value[key] ?? value['${prefix}Ru'] ?? ''}';
}

String _mealText(BuildContext c, Map<String, dynamic> meal, String field) {
  final translations = _rows(meal['translations']);
  final locale = Localizations.localeOf(c).languageCode;
  final value =
      translations.where((t) => t['locale'] == locale).firstOrNull ??
      translations.where((t) => t['locale'] == 'ru').firstOrNull;
  return '${value?[field] ?? meal[field] ?? ''}';
}

String _slot(BuildContext c, String type) => switch (type) {
  'BREAKFAST' => _text(c, 'Завтрак', 'Таңғы ас', 'Breakfast'),
  'LUNCH' => _text(c, 'Обед', 'Түскі ас', 'Lunch'),
  _ => _text(c, 'Ужин', 'Кешкі ас', 'Dinner'),
};
String _number(Object? value) {
  final n = num.tryParse('$value');
  if (n == null) return '—';
  return n == n.round() ? '${n.round()}' : n.toStringAsFixed(1);
}

String _today() =>
    DateFormat('yyyy-MM-dd')
        .format(DateTime.now().toUtc().add(const Duration(hours: 5)));

class PersonalizedHomeScreen extends StatelessWidget {
  const PersonalizedHomeScreen({super.key});
  @override
  Widget build(BuildContext context) => const _PlanView(home: true);
}

class PersonalizedMenuScreen extends StatelessWidget {
  const PersonalizedMenuScreen({super.key, this.initialDate});
  final DateTime? initialDate;
  @override
  Widget build(BuildContext context) =>
      _PlanView(home: false, initialDate: initialDate);
}

class _PlanView extends ConsumerStatefulWidget {
  const _PlanView({required this.home, this.initialDate});
  final bool home;
  final DateTime? initialDate;
  @override
  ConsumerState<_PlanView> createState() => _PlanViewState();
}

class _PlanViewState extends ConsumerState<_PlanView>
    with WidgetsBindingObserver {
  Map<String, dynamic> household = {}, subscription = {}, menu = {};
  bool loading = true;
  Object? error;
  String? memberId, selectedDate;
  int request = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.initialDate != null) {
      selectedDate = DateFormat('yyyy-MM-dd').format(widget.initialDate!);
    }
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) load();
  }

  Future<void> load({String? from}) async {
    final currentRequest = ++request;
    try {
      final api = ref.read(legacy.apiProvider);
      final initial = await Future.wait([
        api.call('GET', '/household'),
        api.callObject('GET', '/subscriptions/current'),
      ]);
      final house = _map(initial[0]), sub = _map(initial[1]);
      final upcoming = _rows(sub['serviceDays'])
          .where(
            (d) =>
                '${d['serviceDate']}'.substring(0, 10).compareTo(_today()) >=
                    0 &&
                d['status'] == 'PLANNED',
          )
          .toList();
      final requestedDate =
          from ??
          selectedDate ??
          (upcoming.isNotEmpty
              ? '${upcoming.first['serviceDate']}'.substring(0, 10)
              : _today());
      final result = await api.call('GET', '/menu?from=$requestedDate');
      if (!mounted || request != currentRequest) return;
      final members = _rows(house['members']);
      final days = _rows(result['days']);
      final withPlan = days
          .where((day) => _rows(day['selections']).isNotEmpty)
          .firstOrNull;
      setState(() {
        household = house;
        subscription = sub;
        menu = result;
        if (!members.any((m) => m['id'] == memberId)) {
          memberId = members.firstOrNull?['id'] as String?;
        }
        selectedDate =
            from ??
            selectedDate ??
            '${withPlan?['serviceDate'] ?? days.firstOrNull?['serviceDate'] ?? requestedDate}';
        loading = false;
        error = null;
      });
    } catch (e) {
      if (mounted && currentRequest == request) {
        setState(() {
          loading = false;
          error = e;
        });
      }
    }
  }

  Future<void> open(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) await load();
  }

  Future<void> chooseDate() async {
    final selected = await showDatePicker(
      useRootNavigator: false,
      context: context,
      initialDate: DateTime.tryParse(selectedDate ?? '') ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 89)),
    );
    if (selected != null) {
      setState(() => loading = true);
      await load(from: DateFormat('yyyy-MM-dd').format(selected));
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = _rows(household['members']);
    final member =
        members.where((m) => m['id'] == memberId).firstOrNull ??
        <String, dynamic>{};
    final days = _rows(menu['days']);
    final day =
        days.where((d) => d['serviceDate'] == selectedDate).firstOrNull ??
        days.firstOrNull ??
        <String, dynamic>{};
    final selections = _rows(day['selections'])
        .where((s) => s['memberId'] == memberId)
        .toList();
    final options = _rows(day['options']);
    final date = DateTime.tryParse('${day['serviceDate']}');
    final locale = Localizations.localeOf(context).languageCode;
    final serviceDays = _rows(subscription['serviceDays']);
    final remaining =
        _map(subscription['summary'])['remainingDays'] ??
        serviceDays.where((d) => d['status'] == 'PLANNED').length;
    final firstSelection = selections.firstOrNull;
    final firstMeal = _map(firstSelection?['meal']);
    final skipped = [
      'SKIPPED',
      'PAUSED',
      'CANCELLED',
    ].contains(day['serviceDayStatus']);
    return ColoredBox(
      color: _cream,
      child: SafeArea(
        bottom: false,
        child: loading
            ? const Center(child: CircularProgressIndicator(color: _green))
            : RefreshIndicator(
                onRefresh: load,
                color: _green,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                  children: [
                    Row(
                      children: [
                        const Expanded(child: JantokWordmark(compact: true)),
                        IconButton.filledTonal(
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white,
                          ),
                          onPressed: () => open(const stage.SupportScreen()),
                          icon: const JantokIcon(Icons.chat_bubble_rounded),
                          tooltip: _text(
                            context,
                            'Поддержка',
                            'Қолдау',
                            'Support',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      widget.home
                          ? _text(
                              context,
                              'Ваш день со вкусом',
                              'Күніңіз дәмді өтсін',
                              'A delicious day ahead',
                            )
                          : _text(
                              context,
                              'Ваше меню',
                              'Сіздің мәзіріңіз',
                              'Your menu',
                            ),
                      style: const TextStyle(
                        fontSize: 24,
                        height: 1.12,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _text(
                        context,
                        'Готовим с заботой о каждом',
                        'Әр адамға қамқорлықпен дайындаймыз',
                        'Thoughtfully prepared for everyone',
                      ),
                      style: const TextStyle(
                        color: JantokColors.muted,
                        fontSize: 14,
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 16),
                      _Notice(
                        text: flowError(context, error!),
                        action: _text(
                          context,
                          'Повторить',
                          'Қайталау',
                          'Retry',
                        ),
                        onTap: load,
                      ),
                    ],
                    const SizedBox(height: 24),
                    if (widget.home && subscription.isNotEmpty) ...[
                      _TomorrowCard(
                        days: days,
                        members: members,
                        onChange: (date) => open(
                          PersonalizedMenuScreen(
                            initialDate: DateTime.tryParse(date),
                          ),
                        ),
                        onWeek: () => open(const WeeklyPlanScreen()),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (widget.home && subscription.isEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: _peach,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _text(
                                      context,
                                      'БОЛЬШЕ ВРЕМЕНИ ДЛЯ СЕБЯ',
                                      'ӨЗІҢІЗГЕ КӨБІРЕК УАҚЫТ',
                                      'MORE TIME FOR YOU',
                                    ),
                                    style: JantokType.overline.copyWith(
                                      color: JantokColors.muted,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    subscription.isEmpty
                                        ? _text(
                                            context,
                                            'Питание уже\nподобрано',
                                            'Рационыңыз\nтаңдалды',
                                            'Your meal plan\nis ready',
                                          )
                                        : '$remaining ${_text(context, 'дней заботы', 'күндік қамқорлық', 'days of care')}',
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      color: _ink,
                                      height: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: _green,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () => open(
                                      subscription.isEmpty
                                          ? const stage.CheckoutScreen()
                                          : const stage.SubscriptionScreen(),
                                    ),
                                    child: Text(
                                      subscription.isEmpty
                                          ? _text(
                                              context,
                                              'Оформить',
                                              'Рәсімдеу',
                                              'Subscribe',
                                            )
                                          : _text(
                                              context,
                                              'Моя подписка',
                                              'Жазылымым',
                                              'My subscription',
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (MediaQuery.sizeOf(context).width >= 360) ...[
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 105,
                                height: 142,
                                child: _FoodImage(
                                  url: '${firstMeal['photoUrl'] ?? ''}',
                                  radius: 54,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (widget.home) ...[
                      JantokTapTarget(
                        hoverDuration: const Duration(milliseconds: 180),
                        borderRadius: BorderRadius.circular(24),
                        onTap: () => open(const stage.DeliveryScreen()),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _blue,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Row(
                            children: [
                              const JantokIcon(
                                Icons.local_shipping_rounded,
                                size: 30,
                                color: JantokColors.muted,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _text(
                                        context,
                                        'Ближайшая доставка',
                                        'Келесі жеткізу',
                                        'Next delivery',
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      subscription.isEmpty
                                          ? _text(
                                              context,
                                              'Выберите адрес при оформлении',
                                              'Мекенжайды рәсімдеу кезінде таңдаңыз',
                                              'Choose your address at checkout',
                                            )
                                          : date == null
                                          ? _text(
                                              context,
                                              'Смотрите календарь',
                                              'Күнтізбені қараңыз',
                                              'See your calendar',
                                            )
                                          : '${DateFormat('d MMMM', locale).format(date)} · ${_text(context, 'привезём вечером накануне', 'алдыңғы күні кешке жеткіземіз', 'delivered the evening before')}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: JantokColors.muted,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const JantokIcon(Icons.chevron_right_rounded),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _text(
                              context,
                              'Рацион семьи',
                              'Отбасы рационы',
                              'Family meals',
                            ),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => open(const WeeklyPlanScreen()),
                          tooltip: _text(
                            context,
                            'Вся неделя',
                            'Бүкіл апта',
                            'Whole week',
                          ),
                          icon: const JantokIcon(Icons.grid_view_rounded),
                        ),
                        IconButton(
                          onPressed: chooseDate,
                          tooltip: _text(
                            context,
                            'Выбрать дату',
                            'Күнді таңдау',
                            'Choose date',
                          ),
                          icon: const JantokIcon(Icons.calendar_month_rounded),
                        ),
                      ],
                    ),
                    if (members.isNotEmpty)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: members
                              .map(
                                (m) => Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text('${m['firstName']}'),
                                    selected: m['id'] == memberId,
                                    selectedColor: _green,
                                    backgroundColor: Colors.white,
                                    checkmarkColor: Colors.white,
                                    labelStyle: TextStyle(
                                      color: m['id'] == memberId
                                          ? Colors.white
                                          : _ink,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    onSelected: (_) =>
                                        setState(() => memberId = '${m['id']}'),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 76,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: days.length,
                        separatorBuilder: (_, index) =>
                            const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final d = DateTime.tryParse(
                            '${days[i]['serviceDate']}',
                          );
                          final active =
                              days[i]['serviceDate'] == day['serviceDate'];
                          return JantokTapTarget(
                            hoverDuration: const Duration(milliseconds: 180),
                            onTap: () => setState(
                              () => selectedDate = '${days[i]['serviceDate']}',
                            ),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              width: 57,
                              decoration: BoxDecoration(
                                color: active ? _green : Colors.white,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    d == null
                                        ? '—'
                                        : DateFormat('EEE', locale).format(d),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: active
                                          ? Colors.white70
                                          : JantokColors.muted,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    d == null ? '—' : '${d.day}',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: active ? Colors.white : _ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (skipped)
                      _Notice(
                        text: _text(
                          context,
                          'В этот день питание перенесено. Посмотрите календарь подписки.',
                          'Бұл күннің тамағы ауыстырылды. Жазылым күнтізбесін қараңыз.',
                          'Meals were moved from this day. See your subscription calendar.',
                        ),
                        action: _text(
                          context,
                          'Календарь',
                          'Күнтізбе',
                          'Calendar',
                        ),
                        onTap: () => open(const stage.SubscriptionScreen()),
                      )
                    else if (selections.isEmpty)
                      _Notice(
                        text: _text(
                          context,
                          'На эту дату персональный рацион ещё не выбран.',
                          'Бұл күнге жеке рацион әлі таңдалмаған.',
                          'No personal meal plan has been selected for this date.',
                        ),
                        action: _text(
                          context,
                          'Настроить питание',
                          'Тамақтануды баптау',
                          'Set up meals',
                        ),
                        onTap: () =>
                            open(FamilySetupFlow(editMemberId: memberId)),
                      )
                    else ...[
                      _DailyTotals(selections: selections),
                      const SizedBox(height: 16),
                      for (final type in ['BREAKFAST', 'LUNCH', 'DINNER']) ...[
                        if (selections.any((s) => s['mealType'] == type))
                          Builder(
                            builder: (_) {
                              final selection = selections.firstWhere(
                                (s) => s['mealType'] == type,
                              );
                              final option =
                                  options
                                      .where(
                                        (o) =>
                                            o['mealId'] ==
                                                selection['mealId'] &&
                                            o['mealType'] == type,
                                      )
                                      .firstOrNull ??
                                  {
                                    'meal': selection['meal'],
                                    'mealType': type,
                                    'mealId': selection['mealId'],
                                    'memberSafety': [],
                                  };
                              return _SelectedMealCard(
                                option: option,
                                selection: selection,
                                onTap: () async {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute<bool>(
                                      builder: (_) =>
                                          PersonalizedMealDetailsScreen(
                                            option: option,
                                            member: member,
                                            serviceDate:
                                                '${day['serviceDate']}',
                                            selection: selection,
                                          ),
                                    ),
                                  );
                                  if (mounted) await load();
                                },
                                onReplace: () async {
                                  final changed = await _chooseReplacement(
                                    context,
                                    ref,
                                    options: options,
                                    member: member,
                                    mealType: type,
                                    serviceDate: '${day['serviceDate']}',
                                    selection: selection,
                                  );
                                  if (changed && mounted) await load();
                                },
                              );
                            },
                          ),
                        const SizedBox(height: 16),
                      ],
                    ],
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: _ShortcutCard(
                            color: JantokColors.goldLight,
                            icon: Icons.add_circle_rounded,
                            title: _text(
                              context,
                              'Добавить к рациону',
                              'Рационға қосу',
                              'Something extra',
                            ),
                            onTap: () => open(const stage.AddonsScreen()),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ShortcutCard(
                            color: _lavender,
                            icon: Icons.auto_awesome_rounded,
                            title: 'Jantok Club',
                            onTap: () =>
                                open(const stage.ClubDashboardScreen()),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _FoodImage extends StatelessWidget {
  const _FoodImage({required this.url, this.radius = 22});
  final String url;
  final double radius;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: url.isEmpty
        ? _fallback()
        : Image.network(
            url,
            fit: BoxFit.cover,
            width: double.infinity,
            errorBuilder: (_, error, stack) => _fallback(),
            loadingBuilder: (_, child, progress) =>
                progress == null ? child : _fallback(),
          ),
  );
  Widget _fallback() => Container(
    color: JantokColors.goldLight,
    alignment: Alignment.center,
    child: const JantokIcon(
      Icons.restaurant_rounded,
      color: JantokColors.gold,
      size: 44,
    ),
  );
}

class _SelectedMealCard extends StatelessWidget {
  const _SelectedMealCard({
    required this.option,
    required this.selection,
    required this.onTap,
    required this.onReplace,
  });
  final Map<String, dynamic> option, selection;
  final VoidCallback onTap, onReplace;
  @override
  Widget build(BuildContext context) {
    final meal = _map(option['meal']),
        nutrition = _map(selection['nutritionSnapshot']);
    final conflict = selection['status'] != 'SAFE';
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(27),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          JantokTapTarget(
            hoverDuration: const Duration(milliseconds: 180),
            onTap: onTap,
            borderRadius: BorderRadius.circular(21),
            child: Stack(
              children: [
                AspectRatio(
                  aspectRatio: 1.8,
                  child: _FoodImage(url: '${meal['photoUrl'] ?? ''}'),
                ),
                Positioned(
                  left: 12,
                  top: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .94),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Text(
                      _slot(context, '${selection['mealType']}'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
            child: Text(
              _mealText(context, meal, 'name'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            child: Text(
              '${_number(nutrition['weightGrams'])} ${_text(context, 'г', 'г', 'g')}  ·  ${_number(nutrition['caloriesKcal'])} ${_text(context, 'ккал', 'ккал', 'kcal')}',
              style: const TextStyle(color: JantokColors.muted, fontSize: 14),
            ),
          ),
          if (conflict)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                _text(
                  context,
                  'Ограничения изменились — нужна проверка',
                  'Шектеулер өзгерді — тексеру қажет',
                  'Restrictions changed — review required',
                ),
                style: const TextStyle(
                  color: JantokColors.danger,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              TextButton(
                onPressed: onTap,
                child: Text(
                  _text(
                    context,
                    'Состав и БЖУ',
                    'Құрамы мен құндылығы',
                    'Ingredients & nutrition',
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onReplace,
                icon: const JantokIcon(Icons.swap_horiz_rounded, size: 18),
                label: Text(_text(context, 'Заменить', 'Ауыстыру', 'Replace')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DailyTotals extends StatelessWidget {
  const _DailyTotals({required this.selections});
  final List<Map<String, dynamic>> selections;
  @override
  Widget build(BuildContext context) {
    num total(String key) => selections.fold<num>(
      0,
      (sum, s) =>
          sum + (num.tryParse('${_map(s['nutritionSnapshot'])[key]}') ?? 0),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: JantokColors.sageLight,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          for (final item in [
            ('caloriesKcal', _text(context, 'ккал', 'ккал', 'kcal')),
            (
              'proteinGrams',
              _text(context, 'белки, г', 'ақуыз, г', 'protein, g'),
            ),
            ('fatGrams', _text(context, 'жиры, г', 'май, г', 'fat, g')),
            (
              'carbGrams',
              _text(context, 'углев., г', 'көмірсу, г', 'carbs, g'),
            ),
          ])
            Expanded(
              child: Column(
                children: [
                  Text(
                    _number(total(item.$1)),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.$2,
                    style: const TextStyle(
                      fontSize: 12,
                      color: JantokColors.muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.text,
    required this.action,
    required this.onTap,
  });
  final String text, action;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: const TextStyle(height: 1.5)),
        const SizedBox(height: 8),
        TextButton(onPressed: onTap, child: Text(action)),
      ],
    ),
  );
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({
    required this.color,
    required this.icon,
    required this.title,
    required this.onTap,
  });
  final Color color;
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => JantokTapTarget(
    hoverDuration: const Duration(milliseconds: 180),
    onTap: onTap,
    borderRadius: BorderRadius.circular(24),
    child: Container(
      padding: const EdgeInsets.all(20),
      constraints: const BoxConstraints(minHeight: 125),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          JantokIcon(icon, color: _ink),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700, height: 1.3),
          ),
        ],
      ),
    ),
  );
}

Future<bool> _chooseReplacement(
  BuildContext context,
  WidgetRef ref, {
  required List<Map<String, dynamic>> options,
  required Map<String, dynamic> member,
  required String mealType,
  required String serviceDate,
  Map<String, dynamic>? selection,
}) async {
  final allowed = options
      .where(
        (o) =>
            o['mealType'] == mealType &&
            o['mealId'] != selection?['mealId'] &&
            _rows(o['memberSafety'])
                .any((s) => s['memberId'] == member['id'] && s['safe'] == true),
      )
      .toList();
  if (allowed.isEmpty) {
    await showDialog<void>(
      useRootNavigator: false,
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          _text(
            c,
            'Подходящей замены нет',
            'Сәйкес балама жоқ',
            'No suitable replacement',
          ),
        ),
        content: Text(
          _text(
            c,
            'Для этого приёма пищи сейчас нет другой опубликованной позиции, подходящей по ограничениям.',
            'Бұл асқа шектеулерге сай басқа тағам әзірге жарияланбаған.',
            'No other published meal currently meets these restrictions.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return false;
  }
  final option = await showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: _cream,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _text(
                c,
                'Выберите замену',
                'Баламаны таңдаңыз',
                'Choose a replacement',
              ),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(c).height * .65,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: allowed.length,
                  separatorBuilder: (_, i) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final meal = _map(allowed[i]['meal']);
                    return ListTile(
                      contentPadding: const EdgeInsets.all(8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      tileColor: Colors.white,
                      leading: SizedBox(
                        width: 62,
                        height: 62,
                        child: _FoodImage(
                          url: '${meal['photoUrl'] ?? ''}',
                          radius: 14,
                        ),
                      ),
                      title: Text(
                        _mealText(c, meal, 'name'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        '${_number(meal['caloriesKcal'])} ${_text(c, 'ккал', 'ккал', 'kcal')}',
                      ),
                      trailing: const JantokIcon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.pop(c, allowed[i]),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  if (option == null || !context.mounted) return false;
  return await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => PersonalizedMealDetailsScreen(
            option: option,
            member: member,
            serviceDate: serviceDate,
            selection: selection,
            replacing: true,
          ),
        ),
      ) ??
      false;
}

class PersonalizedMealDetailsScreen extends ConsumerStatefulWidget {
  const PersonalizedMealDetailsScreen({
    super.key,
    required this.option,
    required this.member,
    required this.serviceDate,
    this.selection,
    this.replacing = false,
  });
  final Map<String, dynamic> option, member;
  final Map<String, dynamic>? selection;
  final String serviceDate;
  final bool replacing;
  @override
  ConsumerState<PersonalizedMealDetailsScreen> createState() =>
      _PersonalizedMealDetailsScreenState();
}

class _PersonalizedMealDetailsScreenState
    extends ConsumerState<PersonalizedMealDetailsScreen> {
  bool busy = false;
  Object? error;
  String portion = 'STANDARD';
  @override
  void initState() {
    super.initState();
    portion =
        '${_map(widget.selection?['recipeSnapshot'])['portion'] ?? 'STANDARD'}';
  }

  Future<void> select() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref
          .read(legacy.apiProvider)
          .call(
            'POST',
            '/members/${widget.member['id']}/meal-selections',
            body: {
              'mealId':
                  widget.option['mealId'] ?? _map(widget.option['meal'])['id'],
              'serviceDate': widget.serviceDate,
              'mealType': widget.option['mealType'],
              'portion': portion,
              'removedIngredientIds': [],
              'addedIngredientIds': [],
              'addonIds': [],
            },
          );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e;
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final meal = _map(widget.option['meal']);
    final safety = _rows(widget.option['memberSafety'])
        .where((s) => s['memberId'] == widget.member['id'])
        .firstOrNull;
    final safe = safety?['safe'] == true;
    final ingredients = _rows(meal['ingredients']);
    final dislikedIds = _rows(widget.member['foodPreferences'])
        .where((p) => p['kind'] == 'DISLIKED')
        .map((p) => p['ingredientId'])
        .toSet();
    final hasDisliked = ingredients.any(
      (i) => dislikedIds.contains(i['ingredientId']),
    );
    final allergens = <String, Map<String, dynamic>>{};
    for (final i in ingredients) {
      for (final a in _rows(_map(i['ingredient'])['allergens'])) {
        final allergen = _map(a['allergen']);
        allergens['${allergen['id']}'] = allergen;
      }
    }
    for (final a in _rows(meal['allergenRisks'])) {
      final allergen = _map(a['allergen']);
      allergens['${allergen['id']}'] = allergen;
    }
    final actual = !widget.replacing
        ? _map(widget.selection?['nutritionSnapshot'])
        : <String, dynamic>{};
    final chosenPortion = _rows(meal['portions'])
        .where((p) => p['code'] == portion)
        .firstOrNull;
    final nutrition = actual.isNotEmpty
        ? actual
        : _map(chosenPortion?['nutrition']);
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        backgroundColor: _cream,
        title: Text(_slot(context, '${widget.option['mealType']}')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          AspectRatio(
            aspectRatio: 1.2,
            child: _FoodImage(url: '${meal['photoUrl'] ?? ''}', radius: 30),
          ),
          const SizedBox(height: 24),
          Text(
            _mealText(context, meal, 'name'),
            style: const TextStyle(
              fontSize: 24,
              height: 1.15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _mealText(context, meal, 'description'),
            style: const TextStyle(
              fontSize: 15,
              height: 1.6,
              color: JantokColors.muted,
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _peach,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              '${_number(nutrition['weightGrams'] ?? meal['servingWeightGrams'])} ${_text(context, 'г', 'г', 'g')}  ·  ${_number(nutrition['caloriesKcal'] ?? meal['caloriesKcal'])} ${_text(context, 'ккал', 'ккал', 'kcal')}\n${_text(context, 'Белки', 'Ақуыз', 'Protein')} ${_number(nutrition['proteinGrams'] ?? meal['proteinGrams'])} · ${_text(context, 'Жиры', 'Май', 'Fat')} ${_number(nutrition['fatGrams'] ?? meal['fatGrams'])} · ${_text(context, 'Углеводы', 'Көмірсу', 'Carbs')} ${_number(nutrition['carbGrams'] ?? meal['carbGrams'])}',
              style: const TextStyle(height: 1.9, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            _text(context, 'Полный состав', 'Толық құрамы', 'Full ingredients'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            ingredients
                .map((i) => _localized(context, _map(i['ingredient']), 'name'))
                .where((n) => n.isNotEmpty)
                .join(', '),
            style: const TextStyle(fontSize: 15, height: 1.6),
          ),
          const SizedBox(height: 24),
          Text(
            _text(
              context,
              'Аллергены и ограничения',
              'Аллергендер мен шектеулер',
              'Allergens and restrictions',
            ),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (allergens.isNotEmpty)
            Wrap(
              spacing: 7,
              runSpacing: 6,
              children: allergens.values
                  .map(
                    (a) => Chip(
                      backgroundColor: JantokColors.peach,
                      label: Text(_localized(context, a, 'name')),
                    ),
                  )
                  .toList(),
            )
          else
            Text(
              _text(
                context,
                'Смотрите состав и ограничения выбранного участника.',
                'Құрамы мен таңдалған адамның шектеулерін тексеріңіз.',
                'Review the ingredients and selected member’s restrictions.',
              ),
              style: const TextStyle(height: 1.5),
            ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: safe ? JantokColors.sageLight : JantokColors.peach,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              safe
                  ? _text(
                      context,
                      'Подходит по сохранённым ограничениям: ${widget.member['firstName']}',
                      'Сақталған шектеулерге сәйкес: ${widget.member['firstName']}',
                      'Matches saved restrictions for ${widget.member['firstName']}',
                    )
                  : _text(
                      context,
                      'Нужна проверка ограничений перед выбором.',
                      'Таңдау алдында шектеулерді тексеру қажет.',
                      'Restrictions must be checked before choosing this meal.',
                    ),
              style: const TextStyle(height: 1.5),
            ),
          ),
          if (widget.replacing) ...[
            if (hasDisliked) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: JantokColors.goldLight,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  _text(
                    context,
                    'В составе есть продукт из списка «Не люблю». Выбирая блюдо, вы подтверждаете эту замену.',
                    'Құрамында ұнатпайтын өнім бар. Тағамды таңдау арқылы осы ауыстыруды растайсыз.',
                    'This meal contains an ingredient marked as disliked. Choosing it confirms this replacement.',
                  ),
                  style: const TextStyle(height: 1.5),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              _text(context, 'Размер порции', 'Порция көлемі', 'Portion size'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Wrap(
              spacing: 7,
              children: [
                for (final p in [
                  ('SMALL', _text(context, 'Небольшая', 'Шағын', 'Small')),
                  (
                    'STANDARD',
                    _text(context, 'Стандартная', 'Стандартты', 'Standard'),
                  ),
                  ('LARGE', _text(context, 'Большая', 'Үлкен', 'Large')),
                ])
                  ChoiceChip(
                    label: Text(p.$2),
                    selected: portion == p.$1,
                    onSelected: busy
                        ? null
                        : (_) => setState(() => portion = p.$1),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  flowError(context, error!),
                  style: const TextStyle(color: JantokColors.danger),
                ),
              ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(54),
              ),
              onPressed: busy || !safe ? null : select,
              child: busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      _text(
                        context,
                        'Выбрать это блюдо',
                        'Осы тағамды таңдау',
                        'Choose this meal',
                      ),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

String _deadlineText(BuildContext context, Map<String, dynamic> day) {
  final deadline = DateTime.tryParse('${day['changeDeadline'] ?? ''}');
  if (day['changesOpen'] != true || deadline == null) {
    return _text(
      context,
      'Меню зафиксировано, кухня уже готовит',
      'Мәзір бекітілді, асхана дайындап жатыр',
      'Menu is locked, the kitchen is cooking',
    );
  }
  final left = deadline.difference(DateTime.now());
  final local = deadline.toUtc().add(const Duration(hours: 5));
  final time =
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  final hours = left.inHours;
  final minutes = left.inMinutes % 60;
  final remaining = hours > 0
      ? _text(
          context,
          '$hours ч $minutes мин',
          '$hours сағ $minutes мин',
          '${hours}h ${minutes}m',
        )
      : _text(context, '$minutes мин', '$minutes мин', '${minutes}m');
  return _text(
    context,
    'Можно изменить до $time · осталось $remaining',
    '$time дейін өзгертуге болады · $remaining қалды',
    'You can change it until $time · $remaining left',
  );
}

/// The first planned service date from today on: what the family eats next.
Map<String, dynamic>? _nextPlannedDay(List<Map<String, dynamic>> days) => days
    .where(
      (d) =>
          '${d['serviceDate']}'.compareTo(_today()) > 0 &&
          (d['serviceDayStatus'] == null ||
              d['serviceDayStatus'] == 'PLANNED') &&
          _rows(d['selections']).isNotEmpty,
    )
    .firstOrNull;

class _TomorrowCard extends StatelessWidget {
  const _TomorrowCard({
    required this.days,
    required this.members,
    required this.onChange,
    required this.onWeek,
  });
  final List<Map<String, dynamic>> days;
  final List<Map<String, dynamic>> members;
  final ValueChanged<String> onChange;
  final VoidCallback onWeek;

  @override
  Widget build(BuildContext context) {
    final day = _nextPlannedDay(days);
    final locale = Localizations.localeOf(context).languageCode;
    if (day == null) {
      return _Notice(
        text: _text(
          context,
          'Ближайших дней питания нет. Посмотрите календарь подписки.',
          'Жақын тамақтану күндері жоқ. Жазылым күнтізбесін қараңыз.',
          'No upcoming meal days. See your subscription calendar.',
        ),
        action: _text(context, 'Календарь', 'Күнтізбе', 'Calendar'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const stage.SubscriptionScreen(),
          ),
        ),
      );
    }
    final serviceDate = '${day['serviceDate']}';
    final date = DateTime.parse(serviceDate);
    final tomorrow = DateTime.parse(_today()).add(const Duration(days: 1));
    final isTomorrow = DateFormat('yyyy-MM-dd').format(tomorrow) == serviceDate;
    final title = isTomorrow
        ? _text(context, 'Завтра у вас', 'Ертең сізде', 'Tomorrow you have')
        : toBeginningOfSentenceCase(
            DateFormat('EEEE, d MMMM', locale).format(date),
          );
    final subtitle = isTomorrow
        ? _text(
            context,
            'Привезём сегодня вечером',
            'Бүгін кешке жеткіземіз',
            'Delivered this evening',
          )
        : _text(
            context,
            'Привезём вечером накануне',
            'Алдыңғы күні кешке жеткіземіз',
            'Delivered the evening before',
          );
    final selections = _rows(day['selections']);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _peach,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(color: JantokColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          for (final type in ['BREAKFAST', 'LUNCH', 'DINNER'])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 78,
                    child: Text(
                      _slot(context, type),
                      style: const TextStyle(
                        color: JantokColors.muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      _mealsForType(context, selections, members, type),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Row(
            children: [
              const JantokIcon(Icons.schedule_rounded, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _deadlineText(context, day),
                  style: const TextStyle(
                    fontSize: 12,
                    color: JantokColors.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (day['changesOpen'] == true) ...[
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _green,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => onChange(serviceDate),
                  child: Text(_text(context, 'Изменить', 'Өзгерту', 'Change')),
                ),
                const SizedBox(width: 8),
              ],
              OutlinedButton(
                onPressed: onWeek,
                child: Text(
                  _text(context, 'Вся неделя', 'Бүкіл апта', 'Whole week'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Манты" when the whole family eats the same, else "Айгуль: манты · Тимур: плов".
String _mealsForType(
  BuildContext context,
  List<Map<String, dynamic>> selections,
  List<Map<String, dynamic>> members,
  String type,
) {
  final rows = selections.where((s) => s['mealType'] == type).toList();
  if (rows.isEmpty) return '—';
  final names = rows.map((s) => _mealText(context, _map(s['meal']), 'name'));
  if (names.toSet().length == 1) return names.first;
  return rows
      .map((s) {
        final member = members
            .where((m) => m['id'] == s['memberId'])
            .firstOrNull;
        return '${member?['firstName'] ?? ''}: ${_mealText(context, _map(s['meal']), 'name')}';
      })
      .join(' · ');
}

/// Seven days × three meals for one family member; tap a meal to replace it
/// while changes for that day are still open.
class WeeklyPlanScreen extends ConsumerStatefulWidget {
  const WeeklyPlanScreen({super.key});
  @override
  ConsumerState<WeeklyPlanScreen> createState() => _WeeklyPlanScreenState();
}

class _WeeklyPlanScreenState extends ConsumerState<WeeklyPlanScreen> {
  Map<String, dynamic> household = {}, menu = {};
  String? memberId;
  bool loading = true;
  Object? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final api = ref.read(legacy.apiProvider);
      final tomorrow = DateFormat('yyyy-MM-dd')
          .format(DateTime.parse(_today()).add(const Duration(days: 1)));
      final values = await Future.wait([
        api.call('GET', '/household'),
        api.call('GET', '/menu?from=$tomorrow'),
      ]);
      if (!mounted) return;
      setState(() {
        household = values[0];
        menu = values[1];
        final members = _rows(household['members']);
        if (!members.any((m) => m['id'] == memberId)) {
          memberId = members.firstOrNull?['id'] as String?;
        }
        loading = false;
        error = null;
      });
    } catch (caught) {
      if (mounted) {
        setState(() {
          loading = false;
          error = caught;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final members = _rows(household['members']);
    final member =
        members.where((m) => m['id'] == memberId).firstOrNull ??
        <String, dynamic>{};
    final days = _rows(menu['days']);
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        backgroundColor: _cream,
        title: Text(
          _text(context, 'Меню на неделю', 'Апталық мәзір', 'Weekly menu'),
        ),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: _green))
          : RefreshIndicator(
              onRefresh: load,
              color: _green,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  if (error != null)
                    _Notice(
                      text: flowError(context, error!),
                      action: _text(context, 'Повторить', 'Қайталау', 'Retry'),
                      onTap: load,
                    ),
                  if (members.length > 1)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final m in members)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text('${m['firstName']}'),
                                selected: m['id'] == memberId,
                                onSelected: (_) =>
                                    setState(() => memberId = '${m['id']}'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  for (final day in days) ...[
                    _WeekDayRow(
                      day: day,
                      member: member,
                      title: toBeginningOfSentenceCase(
                        DateFormat(
                          'EEEE, d MMMM',
                          locale,
                        ).format(DateTime.parse('${day['serviceDate']}')),
                      ),
                      onReplace: (type, selection) async {
                        final changed = await _chooseReplacement(
                          context,
                          ref,
                          options: _rows(day['options']),
                          member: member,
                          mealType: type,
                          serviceDate: '${day['serviceDate']}',
                          selection: selection,
                        );
                        if (changed && mounted) await load();
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
    );
  }
}

class _WeekDayRow extends StatelessWidget {
  const _WeekDayRow({
    required this.day,
    required this.member,
    required this.title,
    required this.onReplace,
  });
  final Map<String, dynamic> day;
  final Map<String, dynamic> member;
  final String title;
  final Future<void> Function(String type, Map<String, dynamic>? selection)
  onReplace;

  @override
  Widget build(BuildContext context) {
    final open = day['changesOpen'] == true;
    final skipped = [
      'SKIPPED',
      'PAUSED',
      'CANCELLED',
    ].contains(day['serviceDayStatus']);
    final selections = _rows(day['selections'])
        .where((s) => s['memberId'] == member['id'])
        .toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: _ink,
                  ),
                ),
              ),
              if (!open && !skipped)
                const JantokIcon(Icons.lock_rounded, size: 16),
            ],
          ),
          const SizedBox(height: 8),
          if (skipped)
            Text(
              _text(
                context,
                'Пропуск или заморозка',
                'Өткізу немесе тоқтату',
                'Skipped or paused',
              ),
              style: const TextStyle(color: JantokColors.muted),
            )
          else
            for (final type in ['BREAKFAST', 'LUNCH', 'DINNER'])
              Builder(
                builder: (context) {
                  final selection = selections
                      .where((s) => s['mealType'] == type)
                      .firstOrNull;
                  final name = selection == null
                      ? '—'
                      : _mealText(context, _map(selection['meal']), 'name');
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: open && selection != null
                        ? () => onReplace(type, selection)
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 78,
                            child: Text(
                              _slot(context, type),
                              style: const TextStyle(
                                color: JantokColors.muted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (open && selection != null)
                            const JantokIcon(
                              Icons.swap_horiz_rounded,
                              size: 18,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
        ],
      ),
    );
  }
}
