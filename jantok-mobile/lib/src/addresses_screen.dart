import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart' as legacy;
import 'design_system.dart';
import 'api.dart';
import 'texts.dart';

String _addressError(BuildContext context, Object error) {
  if (error is UiText) return error.of(context);
  final code = error is ApiException ? error.code : '';
  if (code == 'ADDRESS_OUTSIDE_DELIVERY_ZONE') {
    return flowText(
      context,
      'Пока не доставляем в эту точку. Выберите адрес в зоне доставки.',
      'Бұл нүктеге әзірге жеткізбейміз. Жеткізу аймағынан мекенжай таңдаңыз.',
      'This point is outside our delivery area. Choose another address.',
    );
  }
  return flowText(
    context,
    'Не удалось сохранить изменения. Проверьте соединение и заполненные поля, затем повторите.',
    'Өзгерістер сақталмады. Байланыс пен толтырылған өрістерді тексеріп, қайталаңыз.',
    'Could not save the changes. Check your connection and fields, then retry.',
  );
}

class AddressBookScreen extends ConsumerStatefulWidget {
  const AddressBookScreen({super.key});

  @override
  ConsumerState<AddressBookScreen> createState() => _AddressBookScreenState();
}

class _AddressBookScreenState extends ConsumerState<AddressBookScreen> {
  List<Map<String, dynamic>> addresses = [];
  Map<String, dynamic>? config;
  bool loading = true;
  Object? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final api = ref.read(legacy.apiProvider);
      final results = await Future.wait([
        api.call('GET', '/household'),
        api.call('GET', '/deliveries/config'),
      ]);
      if (!mounted) return;
      setState(() {
        addresses = (results[0]['addresses'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        config = results[1];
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

  Future<void> edit([Map<String, dynamic>? address]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            AddressEditScreen(address: address, config: config ?? {}),
      ),
    );
    if (changed == true) await load();
  }

  @override
  Widget build(BuildContext context) {
    final limit = (config?['maxSavedAddresses'] as num?)?.toInt() ?? 5;
    return Scaffold(
      body: JantokBackdrop(
        child: Stack(
          children: [
            SafeArea(
              child: ListView(
                padding: pagePadding(context, maxWidth: JantokWidth.form),
                children: [
                  Row(
                    children: [
                      _BackButton(onTap: () => Navigator.pop(context)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              flowText(
                                context,
                                'Адреса доставки',
                                'Жеткізу мекенжайлары',
                                'Delivery addresses',
                              ),
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: JantokColors.ink,
                              ),
                            ),
                            Text(
                              flowText(
                                context,
                                'До $limit адресов',
                                '$limit мекенжайға дейін',
                                'Up to $limit addresses',
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                color: JantokColors.muted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: JantokColors.sageLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${addresses.length} ${flowText(context, 'из', '/', 'of')} $limit',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: JantokColors.forest,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (loading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                  if (error != null)
                    JantokSurface(
                      child: Column(
                        children: [
                          Text(
                            _addressError(context, error!),
                            style: const TextStyle(color: JantokColors.danger),
                          ),
                          TextButton(
                            onPressed: load,
                            child: Text(
                              flowText(
                                context,
                                'Повторить',
                                'Қайталау',
                                'Retry',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (!loading && error == null) ...[
                    for (final address in addresses) ...[
                      JantokTapTarget(
                        hoverDuration: const Duration(milliseconds: 180),
                        borderRadius: BorderRadius.circular(JantokRadius.card),
                        onTap: () => edit(address),
                        child: JantokSurface(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: const BoxDecoration(
                                  color: JantokColors.sageLight,
                                  shape: BoxShape.circle,
                                ),
                                child: const JantokIcon(
                                  Icons.location_on_rounded,
                                  color: JantokColors.forest,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 6,
                                      children: [
                                        Text(
                                          '${address['label'] ?? flowText(context, 'Адрес', 'Мекенжай', 'Address')}',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (address['isDefault'] == true)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: JantokColors.forest,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              flowText(
                                                context,
                                                'Основной',
                                                'Негізгі',
                                                'Default',
                                              ),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${address['streetAddress'] ?? ''}${address['apartment'] == null || '${address['apartment']}'.isEmpty ? '' : ', ${flowText(context, 'кв.', 'пәт.', 'apt.')} ${address['apartment']}'}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      [
                                        if ('${address['entrance'] ?? ''}'
                                            .trim()
                                            .isNotEmpty)
                                          '${flowText(context, 'Подъезд', 'Кіреберіс', 'Entrance')} ${address['entrance']}',
                                        if ('${address['floor'] ?? ''}'
                                            .trim()
                                            .isNotEmpty)
                                          '${flowText(context, 'этаж', 'қабат', 'floor')} ${address['floor']}',
                                        if ('${address['intercom'] ?? ''}'
                                            .trim()
                                            .isNotEmpty)
                                          '${flowText(context, 'домофон', 'домофон коды', 'intercom')} ${address['intercom']}',
                                        if ('${address['landmarks'] ?? ''}'
                                            .trim()
                                            .isNotEmpty)
                                          '${address['landmarks']}',
                                      ].join(' · '),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: JantokColors.muted,
                                        height: 1.3,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (addresses.length < limit)
                      FilledButton.icon(
                        onPressed: () => edit(),
                        icon: const JantokIcon(Icons.add),
                        label: Text(
                          flowText(
                            context,
                            'Добавить адрес',
                            'Мекенжай қосу',
                            'Add address',
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      flowText(
                        context,
                        'Изменение адреса не меняет историю прошедших доставок.',
                        'Мекенжайды өзгерту өткен жеткізулер тарихын өзгертпейді.',
                        'Changing an address does not change past deliveries.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: JantokColors.muted,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AddressEditScreen extends ConsumerStatefulWidget {
  const AddressEditScreen({super.key, required this.config, this.address});
  final Map<String, dynamic> config;
  final Map<String, dynamic>? address;

  @override
  ConsumerState<AddressEditScreen> createState() => _AddressEditScreenState();
}

class _AddressEditScreenState extends ConsumerState<AddressEditScreen> {
  late final TextEditingController label;
  late final TextEditingController street;
  late final TextEditingController apartment;
  late final TextEditingController entrance;
  late final TextEditingController floor;
  late final TextEditingController intercom;
  late final TextEditingController landmarks;
  double? latitude;
  double? longitude;
  bool isDefault = false;
  bool busy = false;
  Object? error;

  @override
  void initState() {
    super.initState();
    final address = widget.address;
    String value(String key) => address?[key]?.toString() ?? '';
    label = TextEditingController(text: value('label'));
    street = TextEditingController(text: value('streetAddress'));
    apartment = TextEditingController(text: value('apartment'));
    entrance = TextEditingController(text: value('entrance'));
    floor = TextEditingController(text: value('floor'));
    intercom = TextEditingController(text: value('intercom'));
    landmarks = TextEditingController(text: value('landmarks'));
    final points = (widget.config['sampleAddresses'] as List? ?? [])
        .whereType<Map>();
    // The preview server supplies an Astana control point, not a geocoding result.
    final point = points.firstOrNull;
    latitude = double.tryParse(
      '${address?['latitude'] ?? point?['latitude'] ?? ''}',
    );
    longitude = double.tryParse(
      '${address?['longitude'] ?? point?['longitude'] ?? ''}',
    );
    isDefault = address?['isDefault'] == true || address == null;
  }

  @override
  void dispose() {
    for (final field in [
      label,
      street,
      apartment,
      entrance,
      floor,
      intercom,
      landmarks,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (street.text.trim().isEmpty) {
      setState(
        () => error = const UiText(
          'Укажите улицу и номер дома.',
          'Көше мен үй нөмірін көрсетіңіз.',
          'Enter the street and building number.',
        ),
      );
      return;
    }
    if (latitude == null || longitude == null) {
      setState(
        () => error = const UiText(
          'Не удалось проверить доставку по Астане. Попробуйте ещё раз.',
          'Астана бойынша жеткізуді тексеру мүмкін болмады. Қайталаңыз.',
          'Could not check delivery in Astana. Please retry.',
        ),
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final address = widget.address;
      final payload = {
        'label': label.text.trim().isEmpty
            ? flowText(context, 'Дом', 'Үй', 'Home')
            : label.text.trim(),
        'streetAddress': street.text.trim(),
        'apartment': apartment.text.trim(),
        'entrance': entrance.text.trim(),
        'floor': floor.text.trim(),
        'intercom': intercom.text.trim(),
        'landmarks': landmarks.text.trim(),
        'latitude': latitude,
        'longitude': longitude,
        'isDefault': isDefault,
        if (address != null)
          'version': (address['version'] as num?)?.toInt() ?? 0,
      };
      await ref
          .read(legacy.apiProvider)
          .call(
            address == null ? 'POST' : 'PATCH',
            address == null
                ? '/household/addresses'
                : '/household/addresses/${address['id']}',
            body: payload,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (caught) {
      if (mounted) {
        setState(() {
          error = caught;
          busy = false;
        });
      }
    }
  }

  Future<void> delete() async {
    final address = widget.address;
    if (address == null) return;
    final agreed = await showDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          flowText(
            dialog,
            'Удалить адрес?',
            'Мекенжайды жою керек пе?',
            'Delete address?',
          ),
        ),
        content: Text(
          flowText(
            dialog,
            'Прошедшие доставки сохранят этот адрес в истории.',
            'Өткен жеткізулер осы мекенжаймен тарихта қалады.',
            'Past deliveries will keep this address in their history.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(flowText(dialog, 'Отмена', 'Бас тарту', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(flowText(dialog, 'Удалить', 'Жою', 'Delete')),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref
          .read(legacy.apiProvider)
          .call(
            'DELETE',
            '/household/addresses/${address['id']}?version=${address['version']}',
          );
      if (mounted) Navigator.pop(context, true);
    } catch (caught) {
      if (mounted) {
        setState(() {
          error = caught;
          busy = false;
        });
      }
    }
  }

  Widget field(
    BuildContext context,
    String ru,
    String kk,
    String en,
    TextEditingController controller, {
    TextInputType? keyboardType,
  }) => TextField(
    controller: controller,
    keyboardType: keyboardType,
    decoration: InputDecoration(labelText: flowText(context, ru, kk, en)),
  );

  @override
  Widget build(BuildContext context) {
    final editing = widget.address != null;
    return Scaffold(
      body: JantokBackdrop(
        child: SafeArea(
          child: ListView(
            padding: pagePadding(context, maxWidth: JantokWidth.form),
            children: [
              Row(
                children: [
                  _BackButton(onTap: () => Navigator.pop(context)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          flowText(context, 'Адрес', 'Мекенжай', 'Address'),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          editing
                              ? flowText(
                                  context,
                                  'Редактирование',
                                  'Өңдеу',
                                  'Edit',
                                )
                              : flowText(
                                  context,
                                  'Новый адрес',
                                  'Жаңа мекенжай',
                                  'New address',
                                ),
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
              const SizedBox(height: 16),
              JantokSurface(
                color: JantokColors.sageLight,
                child: Row(
                  children: [
                    const JantokIcon(Icons.location_on_rounded),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        flowText(
                          context,
                          'Город доставки — Астана',
                          'Жеткізу қаласы — Астана',
                          'Delivery city — Astana',
                        ),
                        style: JantokType.action,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              JantokSurface(
                child: Column(
                  children: [
                    field(context, 'Название', 'Атауы', 'Label', label),
                    const SizedBox(height: 8),
                    field(
                      context,
                      'Улица и дом',
                      'Көше және үй',
                      'Street and building',
                      street,
                    ),
                    const SizedBox(height: 8),
                    field(
                      context,
                      'Квартира / офис',
                      'Пәтер / кеңсе',
                      'Apartment / office',
                      apartment,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: field(
                            context,
                            'Подъезд',
                            'Кіреберіс',
                            'Entrance',
                            entrance,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: field(
                            context,
                            'Этаж',
                            'Қабат',
                            'Floor',
                            floor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    field(
                      context,
                      'Домофон',
                      'Домофон коды',
                      'Intercom',
                      intercom,
                    ),
                    const SizedBox(height: 8),
                    field(context, 'Ориентир', 'Бағдар', 'Landmark', landmarks),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              JantokSurface(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            flowText(
                              context,
                              'Сделать основным',
                              'Негізгі мекенжай ету',
                              'Set as default',
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Switch(
                          value: isDefault,
                          onChanged: (value) =>
                              setState(() => isDefault = value),
                        ),
                      ],
                    ),
                    if (editing) ...[
                      const Divider(),
                      TextButton.icon(
                        onPressed: busy ? null : delete,
                        icon: const JantokIcon(Icons.delete_rounded),
                        label: Text(
                          flowText(
                            context,
                            'Удалить адрес',
                            'Мекенжайды жою',
                            'Delete address',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    _addressError(context, error!),
                    style: const TextStyle(color: JantokColors.danger),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: busy ? null : save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                child: Text(flowText(context, 'Сохранить', 'Сақтау', 'Save')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: const CircleBorder(),
    child: IconButton(
      onPressed: onTap,
      icon: const JantokIcon(Icons.chevron_left),
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    ),
  );
}
