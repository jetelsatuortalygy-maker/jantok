import 'design_system.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'app.dart' as legacy;
import 'api.dart';
import 'addresses_screen.dart';
import 'stage8_app.dart' as stage;

String _t(BuildContext c, String ru, String kk, String en) =>
    switch (Localizations.localeOf(c).languageCode) {
      'kk' => kk,
      'en' => en,
      _ => ru,
    };
String _money(dynamic n) =>
    '${NumberFormat('#,##0', 'ru').format(num.tryParse('$n') ?? 0)} ₸';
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
  final code = error is ApiException ? error.code : '';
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
      'Недостаточно товара. Уменьшите количество.',
      'Тауар жеткіліксіз. Саны азайтыңыз.',
      'Insufficient stock. Reduce the quantity.',
    );
  }
  if (code.contains('PLAN') || code.contains('MENU')) {
    return _t(
      c,
      'Рацион требует обновления. Проверьте анкеты и подберите меню снова.',
      'Рационды жаңарту қажет. Сауалнамаларды тексеріп, мәзірді қайта таңдаңыз.',
      'The plan needs updating. Check the profiles and rebuild the menu.',
    );
  }
  return _t(
    c,
    'Не удалось завершить действие. Проверьте подключение и повторите. Сохранённые данные остаются на месте.',
    'Әрекетті аяқтау мүмкін болмады. Байланысты тексеріп, қайталаңыз. Сақталған деректер жоғалмайды.',
    'The action could not be completed. Check your connection and retry. Saved data is preserved.',
  );
}

const _ink = JantokColors.forest;
const _green = JantokColors.forestSoft;
const _peach = JantokColors.peach;
const _blue = JantokColors.sky;
const _lavender = JantokColors.lavender;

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
  });
  final String title;
  final List<Widget> children;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: JantokColors.ivory,
    appBar: AppBar(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      backgroundColor: JantokColors.ivory,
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
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: [
          if (loading) const LinearProgressIndicator(minHeight: 2),
          if (error != null)
            _Box(
              color: JantokColors.peach,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(error!),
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

class DemoCheckoutScreen extends ConsumerStatefulWidget {
  const DemoCheckoutScreen({super.key, this.memberIds, this.startDate});
  final List<String>? memberIds;
  final String? startDate;
  @override
  ConsumerState<DemoCheckoutScreen> createState() => _CheckoutState();
}

class _CheckoutState extends ConsumerState<DemoCheckoutScreen> {
  Map<String, dynamic> household = {}, options = {}, config = {}, wallet = {};
  Map<String, dynamic>? quote, paid;
  final bonuses = TextEditingController(text: '0');
  final promo = TextEditingController();
  Set<String> selected = {};
  String? addressId, slotId, startDate, error;
  bool loading = true;
  bool initialized = false;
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
      ]);
      if (!mounted) return;
      setState(() {
        household = data[0];
        options = data[1];
        config = data[2];
        wallet = (data[3]['wallet'] as Map<String, dynamic>?) ?? {};
        final members = _rows(household['members']);
        if (!initialized) {
          selected =
              (widget.memberIds ?? members.map((m) => '${m['id']}').toList())
                  .toSet();
          final earliest = '${options['earliestStartDate']}';
          startDate =
              widget.startDate != null &&
                  widget.startDate!.compareTo(earliest) >= 0
              ? widget.startDate!
              : earliest;
          initialized = true;
        }
        final addresses = _rows(household['addresses']);
        if (!addresses.any((a) => a['id'] == addressId)) {
          addressId =
              addresses
                  .where((a) => a['isDefault'] == true)
                  .firstOrNull?['id']
                  ?.toString() ??
              addresses.firstOrNull?['id']?.toString();
        }
        final address = addresses
            .where((a) => a['id'] == addressId)
            .firstOrNull;
        slotId ??=
            address?['deliverySlotId']?.toString() ??
            _rows(config['slots']).firstOrNull?['id']?.toString();
        loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = _friendly(context, e);
        });
      }
    }
  }

  void invalidate(VoidCallback mutation) => setState(() {
    mutation();
    quote = null;
    error = null;
  });
  Future<void> chooseDate() async {
    final first = DateTime.parse('${options['earliestStartDate']}');
    final picked = await showDatePicker(
      useRootNavigator: false,
      context: context,
      initialDate: DateTime.parse(startDate ?? _date(first)).isBefore(first)
          ? first
          : DateTime.parse(startDate!),
      firstDate: first,
      lastDate: first.add(const Duration(days: 60)),
    );
    if (picked != null) {
      invalidate(() => startDate = DateFormat('yyyy-MM-dd').format(picked));
    }
  }

  Future<void> calculate() async {
    if (selected.isEmpty ||
        addressId == null ||
        startDate == null ||
        slotId == null) {
      setState(
        () => error = _t(
          context,
          'Выберите участников, адрес, дату и время доставки.',
          'Қатысушыларды, мекенжайды, күн мен уақытты таңдаңыз.',
          'Choose participants, address, start date and delivery time.',
        ),
      );
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final api = ref.read(legacy.apiProvider);
      final address = _rows(household['addresses'])
          .firstWhere((a) => a['id'] == addressId);
      if (address['deliverySlotId'] != slotId) {
        final updated = await api.call(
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
        );
        address.addAll(updated);
      }
      final result = await api.call(
        'POST',
        '/subscriptions/quotes',
        body: {
          'addressId': addressId,
          'startDate': startDate,
          'memberIds': selected.toList(),
          'bonusKzt': int.tryParse(bonuses.text) ?? 0,
          if (promo.text.trim().isNotEmpty) 'promoCode': promo.text.trim(),
        },
      );
      if (mounted) {
        setState(() {
          quote = result;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = _friendly(context, e);
        });
      }
    }
  }

  Future<void> pay() async {
    final frozen = quote!;
    final response = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _PaymentScreen(
          amount: frozen['cashKzt'] as num,
          subtitle: _t(
            context,
            'Участников: ${selected.length} · 30 дней',
            '${selected.length} қатысушы · 30 күн',
            '${selected.length} participants · 30 days',
          ),
          execute: () => ref
              .read(legacy.apiProvider)
              .call(
                'POST',
                '/subscriptions/checkout',
                body: {
                  'quoteId': frozen['id'],
                  'idempotencyKey': 'mobile-checkout-${frozen['id']}',
                  'autoRenew': false,
                },
              ),
        ),
      ),
    );
    if (response != null && mounted) setState(() => paid = response);
  }

  @override
  Widget build(BuildContext context) {
    final addresses = _rows(household['addresses']);
    final slots = _rows(config['slots']);
    if (paid != null) {
      return _CommercePage(
        title: _t(context, 'Оплачено', 'Төленді', 'Paid'),
        children: [
          _Box(
            color: _peach,
            child: Column(
              children: [
                const JantokIcon(
                  Icons.check_circle_rounded,
                  color: _green,
                  size: 72,
                ),
                _gap(),
                _heading(
                  _t(
                    context,
                    'Ваш рацион оформлен',
                    'Рационыңыз рәсімделді',
                    'Your plan is ready',
                  ),
                ),
                Text(
                  _t(
                    context,
                    'Осталось ${paid?['summary']?['remainingDays'] ?? 30} дней питания',
                    '${paid?['summary']?['remainingDays'] ?? 30} тамақтану күні қалды',
                    '${paid?['summary']?['remainingDays'] ?? 30} meal days remaining',
                  ),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                _gap(),
                Text(
                  _t(
                    context,
                    'Первая доставка: $startDate',
                    'Алғашқы жеткізу: $startDate',
                    'First delivery: $startDate',
                  ),
                ),
                _gap(),
                Text(
                  '+${_money(paid?['cashbackKzt'] ?? 0)} ${_t(context, 'бонусами', 'бонус', 'in bonuses')}',
                ),
              ],
            ),
          ),
          _button(
            _t(context, 'Открыть календарь', 'Күнтізбені ашу', 'Open calendar'),
            () {
              Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
                MaterialPageRoute(
                  builder: (_) => const stage.MainShell(
                    initialScreen: DemoSubscriptionScreen(),
                  ),
                ),
                (_) => false,
              );
            },
            icon: Icons.calendar_month_rounded,
          ),
          _gap(),
          TextButton(
            onPressed: () =>
                Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const stage.MainShell()),
                  (_) => false,
                ),
            child: Text(_t(context, 'На главную', 'Басты бетке', 'Go home')),
          ),
        ],
      );
    }
    return _CommercePage(
      title: _t(
        context,
        'Оформить питание',
        'Тамақтануды рәсімдеу',
        'Your meal plan',
      ),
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
                  'Каждый день — с заботой',
                  'Күн сайын қамқорлық',
                  'Care in every meal',
                ),
              ),
              Text(
                _t(
                  context,
                  '30 дней · завтрак, обед и ужин\nОдна утренняя доставка для всей семьи',
                  '30 күн · таңғы, түскі және кешкі ас\nБүкіл отбасына бір таңғы жеткізу',
                  '30 days · breakfast, lunch and dinner\nOne morning delivery for the family',
                ),
              ),
            ],
          ),
        ),
        _Box(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _heading(
                _t(
                  context,
                  'Кто будет питаться?',
                  'Кім тамақтанады?',
                  'Who is included?',
                ),
              ),
              ..._rows(household['members']).map(
                (m) => CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${m['firstName']}'),
                  value: selected.contains('${m['id']}'),
                  onChanged: loading
                      ? null
                      : (v) => invalidate(
                          () => v == true
                              ? selected.add('${m['id']}')
                              : selected.remove('${m['id']}'),
                        ),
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
              _heading(_t(context, 'Доставка', 'Жеткізу', 'Delivery')),
              if (addresses.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: addressId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: _t(context, 'Адрес', 'Мекенжай', 'Address'),
                  ),
                  items: addresses
                      .map(
                        (a) => DropdownMenuItem(
                          value: '${a['id']}',
                          child: Text(
                            '${a['streetAddress']}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: loading
                      ? null
                      : (v) => invalidate(() => addressId = v),
                ),
              TextButton.icon(
                onPressed: loading
                    ? null
                    : () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AddressBookScreen(),
                          ),
                        );
                        await load();
                      },
                icon: const JantokIcon(Icons.add_location_alt_rounded),
                label: Text(
                  _t(
                    context,
                    'Добавить или изменить адрес',
                    'Мекенжай қосу немесе өзгерту',
                    'Add or edit an address',
                  ),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const JantokIcon(Icons.calendar_today_rounded),
                title: Text(startDate ?? '—'),
                subtitle: Text(
                  _t(
                    context,
                    'Начало питания',
                    'Тамақтанудың басталуы',
                    'Start date',
                  ),
                ),
                onTap: loading ? null : chooseDate,
              ),
              if (slots.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: slotId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: _t(
                      context,
                      'Время доставки',
                      'Жеткізу уақыты',
                      'Delivery time',
                    ),
                  ),
                  items: slots
                      .map(
                        (s) => DropdownMenuItem(
                          value: '${s['id']}',
                          child: Text('${s['name']}'),
                        ),
                      )
                      .toList(),
                  onChanged: loading
                      ? null
                      : (v) => invalidate(() => slotId = v),
                ),
            ],
          ),
        ),
        _Box(
          color: _lavender,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _heading(
                _t(
                  context,
                  'Бонусы и промокод',
                  'Бонустар мен промокод',
                  'Bonuses and promo code',
                ),
              ),
              Text(
                _t(
                  context,
                  'Доступно: ${_money(wallet['availableKzt'])}',
                  'Қолжетімді: ${_money(wallet['availableKzt'])}',
                  'Available: ${_money(wallet['availableKzt'])}',
                ),
              ),
              _gap(),
              TextField(
                controller: bonuses,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _t(
                    context,
                    'Использовать бонусы',
                    'Бонустарды пайдалану',
                    'Use bonuses',
                  ),
                ),
                onChanged: (_) => invalidate(() {}),
              ),
              _gap(),
              TextField(
                controller: promo,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: _t(
                    context,
                    'Промокод, если есть',
                    'Промокод, бар болса',
                    'Promo code, if any',
                  ),
                ),
                onChanged: (_) => invalidate(() {}),
              ),
            ],
          ),
        ),
        if (quote != null)
          _Box(
            child: Column(
              children: [
                ..._rows(quote!['lines']).map(
                  (line) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _rows(household['members'])
                                    .where((m) => m['id'] == line['memberId'])
                                    .firstOrNull?['firstName']
                                    ?.toString() ??
                                _t(
                                  context,
                                  'Корректировка стоимости',
                                  'Бағаны түзету',
                                  'Price adjustment',
                                ),
                          ),
                        ),
                        Text(_money(line['totalKzt'])),
                      ],
                    ),
                  ),
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    _t(context, 'К оплате', 'Төлеуге', 'To pay'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  trailing: Text(
                    _money(quote!['cashKzt']),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 24,
                    ),
                  ),
                ),
                _button(
                  _t(
                    context,
                    'Перейти к оплате',
                    'Төлемге өту',
                    'Continue to payment',
                  ),
                  loading ? null : pay,
                ),
              ],
            ),
          )
        else
          _button(
            _t(
              context,
              'Рассчитать стоимость',
              'Бағасын есептеу',
              'Calculate total',
            ),
            loading ? null : calculate,
          ),
      ],
    );
  }
}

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
  String? error;
  Future<void> pay() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.execute();
      if (!mounted) return;
      if (['ACTIVE', 'PAID', 'CAPTURED'].contains('${result['status']}') ||
          result['paymentStatus'] == 'CAPTURED') {
        Navigator.pop(context, result);
      } else {
        setState(
          () => error = _t(
            context,
            'Уточняем результат. Нажмите повторить: проверим ту же оплату.',
            'Нәтижені тексеріп жатырмыз. Сол төлемді тексеру үшін қайталаңыз.',
            'Confirmation is pending. Retry to check the same payment.',
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = _friendly(context, e));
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
                _money(widget.amount),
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
        _gap(),
        Text(
          _t(
            context,
            'Тестовая оплата. Деньги не списываются.',
            'Сынақ төлемі. Ақша алынбайды.',
            'Test payment. No money will be charged.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            color: JantokColors.muted,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

class DemoAddonsScreen extends ConsumerStatefulWidget {
  const DemoAddonsScreen({super.key});
  @override
  ConsumerState<DemoAddonsScreen> createState() => _AddonsState();
}

class _AddonsState extends ConsumerState<DemoAddonsScreen> {
  List<Map<String, dynamic>> items = [];
  Map<String, dynamic> subscription = {}, wallet = {};
  bool loading = true;
  String? error;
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
          error = _friendly(context, e);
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
        () => error = _t(
          context,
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
                '${_localized(context, item, 'name')} × $quantity${recurring ? ' · ${chosenDates.length} ${_t(context, 'дней', 'күн', 'days')}' : ''}\n${participant['member']?['firstName'] ?? ''}',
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
          error = _friendly(context, e);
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
                'Молоко, фрукты и перекусы вместе с вашей доставкой. Выберите получателя — мы проверим ограничения.',
                'Сүт, жемістер және тіскебасарлар жеткізуіңізбен бірге. Алушыны таңдаңыз — шектеулерін тексереміз.',
                'Milk, fruit and snacks with your delivery. Choose a recipient so we can check dietary restrictions.',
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
            MaterialPageRoute(builder: (_) => const DemoCheckoutScreen()),
          ).then((_) => load()),
        ),
      ...items.map(
        (item) => _Box(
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
                      _money(item['priceKzt']),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  FilledButton(
                    onPressed: loading || (item['stockUnits'] as num? ?? 0) <= 0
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
    if (widget.participants.length == 1) {
      participantId = '${widget.participants.first['id']}';
    }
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
              initialValue: participantId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: _t(context, 'Для кого', 'Кімге', 'Recipient'),
              ),
              items: widget.participants
                  .map(
                    (p) => DropdownMenuItem(
                      value: '${p['id']}',
                      child: Text(
                        '${p['member']?['firstName'] ?? p['guest']?['displayName'] ?? ''}',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => participantId = v),
            ),
            _gap(),
            DropdownButtonFormField<String>(
              initialValue: date,
              decoration: InputDecoration(
                labelText: _t(
                  context,
                  'Дата доставки',
                  'Жеткізу күні',
                  'Delivery date',
                ),
              ),
              items: widget.days
                  .map(
                    (d) => DropdownMenuItem(
                      value: _date(d['serviceDate']),
                      child: Text(_date(d['serviceDate'])),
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
              contentPadding: EdgeInsets.zero,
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
                  'Доступно ${_money(widget.availableBonuses)}',
                  'Қолжетімді ${_money(widget.availableBonuses)}',
                  'Available ${_money(widget.availableBonuses)}',
                ),
              ),
            ),
            _gap(),
            Text(
              '${_t(context, 'Стоимость', 'Бағасы', 'Total')}: ${_money(total)} · $count ${_t(context, 'доставок', 'жеткізу', 'deliveries')}',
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

class DemoSubscriptionScreen extends ConsumerStatefulWidget {
  const DemoSubscriptionScreen({super.key});
  @override
  ConsumerState<DemoSubscriptionScreen> createState() => _SubscriptionState();
}

class _SubscriptionState extends ConsumerState<DemoSubscriptionScreen>
    with WidgetsBindingObserver {
  Map<String, dynamic> subscription = {}, options = {};
  bool loading = true, busy = false;
  String? error;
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
          error = _friendly(context, e);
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
      if (mounted) setState(() => error = _friendly(context, e));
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
                  child: Text(_date(d['serviceDate'])),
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
              MaterialPageRoute(builder: (_) => const DemoCheckoutScreen()),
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
                  '${_t(context, 'До', 'Дейін', 'Through')} ${_date(summary['currentEndDate'] ?? subscription['currentEndDate'])}',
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
                  '${summary['nextServiceDate'] ?? '—'}',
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
              MaterialPageRoute(builder: (_) => const DemoAddonsScreen()),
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
          ...days.map(
            (day) => _Box(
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
                          _date(day['serviceDate']),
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
          ),
        ],
      ],
    );
  }
}
