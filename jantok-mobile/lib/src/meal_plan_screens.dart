import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'app.dart' as legacy;
import 'design_system.dart';
import 'mascot.dart';
import 'meal_card.dart';
import 'public_catalog_screen.dart';
import 'ration_flow.dart';
import 'stage8_app.dart' as stage;
import 'texts.dart';

const _cream = JantokColors.ivory;
const _peach = JantokColors.peach;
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

String _number(Object? value) {
  final n = num.tryParse('$value');
  if (n == null) return '—';
  return n == n.round() ? '${n.round()}' : n.toStringAsFixed(1);
}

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
  String? selectedDate;
  int request = 0;

  /// One account is one person.
  Map<String, dynamic> get member =>
      _rows(household['members']).firstOrNull ?? <String, dynamic>{};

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
                '${d['serviceDate']}'
                        .substring(0, 10)
                        .compareTo(astanaToday()) >=
                    0 &&
                d['status'] == 'PLANNED',
          )
          .toList();
      final requestedDate =
          from ??
          selectedDate ??
          (upcoming.isNotEmpty
              ? '${upcoming.first['serviceDate']}'.substring(0, 10)
              : astanaToday());
      final result = await api.call('GET', '/menu?from=$requestedDate');
      if (!mounted || request != currentRequest) return;
      final days = _rows(result['days']);
      final withPlan = days
          .where((day) => _rows(day['selections']).isNotEmpty)
          .firstOrNull;
      setState(() {
        household = house;
        subscription = sub;
        menu = result;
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

  bool get _planned =>
      _map(member['profile'])['questionnaireCompletedAt'] != null ||
      _rows(menu['days']).any((day) => _rows(day['selections']).isNotEmpty);

  @override
  Widget build(BuildContext context) {
    // Without a plan the menu tab shows every dish, as it does for guests.
    if (!widget.home && !loading && error == null && !_planned) {
      return const PublicMenuScreen();
    }
    final wide = MediaQuery.sizeOf(context).width >= 600;
    final sideBar = JantokBreakpoint.hasSideBar(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: pagePadding(context, top: 20),
                  children: [
                    if (!sideBar)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: Row(
                          children: [
                            const Expanded(
                              child: JantokWordmark(compact: true),
                            ),
                            const stage.CompactLanguagePicker(),
                            IconButton(
                              onPressed: () =>
                                  open(const stage.SupportScreen()),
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
                      ),
                    if (error != null) ...[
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
                      const SizedBox(height: 16),
                    ],
                    if (widget.home) ..._home(wide),
                    if (_planned) ..._day(),
                    if (widget.home && subscription.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _shortcuts(),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  List<Widget> _home(bool wide) {
    final lead = subscription.isEmpty
        ? stage.SubscriptionCard(
            member: member.isEmpty ? null : member,
            subscription: null,
            onOpen: open,
          )
        : _TomorrowCard(
            days: _rows(menu['days']),
            onChange: (date) => open(
              PersonalizedMenuScreen(initialDate: DateTime.tryParse(date)),
            ),
            onWeek: () => open(const WeeklyPlanScreen()),
          );
    final next = subscription.isEmpty
        ? null
        : _nextPlannedDay(_rows(menu['days']));
    return [
      Text(
        _text(
          context,
          'Ваш день со вкусом',
          'Күніңіз дәмді өтсін',
          'A delicious day ahead',
        ),
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 16),
      if (wide)
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(flex: 3, child: lead),
            const SizedBox(width: 24),
            const Expanded(
              flex: 2,
              child: JantokMascot(height: 220, scene: 'chef'),
            ),
          ],
        )
      else
        lead,
      if (next != null) ...[
        const SizedBox(height: 16),
        Card(
          margin: EdgeInsets.zero,
          color: JantokColors.sky,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 8,
            ),
            leading: const JantokIcon(
              Icons.local_shipping_rounded,
              size: 30,
              color: JantokColors.forest,
            ),
            title: Text(
              _text(
                context,
                'Ближайшая доставка',
                'Келесі жеткізу',
                'Next delivery',
              ),
            ),
            subtitle: Text(
              toBeginningOfSentenceCase(
                deliveryEvening(context, '${next['serviceDate']}'),
              ),
            ),
            trailing: const JantokIcon(Icons.chevron_right_rounded),
            onTap: () =>
                stage.MainShell.select(context, stage.ShellTab.delivery),
          ),
        ),
      ],
      const SizedBox(height: 28),
    ];
  }

  List<Widget> _day() {
    final locale = Localizations.localeOf(context).languageCode;
    final days = _rows(menu['days']);
    final day =
        days.where((d) => d['serviceDate'] == selectedDate).firstOrNull ??
        days.firstOrNull ??
        <String, dynamic>{};
    final serviceDate = '${day['serviceDate']}';
    final selections = _rows(day['selections'])
        .where((s) => s['memberId'] == member['id'])
        .toList();
    final options = _rows(day['options']);
    final skipped = [
      'SKIPPED',
      'PAUSED',
      'CANCELLED',
    ].contains(day['serviceDayStatus']);
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              _text(context, 'Ваш рацион', 'Сіздің рационыңыз', 'Your meals'),
              style: widget.home
                  ? Theme.of(context).textTheme.titleLarge
                  : Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          IconButton(
            onPressed: () => open(const WeeklyPlanScreen()),
            tooltip: _text(context, 'Вся неделя', 'Бүкіл апта', 'Whole week'),
            icon: const JantokIcon(Icons.grid_view_rounded),
          ),
          IconButton(
            onPressed: chooseDate,
            tooltip: _text(
              context,
              'Выбрать дату',
              'Күнді таңдау',
              'Choose a date',
            ),
            icon: const JantokIcon(Icons.calendar_month_rounded),
          ),
        ],
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 76,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: days.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final date = DateTime.tryParse('${days[i]['serviceDate']}');
            final active = days[i]['serviceDate'] == day['serviceDate'];
            return Material(
              color: active ? _green : JantokColors.cream,
              borderRadius: BorderRadius.circular(20),
              child: JantokTapTarget(
                onTap: () =>
                    setState(() => selectedDate = '${days[i]['serviceDate']}'),
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  width: 60,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        date == null
                            ? '—'
                            : DateFormat('EEE', locale).format(date),
                        style: JantokType.caption.copyWith(
                          color: active ? Colors.white : JantokColors.muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        date == null ? '—' : '${date.day}',
                        style: JantokType.section.copyWith(
                          color: active ? Colors.white : _ink,
                        ),
                      ),
                    ],
                  ),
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
            'Питание этого дня перенесено в конец подписки.',
            'Бұл күннің тамағы жазылым соңына ауыстырылды.',
            'Meals for this day were moved to the end of the subscription.',
          ),
          action: _text(context, 'Календарь', 'Күнтізбе', 'Calendar'),
          onTap: () => open(const stage.SubscriptionScreen()),
        )
      else if (selections.isEmpty)
        _Notice(
          text: _text(
            context,
            'На этот день меню ещё не собрано.',
            'Бұл күнге мәзір әлі құрастырылмаған.',
            'There is no menu for this day yet.',
          ),
          action: _text(
            context,
            'Собрать рацион',
            'Рацион құрастыру',
            'Build my plan',
          ),
          onTap: () => open(const RationFlow()),
        )
      else ...[
        _DailyTotals(selections: selections),
        const SizedBox(height: 16),
        JantokGrid(
          minTileWidth: 250,
          maxColumns: 3,
          children: [
            for (final type in ['BREAKFAST', 'LUNCH', 'DINNER'])
              for (final selection
                  in selections.where((s) => s['mealType'] == type).take(1))
                _mealCard(selection, options, serviceDate),
          ],
        ),
      ],
    ];
  }

  Widget _mealCard(
    Map<String, dynamic> selection,
    List<Map<String, dynamic>> options,
    String serviceDate,
  ) {
    final type = '${selection['mealType']}';
    final option =
        options
            .where(
              (o) =>
                  o['mealId'] == selection['mealId'] && o['mealType'] == type,
            )
            .firstOrNull ??
        {
          'meal': selection['meal'],
          'mealType': type,
          'mealId': selection['mealId'],
          'memberSafety': <Map<String, dynamic>>[],
        };
    return MealCard(
      meal: MealView.of(context, {
        ..._map(option['meal']),
        'mealType': type,
        'nutrition': selection['nutritionSnapshot'],
      }),
      showSlot: true,
      note: selection['status'] == 'SAFE'
          ? null
          : _text(
              context,
              'Ваши ответы изменились, проверьте блюдо',
              'Жауаптарыңыз өзгерді, тағамды тексеріңіз',
              'Your answers changed, check this dish',
            ),
      onTap: () => open(
        PersonalizedMealDetailsScreen(
          option: option,
          member: member,
          serviceDate: serviceDate,
          selection: selection,
        ),
      ),
      footer: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () async {
              final changed = await _chooseReplacement(
                context,
                ref,
                options: options,
                member: member,
                mealType: type,
                serviceDate: serviceDate,
                selection: selection,
              );
              if (changed && mounted) await load();
            },
            icon: const JantokIcon(Icons.swap_horiz_rounded, size: 18),
            label: Text(_text(context, 'Заменить', 'Ауыстыру', 'Replace')),
          ),
        ),
      ),
    );
  }

  Widget _shortcuts() => JantokGrid(
    minColumns: 2,
    maxColumns: 2,
    spacing: 12,
    children: [
      _ShortcutCard(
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
      _ShortcutCard(
        color: _lavender,
        icon: Icons.star_rounded,
        title: 'Jantok Club',
        onTap: () => open(const stage.ClubDashboardScreen()),
      ),
    ],
  );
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
                    wholeNumber(total(item.$1)),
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
                        child: MealPhoto(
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
      appBar: AppBar(
        title: Text(mealSlot(context, '${widget.option['mealType']}')),
      ),
      body: ListView(
        padding: pagePadding(context, maxWidth: JantokWidth.form, top: 4),
        children: [
          AspectRatio(
            aspectRatio: 1.2,
            child: MealPhoto(
              url: '${meal['photoUrl'] ?? ''}',
              radius: JantokRadius.card,
            ),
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
            _text(context, 'Аллергены', 'Аллергендер', 'Allergens'),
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
                'Известных аллергенов в составе нет.',
                'Құрамында белгілі аллергендер жоқ.',
                'No known allergens in the ingredients.',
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
                      'Подходит вам по аллергиям и типу питания.',
                      'Аллергияңыз бен тамақтану түріңізге сай келеді.',
                      'Suits your allergies and diet.',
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

/// The first planned service date from today on: what the person eats next.
Map<String, dynamic>? _nextPlannedDay(List<Map<String, dynamic>> days) => days
    .where(
      (d) =>
          '${d['serviceDate']}'.compareTo(astanaToday()) > 0 &&
          (d['serviceDayStatus'] == null ||
              d['serviceDayStatus'] == 'PLANNED') &&
          _rows(d['selections']).isNotEmpty,
    )
    .firstOrNull;

class _TomorrowCard extends StatelessWidget {
  const _TomorrowCard({
    required this.days,
    required this.onChange,
    required this.onWeek,
  });
  final List<Map<String, dynamic>> days;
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
    final tomorrow = DateTime.parse(astanaToday()).add(const Duration(days: 1));
    final isTomorrow = DateFormat('yyyy-MM-dd').format(tomorrow) == serviceDate;
    final title = isTomorrow
        ? _text(context, 'Завтра у вас', 'Ертең сізде', 'Tomorrow you have')
        : toBeginningOfSentenceCase(
            DateFormat('EEEE, d MMMM', locale).format(date),
          );
    final arrives = deliveryEvening(context, serviceDate);
    final subtitle = _text(
      context,
      'Привезём $arrives',
      '${toBeginningOfSentenceCase(arrives)} жеткіземіз',
      'Delivered $arrives',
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
                      mealSlot(context, type),
                      style: const TextStyle(
                        color: JantokColors.muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      _mealName(context, selections, type),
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

String _mealName(
  BuildContext context,
  List<Map<String, dynamic>> selections,
  String type,
) {
  final selection = selections.where((s) => s['mealType'] == type).firstOrNull;
  return selection == null
      ? '—'
      : _mealText(context, _map(selection['meal']), 'name');
}

/// Seven days × three meals ; tap a meal to replace it
/// while changes for that day are still open.
class WeeklyPlanScreen extends ConsumerStatefulWidget {
  const WeeklyPlanScreen({super.key});
  @override
  ConsumerState<WeeklyPlanScreen> createState() => _WeeklyPlanScreenState();
}

class _WeeklyPlanScreenState extends ConsumerState<WeeklyPlanScreen> {
  Map<String, dynamic> household = {}, menu = {};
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
          .format(DateTime.parse(astanaToday()).add(const Duration(days: 1)));
      final values = await Future.wait([
        api.call('GET', '/household'),
        api.call('GET', '/menu?from=$tomorrow'),
      ]);
      if (!mounted) return;
      setState(() {
        household = values[0];
        menu = values[1];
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
    final member =
        _rows(household['members']).firstOrNull ?? <String, dynamic>{};
    final days = _rows(menu['days']);
    return Scaffold(
      appBar: AppBar(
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
                padding: pagePadding(context, maxWidth: 760, top: 8),
                children: [
                  if (error != null)
                    _Notice(
                      text: flowError(context, error!),
                      action: _text(context, 'Повторить', 'Қайталау', 'Retry'),
                      onTap: load,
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 78,
                            child: Text(
                              mealSlot(context, type),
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
