import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app.dart' as legacy;
import 'design_system.dart';

String _tr(BuildContext context, String ru, String kk, String en) =>
    switch (Localizations.localeOf(context).languageCode) {
      'ru' => ru,
      'en' => en,
      _ => kk,
    };

const _courierStatuses = {
  'DELIVERY_CREATED',
  'COURIER_ASSIGNED',
  'COURIER_PICKED_UP',
  'ON_THE_WAY',
  'ARRIVED',
};
const _finalStatuses = {
  'DELIVERED',
  'SKIPPED',
  'CANCELLED',
  'DELIVERY_FAILED',
  'NO_ANSWER',
};

/// The delivery a customer cares about now: one with a courier, then one that
/// has just ended (its food is for a later day), then the next planned one.
Map<String, dynamic>? currentFulfillment(
  Map<String, dynamic>? subscription, {
  DateTime? now,
}) {
  final days =
      (subscription?['serviceDays'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .where((day) => day['dailyFulfillment'] is Map<String, dynamic>)
          .toList()
        ..sort(
          (a, b) => '${a['serviceDate']}'.compareTo('${b['serviceDate']}'),
        );
  if (days.isEmpty) return null;
  String status(Map<String, dynamic> day) =>
      '${(day['dailyFulfillment'] as Map)['status']}';
  final today = astanaTime(now ?? DateTime.now()).toIso8601String();
  final date = today.substring(0, 10);
  Map<String, dynamic>? pick(bool Function(Map<String, dynamic>) test) =>
      days.where(test).firstOrNull;
  final day =
      pick((day) => _courierStatuses.contains(status(day))) ??
      pick(
        (day) =>
            const {
              'DELIVERED',
              'DELIVERY_FAILED',
              'NO_ANSWER',
            }.contains(status(day)) &&
            '${day['serviceDate']}'.compareTo('${date}T99') > 0,
      ) ??
      pick((day) => !_finalStatuses.contains(status(day))) ??
      days.last;
  return day['dailyFulfillment'] as Map<String, dynamic>;
}

/// Kazakhstan has one time zone, UTC+5, whatever the phone is set to.
DateTime astanaTime(DateTime value) =>
    value.toUtc().add(const Duration(hours: 5));

/// Provider ETA (ISO 8601) as Astana wall-clock time, or null.
String? etaClock(Object? eta) {
  final parsed = eta == null ? null : DateTime.tryParse('$eta');
  if (parsed == null) return null;
  final local = astanaTime(parsed);
  return '${'${local.hour}'.padLeft(2, '0')}:${'${local.minute}'.padLeft(2, '0')}';
}

/// Steps shown to the customer: 0 cooking, 1 courier called, 2 on the way,
/// 3 delivered, null when the delivery did not happen.
int? deliveryStage(String status) => switch (status) {
  'DELIVERY_CREATED' || 'COURIER_ASSIGNED' => 1,
  'COURIER_PICKED_UP' || 'ON_THE_WAY' || 'ARRIVED' => 2,
  'DELIVERED' => 3,
  'DELIVERY_FAILED' || 'NO_ANSWER' || 'CANCELLED' || 'SKIPPED' => null,
  _ => 0,
};

String deliveryStatusText(BuildContext context, String status) =>
    switch (status) {
      'DELIVERY_CREATED' => _tr(
        context,
        'Ищем курьера',
        'Курьер іздеп жатырмыз',
        'Looking for a courier',
      ),
      'COURIER_ASSIGNED' => _tr(
        context,
        'Курьер едет за заказом',
        'Курьер тапсырысты алуға бара жатыр',
        'Courier is on the way to our kitchen',
      ),
      'COURIER_PICKED_UP' || 'ON_THE_WAY' => _tr(
        context,
        'Курьер едет к вам',
        'Курьер сізге келе жатыр',
        'Courier is on the way to you',
      ),
      'ARRIVED' => _tr(
        context,
        'Курьер на месте',
        'Курьер келді',
        'Courier has arrived',
      ),
      'DELIVERED' => _tr(context, 'Доставлено', 'Жеткізілді', 'Delivered'),
      'DELIVERY_FAILED' || 'NO_ANSWER' => _tr(
        context,
        'Доставка не состоялась. Напишите в поддержку',
        'Жеткізу болмады. Қолдау қызметіне жазыңыз',
        'Delivery did not happen. Contact support',
      ),
      'CANCELLED' || 'SKIPPED' => _tr(
        context,
        'Доставки в этот день нет',
        'Бұл күні жеткізу жоқ',
        'No delivery on this day',
      ),
      _ => _tr(
        context,
        'Готовим ваш рацион',
        'Рационыңызды дайындап жатырмыз',
        'Preparing your food',
      ),
    };

/// Delivery status and courier link for the profile. Shows nothing until the
/// customer has a delivery, so it needs no loading or error state.
class DeliveryStatusCard extends ConsumerStatefulWidget {
  const DeliveryStatusCard({super.key, this.onOpen});

  /// Opens the delivery screen.
  final VoidCallback? onOpen;

  @override
  ConsumerState<DeliveryStatusCard> createState() => _DeliveryStatusCardState();
}

class _DeliveryStatusCardState extends ConsumerState<DeliveryStatusCard> {
  Map<String, dynamic>? tracking;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (ModalRoute.of(context)?.isCurrent == true) load();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final api = ref.read(legacy.apiProvider);
      final fulfillment = currentFulfillment(
        await api.call('GET', '/subscriptions/current'),
      );
      final value = fulfillment == null
          ? null
          : await api.call(
              'GET',
              '/deliveries/daily-orders/${fulfillment['id']}/tracking',
            );
      if (mounted) setState(() => tracking = value);
    } catch (_) {
      // Keeps the last known status; the delivery screen reports errors.
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = tracking;
    if (value == null) return const SizedBox.shrink();
    final status = '${value['status']}';
    final point = value['tracking'];
    final url = point is Map ? '${point['url'] ?? ''}' : '';
    final etaValue = value['eta'];
    final eta = etaClock(etaValue is Map ? etaValue['eta'] : null);
    final stage = deliveryStage(status);
    final live = stage == 1 || stage == 2;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: JantokTapTarget(
        borderRadius: BorderRadius.circular(JantokRadius.card),
        onTap: widget.onOpen ?? () {},
        child: JantokSurface(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const JantokIconBadge(Icons.local_shipping_rounded),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          deliveryStatusText(context, status),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (live && eta != null)
                          Text(
                            _tr(
                              context,
                              'Будет около $eta',
                              'Келу уақыты: шамамен $eta',
                              'Arriving around $eta',
                            ),
                            style: const TextStyle(
                              color: JantokColors.muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (live && url.startsWith('https://')) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse(url),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const JantokIcon(Icons.map_rounded, size: 17),
                    label: Text(
                      _tr(
                        context,
                        'Где курьер',
                        'Курьер қайда',
                        'Track courier',
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
