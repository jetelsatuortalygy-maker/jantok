import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api.dart';
import 'app.dart' as legacy;
import 'design_system.dart';
import 'onboarding_flow.dart' show flowText;

String _sharingError(BuildContext context, Object error) {
  final code = error is ApiException ? error.code : '';
  return switch (code) {
    'INVALID_PHONE' || 'PHONE_COUNTRY_NOT_SUPPORTED' => flowText(
      context,
      'Проверьте номер: нужен казахстанский номер.',
      'Нөмірді тексеріңіз: қазақстандық нөмір қажет.',
      'Check the number: a Kazakhstan number is required.',
    ),
    'CO_ADULT_SELF_INVITE' => flowText(
      context,
      'Это ваш номер. Укажите номер второго взрослого.',
      'Бұл сіздің нөміріңіз. Екінші ересектің нөмірін енгізіңіз.',
      'That is your own number.',
    ),
    'CO_ADULT_LIMIT_REACHED' => flowText(
      context,
      'В семье уже есть второй взрослый.',
      'Отбасында екінші ересек бар.',
      'The family already has a second adult.',
    ),
    'ACTIVE_SUBSCRIPTION_EXISTS' => flowText(
      context,
      'Сначала завершите свою подписку, потом присоединяйтесь к семье.',
      'Алдымен өз жазылымыңызды аяқтаңыз.',
      'Finish your own subscription first.',
    ),
    _ => flowText(
      context,
      'Не получилось. Попробуйте ещё раз.',
      'Болмады. Қайталап көріңіз.',
      'Something went wrong. Try again.',
    ),
  };
}

/// Profile screen: invite a second adult, accept an invitation, or leave.
class FamilySharingScreen extends ConsumerStatefulWidget {
  const FamilySharingScreen({super.key});
  @override
  ConsumerState<FamilySharingScreen> createState() =>
      _FamilySharingScreenState();
}

class _FamilySharingScreenState extends ConsumerState<FamilySharingScreen> {
  bool loading = true, busy = false;
  String access = 'OWNER';
  List<Map<String, dynamic>> coAdults = [], invitations = [];
  final phone = TextEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    phone.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final api = ref.read(legacy.apiProvider);
    try {
      final household = await api.call('GET', '/household');
      final role = '${household['access'] ?? 'OWNER'}';
      final values = await Future.wait([
        role == 'OWNER'
            ? api.callList('GET', '/household/co-adults')
            : Future.value(<dynamic>[]),
        api.callList('GET', '/household/invitations'),
      ]);
      if (!mounted) return;
      setState(() {
        access = role;
        coAdults = values[0].cast<Map<String, dynamic>>();
        invitations = values[1].cast<Map<String, dynamic>>();
        loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => loading = false);
      _show(_sharingError(context, error));
    }
  }

  void _show(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> run(Future<void> Function(ApiClient api) action) async {
    setState(() => busy = true);
    try {
      await action(ref.read(legacy.apiProvider));
      await load();
    } catch (error) {
      if (mounted) _show(_sharingError(context, error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          flowText(context, 'Второй взрослый', 'Екінші ересек', 'Second adult'),
        ),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  flowText(
                    context,
                    'Второй взрослый видит меню семьи, может менять блюда до дедлайна и следить за доставкой. Оплата, адреса и анкеты остаются у владельца.',
                    'Екінші ересек отбасы мәзірін көреді, тағамды дедлайнға дейін ауыстыра алады және жеткізуді бақылайды. Төлем, мекенжай және сауалнама иесінде қалады.',
                    'The second adult sees the family menu, can swap meals before the deadline and follow deliveries. Payment, addresses and profiles stay with the owner.',
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: JantokColors.muted,
                  ),
                ),
                const SizedBox(height: 20),
                for (final invitation in invitations)
                  Card(
                    child: ListTile(
                      leading: const JantokIcon(Icons.mail_rounded),
                      title: Text(
                        flowText(
                          context,
                          '${invitation['invitedBy']?['firstName'] ?? 'Семья'} приглашает вас в семью',
                          '${invitation['invitedBy']?['firstName'] ?? 'Отбасы'} сізді отбасына шақырады',
                          '${invitation['invitedBy']?['firstName'] ?? 'A family'} invites you',
                        ),
                      ),
                      trailing: FilledButton(
                        onPressed: busy
                            ? null
                            : () => run(
                                (api) => api.call(
                                  'POST',
                                  '/household/invitations/${invitation['id']}/accept',
                                ),
                              ),
                        child: Text(
                          flowText(context, 'Принять', 'Қабылдау', 'Accept'),
                        ),
                      ),
                    ),
                  ),
                if (access == 'CO_ADULT')
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            flowText(
                              context,
                              'Вы в общей семье',
                              'Сіз ортақ отбасындасыз',
                              'You are in a shared family',
                            ),
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: busy
                                ? null
                                : () => run(
                                    (api) => api.call(
                                      'POST',
                                      '/household/shared/leave',
                                    ),
                                  ),
                            child: Text(
                              flowText(
                                context,
                                'Выйти из семьи',
                                'Отбасыдан шығу',
                                'Leave the family',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  for (final item in coAdults)
                    Card(
                      child: ListTile(
                        leading: const JantokIcon(Icons.person_add_rounded),
                        title: Text(
                          '${item['user']?['firstName'] ?? item['phone']}',
                        ),
                        subtitle: Text(
                          item['status'] == 'ACTIVE'
                              ? flowText(
                                  context,
                                  'Есть доступ',
                                  'Қолжетімді',
                                  'Has access',
                                )
                              : flowText(
                                  context,
                                  'Ждём, когда войдёт в приложение по номеру ${item['phone']}',
                                  '${item['phone']} нөмірімен кіруін күтеміз',
                                  'Waiting for ${item['phone']} to sign in',
                                ),
                        ),
                        trailing: IconButton(
                          tooltip: flowText(
                            context,
                            'Убрать доступ',
                            'Қолжетімділікті алу',
                            'Remove access',
                          ),
                          icon: const JantokIcon(Icons.close_rounded),
                          onPressed: busy
                              ? null
                              : () => run(
                                  (api) => api.call(
                                    'DELETE',
                                    '/household/co-adults/${item['id']}',
                                  ),
                                ),
                        ),
                      ),
                    ),
                  if (coAdults.isEmpty) ...[
                    TextField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: flowText(
                          context,
                          'Номер телефона второго взрослого',
                          'Екінші ересектің телефон нөмірі',
                          'Second adult phone number',
                        ),
                        hintText: '+7 7xx xxx xx xx',
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: busy
                          ? null
                          : () => run((api) async {
                              await api.call(
                                'POST',
                                '/household/co-adults',
                                body: {'phone': phone.text.trim()},
                              );
                              phone.clear();
                            }),
                      child: Text(
                        flowText(context, 'Пригласить', 'Шақыру', 'Invite'),
                      ),
                    ),
                  ],
                ],
              ],
            ),
    );
  }
}

/// Shown to a fresh account that was invited before it set up its own family.
class InvitationChoiceScreen extends ConsumerStatefulWidget {
  const InvitationChoiceScreen({
    super.key,
    required this.invitations,
    required this.onAccepted,
    required this.onOwnFamily,
  });
  final List<Map<String, dynamic>> invitations;
  final VoidCallback onAccepted, onOwnFamily;
  @override
  ConsumerState<InvitationChoiceScreen> createState() =>
      _InvitationChoiceScreenState();
}

class _InvitationChoiceScreenState
    extends ConsumerState<InvitationChoiceScreen> {
  bool busy = false;
  Future<void> accept(Map<String, dynamic> invitation) async {
    setState(() => busy = true);
    try {
      await ref
          .read(legacy.apiProvider)
          .call('POST', '/household/invitations/${invitation['id']}/accept');
      widget.onAccepted();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_sharingError(context, error))));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final invitation = widget.invitations.first;
    final name = '${invitation['invitedBy']?['firstName'] ?? ''}'.trim();
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const JantokIcon(
                Icons.family_restroom,
                size: 56,
                color: JantokColors.forest,
              ),
              const SizedBox(height: 16),
              Text(
                flowText(
                  context,
                  name.isEmpty
                      ? 'Вас пригласили в семью'
                      : '$name приглашает вас в семью',
                  name.isEmpty
                      ? 'Сізді отбасына шақырды'
                      : '$name сізді отбасына шақырады',
                  name.isEmpty
                      ? 'You were invited to a family'
                      : '$name invited you to the family',
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                flowText(
                  context,
                  'Вы будете видеть меню всей семьи, менять блюда и следить за доставкой.',
                  'Бүкіл отбасының мәзірін көріп, тағамды ауыстырып, жеткізуді бақылай аласыз.',
                  'You will see the family menu, swap meals and follow deliveries.',
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: busy ? null : () => accept(invitation),
                  child: Text(
                    flowText(
                      context,
                      'Присоединиться',
                      'Қосылу',
                      'Join the family',
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: busy ? null : widget.onOwnFamily,
                child: Text(
                  flowText(
                    context,
                    'Создать свою семью',
                    'Өз отбасымды құру',
                    'Set up my own family',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
