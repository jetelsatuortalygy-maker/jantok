import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api.dart';
import 'app.dart' as legacy;
import 'design_system.dart';
import 'onboarding_flow.dart';

class SmsLoginButton extends StatelessWidget {
  const SmsLoginButton({super.key, required this.enabled, required this.phone});
  final bool enabled;
  final String Function() phone;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: enabled
        ? () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SmsLoginScreen(initialPhone: phone()),
            ),
          )
        : null,
    child: Text(
      flowText(
        context,
        'Войти по СМС или сменить пароль',
        'СМС арқылы кіру не құпиясөзді ауыстыру',
        'Sign in by SMS or reset password',
      ),
    ),
  );
}

/// Sign-in with an SMS code, optionally setting a new password.
class SmsLoginScreen extends ConsumerStatefulWidget {
  const SmsLoginScreen({super.key, this.initialPhone = ''});
  final String initialPhone;

  @override
  ConsumerState<SmsLoginScreen> createState() => _SmsLoginScreenState();
}

class _SmsLoginScreenState extends ConsumerState<SmsLoginScreen> {
  late final phone = TextEditingController(text: widget.initialPhone);
  final code = TextEditingController();
  final password = TextEditingController();
  String? challengeId, error;
  bool busy = false, newPassword = false;
  int seconds = 0;
  Timer? timer;

  @override
  void dispose() {
    timer?.cancel();
    phone.dispose();
    code.dispose();
    password.dispose();
    super.dispose();
  }

  String _errorText(Object caught) =>
      caught is ApiException && caught.code == 'NAMES_REQUIRED'
      ? flowText(
          context,
          'Аккаунта с этим номером ещё нет. Вернитесь назад и создайте его.',
          'Бұл нөмірмен аккаунт әлі жоқ. Артқа қайтып, аккаунт құрыңыз.',
          'There is no account with this number yet. Go back and create one.',
        )
      : flowError(context, caught);

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (caught) {
      if (mounted) setState(() => error = _errorText(caught));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> requestCode() => _run(() async {
    final value = phone.text.replaceAll(RegExp(r'[\s()\-]'), '');
    final api = ref.read(legacy.apiProvider);
    final data = await api.call(
      'POST',
      '/auth/otp/request',
      authenticated: false,
      body: {'phone': value, 'deviceId': await api.deviceId()},
    );
    if (!mounted) return;
    setState(() {
      phone.text = value;
      code.clear();
      challengeId = '${data['challengeId']}';
      seconds = (data['resendAfterSeconds'] as num?)?.toInt() ?? 60;
    });
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (value) {
      if (!mounted || seconds <= 0) {
        value.cancel();
      } else {
        setState(() => seconds--);
      }
    });
  });

  Future<void> submit() async {
    if (newPassword && password.text.length < 8) {
      setState(
        () => error = flowText(
          context,
          'Пароль должен быть не короче 8 символов.',
          'Құпиясөз кемінде 8 таңбадан тұруы керек.',
          'The password must have at least 8 characters.',
        ),
      );
      return;
    }
    await _run(() async {
      final navigator = Navigator.of(context);
      await ref
          .read(legacy.authProvider.notifier)
          .smsLogin(
            phone: phone.text,
            code: code.text.trim(),
            challengeId: challengeId!,
            newPassword: newPassword ? password.text : null,
          );
      navigator.popUntil((route) => route.isFirst);
    });
  }

  @override
  Widget build(BuildContext context) {
    final sent = challengeId != null;
    return Theme(
      data: onboardingTheme(context),
      child: Scaffold(
        backgroundColor: JantokColors.ivory,
        appBar: AppBar(
          backgroundColor: JantokColors.ivory,
          title: Text(
            flowText(context, 'Вход по СМС', 'СМС арқылы кіру', 'SMS sign-in'),
          ),
          centerTitle: true,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                children: [
                  TextField(
                    controller: phone,
                    enabled: !sent,
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    decoration: InputDecoration(
                      labelText: flowText(
                        context,
                        'Телефон',
                        'Телефон',
                        'Phone',
                      ),
                      hintText: '+77001234567',
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (sent) ...[
                    TextField(
                      controller: code,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      decoration: InputDecoration(
                        labelText: flowText(
                          context,
                          'Код из СМС',
                          'СМС коды',
                          'SMS code',
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: busy || seconds > 0 ? null : requestCode,
                      child: Text(
                        seconds > 0
                            ? flowText(
                                context,
                                'Новый код через $seconds с',
                                '$seconds с кейін жаңа код',
                                'New code in ${seconds}s',
                              )
                            : flowText(
                                context,
                                'Получить новый код',
                                'Жаңа код алу',
                                'Request a new code',
                              ),
                      ),
                    ),
                    CheckboxListTile(
                      value: newPassword,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: busy
                          ? null
                          : (value) =>
                                setState(() => newPassword = value ?? false),
                      title: Text(
                        flowText(
                          context,
                          'Задать новый пароль',
                          'Жаңа құпиясөз орнату',
                          'Set a new password',
                        ),
                      ),
                    ),
                    if (newPassword)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: TextField(
                          controller: password,
                          obscureText: true,
                          autocorrect: false,
                          autofillHints: const [AutofillHints.newPassword],
                          decoration: InputDecoration(
                            labelText: flowText(
                              context,
                              'Новый пароль · от 8 символов',
                              'Жаңа құпиясөз · кемінде 8 таңба',
                              'New password · at least 8 characters',
                            ),
                          ),
                        ),
                      ),
                  ],
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(
                        error!,
                        style: const TextStyle(color: JantokColors.danger),
                      ),
                    ),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : sent
                        ? submit
                        : requestCode,
                    child: busy
                        ? const SizedBox(
                            width: 23,
                            height: 23,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            sent
                                ? flowText(context, 'Войти', 'Кіру', 'Sign in')
                                : flowText(
                                    context,
                                    'Получить код',
                                    'Код алу',
                                    'Get code',
                                  ),
                          ),
                  ),
                  if (sent)
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              challengeId = null;
                              error = null;
                            }),
                      child: Text(
                        flowText(
                          context,
                          'Изменить номер',
                          'Нөмірді өзгерту',
                          'Change number',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
