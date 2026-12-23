import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'api.dart';
import 'app.dart';
import 'design_system.dart';
import 'mascot.dart';
import 'orbit_loader.dart';
import 'ration.dart';
import 'stage8_app.dart' show CompactLanguagePicker, MainShell, ShellTab;
import 'texts.dart';

/// Seven short questions that end with a meal plan.
///
/// Works without an account: the answers stay on the device and the plan comes
/// from the public endpoint. With an account everything is saved on the server.
class RationFlow extends ConsumerStatefulWidget {
  const RationFlow({super.key});
  @override
  ConsumerState<RationFlow> createState() => _RationFlowState();
}

class _RationFlowState extends ConsumerState<RationFlow> {
  static const _steps = 7;
  static const _emptyAnswers = <String, dynamic>{
    'birthDate': null,
    'biologicalSex': 'UNSPECIFIED',
    'heightCm': '',
    'weightKg': '',
    'goal': 'MAINTAIN',
    'activityLevelId': null,
    'sportIntensity': 'NONE',
    'sportHoursPerWeek': '0',
    'sportTypeIds': <String>[],
    'dietTypeId': null,
    'portionPreference': 'RECOMMENDED',
    'allergyDeclarationStatus': 'NOT_ANSWERED',
    'allergies': <Map<String, dynamic>>[],
    'notes': '',
  };

  Map<String, dynamic> catalogs = {}, answers = {..._emptyAnswers};
  int step = 0;
  bool loading = true, building = false, signedIn = false;
  Object? error;
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> entries(String key) =>
      (catalogs[key] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      signedIn = await ref
          .read(authProvider.future)
          .catchError((Object _) => false);
      final draft = await ref.read(rationProvider.future);
      final values = await Future.wait([
        api.call('GET', '/catalogs/questionnaire', authenticated: false),
        if (signedIn && draft == null) api.call('GET', '/household'),
      ]);
      if (!mounted) return;
      final member = values.length < 2
          ? null
          : (values[1]['members'] as List? ?? const [])
                .whereType<Map<String, dynamic>>()
                .firstOrNull;
      setState(() {
        catalogs = values.first;
        if (draft != null) {
          answers = {..._emptyAnswers, ...draft['answers'] as Map};
          step = ((draft['step'] as num?)?.toInt() ?? 0).clamp(0, _steps - 1);
        } else if (member != null) {
          answers = _answersOf(member);
        }
        loading = false;
      });
    } catch (caught) {
      if (mounted) {
        setState(() {
          error = caught;
          loading = false;
        });
      }
    }
  }

  Map<String, dynamic> _answersOf(Map<String, dynamic> member) {
    final profile = member['profile'] as Map<String, dynamic>? ?? const {};
    return {
      ..._emptyAnswers,
      for (final key in _emptyAnswers.keys)
        if (profile[key] != null) key: profile[key],
      for (final key in ['heightCm', 'weightKg', 'sportHoursPerWeek'])
        if (profile[key] != null) key: '${profile[key]}',
      'birthDate': '${member['birthDate']}'.split('T').first,
      'sportTypeIds': [
        for (final sport in member['sports'] as List? ?? const [])
          sport['sportTypeId'],
      ],
      'allergies': [
        for (final allergy in member['allergies'] as List? ?? const [])
          if (allergy['allergenId'] != null)
            {'allergenId': allergy['allergenId']}
          else
            {'freeText': allergy['freeText']},
      ],
    };
  }

  Future<void> store() => ref.read(rationProvider.notifier).save({
    'answers': answers,
    'step': step,
  });

  void change(Map<String, dynamic> values) {
    setState(() {
      answers = {...answers, ...values};
      error = null;
    });
    store();
  }

  void go(int target) {
    setState(() {
      step = target;
      error = null;
    });
    store();
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  bool _between(String key, double min, double max) {
    final value = double.tryParse('${answers[key]}'.replaceAll(',', '.'));
    return value != null && value.isFinite && value >= min && value <= max;
  }

  UiText? invalid() => switch (step) {
    0 when answers['birthDate'] == null => const UiText(
      'Укажите дату рождения.',
      'Туған күніңізді көрсетіңіз.',
      'Enter your date of birth.',
    ),
    0 when !_between('heightCm', 30, 260) || !_between('weightKg', 2, 500) =>
      const UiText(
        'Проверьте рост и вес: рост в сантиметрах, вес в килограммах.',
        'Бой мен салмақты тексеріңіз: бой — сантиметрмен, салмақ — килограммен.',
        'Check your height in centimetres and weight in kilograms.',
      ),
    2 when answers['activityLevelId'] == null => const UiText(
      'Выберите, насколько активен ваш день.',
      'Күніңіз қаншалықты белсенді екенін таңдаңыз.',
      'Choose how active your day is.',
    ),
    2
        when answers['sportIntensity'] != 'NONE' &&
            !_between('sportHoursPerWeek', 0, 168) =>
      const UiText(
        'Укажите часы тренировок в неделю: от 0 до 168.',
        'Аптадағы жаттығу сағатын көрсетіңіз: 0–168.',
        'Enter training hours per week, from 0 to 168.',
      ),
    3 when answers['dietTypeId'] == null => const UiText(
      'Выберите тип питания.',
      'Тамақтану түрін таңдаңыз.',
      'Choose a diet.',
    ),
    4 when answers['allergyDeclarationStatus'] == 'NOT_ANSWERED' =>
      const UiText(
        'Отметьте аллергены или «Аллергий нет».',
        'Аллергендерді белгілеңіз немесе «Аллергия жоқ» дегенді таңдаңыз.',
        'Mark your allergens or choose “No allergies”.',
      ),
    _ => null,
  };

  Future<void> next() async {
    FocusScope.of(context).unfocus();
    final problem = invalid();
    if (problem != null) {
      setState(() => error = problem);
      return;
    }
    if (step < _steps - 1) {
      go(step + 1);
      return;
    }
    setState(() {
      building = true;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final ration = ref.read(rationProvider.notifier);
      // The plan is usually ready at once; hold the screen long enough to read.
      final pause = Future<void>.delayed(
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 2200),
      );
      if (signedIn) {
        await accountPlan(api, answers);
        await pause;
        await ration.clear();
      } else {
        final plan = await guestPlan(api, answers);
        await pause;
        await ration.save({'answers': answers, 'step': step, 'plan': plan});
      }
      if (!mounted) return;
      if (!MainShell.select(
        context,
        signedIn ? ShellTab.menu : ShellTab.ration,
      )) {
        Navigator.of(context).pop(true);
      }
    } catch (caught) {
      if (!mounted) return;
      final review =
          caught is ApiException && caught.code == 'ALLERGY_REVIEW_REQUIRED';
      setState(() {
        building = false;
        error = review && !signedIn
            ? const UiText(
                'Описанную аллергию проверит специалист. Зарегистрируйтесь в профиле: мы сохраним ответы и подберём безопасное меню.',
                'Сипатталған аллергияны маман тексереді. Профильде тіркеліңіз: жауаптарыңызды сақтап, қауіпсіз мәзір таңдаймыз.',
                'A specialist will review the allergy you described. Register in the profile: we will keep your answers and choose a safe menu.',
              )
            : caught;
      });
    }
  }

  void back() {
    if (step > 0) {
      go(step - 1);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (building) return const _Building();
    final wide = MediaQuery.sizeOf(context).width >= JantokBreakpoint.tablet;
    return PopScope(
      canPop: step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: back,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const JantokIcon(Icons.chevron_left_rounded),
          ),
          title: Text(
            flowText(
              context,
              'Шаг ${step + 1} из $_steps',
              '$_steps қадамның ${step + 1}-сі',
              'Step ${step + 1} of $_steps',
            ),
            style: JantokType.action.copyWith(color: JantokColors.muted),
          ),
          actions: const [CompactLanguagePicker(), SizedBox(width: 8)],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(6),
            child: Padding(
              padding: pagePadding(context, maxWidth: 760, top: 0, bottom: 0),
              child: LinearProgressIndicator(
                value: (step + 1) / _steps,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
                backgroundColor: JantokColors.sageLight,
                color: JantokColors.progressGreen,
              ),
            ),
          ),
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : catalogs.isEmpty
            ? AsyncStateView(
                loading: false,
                error: error,
                onRetry: load,
                child: const SizedBox.shrink(),
              )
            : Column(
                children: [
                  Expanded(
                    child: ListView(
                      key: ValueKey('ration-step-$step'),
                      controller: scroll,
                      padding: pagePadding(context, maxWidth: 760, top: 12),
                      children: [
                        JantokMascot(
                          height: wide ? 190 : 140,
                          scene: const [
                            'measure',
                            'goal',
                            'active',
                            'chef',
                            'care',
                            'food',
                            'ready',
                          ][step],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          question(),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 20),
                        body(),
                      ],
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: pagePadding(
                        context,
                        maxWidth: 760,
                        top: 8,
                        bottom: 16,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (error != null) ...[
                            ErrorNote(error!),
                            const SizedBox(height: 12),
                          ],
                          FilledButton(
                            onPressed: next,
                            child: Text(
                              step == _steps - 1
                                  ? flowText(
                                      context,
                                      'Собрать рацион',
                                      'Рацион құрастыру',
                                      'Build my plan',
                                    )
                                  : flowText(
                                      context,
                                      'Продолжить',
                                      'Жалғастыру',
                                      'Continue',
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  String question() => switch (step) {
    0 => flowText(
      context,
      'Немного о вас',
      'Өзіңіз туралы',
      'A little about you',
    ),
    1 => flowText(
      context,
      'Какая у вас цель?',
      'Мақсатыңыз қандай?',
      'What is your goal?',
    ),
    2 => flowText(
      context,
      'Насколько активен ваш день?',
      'Күніңіз қаншалықты белсенді?',
      'How active is your day?',
    ),
    3 => flowText(
      context,
      'Какое питание вам подходит?',
      'Сізге қандай тамақтану түрі сай келеді?',
      'What diet suits you?',
    ),
    4 => flowText(
      context,
      'Есть ли аллергии?',
      'Аллергияңыз бар ма?',
      'Any food allergies?',
    ),
    5 => flowText(
      context,
      'Какую порцию предпочитаете?',
      'Қандай порцияны қалайсыз?',
      'How big a portion do you like?',
    ),
    _ => flowText(
      context,
      'Всё верно?',
      'Бәрі дұрыс па?',
      'Does this look right?',
    ),
  };

  Widget body() => switch (step) {
    0 => _about(),
    1 => _goals(),
    2 => _activity(),
    3 => _choices([
      for (final diet in entries('dietTypes'))
        ChoiceTile(
          label: catalogText(context, diet),
          food: dietFood('${diet['code']}'),
          selected: answers['dietTypeId'] == diet['id'],
          onTap: () => change({'dietTypeId': diet['id']}),
        ),
    ]),
    4 => _allergies(),
    5 => _choices([
      for (final portion in portionTexts.keys)
        ChoiceTile(
          label: portionTexts[portion]!.of(context),
          food: portion == 'RECOMMENDED' ? 'sparkle' : 'rice',
          foodSize: switch (portion) {
            'SMALL' => 34,
            'STANDARD' => 46,
            _ => 58,
          },
          selected: answers['portionPreference'] == portion,
          onTap: () => change({'portionPreference': portion}),
        ),
    ]),
    _ => _summary(),
  };

  Widget _choices(List<Widget> children) => JantokGrid(
    minTileWidth: 150,
    minColumns: 2,
    spacing: 12,
    children: children,
  );

  Widget _input(
    String key,
    String label, {
    TextInputType? keyboard,
    int maxLines = 1,
  }) => TextFormField(
    key: ValueKey('answer-$key'),
    initialValue: '${answers[key] ?? ''}',
    keyboardType: keyboard,
    maxLines: maxLines,
    minLines: 1,
    onChanged: (value) => change({key: value}),
    decoration: InputDecoration(labelText: label),
  );

  static const _number = TextInputType.numberWithOptions(decimal: true);

  Widget _about() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Material(
        color: JantokColors.cream,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(JantokRadius.field),
          side: const BorderSide(color: Color(0xFF75877D)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: _chooseBirthDate,
          leading: const JantokIcon(Icons.cake_rounded),
          title: Text(
            answers['birthDate'] == null
                ? flowText(
                    context,
                    'Дата рождения',
                    'Туған күні',
                    'Date of birth',
                  )
                : shortDate(context, answers['birthDate'], 'd MMMM y'),
          ),
          subtitle: answers['birthDate'] == null
              ? null
              : Text(
                  flowText(
                    context,
                    'Дата рождения',
                    'Туған күні',
                    'Date of birth',
                  ),
                ),
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _input(
              'heightCm',
              flowText(context, 'Рост, см', 'Бойы, см', 'Height, cm'),
              keyboard: _number,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _input(
              'weightKg',
              flowText(context, 'Вес, кг', 'Салмағы, кг', 'Weight, kg'),
              keyboard: _number,
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      Text(flowText(context, 'Пол', 'Жынысы', 'Sex'), style: JantokType.action),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final sex in const {
            'FEMALE': UiText('Женский', 'Әйел', 'Female'),
            'MALE': UiText('Мужской', 'Ер', 'Male'),
            'UNSPECIFIED': UiText(
              'Не указывать',
              'Көрсетпеу',
              'Prefer not to say',
            ),
          }.entries)
            ChoiceChip(
              label: Text(sex.value.of(context)),
              selected: answers['biologicalSex'] == sex.key,
              onSelected: (_) => change({'biologicalSex': sex.key}),
            ),
        ],
      ),
    ],
  );

  Future<void> _chooseBirthDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      useRootNavigator: false,
      context: context,
      initialDate:
          DateTime.tryParse('${answers['birthDate']}') ?? DateTime(1995),
      firstDate: DateTime(1920),
      lastDate: today,
      initialDatePickerMode: DatePickerMode.year,
      helpText: flowText(
        context,
        'Дата рождения',
        'Туған күні',
        'Date of birth',
      ),
    );
    if (picked != null) {
      change({'birthDate': DateFormat('yyyy-MM-dd').format(picked)});
    }
  }

  static const _goalFoods = {
    'MAINTAIN': 'scales',
    'LOSE_WEIGHT': 'apple',
    'GAIN_WEIGHT': 'avocado',
    'SPORT': 'muscle',
  };

  Widget _goals() => _choices([
    for (final goal in goalTexts.entries)
      ChoiceTile(
        label: goal.value.$1.of(context),
        detail: goal.value.$2.of(context),
        food: _goalFoods[goal.key]!,
        selected: answers['goal'] == goal.key,
        onTap: () => change({'goal': goal.key}),
      ),
  ]);

  Widget _activity() {
    const foods = ['couch', 'walking', 'running', 'muscle'];
    final levels = entries('activityLevels');
    final trains = answers['sportIntensity'] != 'NONE';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _choices([
          for (final (index, level) in levels.indexed)
            ChoiceTile(
              label: catalogText(context, level),
              food: foods[index.clamp(0, foods.length - 1)],
              selected: answers['activityLevelId'] == level['id'],
              onTap: () => change({'activityLevelId': level['id']}),
            ),
        ]),
        const SizedBox(height: 24),
        Text(
          flowText(context, 'Тренировки', 'Жаттығулар', 'Training'),
          style: JantokType.action,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final intensity in const {
              'NONE': UiText('Нет', 'Жоқ', 'None'),
              'LIGHT': UiText('Лёгкие', 'Жеңіл', 'Light'),
              'MODERATE': UiText('Умеренные', 'Орташа', 'Moderate'),
              'HIGH': UiText('Интенсивные', 'Қарқынды', 'Intense'),
            }.entries)
              ChoiceChip(
                label: Text(intensity.value.of(context)),
                selected: answers['sportIntensity'] == intensity.key,
                onSelected: (_) => change({
                  'sportIntensity': intensity.key,
                  if (intensity.key == 'NONE') ...{
                    'sportHoursPerWeek': '0',
                    'sportTypeIds': <String>[],
                  },
                }),
              ),
          ],
        ),
        if (trains) ...[
          const SizedBox(height: 16),
          _input(
            'sportHoursPerWeek',
            flowText(
              context,
              'Часов в неделю',
              'Аптасына сағат',
              'Hours per week',
            ),
            keyboard: _number,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sport in entries('sportTypes'))
                FilterChip(
                  label: Text(catalogText(context, sport)),
                  selected: (answers['sportTypeIds'] as List).contains(
                    sport['id'],
                  ),
                  onSelected: (selected) => change({
                    'sportTypeIds': [
                      for (final id in answers['sportTypeIds'] as List)
                        if (id != sport['id']) id,
                      if (selected) sport['id'],
                    ],
                  }),
                ),
            ],
          ),
        ],
      ],
    );
  }

  List<Map<String, dynamic>> get _chosenAllergies => [
    for (final item in answers['allergies'] as List)
      Map<String, dynamic>.from(item as Map),
  ];

  void _setAllergies(List<Map<String, dynamic>> values) => change({
    'allergies': values,
    'allergyDeclarationStatus': values.isEmpty ? 'NOT_ANSWERED' : 'DECLARED',
  });

  Widget _allergies() {
    final chosen = _chosenAllergies;
    final ids = {for (final item in chosen) item['allergenId']};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _choices([
          ChoiceTile(
            label: flowText(
              context,
              'Аллергий нет',
              'Аллергия жоқ',
              'No allergies',
            ),
            food: 'none',
            selected: answers['allergyDeclarationStatus'] == 'NONE',
            onTap: () => change({
              'allergies': <Map<String, dynamic>>[],
              'allergyDeclarationStatus': 'NONE',
            }),
          ),
          for (final allergen in entries('allergens'))
            ChoiceTile(
              label: catalogText(context, allergen),
              food: allergenFood('${allergen['code']}'),
              selected: ids.contains(allergen['id']),
              onTap: () => _setAllergies([
                for (final item in chosen)
                  if (item['allergenId'] != allergen['id']) item,
                if (!ids.contains(allergen['id']))
                  {'allergenId': allergen['id']},
              ]),
            ),
        ]),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in chosen)
              if (item['freeText'] != null)
                InputChip(
                  label: Text(
                    '${item['freeText']} · ${flowText(context, 'проверит специалист', 'маман тексереді', 'specialist review')}',
                  ),
                  onDeleted: () => _setAllergies([
                    for (final other in chosen)
                      if (other['freeText'] != item['freeText']) other,
                  ]),
                ),
          ],
        ),
        OutlinedButton.icon(
          onPressed: _findAllergy,
          icon: const JantokIcon(Icons.search_rounded),
          label: Text(
            flowText(
              context,
              'Другая аллергия',
              'Басқа аллергия',
              'Another allergy',
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _findAllergy() async {
    final additions = await showModalBottomSheet<List<Map<String, dynamic>>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AllergySearch(),
    );
    if (additions == null || !mounted) return;
    final next = _chosenAllergies;
    for (final item in additions) {
      final known = next.any(
        (other) => item['allergenId'] != null
            ? other['allergenId'] == item['allergenId']
            : '${other['freeText']}'.toLowerCase() ==
                  '${item['freeText']}'.toLowerCase(),
      );
      if (!known) next.add(item);
    }
    _setAllergies(next);
  }

  Widget _summary() {
    String named(String catalog, Object? id) {
      final item = entries(catalog).where((x) => x['id'] == id).firstOrNull;
      return item == null ? '—' : catalogText(context, item);
    }

    final sizes = flowText(
      context,
      '${answers['heightCm']} см · ${answers['weightKg']} кг',
      '${answers['heightCm']} см · ${answers['weightKg']} кг',
      '${answers['heightCm']} cm · ${answers['weightKg']} kg',
    );
    final allergies = answers['allergyDeclarationStatus'] == 'NONE'
        ? flowText(context, 'Нет', 'Жоқ', 'None')
        : [
            for (final item in _chosenAllergies)
              item['freeText'] ?? named('allergens', item['allergenId']),
          ].join(', ');
    final rows = [
      (
        const UiText('О вас', 'Өзіңіз туралы', 'About you'),
        '${shortDate(context, answers['birthDate'], 'd MMM y')} · $sizes',
      ),
      (
        const UiText('Цель', 'Мақсат', 'Goal'),
        goalTexts[answers['goal']]!.$1.of(context),
      ),
      (
        const UiText('Активность', 'Белсенділік', 'Activity'),
        named('activityLevels', answers['activityLevelId']),
      ),
      (
        const UiText('Питание', 'Тамақтану', 'Diet'),
        named('dietTypes', answers['dietTypeId']),
      ),
      (const UiText('Аллергии', 'Аллергия', 'Allergies'), allergies),
      (
        const UiText('Порция', 'Порция', 'Portion'),
        portionTexts[answers['portionPreference']]!.of(context),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (index, row) in rows.indexed)
                ListTile(
                  onTap: () => go(index),
                  title: Text(
                    row.$1.of(context),
                    style: JantokType.caption.copyWith(
                      color: JantokColors.muted,
                    ),
                  ),
                  subtitle: Text(
                    row.$2,
                    style: JantokType.action.copyWith(color: JantokColors.ink),
                  ),
                  trailing: const JantokIcon(Icons.edit_rounded, size: 18),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _input(
          'notes',
          flowText(
            context,
            'Что ещё учесть? Необязательно',
            'Тағы нені ескерейік? Міндетті емес',
            'Anything else? Optional',
          ),
          maxLines: 3,
        ),
      ],
    );
  }
}

const goalTexts = {
  'MAINTAIN': (
    UiText('Держать вес', 'Салмақты сақтау', 'Keep my weight'),
    UiText('Сбалансированное', 'Теңгерімді мәзір', 'Balanced menu'),
  ),
  'LOSE_WEIGHT': (
    UiText('Снизить вес', 'Салмақ тастау', 'Lose weight'),
    UiText('Лёгкое', 'Жеңіл мәзір', 'Light menu'),
  ),
  'GAIN_WEIGHT': (
    UiText('Набрать вес', 'Салмақ қосу', 'Gain weight'),
    UiText('Сытное', 'Тойымды мәзір', 'Hearty menu'),
  ),
  'SPORT': (
    UiText('Спорт и сила', 'Спорт және күш', 'Sport and strength'),
    UiText('Больше белка', 'Ақуызы көбірек', 'More protein'),
  ),
};

const portionTexts = {
  'RECOMMENDED': UiText(
    'Подобрать автоматически',
    'Автоматты таңдау',
    'Choose for me',
  ),
  'SMALL': UiText('Небольшая', 'Шағын', 'Small'),
  'STANDARD': UiText('Обычная', 'Әдеттегі', 'Regular'),
  'LARGE': UiText('Большая', 'Үлкен', 'Large'),
};

class _Building extends StatelessWidget {
  const _Building();
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const OrbitLoader(),
                const SizedBox(height: 32),
                Text(
                  flowText(
                    context,
                    'Собираем ваш рацион',
                    'Рационыңызды құрастырып жатырмыз',
                    'Putting your plan together',
                  ),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  flowText(
                    context,
                    'Проверяем состав и считаем калории',
                    'Құрамын тексеріп, калориясын есептейміз',
                    'Checking ingredients and counting calories',
                  ),
                  textAlign: TextAlign.center,
                  style: JantokType.body.copyWith(color: JantokColors.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Large selectable card with a picture.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.label,
    required this.food,
    required this.selected,
    required this.onTap,
    this.detail,
    this.foodSize = 52,
  });
  final String label, food;
  final String? detail;
  final double foodSize;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: selected ? JantokColors.sageLight : JantokColors.cream,
        borderRadius: BorderRadius.circular(JantokRadius.card),
        border: Border.all(
          color: selected ? JantokColors.forestSoft : JantokColors.border,
          width: 2,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: JantokTapTarget(
          // The border sits outside, so the inner corner is tighter.
          borderRadius: BorderRadius.circular(JantokRadius.card - 2),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            child: Column(
              children: [
                SizedBox(
                  height: 60,
                  child: Center(child: FoodIcon(food, size: foodSize)),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: JantokType.action.copyWith(
                    fontSize: 14,
                    color: JantokColors.ink,
                  ),
                ),
                if (detail != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    detail!,
                    textAlign: TextAlign.center,
                    style: JantokType.caption.copyWith(
                      color: JantokColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Error text that follows the app language.
class ErrorNote extends StatelessWidget {
  const ErrorNote(this.error, {super.key});
  final Object error;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: JantokColors.peach,
        borderRadius: BorderRadius.circular(JantokRadius.field),
      ),
      child: Text(
        flowError(context, error),
        style: JantokType.body.copyWith(color: JantokColors.danger),
      ),
    ),
  );
}

/// Finds a known allergen by name in any of the three languages, or keeps the
/// description for a specialist.
class _AllergySearch extends ConsumerStatefulWidget {
  const _AllergySearch();
  @override
  ConsumerState<_AllergySearch> createState() => _AllergySearchState();
}

class _AllergySearchState extends ConsumerState<_AllergySearch> {
  final text = TextEditingController();
  List<Map<String, dynamic>> found = [], segments = [];
  final selected = <String>{};
  bool searching = false;
  Object? error;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> search() async {
    final query = text.text.trim();
    if (query.isEmpty) return;
    setState(() {
      searching = true;
      error = null;
    });
    try {
      final data = await ref
          .read(apiProvider)
          .call(
            'GET',
            '/catalogs/allergy-search?q=${Uri.encodeQueryComponent(query)}',
            authenticated: false,
          );
      if (!mounted || text.text.trim() != query) return;
      setState(() {
        found = (data['matches'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        segments = (data['segments'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        selected
          ..clear()
          ..addAll(found.map((item) => '${item['id']}'));
        if (found.isEmpty) {
          error = const UiText(
            'В списке такого нет. Сохраните описание, его проверит специалист.',
            'Тізімде мұндай жоқ. Сипаттаманы сақтаңыз, оны маман тексереді.',
            'Not in the list. Save the description for a specialist to review.',
          );
        }
      });
    } catch (caught) {
      if (mounted) setState(() => error = caught);
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  /// Chosen allergens plus every part of the text they do not explain.
  void apply() {
    final codes = {
      for (final item in found)
        if (selected.contains('${item['id']}')) item['code'],
    };
    Navigator.pop(context, <Map<String, dynamic>>[
      for (final id in selected) {'allergenId': id},
      for (final segment in segments)
        if (!(segment['codes'] as List? ?? const []).any(codes.contains) &&
            '${segment['text'] ?? ''}'.trim().isNotEmpty)
          {'freeText': '${segment['text']}'.trim()},
    ]);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      24,
      24,
      24,
      MediaQuery.viewInsetsOf(context).bottom + 24,
    ),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            flowText(
              context,
              'На что ещё аллергия?',
              'Тағы неге аллергияңыз бар?',
              'What else are you allergic to?',
            ),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: text,
            autofocus: true,
            maxLength: 200,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => search(),
            onChanged: (_) => setState(() {
              found = [];
              segments = [];
              selected.clear();
              error = null;
            }),
            decoration: InputDecoration(
              hintText: flowText(
                context,
                'Например: молоко, личи',
                'Мысалы: сүт, личи',
                'For example: milk, lychee',
              ),
            ),
          ),
          if (error != null) ...[ErrorNote(error!), const SizedBox(height: 12)],
          for (final item in found)
            CheckboxListTile(
              value: selected.contains('${item['id']}'),
              secondary: FoodIcon(allergenFood('${item['code']}'), size: 36),
              title: Text(catalogText(context, item)),
              onChanged: (value) => setState(
                () => value == true
                    ? selected.add('${item['id']}')
                    : selected.remove('${item['id']}'),
              ),
            ),
          const SizedBox(height: 8),
          if (found.isEmpty)
            FilledButton(
              onPressed: searching || text.text.trim().isEmpty ? null : search,
              child: Text(flowText(context, 'Найти', 'Іздеу', 'Search')),
            )
          else
            FilledButton(
              onPressed: selected.isEmpty ? null : apply,
              child: Text(flowText(context, 'Добавить', 'Қосу', 'Add')),
            ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: text.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, [
                    {'freeText': text.text.trim()},
                  ]),
            child: Text(
              flowText(
                context,
                'Сохранить описание для специалиста',
                'Сипаттаманы маманға сақтау',
                'Save the description for a specialist',
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
