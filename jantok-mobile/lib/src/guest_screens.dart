import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'design_system.dart';
import 'legal_links.dart';
import 'mascot.dart';
import 'meal_card.dart';
import 'public_catalog_screen.dart';
import 'ration.dart';
import 'ration_flow.dart';
import 'stage8_app.dart';
import 'texts.dart';

/// Registration starts here and nowhere else.
void buySubscription(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => const LoginScreen(register: true),
      ),
    );

String _buyLabel(BuildContext context) => flowText(
  context,
  'Купить подписку',
  'Жазылым сатып алу',
  'Buy a subscription',
);

void _openRation(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const RationFlow()));

class GuestHomeScreen extends ConsumerWidget {
  const GuestHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasPlan = ref.watch(rationProvider).value?['plan'] != null;
    final width = MediaQuery.sizeOf(context).width;
    // The side bar already carries the logo and the language.
    final sideBar = JantokBreakpoint.hasSideBar(context);
    final wide = width >= 600;
    final title = Theme.of(context).textTheme.titleLarge;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: pagePadding(context, top: 20),
          children: [
            if (!sideBar)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: Row(
                  children: [
                    Expanded(child: JantokWordmark(compact: true)),
                    CompactLanguagePicker(),
                  ],
                ),
              ),
            _Hero(hasPlan: hasPlan, wide: wide),
            const SizedBox(height: 28),
            Text(
              flowText(
                context,
                'Как это работает',
                'Бұл қалай жұмыс істейді',
                'How it works',
              ),
              style: title,
            ),
            const SizedBox(height: 12),
            const _Steps(),
            const SizedBox(height: 28),
            CatalogBuilder(
              builder: (context, catalog) {
                final meals = catalogMeals(catalog);
                final columns = wide ? 4 : 2;
                // A few of each meal type, so the row is not all breakfasts.
                final samples = [
                  for (var i = 0; i < columns; i++)
                    for (final type in ['LUNCH', 'BREAKFAST', 'DINNER'])
                      ?meals
                          .where((meal) => meal['mealType'] == type)
                          .elementAtOrNull(i),
                ].take(columns * 2).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      flowText(context, 'Цены', 'Бағалар', 'Prices'),
                      style: title,
                    ),
                    const SizedBox(height: 12),
                    PriceCards(catalog: catalog),
                    const SizedBox(height: 28),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            flowText(
                              context,
                              'Что в меню',
                              'Мәзірде не бар',
                              'On the menu',
                            ),
                            style: title,
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              MainShell.select(context, ShellTab.menu),
                          child: Text(
                            flowText(
                              context,
                              'Всё меню',
                              'Бүкіл мәзір',
                              'Full menu',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    MealGrid(meals: samples, showSlot: true),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.hasPlan, required this.wide});
  final bool hasPlan, wide;

  @override
  Widget build(BuildContext context) {
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          flowText(
            context,
            'Готовая еда\nна каждый день',
            'Күн сайынға\nдайын ас',
            'Ready meals\nfor every day',
          ),
          style: JantokType.screen.copyWith(
            fontSize: wide ? 38 : 26,
            height: 1.15,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          flowText(
            context,
            'Подберём завтрак, обед и ужин под ваши цели и аллергии. Привозим вечером на следующий день.',
            'Мақсатыңыз бен аллергияңызға сай таңғы, түскі және кешкі ас таңдаймыз. Келесі күнге кешке жеткіземіз.',
            'Breakfast, lunch and dinner matched to your goals and allergies, delivered in the evening for the next day.',
          ),
          style: JantokType.body.copyWith(color: JantokColors.paleInk),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: JantokColors.forest,
                overlayColor: JantokColors.forest,
              ),
              onPressed: () => hasPlan
                  ? MainShell.select(context, ShellTab.ration)
                  : _openRation(context),
              child: Text(
                hasPlan
                    ? flowText(
                        context,
                        'Мой рацион',
                        'Менің рационым',
                        'My plan',
                      )
                    : flowText(
                        context,
                        'Собрать рацион',
                        'Рацион құрастыру',
                        'Build my plan',
                      ),
              ),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white),
                overlayColor: Colors.white,
              ),
              onPressed: () => buySubscription(context),
              child: Text(_buyLabel(context)),
            ),
          ],
        ),
      ],
    );
    return Container(
      padding: EdgeInsets.all(wide ? 36 : 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [JantokColors.forestDeep, JantokColors.forestSoft],
        ),
        borderRadius: BorderRadius.circular(JantokRadius.hero),
      ),
      child: wide
          ? Row(
              children: [
                Expanded(child: words),
                const SizedBox(width: 24),
                const JantokMascot(height: 210, scene: 'chef'),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const JantokMascot(height: 130, scene: 'chef'),
                const SizedBox(height: 12),
                words,
              ],
            ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps();

  @override
  Widget build(BuildContext context) => JantokGrid(
    maxColumns: 3,
    minTileWidth: 200,
    spacing: 12,
    children: [
      for (final (index, step) in const [
        (
          UiText('Соберите рацион', 'Рацион құрастырыңыз', 'Build your plan'),
          UiText(
            'Семь коротких вопросов, без регистрации.',
            'Жеті қысқа сұрақ, тіркелусіз.',
            'Seven short questions, no account needed.',
          ),
        ),
        (
          UiText(
            'Купите подписку',
            'Жазылым сатып алыңыз',
            'Buy a subscription',
          ),
          UiText(
            'Укажите адрес, день начала и оплатите.',
            'Мекенжай мен басталатын күнді көрсетіп, төлеңіз.',
            'Give an address and a start date, then pay.',
          ),
        ),
        (
          UiText(
            'Встречайте доставку',
            'Жеткізуді күтіп алыңыз',
            'Get your food',
          ),
          UiText(
            'Каждый вечер привозим еду на завтра. Блюдо на завтра можно заменить сегодня до 12:00.',
            'Күн сайын кешке ертеңгі асты жеткіземіз. Ертеңгі тағамды бүгін 12:00-ге дейін ауыстыруға болады.',
            'Food for tomorrow comes every evening. Swap a dish for tomorrow until 12:00 today.',
          ),
        ),
      ].indexed)
        JantokSurface(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: JantokColors.sageLight,
                child: Text(
                  '${index + 1}',
                  style: JantokType.action.copyWith(color: JantokColors.forest),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(step.$1.of(context), style: JantokType.action),
                    const SizedBox(height: 4),
                    Text(
                      step.$2.of(context),
                      style: JantokType.body.copyWith(
                        color: JantokColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

/// The plan a guest has put together, or an invitation to do it.
class GuestRationScreen extends ConsumerStatefulWidget {
  const GuestRationScreen({super.key});
  @override
  ConsumerState<GuestRationScreen> createState() => _GuestRationScreenState();
}

class _GuestRationScreenState extends ConsumerState<GuestRationScreen> {
  int day = 0;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  /// Plans start with the next deliverable day; rebuild one that has passed.
  Future<void> refresh() async {
    final draft = await ref.read(rationProvider.future);
    final start = '${(draft?['plan'] as Map?)?['serviceStartDate'] ?? ''}';
    if (start.isEmpty || start.compareTo(astanaToday()) > 0) return;
    try {
      final answers = Map<String, dynamic>.from(draft!['answers'] as Map);
      final plan = await guestPlan(ref.read(apiProvider), answers);
      if (mounted) {
        await ref.read(rationProvider.notifier).save({...draft, 'plan': plan});
      }
    } catch (_) {
      // The older plan is still a fair example.
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(rationProvider).value;
    final plan = draft?['plan'] as Map<String, dynamic>?;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: plan == null ? _invitation(started: draft != null) : _plan(plan),
      ),
    );
  }

  Widget _invitation({required bool started}) => ListView(
    padding: pagePadding(context, maxWidth: 480, top: 40),
    children: [
      const JantokMascot(height: 220, scene: 'food'),
      const SizedBox(height: 20),
      Text(
        flowText(
          context,
          'Соберём ваш рацион',
          'Рационыңызды құрастырайық',
          'Let’s build your plan',
        ),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 8),
      Text(
        flowText(
          context,
          'Семь вопросов о целях, вкусах и аллергиях, и вы увидите меню на неделю. Регистрация не нужна.',
          'Мақсат, талғам және аллергия туралы жеті сұрақтан кейін апталық мәзірді көресіз. Тіркелу қажет емес.',
          'Seven questions about goals, taste and allergies, and you will see a week’s menu. No account needed.',
        ),
        textAlign: TextAlign.center,
        style: JantokType.body.copyWith(color: JantokColors.muted),
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: () => _openRation(context),
        child: Text(
          started
              ? flowText(context, 'Продолжить', 'Жалғастыру', 'Continue')
              : flowText(
                  context,
                  'Собрать рацион',
                  'Рацион құрастыру',
                  'Build my plan',
                ),
        ),
      ),
    ],
  );

  Widget _plan(Map<String, dynamic> plan) {
    final days = (plan['menuProposal'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final current = days.isEmpty
        ? const <String, dynamic>{}
        : days[day.clamp(0, days.length - 1)];
    final meals = (current['meals'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final adult = plan['ageGroup'] == 'AGE_18_PLUS';
    return ListView(
      padding: pagePadding(context, top: 24),
      children: [
        Text(
          flowText(
            context,
            'Ваш рацион готов',
            'Рационыңыз дайын',
            'Your plan is ready',
          ),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          flowText(
            context,
            'Около ${wholeNumber(plan['caloriesKcal'])} ккал в день с учётом ваших ответов.',
            'Жауаптарыңыз бойынша күніне шамамен ${wholeNumber(plan['caloriesKcal'])} ккал.',
            'About ${wholeNumber(plan['caloriesKcal'])} kcal a day, based on your answers.',
          ),
          style: JantokType.body.copyWith(color: JantokColors.muted),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (index, item) in days.indexed)
              ChoiceChip(
                label: Text(shortDate(context, item['date'], 'EEE, d')),
                selected: index == day,
                onSelected: (_) => setState(() => day = index),
              ),
          ],
        ),
        const SizedBox(height: 16),
        MealGrid(meals: meals, showSlot: true, maxColumns: 3),
        const SizedBox(height: 24),
        CatalogBuilder(
          builder: (context, catalog) {
            final prices = catalog['prices'] as Map<String, dynamic>? ?? {};
            return JantokSurface(
              color: JantokColors.goldLight,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    flowText(
                      context,
                      'Подписка на ${catalog['serviceDays'] ?? 30} дней',
                      '${catalog['serviceDays'] ?? 30} күндік жазылым',
                      '${catalog['serviceDays'] ?? 30}-day subscription',
                    ),
                    style: JantokType.action,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatKzt(
                      adult
                          ? prices['adultMonthlyKzt']
                          : prices['teenMonthlyKzt'],
                    ),
                    style: JantokType.screen.copyWith(
                      fontSize: 28,
                      color: JantokColors.forest,
                    ),
                  ),
                  DailyPriceNote(prices: prices, minor: !adult),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      FilledButton(
                        onPressed: () => buySubscription(context),
                        child: Text(_buyLabel(context)),
                      ),
                      TextButton(
                        onPressed: () => _openRation(context),
                        child: Text(
                          flowText(
                            context,
                            'Изменить ответы',
                            'Жауаптарды өзгерту',
                            'Change my answers',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class GuestProfileScreen extends ConsumerWidget {
  const GuestProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final whatsapp = ref.watch(supportWhatsappProvider).value;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: pagePadding(context, maxWidth: JantokWidth.form, top: 24),
          children: [
            Text(
              flowText(context, 'Профиль', 'Профиль', 'Profile'),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            JantokSurface(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const JantokMascot(height: 130),
                  const SizedBox(height: 12),
                  Text(
                    flowText(
                      context,
                      'Вы пока без аккаунта',
                      'Әзірге аккаунтыңыз жоқ',
                      'You have no account yet',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    flowText(
                      context,
                      'Он понадобится только для подписки и доставки.',
                      'Ол тек жазылым мен жеткізу үшін қажет.',
                      'You need one only for a subscription and delivery.',
                    ),
                    textAlign: TextAlign.center,
                    style: JantokType.body.copyWith(color: JantokColors.muted),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => buySubscription(context),
                    child: Text(_buyLabel(context)),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () =>
                        Navigator.of(context, rootNavigator: true).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const LoginScreen(),
                          ),
                        ),
                    child: Text(flowText(context, 'Войти', 'Кіру', 'Sign in')),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const LanguageCard(),
            const SizedBox(height: 16),
            MenuCard(
              items: [
                if (whatsapp != null)
                  MenuItem(
                    Icons.chat_rounded,
                    flowText(
                      context,
                      'Написать в WhatsApp',
                      'WhatsApp-қа жазу',
                      'Write on WhatsApp',
                    ),
                    () => openWhatsappSupport(whatsapp),
                  ),
                for (final page in legalPages.entries)
                  MenuItem(
                    Icons.description_rounded,
                    page.value.of(context),
                    () => openLegal(context, page.key),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
