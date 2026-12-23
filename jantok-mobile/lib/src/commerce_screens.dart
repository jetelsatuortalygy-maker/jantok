import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:jantok/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

import 'addresses_screen.dart';
import 'api.dart';
import 'app.dart' as legacy;
import 'design_system.dart';
import 'mascot.dart';
import 'onboarding_flow.dart' show ConsentTile;
import 'ration.dart' show ageOn;
import 'ration_flow.dart';
import 'stage8_app.dart' as stage;
import 'texts.dart';

String _t(BuildContext c, String ru, String kk, String en) =>
    flowText(c, ru, kk, en);
String _date(dynamic value) => '$value'.split('T').first;
List<Map<String, dynamic>> _rows(dynamic v) =>
    (v is List ? v : <dynamic>[]).whereType<Map<String, dynamic>>().toList();
String _localized(BuildContext c, Map<String, dynamic> value, String base) {
  final suffix = switch (Localizations.localeOf(c).languageCode) {
    'kk' => 'Kk',
    'en' => 'En',
    _ => 'Ru',
  };
  return '${value['$base$suffix'] ?? value['${base}Ru'] ?? value[base] ?? ''}';
}

String _friendly(BuildContext c, Object error) {
  if (error is! ApiException) return flowError(c, error);
  final code = error.code;
  if (code == 'PAYMENT_PROVIDER_NOT_CONFIGURED') {
    return _t(
      c,
      'Онлайн-оплата скоро заработает. Напишите в поддержку, и мы поможем оплатить.',
      'Онлайн төлем жақында іске қосылады. Қолдауға жазыңыз, төлеуге көмектесеміз.',
      'Online payment is coming soon. Write to support and we will help you pay.',
    );
  }
  if (code.contains('UNSAFE') ||
      code.contains('ALLERG') ||
      code.contains('REVIEW')) {
    return _t(
      c,
      'Этот вариант не подходит по ограничениям. Проверьте состав и анкету.',
      'Бұл нұсқа шектеулерге сай емес. Құрам мен сауалнаманы тексеріңіз.',
      'This option conflicts with dietary restrictions. Check the ingredients and profile.',
    );
  }
  if (code.contains('CUTOFF') || code.contains('TOO_EARLY')) {
    return _t(
      c,
      'Изменения на эту дату уже закрыты. Выберите более поздний день.',
      'Бұл күнге өзгеріс енгізу жабылды. Кейінгі күнді таңдаңыз.',
      'Changes for this date are closed. Choose a later day.',
    );
  }
  if (code.contains('BONUS')) {
    return _t(
      c,
      'Баланс бонусов изменился. Обновите расчёт.',
      'Бонус балансы өзгерді. Есепті жаңартыңыз.',
      'The bonus balance changed. Refresh the quote.',
    );
  }
  if (code.contains('STOCK')) {
    return _t(
      c,
      'Столько сейчас нет. Уменьшите количество.',
      'Мұндай мөлшер қазір жоқ. Санын азайтыңыз.',
      'Insufficient stock. Reduce the quantity.',
    );
  }
  if (code.contains('PLAN') || code.contains('MENU')) {
    return _t(
      c,
      'Рацион пора обновить. Проверьте анкету и соберите его заново.',
      'Рационды жаңарту қажет. Сауалнаманы тексеріп, рационды қайта құрастырыңыз.',
      'The plan needs updating. Check your answers and build it again.',
    );
  }
  return flowError(c, error);
}

const _ink = JantokColors.forest;
const _green = JantokColors.forestSoft;
const _peach = JantokColors.peach;
const _blue = JantokColors.sky;

class _Box extends StatelessWidget {
  const _Box({required this.child, this.color = Colors.white});
  final Widget child;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Material(
      color: color,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    ),
  );
}

Widget _heading(String text) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Text(
    text,
    style: const TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: _ink,
    ),
  ),
);
Widget _gap([double n = 12]) => SizedBox(height: n);
Widget _button(String label, VoidCallback? action, {IconData? icon}) =>
    FilledButton.icon(
      onPressed: action,
      icon: JantokIcon(icon ?? Icons.arrow_forward_rounded, size: 19),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: _green,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );

class _CommercePage extends StatelessWidget {
  const _CommercePage({
    required this.title,
    required this.children,
    this.loading = false,
    this.error,
    this.onRetry,
    this.maxWidth = JantokWidth.form,
  });
  final double maxWidth;
  final String title;
  final List<Widget> children;
  final bool loading;
  final Object? error;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      actions: [
        if (onRetry != null)
          IconButton(
            onPressed: loading ? null : onRetry,
            icon: const JantokIcon(Icons.refresh_rounded),
            tooltip: _t(context, 'Обновить', 'Жаңарту', 'Refresh'),
          ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: pagePadding(context, maxWidth: maxWidth, top: 8),
        children: [
          if (loading) const LinearProgressIndicator(minHeight: 2),
          if (error != null)
            _Box(
              color: JantokColors.peach,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_friendly(context, error!)),
                  if (onRetry != null)
                    TextButton(
                      onPressed: loading ? null : onRetry,
                      child: Text(
                        _t(context, 'Повторить', 'Қайталау', 'Retry'),
                      ),
                    ),
                ],
              ),
            ),
          ...children,
        ],
      ),
    ),
  );
}

/// Address, start date and total, then the Pay button.
class SubscriptionCheckoutScreen extends ConsumerStatefulWidget {
  const SubscriptionCheckoutScreen({super.key});
  @override
  ConsumerState<SubscriptionCheckoutScreen> createState() => _CheckoutState();
}

class _CheckoutState extends ConsumerState<SubscriptionCheckoutScreen> {
  Map<String, dynamic> household = {},
      options = {},
      config = {},
      wallet = {},
      payment = {};
  Map<String, dynamic>? quote, paid;
  Map<String, dynamic> prices = {};
  // Payment per day: which days and for how many weeks.
  bool daily = false;
  String rhythm = 'EVERY_OTHER_DAY';
  final weekdays = <int>{};
  int weeks = 1;
  final bonuses = TextEditingController(text: '0');
  final promo = TextEditingController();
  String? addressId, slotId, startDate, checkoutUrl;
  Object? error;
  bool loading = true, agreed = false, requested = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    bonuses.dispose();
    promo.dispose();
    super.dispose();
  }

  Map<String, dynamic>? get member => _rows(household['members']).firstOrNull;

  bool get minor => (ageOn(member?['birthDate'], DateTime.now()) ?? 18) < 18;

  bool get ready =>
      member != null &&
      addressId != null &&
      slotId != null &&
      (!daily || rhythm != 'WEEKDAYS' || weekdays.isNotEmpty);

  /// The first meal day: with picked days it can be later than [startDate].
  String get firstDay => _date(quote?['startDate'] ?? startDate);

  /// Dates of the picked days; empty for the 30-day subscription.
  List<String> get mealDays => [
    for (final day
        in ((quote?['inputSnapshot'] as Map?)?['serviceDates'] as List?) ?? [])
      '$day',
  ];

  String? get paymentLink {
    final link = '${payment['linkUrl'] ?? ''}';
    return link.startsWith('https://') ? link : null;
  }

  Future<void> load() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final api = ref.read(legacy.apiProvider);
      final data = await Future.wait([
        api.call('GET', '/household'),
        api.call('GET', '/subscriptions/options'),
        api.call('GET', '/deliveries/config'),
        api.call('GET', '/loyalty/club'),
        api.call('GET', '/public/catalog?locale=ru', authenticated: false),
      ]);
      if (!mounted) return;
      setState(() {
        household = data[0];
        options = data[1];
        config = data[2];
        wallet = (data[3]['wallet'] as Map<String, dynamic>?) ?? {};
        payment = (data[4]['payment'] as Map<String, dynamic>?) ?? {};
        prices = (data[4]['prices'] as Map<String, dynamic>?) ?? {};
        final earliest = '${options['earliestStartDate']}';
        if (startDate == null || startDate!.compareTo(earliest) < 0) {
          startDate = earliest;
        }
        final addresses = _rows(household['addresses']);
        if (!addresses.any((a) => a['id'] == addressId)) {
          final address =
              addresses.where((a) => a['isDefault'] == true).firstOrNull ??
              addresses.firstOrNull;
          addressId = address?['id']?.toString();
          slotId = address?['deliverySlotId']?.toString();
        }
        final slots = _rows(config['slots']);
        if (!slots.any((slot) => slot['id'] == slotId)) {
          slotId = slots.firstOrNull?['id']?.toString();
        }
        loading = false;
      });
      if (ready) await calculate();
    } catch (caught) {
      if (mounted) {
        setState(() {
          loading = false;
          error = caught;
        });
      }
    }
  }

  void change(VoidCallback mutation, {bool recalculate = true}) {
    setState(() {
      mutation();
      quote = null;
      error = null;
    });
    if (recalculate && ready) calculate();
  }

  Future<void> chooseDate() async {
    final first = DateTime.parse('${options['earliestStartDate']}');
    final picked = await showDatePicker(
      useRootNavigator: false,
      context: context,
      initialDate: DateTime.parse(startDate!),
      firstDate: first,
      lastDate: first.add(const Duration(days: 60)),
    );
    if (picked != null) {
      change(() => startDate = DateFormat('yyyy-MM-dd').format(picked));
    }
  }

  Future<void> openAddresses() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        // The first address needs no list to pick from.
        builder: (_) => _rows(household['addresses']).isEmpty
            ? AddressEditScreen(config: config)
            : const AddressBookScreen(),
      ),
    );
    if (mounted) await load();
  }

  Future<void> calculate() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final api = ref.read(legacy.apiProvider);
      final address = _rows(household['addresses'])
          .firstWhere((a) => a['id'] == addressId);
      if (address['deliverySlotId'] != slotId) {
        address.addAll(
          await api.call(
            'PATCH',
            '/household/addresses/$addressId',
            body: {
              for (final key in [
                'label',
                'streetAddress',
                'apartment',
                'entrance',
                'floor',
                'intercom',
                'deliveryInstructions',
                'landmarks',
                'isDefault',
              ])
                if (address[key] != null) key: address[key],
              'latitude': num.parse('${address['latitude']}'),
              'longitude': num.parse('${address['longitude']}'),
              'version': address['version'] ?? 0,
              'deliverySlotId': slotId,
            },
          ),
        );
      }
      final result = await api.call(
        'POST',
        '/subscriptions/quotes',
        body: {
          'addressId': addressId,
          'startDate': startDate,
          'memberIds': [member!['id']],
          'bonusKzt': int.tryParse(bonuses.text) ?? 0,
          if (daily)
            'schedule': {
              'kind': rhythm,
              if (rhythm == 'WEEKDAYS') 'weekdays': weekdays.toList()..sort(),
              'weeks': weeks,
            },
          if (promo.text.trim().isNotEmpty) 'promoCode': promo.text.trim(),
        },
      );
      if (mounted) {
        setState(() {
          quote = result;
          loading = false;
        });
      }
    } catch (caught) {
      if (mounted) {
        setState(() {
          loading = false;
          error = caught;
        });
      }
    }
  }

  Future<void> pay() async {
    if (!agreed) {
      setState(
        () => error = const UiText(
          'Чтобы оплатить, примите условия оферты.',
          'Төлеу үшін оферта шарттарын қабылдаңыз.',
          'Accept the offer terms to pay.',
        ),
      );
      return;
    }
    final link = paymentLink;
    final online = payment['online'] == true;
    // Browsers block a new tab that opens after waiting for the server.
    if (!online && link != null) {
      unawaited(
        launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication),
      );
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      if (online) {
        await checkout();
      } else {
        await request();
      }
    } catch (caught) {
      if (mounted) setState(() => error = caught);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  /// Repeating the call with the same quote asks the server for the state of
  /// the same payment; it never creates a second one.
  Future<Map<String, dynamic>> submitCheckout() => ref
      .read(legacy.apiProvider)
      .call(
        'POST',
        '/subscriptions/checkout',
        body: {
          'quoteId': quote!['id'],
          'idempotencyKey': 'mobile-checkout-${quote!['id']}',
          'autoRenew': false,
        },
      );

  Future<void> checkout({bool retry = true}) async {
    final result = await submitCheckout();
    if (!mounted) return;
    if (_isPaid(result)) {
      setState(() => paid = result);
      return;
    }
    // The bank closed the previous attempt, so this one needs a new quote.
    if (['CANCELLED', 'FAILED'].contains(result['status']) && retry) {
      await calculate();
      if (mounted && quote != null) await checkout(retry: false);
      return;
    }
    final url = '${result['checkoutUrl'] ?? ''}';
    if (!url.startsWith('https://')) {
      throw const UiText(
        'Банк ещё обрабатывает оплату. Проверьте её через минуту.',
        'Банк төлемді өңдеп жатыр. Бір минуттан кейін тексеріңіз.',
        'The bank is still processing the payment. Check again in a minute.',
      );
    }
    setState(() => checkoutUrl = url);
    await openCheckout();
  }

  Future<void> openCheckout() => launchUrl(
    Uri.parse(checkoutUrl!),
    mode: LaunchMode.externalApplication,
    webOnlyWindowName: '_self',
  );

  /// Without an online provider staff confirm the payment, so they need to
  /// know who is paying for what.
  Future<void> request() async {
    final address = _rows(household['addresses'])
        .firstWhere((a) => a['id'] == addressId);
    final amount = formatKzt(quote!['cashKzt']);
    final picked = mealDays;
    final days = [
      for (final day in picked.isEmpty ? [firstDay] : picked)
        shortDate(context, day),
    ].join(', ');
    await ref
        .read(legacy.apiProvider)
        .call(
          'POST',
          '/support/threads',
          body: {
            'reason': 'OTHER',
            'subject': _t(
              context,
              'Оплата подписки: $amount',
              'Жазылымды төлеу: $amount',
              'Subscription payment: $amount',
            ),
            'body': _t(
              context,
              'Хочу оплатить питание. Сумма: $amount. ${picked.isEmpty ? 'Подписка, начало' : 'Дни питания'}: $days. Адрес: ${address['streetAddress']}. Расчёт: ${quote!['id']}.',
              'Тамақтануды төлегім келеді. Сома: $amount. ${picked.isEmpty ? 'Жазылым, басталуы' : 'Тамақтану күндері'}: $days. Мекенжай: ${address['streetAddress']}. Есеп: ${quote!['id']}.',
              'I want to pay for meals. Amount: $amount. ${picked.isEmpty ? 'Subscription, start' : 'Meal days'}: $days. Address: ${address['streetAddress']}. Quote: ${quote!['id']}.',
            ),
            'clientMessageId': 'payment-${quote!['id']}',
          },
        );
    if (mounted) setState(() => requested = true);
  }

  Future<void> check() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final current = await submitCheckout();
      if (!mounted) return;
      if (_isPaid(current)) {
        setState(() => paid = current);
      } else {
        throw const UiText(
          'Оплата пока не пришла. Обычно это занимает до минуты.',
          'Төлем әзірге түскен жоқ. Әдетте бір минутқа дейін созылады.',
          'The payment has not arrived yet. It usually takes up to a minute.',
        );
      }
    } catch (caught) {
      if (mounted) setState(() => error = caught);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (paid != null) return _paid();
    if (checkoutUrl != null || requested) return _waiting();
    final wide = MediaQuery.sizeOf(context).width >= 860;
    return _CommercePage(
      title: _t(context, 'Подписка', 'Жазылым', 'Subscription'),
      maxWidth: wide ? 1000 : JantokWidth.form,
      loading: loading,
      error: error,
      onRetry: load,
      children: [
        if (household.isNotEmpty && member == null)
          _Box(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _t(
                    context,
                    'Сначала соберите рацион: от возраста зависит цена, от ответов меню.',
                    'Алдымен рацион құрастырыңыз: баға жасқа, мәзір жауаптарға байланысты.',
                    'Build your plan first: the price depends on age and the menu on your answers.',
                  ),
                ),
                _gap(),
                _button(
                  _t(
                    context,
                    'Собрать рацион',
                    'Рацион құрастыру',
                    'Build my plan',
                  ),
                  () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(builder: (_) => const RationFlow()),
                  ),
                ),
              ],
            ),
          )
        else if (household.isNotEmpty && wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(children: [_plan(), _delivery(), _discounts()]),
              ),
              const SizedBox(width: 20),
              Expanded(flex: 5, child: _total()),
            ],
          )
        else if (household.isNotEmpty) ...[
          _plan(),
          _delivery(),
          _discounts(),
          _total(),
        ],
      ],
    );
  }

  /// The 30-day subscription or payment for the days the customer picks.
  Widget _plan() {
    final dailyPrice = prices[minor ? 'minorDailyKzt' : 'adultDailyKzt'];
    if (dailyPrice == null) return const SizedBox.shrink();
    final monthly = prices[minor ? 'teenMonthlyKzt' : 'adultMonthlyKzt'];
    final cycle = options['serviceDaysPerCycle'] ?? 30;
    Widget chips(List<(String, bool, VoidCallback)> items) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (label, selected, select) in items)
          ChoiceChip(
            label: Text(label),
            selected: selected,
            onSelected: loading ? null : (_) => change(select),
          ),
      ],
    );
    // 5 January 2026 is a Monday.
    String weekday(int day) => toBeginningOfSentenceCase(
      shortDate(context, DateTime(2026, 1, 4 + day), 'EEE'),
    );
    return _Box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(_t(context, 'Питание', 'Тамақтану', 'Meals')),
          RadioGroup<bool>(
            groupValue: daily,
            onChanged: (value) {
              if (!loading) change(() => daily = value ?? false);
            },
            child: Column(
              children: [
                for (final (value, title, price) in [
                  (
                    false,
                    _t(
                      context,
                      'Подписка на $cycle дней',
                      '$cycle күндік жазылым',
                      '$cycle-day subscription',
                    ),
                    formatKzt(monthly),
                  ),
                  (
                    true,
                    _t(
                      context,
                      'Выбрать дни',
                      'Күндерді таңдау',
                      'Pick the days',
                    ),
                    _t(
                      context,
                      '${formatKzt(dailyPrice)} за день',
                      'Күніне ${formatKzt(dailyPrice)}',
                      '${formatKzt(dailyPrice)} a day',
                    ),
                  ),
                ])
                  RadioListTile<bool>(
                    value: value,
                    contentPadding: EdgeInsets.zero,
                    title: Text(title),
                    subtitle: Text(price),
                  ),
              ],
            ),
          ),
          if (daily) ...[
            _gap(),
            chips([
              for (final (kind, label) in [
                (
                  'EVERY_OTHER_DAY',
                  _t(context, 'Через день', 'Күнара', 'Every other day'),
                ),
                (
                  'WEEKDAYS',
                  _t(
                    context,
                    'По дням недели',
                    'Апта күндері',
                    'Days of the week',
                  ),
                ),
                (
                  'EVERY_DAY',
                  _t(context, 'Каждый день', 'Күн сайын', 'Every day'),
                ),
              ])
                (label, rhythm == kind, () => rhythm = kind),
            ]),
            if (rhythm == 'WEEKDAYS') ...[
              _gap(16),
              Text(
                _t(context, 'В какие дни', 'Қай күндері', 'On which days'),
                style: JantokType.action,
              ),
              _gap(8),
              chips([
                for (var day = 1; day <= 7; day++)
                  (
                    weekday(day),
                    weekdays.contains(day),
                    () => weekdays.contains(day)
                        ? weekdays.remove(day)
                        : weekdays.add(day),
                  ),
              ]),
            ],
            _gap(16),
            Text(
              _t(context, 'На какой срок', 'Қандай мерзімге', 'For how long'),
              style: JantokType.action,
            ),
            _gap(8),
            chips([
              for (final (count, label) in [
                (1, _t(context, '1 неделя', '1 апта', '1 week')),
                (2, _t(context, '2 недели', '2 апта', '2 weeks')),
                (4, _t(context, '4 недели', '4 апта', '4 weeks')),
              ])
                (label, weeks == count, () => weeks = count),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _delivery() {
    final l = AppLocalizations.of(context);
    final addresses = _rows(household['addresses']);
    final slots = _rows(config['slots']);
    return _Box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(_t(context, 'Доставка', 'Жеткізу', 'Delivery')),
          if (addresses.isEmpty) ...[
            Text(
              _t(
                context,
                'Куда привозить еду? Добавьте адрес в Астане.',
                'Асты қайда жеткіземіз? Астанадағы мекенжайды қосыңыз.',
                'Where should we deliver? Add an address in Astana.',
              ),
            ),
            _gap(),
            _button(
              _t(context, 'Добавить адрес', 'Мекенжай қосу', 'Add an address'),
              loading ? null : openAddresses,
              icon: Icons.add_location_alt_rounded,
            ),
          ] else ...[
            DropdownButtonFormField<String>(
              key: ValueKey('address-$addressId'),
              initialValue: addressId,
              isExpanded: true,
              borderRadius: BorderRadius.circular(16),
              decoration: InputDecoration(
                labelText: _t(context, 'Адрес', 'Мекенжай', 'Address'),
              ),
              items: [
                for (final address in addresses)
                  DropdownMenuItem(
                    value: '${address['id']}',
                    child: Text(
                      '${address['streetAddress']}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: loading
                  ? null
                  : (value) => change(() => addressId = value),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: loading ? null : openAddresses,
                child: Text(
                  _t(
                    context,
                    'Добавить или изменить адрес',
                    'Мекенжай қосу немесе өзгерту',
                    'Add or edit an address',
                  ),
                ),
              ),
            ),
            if (slots.isNotEmpty)
              DropdownButtonFormField<String>(
                key: ValueKey('slot-$slotId'),
                initialValue: slotId,
                isExpanded: true,
                borderRadius: BorderRadius.circular(16),
                decoration: InputDecoration(
                  labelText: _t(
                    context,
                    'Когда привозить',
                    'Қашан жеткізу керек',
                    'When to deliver',
                  ),
                ),
                items: [
                  for (final slot in slots)
                    DropdownMenuItem(
                      value: '${slot['id']}',
                      child: Text(
                        toBeginningOfSentenceCase(
                          stage.deliveryWindowLabel(slot, l),
                        ),
                      ),
                    ),
                ],
                onChanged: loading
                    ? null
                    : (value) => change(() => slotId = value),
              ),
            const SizedBox(height: 8),
          ],
          if (startDate != null)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              leading: const JantokIcon(Icons.calendar_month_rounded),
              title: Text(
                _t(
                  context,
                  'Начинаем ${shortDate(context, firstDay)}',
                  '${shortDate(context, firstDay)} күні бастаймыз',
                  'Starting ${shortDate(context, firstDay)}',
                ),
              ),
              subtitle: Text(
                _t(
                  context,
                  'Первая доставка ${deliveryEvening(context, firstDay)}',
                  'Алғашқы жеткізу ${deliveryEvening(context, firstDay)}',
                  'First delivery ${deliveryEvening(context, firstDay)}',
                ),
              ),
              trailing: const JantokIcon(Icons.edit_rounded, size: 18),
              onTap: loading ? null : chooseDate,
            ),
        ],
      ),
    );
  }

  Widget _discounts() => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Card(
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        title: Text(
          _t(
            context,
            'Промокод и бонусы',
            'Промокод пен бонустар',
            'Promo code and bonuses',
          ),
          style: JantokType.action,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          TextField(
            controller: promo,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: _t(context, 'Промокод', 'Промокод', 'Promo code'),
            ),
            onChanged: (_) => change(() {}, recalculate: false),
          ),
          _gap(),
          TextField(
            controller: bonuses,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: _t(
                context,
                'Списать бонусы, доступно ${wallet['availableKzt'] ?? 0}',
                'Бонус жұмсау, қолжетімді: ${wallet['availableKzt'] ?? 0}',
                'Use bonuses, ${wallet['availableKzt'] ?? 0} available',
              ),
            ),
            onChanged: (_) => change(() {}, recalculate: false),
          ),
        ],
      ),
    ),
  );

  Widget _total() {
    final cash = quote?['cashKzt'];
    final days = options['serviceDaysPerCycle'] ?? 30;
    final picked = mealDays;
    final monthly = prices[minor ? 'teenMonthlyKzt' : 'adultMonthlyKzt'];
    final cheaper =
        picked.isNotEmpty &&
        monthly is num &&
        (num.tryParse('${quote?['subtotalKzt']}') ?? 0) > monthly;
    final deductions = [
      (_t(context, 'Скидка', 'Жеңілдік', 'Discount'), quote?['discountKzt']),
      (_t(context, 'Бонусы', 'Бонустар', 'Bonuses'), quote?['bonusKzt']),
    ];
    return _Box(
      color: JantokColors.goldLight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            !daily
                ? _t(
                    context,
                    'Подписка на $days дней',
                    '$days күндік жазылым',
                    '$days-day subscription',
                  )
                : picked.isEmpty
                ? _t(
                    context,
                    'Питание по дням',
                    'Күндер бойынша тамақтану',
                    'Meals by the day',
                  )
                : _t(
                    context,
                    'Дней питания: ${picked.length}',
                    'Тамақтану күндері: ${picked.length}',
                    'Meal days: ${picked.length}',
                  ),
            style: JantokType.card,
          ),
          const SizedBox(height: 4),
          if (picked.isNotEmpty) ...[
            Text(
              picked.map((day) => shortDate(context, day, 'd MMM')).join(', '),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            daily
                ? _t(
                    context,
                    'Завтрак, обед и ужин на каждый выбранный день. Привозим вечером накануне, доставка включена.',
                    'Әр таңдалған күнге таңғы, түскі және кешкі ас. Алдыңғы күні кешке жеткіземіз, жеткізу кіреді.',
                    'Breakfast, lunch and dinner for every picked day. Delivered the evening before, delivery included.',
                  )
                : _t(
                    context,
                    'Завтрак, обед и ужин каждый день, доставка включена.',
                    'Күн сайын таңғы, түскі және кешкі ас, жеткізу кіреді.',
                    'Breakfast, lunch and dinner every day, delivery included.',
                  ),
            style: JantokType.body.copyWith(color: JantokColors.muted),
          ),
          if (cheaper) ...[
            const SizedBox(height: 8),
            Text(
              _t(
                context,
                'Подписка на $days дней дешевле: ${formatKzt(monthly)}.',
                '$days күндік жазылым арзанырақ: ${formatKzt(monthly)}.',
                'The $days-day subscription costs less: ${formatKzt(monthly)}.',
              ),
              style: JantokType.action,
            ),
          ],
          for (final (label, value) in deductions)
            if ((num.tryParse('$value') ?? 0) > 0) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: Text(label)),
                  Text('−${formatKzt(value)}', style: JantokType.action),
                ],
              ),
            ],
          const SizedBox(height: 12),
          if (cash != null) ...[
            Text(
              formatKzt(cash),
              style: JantokType.screen.copyWith(fontSize: 32, color: _ink),
            ),
            const SizedBox(height: 12),
            ConsentTile(
              value: agreed,
              onChanged: (value) => setState(() => agreed = value),
              parts: const [
                (UiText('Принимаю ', 'Мен ', 'I accept the '), null),
                (
                  UiText(
                    'условия публичной оферты',
                    'жария оферта шарттарын',
                    'public offer terms',
                  ),
                  '/offer/',
                ),
                (UiText('', ' қабылдаймын', ''), null),
              ],
            ),
            const SizedBox(height: 12),
            _button(
              _t(
                context,
                'Оплатить ${formatKzt(cash)}',
                '${formatKzt(cash)} төлеу',
                'Pay ${formatKzt(cash)}',
              ),
              loading ? null : pay,
              icon: Icons.lock_rounded,
            ),
          ] else if (ready)
            _button(
              _t(
                context,
                'Рассчитать стоимость',
                'Бағасын есептеу',
                'Calculate the total',
              ),
              loading ? null : calculate,
            )
          else
            Text(
              addressId != null
                  ? _t(
                      context,
                      'Выберите хотя бы один день недели.',
                      'Аптаның кемінде бір күнін таңдаңыз.',
                      'Pick at least one day of the week.',
                    )
                  : _t(
                      context,
                      'Сумма появится, когда вы укажете адрес.',
                      'Мекенжайды көрсеткенде сома шығады.',
                      'The total appears once you give an address.',
                    ),
              style: JantokType.body.copyWith(color: JantokColors.muted),
            ),
        ],
      ),
    );
  }

  Widget _waiting() {
    final whatsapp = ref.watch(stage.supportWhatsappProvider).value;
    final link = paymentLink;
    return _CommercePage(
      title: _t(context, 'Оплата', 'Төлем', 'Payment'),
      loading: loading,
      error: error,
      children: [
        const JantokMascot(height: 170, scene: 'care'),
        _gap(),
        _Box(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _heading(
                checkoutUrl != null
                    ? _t(
                        context,
                        'Ждём оплату',
                        'Төлемді күтеміз',
                        'Waiting for the payment',
                      )
                    : _t(
                        context,
                        'Заявка принята',
                        'Өтінім қабылданды',
                        'Request received',
                      ),
              ),
              Text(
                checkoutUrl != null
                    ? _t(
                        context,
                        'Завершите оплату на странице банка, затем проверьте её здесь.',
                        'Төлемді банк бетінде аяқтап, осы жерден тексеріңіз.',
                        'Finish the payment on the bank page, then check it here.',
                      )
                    : link != null
                    ? _t(
                        context,
                        'Оплатите ${formatKzt(quote?['cashKzt'])} на открывшейся странице. Мы проверим платёж и включим подписку.',
                        'Ашылған бетте ${formatKzt(quote?['cashKzt'])} төлеңіз. Төлемді тексеріп, жазылымды қосамыз.',
                        'Pay ${formatKzt(quote?['cashKzt'])} on the page that opened. We will check the payment and start the subscription.',
                      )
                    : _t(
                        context,
                        'Онлайн-оплата скоро заработает. Менеджер напишет вам, как оплатить ${formatKzt(quote?['cashKzt'])}, и включит подписку.',
                        'Онлайн төлем жақында іске қосылады. Менеджер ${formatKzt(quote?['cashKzt'])} қалай төлеу керегін жазып, жазылымды қосады.',
                        'Online payment is coming soon. A manager will tell you how to pay ${formatKzt(quote?['cashKzt'])} and start the subscription.',
                      ),
              ),
              _gap(16),
              if (checkoutUrl != null) ...[
                _button(
                  _t(
                    context,
                    'Проверить оплату',
                    'Төлемді тексеру',
                    'Check the payment',
                  ),
                  loading ? null : check,
                  icon: Icons.refresh_rounded,
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: openCheckout,
                  child: Text(
                    _t(
                      context,
                      'Открыть страницу оплаты',
                      'Төлем бетін ашу',
                      'Open the payment page',
                    ),
                  ),
                ),
              ] else if (link != null)
                _button(
                  _t(
                    context,
                    'Открыть страницу оплаты',
                    'Төлем бетін ашу',
                    'Open the payment page',
                  ),
                  () => launchUrl(
                    Uri.parse(link),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              if (whatsapp != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => stage.openWhatsappSupport(whatsapp),
                  icon: const JantokIcon(Icons.chat_rounded),
                  label: Text(AppLocalizations.of(context).whatsappSupport),
                ),
              ],
            ],
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            _t(
              context,
              'Вернуться в профиль',
              'Профильге оралу',
              'Back to the profile',
            ),
          ),
        ),
      ],
    );
  }

  Widget _paid() => _CommercePage(
    title: _t(context, 'Оплачено', 'Төленді', 'Paid'),
    children: [
      const JantokMascot(height: 190, scene: 'ready'),
      _gap(),
      _Box(
        color: JantokColors.sageLight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _heading(
              _t(
                context,
                'Подписка оформлена',
                'Жазылым рәсімделді',
                'You are subscribed',
              ),
            ),
            Text(
              _t(
                context,
                'Дней питания: ${paid?['summary']?['remainingDays'] ?? 30}. Первая доставка ${deliveryEvening(context, firstDay)}.',
                'Тамақтану күндері: ${paid?['summary']?['remainingDays'] ?? 30}. Алғашқы жеткізу ${deliveryEvening(context, firstDay)}.',
                'Meal days: ${paid?['summary']?['remainingDays'] ?? 30}. First delivery ${deliveryEvening(context, firstDay)}.',
              ),
            ),
            if ((num.tryParse('${paid?['cashbackKzt']}') ?? 0) > 0)
              Text(
                _t(
                  context,
                  'Начислили бонусов: ${paid?['cashbackKzt']}',
                  'Есептелген бонус: ${paid?['cashbackKzt']}',
                  'Bonuses earned: ${paid?['cashbackKzt']}',
                ),
              ),
          ],
        ),
      ),
      _button(
        _t(context, 'Открыть календарь', 'Күнтізбені ашу', 'Open the calendar'),
        () => Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => const SubscriptionCalendarScreen(),
          ),
        ),
        icon: Icons.calendar_month_rounded,
      ),
    ],
  );
}

bool _isPaid(Map<String, dynamic> result) =>
    ['ACTIVE', 'PAID', 'CAPTURED'].contains('${result['status']}') ||
    result['paymentStatus'] == 'CAPTURED';

class _PaymentScreen extends StatefulWidget {
  const _PaymentScreen({
    required this.amount,
    required this.subtitle,
    required this.execute,
  });
  final num amount;
  final String subtitle;
  final Future<Map<String, dynamic>> Function() execute;
  @override
  State<_PaymentScreen> createState() => _PaymentState();
}

class _PaymentState extends State<_PaymentScreen> {
  bool busy = false;
  Object? error;
  Future<void> pay() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.execute();
      if (!mounted) return;
      final url = '${result['checkoutUrl'] ?? ''}';
      if (_isPaid(result)) {
        Navigator.pop(context, result);
      } else {
        if (url.startsWith('https://')) {
          await launchUrl(
            Uri.parse(url),
            mode: LaunchMode.externalApplication,
            webOnlyWindowName: '_self',
          );
          if (!mounted) return;
        }
        setState(
          () => error = const UiText(
            'Ждём подтверждения оплаты. Нажмите «Оплатить» ещё раз: проверим тот же платёж, второй раз деньги не спишутся.',
            'Төлемнің расталуын күтудеміз. «Төлеу» батырмасын қайта басыңыз: сол төлемді тексереміз, ақша екінші рет алынбайды.',
            'Waiting for confirmation. Press Pay again to check the same payment; you will not be charged twice.',
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: _CommercePage(
      title: _t(context, 'Оплата заказа', 'Тапсырысты төлеу', 'Payment'),
      loading: busy,
      error: error,
      children: [
        _Box(
          color: _peach,
          child: Column(
            children: [
              const JantokIcon(
                Icons.account_balance_wallet_rounded,
                size: 56,
                color: _green,
              ),
              _gap(20),
              Text(_t(context, 'К оплате', 'Төлеуге', 'To pay')),
              Text(
                formatKzt(widget.amount),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              _gap(),
              Text(widget.subtitle, textAlign: TextAlign.center),
            ],
          ),
        ),
        _button(
          _t(context, 'Оплатить', 'Төлеу', 'Pay'),
          busy ? null : pay,
          icon: Icons.lock_rounded,
        ),
      ],
    ),
  );
}

class AddonsCatalogScreen extends ConsumerStatefulWidget {
  const AddonsCatalogScreen({super.key});
  @override
  ConsumerState<AddonsCatalogScreen> createState() => _AddonsState();
}

class _AddonsState extends ConsumerState<AddonsCatalogScreen> {
  List<Map<String, dynamic>> items = [];
  Map<String, dynamic> subscription = {}, wallet = {};
  bool loading = true;
  Object? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final api = ref.read(legacy.apiProvider);
      final data = await Future.wait<dynamic>([
        api.callList('GET', '/loyalty/addons'),
        api
            .callObject('GET', '/subscriptions/current')
            .then(
              (value) =>
                  value is Map<String, dynamic> ? value : <String, dynamic>{},
            ),
        api.call('GET', '/loyalty/club'),
      ]);
      if (!mounted) return;
      setState(() {
        items = _rows(data[0]);
        subscription = data[1] as Map<String, dynamic>;
        wallet = (data[2]['wallet'] as Map<String, dynamic>?) ?? {};
        loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = e;
        });
      }
    }
  }

  Future<void> select(Map<String, dynamic> item) async {
    final participants = _rows(subscription['participants'])
        .where((p) => p['memberId'] != null)
        .toList();
    final days = _rows(subscription['serviceDays'])
        .where((d) => d['status'] == 'PLANNED')
        .toList();
    if (participants.isEmpty || days.isEmpty) {
      setState(
        () => error = const UiText(
          'Сначала оформите подписку с доступными днями питания.',
          'Алдымен тамақтану күндері бар жазылымды рәсімдеңіз.',
          'First activate a subscription with available meal days.',
        ),
      );
      return;
    }
    final choice = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddonChoice(
        item: item,
        participants: participants,
        days: days,
        availableBonuses: (wallet['availableKzt'] as num?)?.toInt() ?? 0,
      ),
    );
    if (choice == null || !mounted) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final api = ref.read(legacy.apiProvider);
      final recurring = choice['recurring'] == true;
      final chosenDates = days
          .map((d) => _date(d['serviceDate']))
          .where((d) => d.compareTo('${choice['date']}') >= 0)
          .toList();
      final participant = participants.firstWhere(
        (p) => p['id'] == choice['participantId'],
      );
      Map<String, dynamic>? quote;
      final quantity = choice['quantity'] as int;
      final requestedBonus = choice['bonuses'] as int;
      final operationKey =
          'mobile-recurring-${DateTime.now().microsecondsSinceEpoch}';
      num cash;
      if (recurring) {
        quote = await api.call(
          'POST',
          '/loyalty/addons/recurring-quote',
          body: {
            'subscriptionId': subscription['id'],
            'participantId': choice['participantId'],
            'addonId': item['id'],
            'quantityPerDay': quantity,
            'serviceDates': chosenDates,
            'bonusKzt': requestedBonus,
            'idempotencyKey': operationKey,
          },
        );
        cash = quote['cashKzt'] as num;
      } else {
        quote = await api.call(
          'POST',
          '/subscriptions/${subscription['id']}/standalone-addon-quotes',
          body: {
            'memberId': participant['memberId'],
            'addonId': item['id'],
            'serviceDate': choice['date'],
            'quantity': quantity,
            'bonusKzt': requestedBonus,
          },
        );
        cash = quote['cashKzt'] as num;
      }
      if (!mounted) return;
      setState(() => loading = false);
      final paid = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (_) => _PaymentScreen(
            amount: cash,
            subtitle:
                '${_localized(context, item, 'name')} × $quantity${recurring ? ' · ${chosenDates.length} ${_t(context, 'дней', 'күн', 'days')}' : ''}',
            execute: () => recurring
                ? api.call(
                    'POST',
                    '/payments/addons/recurring',
                    body: {
                      'subscriptionId': subscription['id'],
                      'participantId': choice['participantId'],
                      'addonId': item['id'],
                      'quantityPerDay': quantity,
                      'serviceDates': chosenDates,
                      'bonusKzt': quote!['bonusKzt'],
                      'expectedCashKzt': quote['cashKzt'],
                      'expectedTotalKzt': quote['totalKzt'],
                      'idempotencyKey': operationKey,
                    },
                  )
                : api.call(
                    'POST',
                    '/subscriptions/${subscription['id']}/change-checkout',
                    body: {
                      'quoteId': quote!['id'],
                      'idempotencyKey': 'mobile-addon-${quote['id']}',
                    },
                  ),
          ),
        ),
      );
      if (!mounted) return;
      if (paid != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _t(
                context,
                'Покупка оплачена и добавлена в доставку',
                'Сатып алу төленіп, жеткізуге қосылды',
                'Paid and added to your delivery',
              ),
            ),
          ),
        );
        await load();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => _CommercePage(
    title: _t(
      context,
      'К вашему рациону',
      'Рационыңызға қосымша',
      'A little extra',
    ),
    maxWidth: JantokWidth.page,
    loading: loading,
    error: error,
    onRetry: load,
    children: [
      _Box(
        color: _peach,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _heading(
              _t(
                context,
                'Вкусные дополнения',
                'Дәмді қосымшалар',
                'Something delicious',
              ),
            ),
            Text(
              _t(
                context,
                'Молоко, фрукты и перекусы вместе с вашей доставкой. Проверим их по вашим аллергиям.',
                'Сүт, жемістер және тіскебасарлар жеткізуіңізбен бірге келеді. Аллергияңыз бойынша тексереміз.',
                'Milk, fruit and snacks with your delivery. We check them against your allergies.',
              ),
            ),
          ],
        ),
      ),
      if (subscription.isEmpty && !loading)
        _button(
          _t(
            context,
            'Оформить питание',
            'Тамақтануды рәсімдеу',
            'Choose a meal plan',
          ),
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const SubscriptionCheckoutScreen(),
            ),
          ).then((_) => load()),
        ),
      JantokGrid(
        minTileWidth: 280,
        maxColumns: 3,
        runSpacing: 0,
        children: [
          for (final item in items)
            _Box(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item['photoUrl'] != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.network(
                        '${item['photoUrl']}',
                        height: 170,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, e, st) => Container(
                          height: 120,
                          color: _peach,
                          child: const Center(
                            child: JantokIcon(
                              Icons.restaurant_rounded,
                              size: 42,
                              color: _green,
                            ),
                          ),
                        ),
                      ),
                    ),
                  _gap(),
                  _heading(_localized(context, item, 'name')),
                  if (_localized(context, item, 'description').isNotEmpty)
                    Text(_localized(context, item, 'description')),
                  _gap(),
                  if (_localized(context, item, 'composition').isNotEmpty)
                    Text(
                      '${_t(context, 'Состав', 'Құрамы', 'Ingredients')}: ${_localized(context, item, 'composition')}',
                      style: const TextStyle(
                        color: JantokColors.muted,
                        fontSize: 14,
                      ),
                    ),
                  _gap(),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          formatKzt(item['priceKzt']),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      FilledButton(
                        onPressed:
                            loading || (item['stockUnits'] as num? ?? 0) <= 0
                            ? null
                            : () => select(item),
                        child: Text(
                          (item['stockUnits'] as num? ?? 0) > 0
                              ? _t(context, 'Добавить', 'Қосу', 'Add')
                              : _t(
                                  context,
                                  'Нет в наличии',
                                  'Қолда жоқ',
                                  'Out of stock',
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
      if (items.isEmpty && !loading)
        _Box(
          child: Text(
            _t(
              context,
              'Каталог сейчас пуст. Обновите его чуть позже.',
              'Каталог қазір бос. Кейінірек жаңартыңыз.',
              'The catalog is empty. Please refresh later.',
            ),
          ),
        ),
    ],
  );
}

class _AddonChoice extends StatefulWidget {
  const _AddonChoice({
    required this.item,
    required this.participants,
    required this.days,
    required this.availableBonuses,
  });
  final Map<String, dynamic> item;
  final List<Map<String, dynamic>> participants, days;
  final int availableBonuses;
  @override
  State<_AddonChoice> createState() => _AddonChoiceState();
}

class _AddonChoiceState extends State<_AddonChoice> {
  String? participantId;
  late String date;
  int quantity = 1;
  bool recurring = false;
  final bonuses = TextEditingController(text: '0');
  @override
  void initState() {
    super.initState();
    date = _date(widget.days.first['serviceDate']);
    // One account is one person.
    participantId = '${widget.participants.first['id']}';
  }

  @override
  void dispose() {
    bonuses.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = recurring
        ? widget.days
              .where((d) => _date(d['serviceDate']).compareTo(date) >= 0)
              .length
        : 1;
    final total =
        (num.tryParse(
              '${recurring ? (widget.item['recurringPriceKzt'] ?? widget.item['priceKzt']) : widget.item['priceKzt']}',
            ) ??
            0) *
        quantity *
        count;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        8,
        22,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _heading(_localized(context, widget.item, 'name')),
            DropdownButtonFormField<String>(
              initialValue: date,
              borderRadius: BorderRadius.circular(16),
              decoration: InputDecoration(
                labelText: _t(
                  context,
                  'На какой день',
                  'Қай күнге',
                  'For which day',
                ),
              ),
              items: widget.days
                  .map(
                    (d) => DropdownMenuItem(
                      value: _date(d['serviceDate']),
                      child: Text(shortDate(context, d['serviceDate'])),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => date = v!),
            ),
            _gap(),
            Row(
              children: [
                Expanded(
                  child: Text(_t(context, 'Количество', 'Саны', 'Quantity')),
                ),
                IconButton(
                  onPressed: quantity > 1
                      ? () => setState(() => quantity--)
                      : null,
                  icon: const JantokIcon(Icons.remove_circle_rounded),
                ),
                Text(
                  '$quantity',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 24,
                  ),
                ),
                IconButton(
                  onPressed: quantity < 20
                      ? () => setState(() => quantity++)
                      : null,
                  icon: const JantokIcon(Icons.add_circle_rounded),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              value: recurring,
              onChanged: (v) => setState(() => recurring = v),
              title: Text(
                _t(
                  context,
                  'Каждый оставшийся день',
                  'Әр қалған күн',
                  'Every remaining day',
                ),
              ),
              subtitle: Text(
                _t(
                  context,
                  'Начиная с выбранной даты',
                  'Таңдалған күннен бастап',
                  'Starting from the selected date',
                ),
              ),
            ),
            TextField(
              controller: bonuses,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: _t(
                  context,
                  'Списать бонусы',
                  'Бонустарды жұмсау',
                  'Use bonuses',
                ),
                helperText: _t(
                  context,
                  'Доступно ${formatKzt(widget.availableBonuses)}',
                  'Қолжетімді ${formatKzt(widget.availableBonuses)}',
                  'Available ${formatKzt(widget.availableBonuses)}',
                ),
              ),
            ),
            _gap(),
            Text(
              '${_t(context, 'Стоимость', 'Бағасы', 'Total')}: ${formatKzt(total)} · $count ${_t(context, 'доставок', 'жеткізу', 'deliveries')}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            _gap(),
            _button(
              _t(context, 'Продолжить', 'Жалғастыру', 'Continue'),
              participantId == null
                  ? null
                  : () => Navigator.pop(context, {
                      'participantId': participantId,
                      'date': date,
                      'quantity': quantity,
                      'recurring': recurring,
                      'bonuses': (int.tryParse(bonuses.text) ?? 0)
                          .clamp(0, widget.availableBonuses)
                          .clamp(0, total.toInt()),
                    }),
            ),
          ],
        ),
      ),
    );
  }
}

class SubscriptionCalendarScreen extends ConsumerStatefulWidget {
  const SubscriptionCalendarScreen({super.key});
  @override
  ConsumerState<SubscriptionCalendarScreen> createState() =>
      _SubscriptionState();
}

class _SubscriptionState extends ConsumerState<SubscriptionCalendarScreen>
    with WidgetsBindingObserver {
  Map<String, dynamic> subscription = {}, options = {};
  bool loading = true, busy = false;
  Object? error;
  Timer? timer;
  final Map<String, String> keys = {};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
    timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && !busy && ModalRoute.of(context)?.isCurrent == true) {
        load(quiet: true);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) load(quiet: true);
  }

  Future<void> load({bool quiet = false}) async {
    if (!quiet && mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final api = ref.read(legacy.apiProvider);
      final data = await Future.wait([
        api
            .callObject('GET', '/subscriptions/current')
            .then(
              (value) =>
                  value is Map<String, dynamic> ? value : <String, dynamic>{},
            ),
        api.call('GET', '/subscriptions/options'),
      ]);
      if (mounted) {
        setState(() {
          subscription = data[0];
          options = data[1];
          loading = false;
          if (!quiet) error = null;
        });
      }
    } catch (e) {
      if (mounted && !quiet) {
        setState(() {
          loading = false;
          error = e;
        });
      }
    }
  }

  Future<void> action(
    String name,
    String endpoint,
    Map<String, dynamic> body,
  ) async {
    if (busy || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    final key = keys.putIfAbsent(
      name,
      () => '$name-${DateTime.now().microsecondsSinceEpoch}',
    );
    try {
      await ref
          .read(legacy.apiProvider)
          .call('POST', endpoint, body: {...body, 'idempotencyKey': key});
      keys.remove(name);
      await load(quiet: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _t(
                context,
                'Изменения сохранены',
                'Өзгерістер сақталды',
                'Changes saved',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> skip(Map<String, dynamic> day) async {
    final yes = await showDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          _t(
            c,
            'Перенести день?',
            'Күнді ауыстыру керек пе?',
            'Skip this day?',
          ),
        ),
        content: Text(
          _t(
            c,
            'Оплаченный день сохранится и перенесётся в конец подписки. Для разовых дополнений предложим перенос или возврат.',
            'Төленген күн сақталып, жазылым соңына ауысады. Бір реттік қосымшаларды ауыстыруды немесе қайтаруды ұсынамыз.',
            'Your paid day moves to the end of the plan. One-off extras will need a move or refund decision.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(_t(c, 'Отмена', 'Бас тарту', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(_t(c, 'Перенести', 'Ауыстыру', 'Move')),
          ),
        ],
      ),
    );
    if (yes == true) {
      await action(
        'skip-${day['id']}',
        '/subscriptions/${subscription['id']}/skip',
        {'serviceDate': _date(day['serviceDate'])},
      );
    }
  }

  Future<void> pause() async {
    final earliest = DateTime.parse('${options['earliestStartDate']}');
    final range = await showDateRangePicker(
      useRootNavigator: false,
      context: context,
      firstDate: earliest,
      lastDate: earliest.add(const Duration(days: 90)),
      helpText: _t(context, 'Период паузы', 'Үзіліс кезеңі', 'Pause dates'),
    );
    if (range == null) return;
    final a = DateFormat('yyyy-MM-dd').format(range.start),
        b = DateFormat('yyyy-MM-dd').format(range.end);
    await action('pause-$a-$b', '/subscriptions/${subscription['id']}/pauses', {
      'startDate': a,
      'endDate': b,
    });
  }

  Future<void> resume() async {
    final earliest = DateTime.parse('${options['earliestStartDate']}');
    final picked = await showDatePicker(
      useRootNavigator: false,
      context: context,
      initialDate: earliest,
      firstDate: earliest,
      lastDate: earliest.add(const Duration(days: 90)),
      helpText: _t(
        context,
        'Возобновить с даты',
        'Қай күннен жалғастыру',
        'Resume from',
      ),
    );
    if (picked != null) {
      final day = DateFormat('yyyy-MM-dd').format(picked);
      await action(
        'resume-$day',
        '/subscriptions/${subscription['id']}/resume',
        {'resumeDate': day},
      );
    }
  }

  Future<void> resolve(Map<String, dynamic> item, bool refund) async {
    String? chosen;
    if (!refund) {
      final days = _rows(subscription['serviceDays'])
          .where((d) => d['status'] == 'PLANNED')
          .toList();
      chosen = await showDialog<String>(
        useRootNavigator: false,
        context: context,
        builder: (c) => SimpleDialog(
          title: Text(
            _t(
              c,
              'Выберите доставку',
              'Жеткізуді таңдаңыз',
              'Choose a delivery',
            ),
          ),
          children: days
              .map(
                (d) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(c, _date(d['serviceDate'])),
                  child: Text(shortDate(c, d['serviceDate'])),
                ),
              )
              .toList(),
        ),
      );
      if (chosen == null) return;
    } else {
      final yes = await showDialog<bool>(
        useRootNavigator: false,
        context: context,
        builder: (c) => AlertDialog(
          title: Text(
            _t(
              c,
              'Вернуть дополнение?',
              'Қосымшаны қайтару керек пе?',
              'Refund this extra?',
            ),
          ),
          content: Text(
            _t(
              c,
              'Покупка будет отменена, использованные бонусы вернутся. Начисленные за покупку бонусы будут пересчитаны.',
              'Сатып алу жойылып, жұмсалған бонустар қайтарылады. Осы сатып алу үшін берілген бонустар қайта есептеледі.',
              'The purchase will be cancelled and spent bonuses restored. Cashback from this purchase will be reversed.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(_t(c, 'Отмена', 'Бас тарту', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(_t(c, 'Вернуть', 'Қайтару', 'Refund')),
            ),
          ],
        ),
      );
      if (yes != true) return;
    }
    await action(
      'resolve-${item['id']}-${refund ? 'refund' : chosen}',
      '/subscriptions/${subscription['id']}/addons/${item['id']}/resolve',
      {'action': refund ? 'REFUND' : 'MOVE', 'serviceDate': ?chosen},
    );
  }

  String status(String code) => switch (code) {
    'DELIVERED' => _t(context, 'Доставлено', 'Жеткізілді', 'Delivered'),
    'SKIPPED' => _t(context, 'Перенесён', 'Ауыстырылды', 'Moved'),
    'PAUSED' => _t(context, 'Пауза', 'Үзіліс', 'Paused'),
    'CANCELLED' => _t(context, 'Отменён', 'Бас тартылды', 'Cancelled'),
    'FAILED_HELD' => _t(
      context,
      'Нужно уточнение',
      'Нақтылау қажет',
      'Needs review',
    ),
    'DISPATCHED' => _t(context, 'В пути', 'Жолда', 'On the way'),
    _ => _t(context, 'Запланирован', 'Жоспарланған', 'Scheduled'),
  };
  @override
  Widget build(BuildContext context) {
    final summary = (subscription['summary'] as Map<String, dynamic>?) ?? {};
    final days = _rows(subscription['serviceDays']);
    final pending = _rows(subscription['standaloneAddonOrders'])
        .where((a) => a['status'] == 'AWAITING_DECISION');
    final futurePauses = _rows(subscription['pauses']).where(
      (p) =>
          p['cancelledAt'] == null &&
          _date(p['endDate'])
                  .compareTo(DateFormat('yyyy-MM-dd').format(DateTime.now())) >=
              0,
    );
    return _CommercePage(
      title: _t(context, 'Моя подписка', 'Менің жазылымым', 'My subscription'),
      maxWidth: JantokWidth.page,
      loading: loading || busy,
      error: error,
      onRetry: () => load(),
      children: [
        if (subscription.isEmpty && !loading) ...[
          _Box(
            color: _peach,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _heading(
                  _t(
                    context,
                    'Ваше питание начинается здесь',
                    'Тамақтануыңыз осы жерден басталады',
                    'Your meal plan starts here',
                  ),
                ),
                Text(
                  _t(
                    context,
                    'Подберите рацион и выберите первую доставку.',
                    'Рационды таңдап, алғашқы жеткізу күнін белгілеңіз.',
                    'Find your meal plan and choose the first delivery.',
                  ),
                ),
              ],
            ),
          ),
          _button(
            _t(
              context,
              'Оформить питание',
              'Тамақтануды рәсімдеу',
              'Choose a meal plan',
            ),
            () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const SubscriptionCheckoutScreen(),
              ),
            ).then((_) => load()),
          ),
        ],
        if (subscription.isNotEmpty) ...[
          _Box(
            color: _peach,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t(
                    context,
                    'Осталось дней питания',
                    'Тамақтану күндері қалды',
                    'Meal days remaining',
                  ),
                ),
                Text(
                  '${summary['remainingDays'] ?? 0}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
                Text(
                  '${_t(context, 'Оплачено', 'Төленді', 'Paid')}: ${summary['paidDays'] ?? 30} · ${_t(context, 'Доставлено', 'Жеткізілді', 'Delivered')}: ${summary['deliveredDays'] ?? 0}',
                ),
                _gap(),
                Text(
                  _t(
                    context,
                    'До ${shortDate(context, summary['currentEndDate'] ?? subscription['currentEndDate'])}',
                    'Соңғы күні: ${shortDate(context, summary['currentEndDate'] ?? subscription['currentEndDate'])}',
                    'Until ${shortDate(context, summary['currentEndDate'] ?? subscription['currentEndDate'])}',
                  ),
                ),
              ],
            ),
          ),
          _Box(
            color: _blue,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _heading(
                  _t(
                    context,
                    'Ближайшая доставка',
                    'Келесі жеткізу',
                    'Next delivery',
                  ),
                ),
                Text(
                  summary['nextServiceDate'] == null
                      ? '—'
                      : toBeginningOfSentenceCase(
                          deliveryEvening(
                            context,
                            _date(summary['nextServiceDate']),
                          ),
                        ),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (summary['isPaused'] == true)
                  Text(
                    _t(
                      context,
                      'Сейчас подписка на паузе',
                      'Жазылым қазір үзілісте',
                      'Your subscription is paused',
                    ),
                  ),
                _gap(),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: busy ? null : pause,
                      icon: const JantokIcon(Icons.pause_circle_rounded),
                      label: Text(
                        _t(context, 'Приостановить', 'Үзіліс жасау', 'Pause'),
                      ),
                    ),
                    if (futurePauses.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: busy ? null : resume,
                        icon: const JantokIcon(Icons.play_circle_rounded),
                        label: Text(
                          _t(context, 'Возобновить', 'Жалғастыру', 'Resume'),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          ...pending.map(
            (item) => _Box(
              color: JantokColors.goldLight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _heading(
                    _t(
                      context,
                      'Что сделать с дополнением?',
                      'Қосымшамен не істеу керек?',
                      'Choose what happens to your extra',
                    ),
                  ),
                  Text(
                    '${_localized(context, (item['addon'] as Map<String, dynamic>?) ?? {}, 'name')} × ${item['quantity']}',
                  ),
                  Text(
                    _t(
                      context,
                      'День перенесён. Покупка сохранена и ждёт вашего решения.',
                      'Күн ауыстырылды. Сатып алу сақталып, шешіміңізді күтуде.',
                      'The day moved. Your purchase is saved and awaiting your decision.',
                    ),
                  ),
                  _gap(),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton(
                        onPressed: busy ? null : () => resolve(item, false),
                        child: Text(
                          _t(context, 'Перенести', 'Ауыстыру', 'Move'),
                        ),
                      ),
                      TextButton(
                        onPressed: busy ? null : () => resolve(item, true),
                        child: Text(
                          _t(context, 'Вернуть', 'Қайтару', 'Refund'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          _button(
            _t(
              context,
              'Добавить к рациону',
              'Рационға қосу',
              'Add something extra',
            ),
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AddonsCatalogScreen()),
            ).then((_) => load()),
            icon: Icons.add_shopping_cart_rounded,
          ),
          _gap(22),
          _heading(
            _t(
              context,
              'Календарь питания',
              'Тамақтану күнтізбесі',
              'Meal calendar',
            ),
          ),
          JantokGrid(
            minTileWidth: 320,
            maxColumns: 3,
            runSpacing: 0,
            children: [
              for (final day in days)
                _Box(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: day['status'] == 'DELIVERED'
                              ? JantokColors.sageLight
                              : _blue,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: JantokIcon(
                          day['status'] == 'DELIVERED'
                              ? Icons.check_rounded
                              : Icons.restaurant_rounded,
                          color: _green,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              toBeginningOfSentenceCase(
                                shortDate(
                                  context,
                                  day['serviceDate'],
                                  'EEEE, d MMMM',
                                ),
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              status('${day['status']}'),
                              style: const TextStyle(color: JantokColors.muted),
                            ),
                          ],
                        ),
                      ),
                      if (day['status'] == 'PLANNED')
                        IconButton(
                          onPressed: busy ? null : () => skip(day),
                          icon: const JantokIcon(Icons.event_busy_rounded),
                          tooltip: _t(
                            context,
                            'Пропустить день',
                            'Күнді өткізу',
                            'Skip day',
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
