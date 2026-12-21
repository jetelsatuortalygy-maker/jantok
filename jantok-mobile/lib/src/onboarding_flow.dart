import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api.dart';
import 'app.dart' as legacy;
import 'design_system.dart';
import 'legal_links.dart';
import 'mascot.dart';
import 'ration.dart';
import 'ration_flow.dart' show ErrorNote;
import 'sms_login_screen.dart';
import 'stage8_app.dart' as stage;
import 'texts.dart';

export 'texts.dart';

class WelcomeFlow extends ConsumerWidget {
  const WelcomeFlow({super.key});

  Future<void> enter(WidgetRef ref) =>
      ref.read(stage.onboardingProvider.notifier).complete();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= JantokBreakpoint.tablet;
          final mascot = Container(
            width: wide ? 400 : 260,
            height: wide ? 400 : 260,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: JantokColors.sageLight,
            ),
            alignment: Alignment.center,
            child: JantokMascot(height: wide ? 380 : 260),
          );
          final words = Column(
            crossAxisAlignment: wide
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                flowText(
                  context,
                  'Забота начинается\nс хорошей еды',
                  'Қамқорлық дәмді\nастан басталады',
                  'Good food.\nA little more care.',
                ),
                textAlign: wide ? TextAlign.start : TextAlign.center,
                style: JantokType.screen.copyWith(
                  fontSize: wide ? 44 : 28,
                  height: 1.15,
                  color: JantokColors.forest,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                flowText(
                  context,
                  'Соберём рацион под вас и будем привозить готовые завтрак, обед и ужин. Меню и цены открыты без регистрации.',
                  'Сізге арнап рацион құрастырып, дайын таңғы, түскі және кешкі асты жеткіземіз. Мәзір мен бағаны тіркелмей-ақ көре аласыз.',
                  'We build a plan for you and deliver breakfast, lunch and dinner ready to eat. The menu and prices are open without an account.',
                ),
                textAlign: wide ? TextAlign.start : TextAlign.center,
                style: JantokType.body.copyWith(
                  fontSize: 16,
                  color: JantokColors.muted,
                ),
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: () => enter(ref),
                icon: const JantokIcon(Icons.arrow_forward_rounded),
                label: Text(
                  flowText(context, 'Начать', 'Бастау', 'Get started'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () async {
                  final navigator = Navigator.of(context);
                  await enter(ref);
                  await navigator.push(
                    MaterialPageRoute<void>(
                      builder: (_) => const stage.LoginScreen(),
                    ),
                  );
                },
                child: Text(
                  flowText(
                    context,
                    'У меня есть аккаунт',
                    'Аккаунтым бар',
                    'I have an account',
                  ),
                ),
              ),
            ],
          );
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: pagePadding(context, bottom: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(child: JantokWordmark(compact: true)),
                        stage.CompactLanguagePicker(),
                      ],
                    ),
                    if (wide)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Row(
                          children: [
                            Expanded(child: words),
                            const SizedBox(width: 48),
                            mascot,
                          ],
                        ),
                      )
                    else ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: mascot,
                      ),
                      words,
                    ],
                    if (wide) const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

/// Sign-in and registration. Opened only when a person asks for an account:
/// the menu and the plan do not need one.
class NewAuthScreen extends ConsumerStatefulWidget {
  const NewAuthScreen({super.key, this.register = false});
  final bool register;
  @override
  ConsumerState<NewAuthScreen> createState() => _NewAuthScreenState();
}

class _NewAuthScreenState extends ConsumerState<NewAuthScreen> {
  final phone = TextEditingController(text: '+7'),
      password = TextEditingController(),
      confirm = TextEditingController(),
      first = TextEditingController(),
      last = TextEditingController(),
      code = TextEditingController(),
      referral = TextEditingController();
  late bool register = widget.register;
  bool busy = false, hidden = true, consent = false, guardian = false;
  int step = 0, seconds = 0;
  String? challengeId;
  Object? error;
  Timer? timer;

  /// The person in the plan is under 18: an adult registers and agrees for them.
  bool get minor {
    final answers = ref.read(rationProvider).value?['answers'];
    final age = ageOn(
      answers is Map ? answers['birthDate'] : null,
      DateTime.now(),
    );
    return age != null && age < 18;
  }

  @override
  void dispose() {
    for (final field in [
      phone,
      password,
      confirm,
      first,
      last,
      code,
      referral,
    ]) {
      field.dispose();
    }
    timer?.cancel();
    super.dispose();
  }

  bool validPhone() {
    final value = phone.text.trim().replaceAll(RegExp(r'[\s()\-]'), '');
    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(value)) {
      setState(
        () => error = const UiText(
          'Укажите номер с кодом страны, например +77001234567.',
          'Ел коды бар нөмірді енгізіңіз, мысалы +77001234567.',
          'Enter a phone number with country code, for example +77001234567.',
        ),
      );
      return false;
    }
    phone.text = value;
    return true;
  }

  UiText? detailsProblem() {
    if (first.text.trim().isEmpty || last.text.trim().isEmpty) {
      return const UiText(
        'Заполните имя и фамилию.',
        'Аты-жөніңізді толтырыңыз.',
        'Enter your first and last name.',
      );
    }
    if (password.text.length < 8) {
      return const UiText(
        'Пароль должен быть не короче 8 символов.',
        'Құпиясөз кемінде 8 таңбадан тұруы керек.',
        'The password needs at least 8 characters.',
      );
    }
    if (password.text != confirm.text) {
      return const UiText(
        'Пароли не совпадают.',
        'Құпиясөздер сәйкес емес.',
        'The passwords do not match.',
      );
    }
    if (!consent) {
      return const UiText(
        'Чтобы продолжить, отметьте согласие на обработку данных.',
        'Жалғастыру үшін деректерді өңдеуге келісім беріңіз.',
        'Tick the consent to data processing to continue.',
      );
    }
    if (minor && !guardian) {
      return const UiText(
        'Для рациона ребёнка нужно согласие родителя или законного представителя.',
        'Баланың рационы үшін ата-анасының немесе заңды өкілінің келісімі керек.',
        'A child’s plan needs the consent of a parent or legal guardian.',
      );
    }
    return null;
  }

  Future<void> requestCode({bool resend = false}) async {
    if (!validPhone()) return;
    final problem = resend ? null : detailsProblem();
    if (problem != null) {
      setState(() => error = problem);
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final api = ref.read(legacy.apiProvider);
      final data = await api.call(
        'POST',
        resend ? '/auth/otp/resend' : '/auth/otp/request',
        authenticated: false,
        body: {'phone': phone.text.trim(), 'deviceId': await api.deviceId()},
      );
      if (!mounted) return;
      setState(() {
        challengeId = data['challengeId']?.toString();
        step = 2;
        seconds = (data['resendAfterSeconds'] as num?)?.toInt() ?? 60;
      });
      timer?.cancel();
      timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted || seconds <= 0) {
          t.cancel();
          return;
        }
        setState(() => seconds--);
      });
    } catch (caught) {
      if (mounted) setState(() => error = caught);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (!validPhone()) return;
    if (register && code.text.trim().length < 4) {
      setState(
        () => error = const UiText(
          'Введите код из СМС.',
          'СМС-тен келген кодты енгізіңіз.',
          'Enter the code from the SMS.',
        ),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      error = null;
      busy = true;
    });
    final auth = ref.read(legacy.authProvider.notifier);
    if (register) {
      // A new account continues in the profile, where the subscription is paid.
      ref.read(stage.startTabProvider.notifier).set(stage.ShellTab.profile);
      await auth.verify(
        phone.text.trim(),
        code.text.trim(),
        first.text.trim(),
        last.text.trim(),
        referral.text.trim(),
        password.text,
        challengeId,
      );
    } else {
      await auth.login(phone.text.trim(), password.text);
    }
    if (!mounted) return;
    final result = ref.read(legacy.authProvider);
    setState(() {
      busy = false;
      error = result.hasError ? result.error : null;
    });
    if (result.value == true) {
      TextInput.finishAutofillContext();
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  void proceed() {
    if (!register || step == 2) {
      submit();
    } else if (step == 1) {
      requestCode();
    } else if (validPhone()) {
      setState(() {
        step = 1;
        error = null;
      });
    }
  }

  void switchMode() => setState(() {
    register = !register;
    step = 0;
    error = null;
    code.clear();
  });

  Widget field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
    bool secret = false,
    String? autofill,
    bool autofocus = false,
  }) => Padding(
    // Steps swap fields in place; a new field must not inherit the old one.
    key: ObjectKey(controller),
    padding: const EdgeInsets.only(bottom: 16),
    child: TextField(
      autofocus: autofocus,
      controller: controller,
      keyboardType: keyboard,
      obscureText: secret && hidden,
      autocorrect: !secret,
      autofillHints: autofill == null ? null : [autofill],
      onSubmitted: (_) => busy ? null : proceed(),
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: secret
            ? Padding(
                padding: const EdgeInsets.only(right: 4),
                child: IconButton(
                  onPressed: () => setState(() => hidden = !hidden),
                  tooltip: hidden
                      ? flowText(
                          context,
                          'Показать пароль',
                          'Құпиясөзді көрсету',
                          'Show password',
                        )
                      : flowText(
                          context,
                          'Скрыть пароль',
                          'Құпиясөзді жасыру',
                          'Hide password',
                        ),
                  icon: JantokIcon(
                    hidden
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                  ),
                ),
              )
            : null,
      ),
    ),
  );

  String title() => !register
      ? flowText(
          context,
          'С возвращением',
          'Қайта келгеніңізге қуаныштымыз',
          'Welcome back',
        )
      : switch (step) {
          0 => flowText(
            context,
            'Создадим аккаунт',
            'Аккаунт ашамыз',
            'Create your account',
          ),
          1 => flowText(
            context,
            'Давайте познакомимся',
            'Танысайық',
            'Let’s get to know you',
          ),
          _ => flowText(
            context,
            'Введите код из СМС',
            'СМС-тен келген кодты енгізіңіз',
            'Enter the code from the SMS',
          ),
        };

  String subtitle() => !register
      ? flowText(
          context,
          'Войдите, чтобы увидеть свой рацион и доставку.',
          'Рационыңыз бен жеткізуді көру үшін кіріңіз.',
          'Sign in to see your plan and deliveries.',
        )
      : switch (step) {
          0 => flowText(
            context,
            'Он нужен, чтобы оформить подписку. Собранный рацион сохранится.',
            'Ол жазылым рәсімдеу үшін керек. Құрастырған рационыңыз сақталады.',
            'You need it to subscribe. The plan you built will be kept.',
          ),
          1 => flowText(
            context,
            'Имя увидит курьер, пароль нужен для входа.',
            'Атыңызды курьер көреді, құпиясөз кіру үшін керек.',
            'The courier sees your name; the password is for signing in.',
          ),
          _ => flowText(
            context,
            'Отправили на ${phone.text}',
            '${phone.text} нөміріне жібердік',
            'Sent to ${phone.text}',
          ),
        };

  String action() => !register
      ? flowText(context, 'Войти', 'Кіру', 'Sign in')
      : switch (step) {
          0 => flowText(context, 'Продолжить', 'Жалғастыру', 'Continue'),
          1 => flowText(context, 'Получить код', 'Код алу', 'Get code'),
          _ => flowText(context, 'Подтвердить', 'Растау', 'Confirm'),
        };

  @override
  Widget build(BuildContext context) {
    // Loads the draft that [minor] looks at.
    ref.watch(rationProvider);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: busy
              ? null
              : () {
                  if (register && step > 0) {
                    setState(() {
                      step--;
                      error = null;
                    });
                  } else {
                    Navigator.of(context).maybePop();
                  }
                },
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const JantokIcon(Icons.chevron_left_rounded),
        ),
        actions: const [stage.CompactLanguagePicker(), SizedBox(width: 8)],
      ),
      body: SafeArea(
        child: AutofillGroup(
          child: ListView(
            padding: pagePadding(context, maxWidth: 480, top: 4),
            children: [
              JantokMascot(height: 130, scene: step == 2 ? 'care' : 'welcome'),
              const SizedBox(height: 12),
              Text(
                title(),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                subtitle(),
                textAlign: TextAlign.center,
                style: JantokType.body.copyWith(color: JantokColors.muted),
              ),
              const SizedBox(height: 24),
              if (step == 0)
                field(
                  phone,
                  flowText(context, 'Телефон', 'Телефон', 'Phone'),
                  keyboard: TextInputType.phone,
                  autofill: AutofillHints.telephoneNumber,
                ),
              if (!register)
                field(
                  password,
                  flowText(context, 'Пароль', 'Құпиясөз', 'Password'),
                  secret: true,
                  autofill: AutofillHints.password,
                ),
              if (register && step == 1) ...[
                field(
                  first,
                  flowText(context, 'Имя', 'Аты', 'First name'),
                  autofill: AutofillHints.givenName,
                ),
                field(
                  last,
                  flowText(context, 'Фамилия', 'Тегі', 'Last name'),
                  autofill: AutofillHints.familyName,
                ),
                field(
                  password,
                  flowText(
                    context,
                    'Пароль · от 8 символов',
                    'Құпиясөз · кемінде 8 таңба',
                    'Password · at least 8 characters',
                  ),
                  secret: true,
                  autofill: AutofillHints.newPassword,
                ),
                field(
                  confirm,
                  flowText(
                    context,
                    'Повторите пароль',
                    'Құпиясөзді қайталаңыз',
                    'Repeat the password',
                  ),
                  secret: true,
                  autofill: AutofillHints.newPassword,
                ),
                ExpansionTile(
                  title: Text(
                    flowText(
                      context,
                      'Есть код приглашения?',
                      'Шақыру коды бар ма?',
                      'Have an invitation code?',
                    ),
                  ),
                  childrenPadding: const EdgeInsets.only(top: 8),
                  children: [
                    field(
                      referral,
                      flowText(
                        context,
                        'Код приглашения',
                        'Шақыру коды',
                        'Invitation code',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ConsentTile(
                  value: consent,
                  onChanged: (value) => setState(() => consent = value),
                  parts: [
                    (
                      const UiText(
                        'Даю согласие на ',
                        'Дербес деректерімді ',
                        'I agree to the ',
                      ),
                      null,
                    ),
                    (
                      const UiText(
                        'обработку персональных данных',
                        'өңдеуге келісім беремін',
                        'processing of my personal data',
                      ),
                      '/consent/',
                    ),
                    (
                      const UiText(
                        ', в том числе данных о здоровье, по ',
                        ', соның ішінде денсаулық туралы деректерді, ',
                        ', including health data, under the ',
                      ),
                      null,
                    ),
                    (
                      const UiText(
                        'политике конфиденциальности',
                        'құпиялық саясатына сәйкес',
                        'privacy policy',
                      ),
                      '/privacy/',
                    ),
                  ],
                ),
                if (minor)
                  ConsentTile(
                    value: guardian,
                    onChanged: (value) => setState(() => guardian = value),
                    parts: const [
                      (
                        UiText(
                          'Я родитель или законный представитель и ',
                          'Мен ата-анасымын немесе заңды өкілімін және ',
                          'I am a parent or legal guardian and ',
                        ),
                        null,
                      ),
                      (
                        UiText(
                          'даю согласие от имени ребёнка',
                          'баланың атынан келісім беремін',
                          'consent on behalf of the child',
                        ),
                        '/consent/#minors',
                      ),
                    ],
                  ),
                const SizedBox(height: 8),
              ],
              if (register && step == 2) ...[
                field(
                  code,
                  flowText(context, 'Код', 'Код', 'Code'),
                  keyboard: TextInputType.number,
                  autofill: AutofillHints.oneTimeCode,
                  autofocus: true,
                ),
                TextButton(
                  onPressed: busy || seconds > 0
                      ? null
                      : () => requestCode(resend: true),
                  child: Text(
                    seconds > 0
                        ? flowText(
                            context,
                            'Новый код через $seconds с',
                            'Жаңа код $seconds с кейін',
                            'New code in $seconds s',
                          )
                        : flowText(
                            context,
                            'Отправить код ещё раз',
                            'Кодты қайта жіберу',
                            'Send the code again',
                          ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (error != null) ...[
                ErrorNote(error!),
                const SizedBox(height: 12),
              ],
              FilledButton(
                onPressed: busy ? null : proceed,
                child: busy
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : Text(action()),
              ),
              const SizedBox(height: 8),
              if (!register)
                SmsLoginButton(enabled: !busy, phone: () => phone.text),
              TextButton(
                onPressed: busy ? null : switchMode,
                child: Text(
                  register
                      ? flowText(
                          context,
                          'У меня есть аккаунт',
                          'Аккаунтым бар',
                          'I have an account',
                        )
                      : flowText(
                          context,
                          'Создать аккаунт',
                          'Аккаунт ашу',
                          'Create an account',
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

/// Checkbox with links to the legal pages inside its text.
class ConsentTile extends StatefulWidget {
  const ConsentTile({
    super.key,
    required this.value,
    required this.onChanged,
    required this.parts,
  });
  final bool value;
  final ValueChanged<bool> onChanged;

  /// Text and, for a link, the path of the page on the site.
  final List<(UiText, String?)> parts;

  @override
  State<ConsentTile> createState() => _ConsentTileState();
}

class _ConsentTileState extends State<ConsentTile> {
  late final links = [
    for (final (_, path) in widget.parts)
      path == null
          ? null
          : (TapGestureRecognizer()..onTap = () => openLegal(context, path)),
  ];

  @override
  void dispose() {
    for (final link in links) {
      link?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CheckboxListTile(
    value: widget.value,
    onChanged: (value) => widget.onChanged(value == true),
    controlAffinity: ListTileControlAffinity.leading,
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    title: Text.rich(
      TextSpan(
        children: [
          for (final (index, part) in widget.parts.indexed)
            TextSpan(
              text: part.$1.of(context),
              recognizer: links[index],
              style: part.$2 == null
                  ? null
                  : const TextStyle(
                      color: JantokColors.forestSoft,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
            ),
        ],
      ),
      style: JantokType.body.copyWith(color: JantokColors.ink),
    ),
  );
}

/// After sign-in: moves the plan put together without an account to the
/// server, then opens the app.
class SetupGate extends ConsumerStatefulWidget {
  const SetupGate({super.key});
  @override
  ConsumerState<SetupGate> createState() => _SetupGateState();
}

class _SetupGateState extends ConsumerState<SetupGate> {
  bool ready = false;

  @override
  void initState() {
    super.initState();
    sync();
  }

  Future<void> sync() async {
    final api = ref.read(legacy.apiProvider);
    final ration = ref.read(rationProvider.notifier);
    final draft = await ref.read(rationProvider.future);
    if (draft != null) {
      try {
        final household = await api.call('GET', '/household');
        final answered = (household['members'] as List? ?? const []).any(
          (member) => member['profile']?['questionnaireCompletedAt'] != null,
        );
        if (answered) {
          // The account already has its own answers; they win.
          await ration.clear();
        } else if (draft['plan'] != null) {
          await accountPlan(
            api,
            Map<String, dynamic>.from(draft['answers'] as Map),
          );
          await ration.clear();
        }
      } on ApiException catch (error) {
        // The answers are saved and wait for a specialist.
        if (error.code == 'ALLERGY_REVIEW_REQUIRED') await ration.clear();
      } catch (_) {
        // Keep the draft: the plan can be built again from the home page.
      }
    }
    if (mounted) setState(() => ready = true);
  }

  @override
  Widget build(BuildContext context) =>
      ready ? const stage.MainShell() : const stage.SplashScreen();
}
