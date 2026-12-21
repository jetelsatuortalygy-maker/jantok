import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'app.dart' as legacy;
import 'api.dart';
import 'design_system.dart';
import 'sms_login_screen.dart';
import 'cooking_mascot.dart';
import 'stage8_app.dart' as stage;
import 'public_catalog_screen.dart';
import 'family_sharing_screen.dart';

String flowText(BuildContext context, String ru, String kk, String en) =>
    switch (Localizations.localeOf(context).languageCode) {
      'kk' => kk,
      'en' => en,
      _ => ru,
    };
String catalogText(BuildContext context, Map<String, dynamic> item) {
  final lang = Localizations.localeOf(context).languageCode;
  return '${item[lang == 'kk'
          ? 'nameKk'
          : lang == 'en'
          ? 'nameEn'
          : 'nameRu'] ?? item['nameRu'] ?? item['name'] ?? item['code'] ?? ''}';
}

String flowError(BuildContext context, Object e) {
  if (e is TimeoutException) {
    return flowText(
      context,
      'Сервер не ответил. Проверьте соединение и повторите.',
      'Сервер жауап бермеді. Байланысты тексеріп, қайталаңыз.',
      'The server did not respond. Check your connection and retry.',
    );
  }
  if (e is ApiException) {
    switch (e.code) {
      case 'OFFLINE':
      case 'NETWORK_UNAVAILABLE':
      case 'NETWORK_ERROR':
      case 'SERVICE_UNAVAILABLE':
      case 'INVALID_RESPONSE':
        return flowText(
          context,
          'Не удалось подключиться. Проверьте соединение и повторите.',
          'Желіге қосылмады. Байланысты тексеріп, қайталаңыз.',
          'Could not connect. Check your connection and retry.',
        );
      case 'OTP_INVALID':
      case 'INVALID_OTP':
      case 'OTP_INVALID_OR_EXPIRED':
        return flowText(
          context,
          'Неверный или устаревший код. Запросите новый.',
          'Код қате немесе ескірген. Жаңасын сұраңыз.',
          'Invalid or expired code. Request a new one.',
        );
      case 'DEMO_SESSION_INVALID':
        return flowText(
          context,
          'Срок сессии истёк. Получите новый тестовый номер.',
          'Сессия мерзімі аяқталды. Жаңа сынақ нөмірін алыңыз.',
          'The session expired. Get a new test number.',
        );
      case 'INVALID_PHONE':
      case 'PHONE_COUNTRY_NOT_SUPPORTED':
        return flowText(
          context,
          'Нужен казахстанский мобильный номер, например +77001234567.',
          'Қазақстандық ұялы нөмір керек, мысалы +77001234567.',
          'Enter a Kazakhstan mobile number, for example +77001234567.',
        );
      case 'SMS_SEND_FAILED':
      case 'OTP_PROVIDER_NOT_CONFIGURED':
        return flowText(
          context,
          'Не получилось отправить СМС. Попробуйте ещё раз через минуту.',
          'СМС жіберілмеді. Бір минуттан кейін қайталап көріңіз.',
          'We could not send the SMS. Try again in a minute.',
        );
      case 'OTP_RATE_LIMITED':
        return flowText(
          context,
          'Слишком много запросов кода. Попробуйте через час.',
          'Код тым көп сұралды. Бір сағаттан кейін қайталаңыз.',
          'Too many code requests. Try again in an hour.',
        );
      case 'OTP_RESEND_DELAY':
        return flowText(
          context,
          'Немного подождите перед повторной отправкой кода.',
          'Кодты қайта сұрамас бұрын сәл күтіңіз.',
          'Wait a moment before requesting another code.',
        );
      case 'DRAFT_VERSION_CONFLICT':
        return flowText(
          context,
          'Ответы изменены в другом сеансе. Загрузите сохранённую версию, чтобы продолжить.',
          'Жауаптар басқа сессияда өзгертілді. Жалғастыру үшін сақталған нұсқаны жүктеңіз.',
          'Answers changed in another session. Load the saved version to continue.',
        );
      case 'MEMBER_VERSION_CONFLICT':
      case 'PLAN_STALE':
      case 'PROFILE_CHANGED':
        return flowText(
          context,
          'Данные изменились. Обновите анкету и подберите рацион заново.',
          'Деректер өзгерді. Сауалнаманы жаңартып, мәзірді қайта таңдаңыз.',
          'Your information changed. Refresh the profile and rebuild the plan.',
        );
      case 'SUBSCRIBED_MEMBER_CHANGE':
        return flowText(
          context,
          'Участник уже связан с подпиской. Изменение даты рождения или удаление доступно через поддержку.',
          'Бұл қатысушы жазылымға қосылған. Туған күнін өзгерту немесе жою үшін қолдау қызметіне жазыңыз.',
          'This member has a subscription. Contact support to change their birth date or remove them.',
        );
      case 'NO_SAFE_MEAL':
      case 'NO_SAFE_MEAL_FOR_SLOT':
      case 'MENU_NOT_PUBLISHED':
      case 'INCOMPLETE_MENU':
      case 'MENU_INCOMPLETE':
        return flowText(
          context,
          'Для всех приёмов пищи пока не хватает подходящих блюд. Мы сохранили ограничения — подберите другой период или обратитесь в поддержку.',
          'Барлық ас уақытына сай тағамдар жеткіліксіз. Шектеулер сақталды. Басқа кезеңді таңдаңыз немесе қолдауға жазыңыз.',
          'There are not enough suitable dishes for every meal. Your restrictions are saved. Choose another period or contact support.',
        );
      case 'PREFERENCES_CONFIRMATION_REQUIRED':
        return flowText(
          context,
          'В рационе есть нелюбимые продукты. Проверьте состав и подтвердите вариант.',
          'Мәзірде ұнамайтын өнімдер бар. Құрамын тексеріп, нұсқаны растаңыз.',
          'The plan includes foods you dislike. Review the ingredients and confirm this option.',
        );
      case 'UNSAFE_ADDON':
      case 'UNSAFE_MEAL_SELECTION':
        return flowText(
          context,
          'Этот продукт не подходит по текущим ограничениям. Выберите другой вариант.',
          'Бұл өнім қазіргі шектеулерге сай емес. Басқа нұсқаны таңдаңыз.',
          'This item does not meet the current restrictions. Choose another option.',
        );
      case 'DEMO_NUMBERS_EXHAUSTED':
        return flowText(
          context,
          'Свободные тестовые номера закончились. Обратитесь к организатору показа.',
          'Бос сынақ нөмірлері таусылды. Көрсетілім ұйымдастырушысына хабарласыңыз.',
          'No test numbers are available. Contact the presentation host.',
        );
      case 'INVALID_CREDENTIALS':
        return flowText(
          context,
          'Проверьте номер телефона и пароль.',
          'Телефон нөмірі мен құпиясөзді тексеріңіз.',
          'Check your phone number and password.',
        );
      case 'ALLERGY_REVIEW_REQUIRED':
        return flowText(
          context,
          'Ограничение требует проверки. Мы сохранили его для специалиста.',
          'Шектеуді маман тексеруі керек. Деректер сақталды.',
          'This restriction needs review. Your information has been saved.',
        );
    }
    return flowText(
      context,
      'Не удалось выполнить действие. Проверьте данные и повторите.',
      'Әрекет орындалмады. Деректерді тексеріп, қайталаңыз.',
      'Could not complete this action. Check your details and retry.',
    );
  }
  return flowText(
    context,
    'Не удалось выполнить действие. Проверьте соединение и повторите.',
    'Әрекет орындалмады. Байланысты тексеріп, қайталаңыз.',
    'Could not complete this action. Check your connection and retry.',
  );
}

const _paper = JantokColors.ivory,
    _green = JantokColors.progressGreen,
    _ink = JantokColors.forest;
ThemeData onboardingTheme(BuildContext context) => Theme.of(context).copyWith(
  scaffoldBackgroundColor: _paper,
  colorScheme: Theme.of(context).colorScheme
      .copyWith(primary: JantokColors.forestSoft, surface: _paper),
  filledButtonTheme: FilledButtonThemeData(
    style:
        FilledButton.styleFrom(
          backgroundColor: _green,
          foregroundColor: _ink,
          disabledForegroundColor: JantokColors.muted,
          disabledBackgroundColor: JantokColors.sageLight,
          minimumSize: const Size(160, 56),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: 'Onest',
            fontFamilyFallback: [],
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ).copyWith(
          animationDuration: const Duration(milliseconds: 180),
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.focused)
                  ? JantokColors.forest
                  : Colors.transparent,
              width: 2,
            ),
          ),
        ),
  ),
);

class JantokMascot extends StatefulWidget {
  const JantokMascot({
    super.key,
    this.height = 205,
    this.scene = 'welcome',
    this.celebrate = false,
  });
  final double height;
  final String scene;
  final bool celebrate;
  @override
  State<JantokMascot> createState() => _JantokMascotState();
}

class _JantokMascotState extends State<JantokMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      motion.stop();
    } else if (!motion.isAnimating) {
      motion.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: flowText(
        context,
        'Помощник Jantok',
        'Jantok көмекшісі',
        'Jantok companion',
      ),
      image: true,
      child: SizedBox(
        height: widget.height,
        child: AnimatedBuilder(
          animation: motion,
          builder: (context, child) => Transform.translate(
            offset: Offset(
              0,
              reduced ? 0 : math.sin(motion.value * math.pi) * -5,
            ),
            child: Transform.rotate(
              angle: reduced ? 0 : (motion.value - .5) * .025,
              child: child,
            ),
          ),
          child: Image.asset(
            'assets/mascot/${widget.scene}.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            errorBuilder: (_, e, s) =>
                Image.asset('assets/mascot/welcome.png', fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}

class WelcomeFlow extends ConsumerWidget {
  const WelcomeFlow({super.key});
  Future<void> begin(WidgetRef ref, bool register) async {
    await ref
        .read(legacy.storageProvider)
        .write(
          key: 'registration_intent',
          value: register ? 'new' : 'existing',
        );
    await ref.read(stage.onboardingProvider.notifier).complete();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Theme(
    data: onboardingTheme(context),
    child: Scaffold(
      backgroundColor: _paper,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 20,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'jantok',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0,
                            color: _ink,
                          ),
                        ),
                        const stage.CompactLanguagePicker(),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 240,
                          height: 240,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [JantokColors.sageLight, _paper],
                            ),
                          ),
                        ),
                        const JantokMascot(height: 290),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      flowText(
                        context,
                        'Забота начинается\nс хорошей еды',
                        'Қамқорлық дәмді\nастан басталады',
                        'Good food.\nA little more care.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 24,
                        height: 1.16,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                        letterSpacing: 0,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      flowText(
                        context,
                        'Познакомимся с вашей семьёй, подберём питание для каждого и доставим готовые блюда.',
                        'Отбасыңызбен танысып, әрқайсысына ас мәзірін таңдаймыз және дайын тағамды жеткіземіз.',
                        'Meet your family, find meals for everyone, and have them delivered ready to enjoy.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.55,
                        color: JantokColors.muted,
                      ),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => begin(ref, true),
                        label: Text(
                          flowText(context, 'Начать', 'Бастау', 'Get started'),
                        ),
                        icon: const JantokIcon(Icons.arrow_forward_rounded),
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PublicCatalogScreen(
                              onStart: () {
                                Navigator.of(context).pop();
                                begin(ref, true);
                              },
                            ),
                          ),
                        ),
                        icon: const JantokIcon(Icons.restaurant_menu_rounded),
                        label: Text(
                          flowText(
                            context,
                            'Посмотреть меню и цены',
                            'Мәзір мен бағаны көру',
                            'See menu and prices',
                          ),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => begin(ref, false),
                      child: Text(
                        flowText(
                          context,
                          'Уже есть аккаунт',
                          'Аккаунтым бар',
                          'I already have an account',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class NewAuthScreen extends ConsumerStatefulWidget {
  const NewAuthScreen({super.key, this.initialError});
  final String? initialError;
  @override
  ConsumerState<NewAuthScreen> createState() => _NewAuthScreenState();
}

class _NewAuthScreenState extends ConsumerState<NewAuthScreen> {
  final phone = TextEditingController(),
      password = TextEditingController(),
      confirm = TextEditingController(),
      first = TextEditingController(),
      last = TextEditingController(),
      code = TextEditingController(),
      referral = TextEditingController();
  bool register = false, busy = false, hidden = true;
  int step = 0, seconds = 0;
  String? error, demoToken, challengeId;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    ref.read(legacy.storageProvider).read(key: 'registration_intent').then((v) {
      if (mounted) {
        setState(() => register = v == 'new');
        if (register &&
            const bool.fromEnvironment('DEMO_REGISTRATION_ENABLED')) {
          demoNumber();
        }
      }
    });
  }

  @override
  void dispose() {
    for (final c in [phone, password, confirm, first, last, code, referral]) {
      c.dispose();
    }
    timer?.cancel();
    super.dispose();
  }

  Future<void> demoNumber() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final api = ref.read(legacy.apiProvider);
      final v = await api.call(
        'POST',
        '/auth/demo/session',
        authenticated: false,
        body: {'deviceId': await api.deviceId()},
      );
      if (mounted) {
        setState(() {
          phone.text = '${v['phone']}';
          demoToken = '${v['demoSessionToken']}';
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = flowError(context, e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool validPhone() {
    final value = phone.text.trim().replaceAll(RegExp(r'[\s()\-]'), '');
    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(value)) {
      setState(
        () => error = flowText(
          context,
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

  Future<void> requestCode({bool resend = false}) async {
    if (!validPhone()) return;
    if (!resend &&
        (first.text.trim().isEmpty ||
            last.text.trim().isEmpty ||
            password.text.length < 8 ||
            password.text != confirm.text)) {
      setState(
        () => error = flowText(
          context,
          'Заполните имя и фамилию. Пароль — минимум 8 символов; оба пароля должны совпадать.',
          'Аты-жөніңізді толтырыңыз. Құпиясөз кемінде 8 таңбадан тұрып, екеуі сәйкес болуы керек.',
          'Enter your name. Use at least 8 characters and matching passwords.',
        ),
      );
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
        body: {
          'phone': phone.text.trim(),
          'deviceId': await api.deviceId(),
          if (demoToken != null) 'demoSessionToken': demoToken,
        },
      );
      if (!mounted) return;
      setState(() {
        challengeId = '${data['challengeId']}';
        step = 2;
        if (data['demoCode'] != null) code.text = '${data['demoCode']}';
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
    } catch (e) {
      if (mounted) setState(() => error = flowError(context, e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (!validPhone()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      error = null;
      busy = true;
    });
    if (register) {
      await ref
          .read(legacy.authProvider.notifier)
          .verify(
            phone.text.trim(),
            code.text.trim(),
            first.text.trim(),
            last.text.trim(),
            referral.text.trim(),
            password.text,
            demoToken,
            challengeId,
          );
    } else {
      await ref
          .read(legacy.authProvider.notifier)
          .login(phone.text.trim(), password.text);
    }
    if (mounted) {
      final auth = ref.read(legacy.authProvider);
      setState(() {
        busy = false;
        if (auth.hasError) error = flowError(context, auth.error!);
      });
    }
  }

  Widget field(
    TextEditingController c,
    String label, {
    TextInputType? keyboard,
    bool secret = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextField(
      controller: c,
      keyboardType: keyboard,
      obscureText: secret && hidden,
      autocorrect: !secret,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: secret
            ? IconButton(
                onPressed: () => setState(() => hidden = !hidden),
                icon: JantokIcon(
                  hidden
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                ),
              )
            : null,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Theme(
    data: onboardingTheme(context),
    child: Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _paper,
        title: const Text(
          'jantok',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -1),
        ),
        centerTitle: true,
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
                    setState(() {
                      register = !register;
                      error = null;
                    });
                  }
                },
          icon: const JantokIcon(Icons.arrow_back_ios_new_rounded, size: 20),
        ),
        actions: const [stage.CompactLanguagePicker()],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
              children: [
                JantokMascot(height: step == 2 ? 170 : 145),
                const SizedBox(height: 16),
                Text(
                  register
                      ? (step == 0
                            ? flowText(
                                context,
                                'Сохраним ваш рацион',
                                'Ас мәзіріңізді сақтаймыз',
                                'Keep your plan close',
                              )
                            : step == 1
                            ? flowText(
                                context,
                                'Давайте познакомимся',
                                'Танысайық',
                                'Let’s get to know you',
                              )
                            : flowText(
                                context,
                                'Подтвердите номер',
                                'Нөмірді растаңыз',
                                'Confirm your number',
                              ))
                      : flowText(
                          context,
                          'С возвращением',
                          'Қайта келгеніңізге қуаныштымыз',
                          'Welcome back',
                        ),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  step == 2
                      ? phone.text
                      : flowText(
                          context,
                          'Ваша семья, предпочтения и заказы — в одном месте.',
                          'Отбасыңыз, талғамыңыз және тапсырыстарыңыз — бір жерде.',
                          'Your family, preferences and orders, all together.',
                        ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: JantokColors.muted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                if (!register || step == 0) ...[
                  field(
                    phone,
                    flowText(context, 'Телефон', 'Телефон', 'Phone'),
                    keyboard: TextInputType.phone,
                  ),
                  if (register &&
                      const bool.fromEnvironment('DEMO_REGISTRATION_ENABLED'))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: busy ? null : demoNumber,
                        icon: const JantokIcon(
                          Icons.add_circle_rounded,
                          size: 18,
                        ),
                        label: Text(
                          flowText(
                            context,
                            'Получить номер для знакомства',
                            'Танысу үшін нөмір алу',
                            'Get a preview number',
                          ),
                        ),
                      ),
                    ),
                ],
                if (!register)
                  field(
                    password,
                    flowText(context, 'Пароль', 'Құпиясөз', 'Password'),
                    secret: true,
                  ),
                if (register && step == 1) ...[
                  field(first, flowText(context, 'Имя', 'Аты', 'First name')),
                  field(
                    last,
                    flowText(context, 'Фамилия', 'Тегі', 'Last name'),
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
                  ),
                  field(
                    confirm,
                    flowText(
                      context,
                      'Повторите пароль',
                      'Құпиясөзді қайталаңыз',
                      'Confirm password',
                    ),
                    secret: true,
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
                ],
                if (register && step == 2) ...[
                  field(
                    code,
                    flowText(
                      context,
                      'Код подтверждения',
                      'Растау коды',
                      'Verification code',
                    ),
                    keyboard: TextInputType.number,
                  ),
                  if (code.text.isNotEmpty && demoToken != null)
                    Text(
                      flowText(
                        context,
                        'Код подставлен',
                        'Код толтырылды',
                        'Code filled in',
                      ),
                      style: const TextStyle(color: JantokColors.forestSoft),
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
                ],
                if (error != null || widget.initialError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      error ?? widget.initialError!,
                      style: const TextStyle(color: JantokColors.danger),
                    ),
                  ),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () {
                          if (!register || step == 2) {
                            submit();
                          } else if (step == 0) {
                            if (!validPhone()) {
                              return;
                            } else {
                              setState(() {
                                step = 1;
                                error = null;
                              });
                            }
                          } else {
                            requestCode();
                          }
                        },
                  child: busy
                      ? const SizedBox(
                          width: 23,
                          height: 23,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          register
                              ? (step == 1
                                    ? flowText(
                                        context,
                                        'Получить код',
                                        'Код алу',
                                        'Get code',
                                      )
                                    : step == 2
                                    ? flowText(
                                        context,
                                        'Подтвердить',
                                        'Растау',
                                        'Confirm',
                                      )
                                    : flowText(
                                        context,
                                        'Продолжить',
                                        'Жалғастыру',
                                        'Continue',
                                      ))
                              : flowText(context, 'Войти', 'Кіру', 'Sign in'),
                        ),
                ),
                if (!register)
                  SmsLoginButton(enabled: !busy, phone: () => phone.text),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          register = !register;
                          step = 0;
                          error = null;
                          code.clear();
                        }),
                  child: Text(
                    register
                        ? flowText(
                            context,
                            'Уже есть аккаунт',
                            'Аккаунтым бар',
                            'I have an account',
                          )
                        : flowText(
                            context,
                            'Создать аккаунт',
                            'Аккаунт құру',
                            'Create an account',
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

class SetupGate extends ConsumerStatefulWidget {
  const SetupGate({super.key});
  @override
  ConsumerState<SetupGate> createState() => _SetupGateState();
}

class _SetupGateState extends ConsumerState<SetupGate> {
  bool loading = true, setup = false, ownFamilyChosen = false;
  List<Map<String, dynamic>> invitations = [];
  Object? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final api = ref.read(legacy.apiProvider);
      final h = await api.call('GET', '/household');
      final members = (h['members'] as List?) ?? [];
      final needsSetup =
          members.isEmpty ||
          members.any((m) => m['profile']?['questionnaireCompletedAt'] == null);
      // A new account invited as the second adult can join instead of
      // filling in a family of its own.
      var pending = <Map<String, dynamic>>[];
      if (needsSetup && members.isEmpty && h['access'] != 'CO_ADULT') {
        try {
          pending = (await api.callList(
            'GET',
            '/household/invitations',
          )).cast<Map<String, dynamic>>();
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          setup = needsSetup;
          invitations = pending;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e;
          loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const stage.SplashScreen();
    if (error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(flowError(context, error!)),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      loading = true;
                      error = null;
                    });
                    load();
                  },
                  child: Text(
                    flowText(context, 'Повторить', 'Қайталау', 'Retry'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (setup && invitations.isNotEmpty && !ownFamilyChosen) {
      return InvitationChoiceScreen(
        invitations: invitations,
        onAccepted: () {
          setState(() {
            loading = true;
            invitations = [];
          });
          load();
        },
        onOwnFamily: () => setState(() => ownFamilyChosen = true),
      );
    }
    return setup ? const FamilySetupFlow() : const stage.MainShell();
  }
}

class FamilySetupFlow extends ConsumerStatefulWidget {
  const FamilySetupFlow({super.key, this.editMemberId});
  final String? editMemberId;
  @override
  ConsumerState<FamilySetupFlow> createState() => _FamilySetupFlowState();
}

class _FamilySetupFlowState extends ConsumerState<FamilySetupFlow>
    with WidgetsBindingObserver {
  Map<String, dynamic> catalogs = {}, household = {}, answers = {};
  List<Map<String, dynamic>> members = [], results = [];
  bool loading = true, busy = false, draftConflict = false;
  final confirmedRecommendations = <String>{};
  final pendingMemberIds = <String, String>{};
  String phase = 'family', search = '', allergySearch = '';
  int memberIndex = 0,
      stepIndex = 0,
      draftVersion = 0,
      inputGeneration = 0,
      resultMember = 0,
      resultDay = 0;
  String? error, startDate;
  Timer? debounce;
  Future<void> persistence = Future.value();
  final scroll = ScrollController();
  Map<String, dynamic> get member =>
      members[memberIndex.clamp(0, members.length - 1)];
  Map<String, dynamic> get answer =>
      answers['${member['id']}'] as Map<String, dynamic>;
  List<Map<String, dynamic>> entries(String key) =>
      (catalogs[key] as List? ?? []).whereType<Map<String, dynamic>>().toList();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive && !loading && !draftConflict) {
      debounce?.cancel();
      saveProgress();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    debounce?.cancel();
    scroll.dispose();
    super.dispose();
  }

  Map<String, dynamic> initialAnswer(Map<String, dynamic> m) {
    final p = m['profile'] as Map<String, dynamic>? ?? {};
    return {
      'biologicalSex': p['biologicalSex'] ?? 'UNSPECIFIED',
      'heightCm': p['heightCm']?.toString() ?? '',
      'weightKg': p['weightKg']?.toString() ?? '',
      'goal': p['goal'] ?? 'MAINTAIN',
      'activityLevelId': p['activityLevelId'],
      'sportIntensity': p['sportIntensity'] ?? 'NONE',
      'sportHoursPerWeek': p['sportHoursPerWeek']?.toString() ?? '0',
      'sportTypeIds': (m['sports'] as List? ?? [])
          .map((x) => x['sportTypeId'])
          .toList(),
      'dietTypeId': p['dietTypeId'],
      'portionPreference': p['portionPreference'] ?? 'RECOMMENDED',
      'allergyDeclarationStatus':
          p['allergyDeclarationStatus'] ?? 'NOT_ANSWERED',
      'allergies': (m['allergies'] as List? ?? [])
          .map(
            (x) => {
              if (x['allergenId'] != null) 'allergenId': x['allergenId'],
              if (x['freeText'] != null) 'freeText': x['freeText'],
            },
          )
          .toList(),
      'preferences': <Map<String, dynamic>>[],
      'notes': p['notes'] ?? '',
    };
  }

  Future<void> load() async {
    try {
      final api = ref.read(legacy.apiProvider);
      final values = await Future.wait([
        api.call('GET', '/household'),
        api.call('GET', '/catalogs/questionnaire'),
        api.call('GET', '/household/onboarding-draft'),
      ]);
      if (!mounted) return;
      inputGeneration++;
      answers = {};
      household = values[0];
      catalogs = values[1];
      members = (household['members'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();
      for (final m in members) {
        answers['${m['id']}'] = initialAnswer(m);
      }
      final draft = values[2];
      draftVersion = (draft['version'] as num?)?.toInt() ?? 0;
      final payload = draft['payload'] as Map<String, dynamic>? ?? {};
      if (widget.editMemberId != null) {
        memberIndex = members.indexWhere((m) => m['id'] == widget.editMemberId);
        if (memberIndex < 0) memberIndex = 0;
        phase = members.isEmpty ? 'family' : 'questions';
      } else if (payload.isNotEmpty) {
        final saved = payload['answers'];
        if (saved is Map) {
          for (final m in members) {
            if (saved['${m['id']}'] is Map) {
              answers['${m['id']}'] = Map<String, dynamic>.from(
                saved['${m['id']}'] as Map,
              );
            }
          }
        }
        phase = '${payload['phase'] ?? 'family'}';
        memberIndex = ((payload['memberIndex'] as num?)?.toInt() ?? 0).clamp(
          0,
          math.max(0, members.length - 1),
        );
        final savedStep = (payload['stepIndex'] as num?)?.toInt() ?? 0;
        stepIndex =
            (payload['flowVersion'] == 2
                    ? savedStep
                    : (savedStep >= 8
                          ? 6
                          : savedStep >= 5
                          ? 5
                          : savedStep))
                .clamp(0, 6);
        for (final value in answers.values) {
          value['preferences'] = <Map<String, dynamic>>[];
        }
        if (phase == 'result' || phase == 'building' || phase == 'complete') {
          phase = 'family';
        }
      }
      setState(() {
        loading = false;
        draftConflict = false;
        error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          error = flowError(context, e);
          loading = false;
        });
      }
    }
  }

  Future<void> persist() {
    final payload = {
      'flowVersion': 2,
      'phase': phase,
      'memberIndex': memberIndex,
      'stepIndex': stepIndex,
      'answers': answers,
    };
    final copy = jsonDecode(jsonEncode(payload));
    final api = ref.read(legacy.apiProvider);
    final step = phase;
    final currentId = members.isEmpty ? null : member['id'];
    persistence = persistence.catchError((Object _) {}).then((_) async {
      if (draftConflict) {
        throw ApiException('DRAFT_VERSION_CONFLICT', 'Draft conflict');
      }
      try {
        final v = await api.call(
          'PUT',
          '/household/onboarding-draft',
          body: {
            'expectedVersion': draftVersion,
            'step': step,
            'currentMemberId': currentId,
            'payload': copy,
          },
        );
        draftVersion = (v['version'] as num).toInt();
      } catch (e) {
        if (e is ApiException && e.code == 'DRAFT_VERSION_CONFLICT') {
          draftConflict = true;
          if (mounted) setState(() => error = flowError(context, e));
        }
        rethrow;
      }
    });
    return persistence;
  }

  Future<void> reloadDraft() async {
    debounce?.cancel();
    await persistence.catchError((Object _) {});
    if (!mounted) return;
    setState(() {
      loading = true;
      phase = 'family';
      stepIndex = 0;
      memberIndex = 0;
    });
    await load();
    top();
  }

  bool preferenceConfirmationNeeded(Map<String, dynamic> result) =>
      result['inputSnapshot']?['requiresPreferenceConfirmation'] == true &&
      result['inputSnapshot']?['preferenceConfirmed'] != true &&
      !confirmedRecommendations.contains(result['id']);

  String newMemberId() {
    final random = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final value = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${value.substring(0, 8)}-${value.substring(8, 12)}-${value.substring(12, 16)}-${value.substring(16, 20)}-${value.substring(20)}';
  }

  void changed(String key, dynamic value) {
    setState(() => answer[key] = value);
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 500), () {
      persist().catchError((Object e) {
        if (mounted) setState(() => error = flowError(context, e));
      });
    });
  }

  void top() {
    if (scroll.hasClients) {
      scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 230),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> addMember([Map<String, dynamic>? existing]) async {
    final name = TextEditingController(text: '${existing?['firstName'] ?? ''}');
    DateTime birth =
        DateTime.tryParse('${existing?['birthDate']}') ?? DateTime(1995, 1, 1);
    bool birthChosen = existing != null;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            MediaQuery.viewInsetsOf(ctx).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                flowText(
                  ctx,
                  'Кто будет с нами?',
                  'Бізбен кім болады?',
                  'Who’s joining us?',
                ),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: name,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: flowText(ctx, 'Имя', 'Аты', 'First name'),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () async {
                  final selected = await showDatePicker(
                    useRootNavigator: false,
                    context: ctx,
                    initialDate: birth,
                    firstDate: DateTime(1900),
                    lastDate: DateTime.now(),
                    initialDatePickerMode: DatePickerMode.year,
                  );
                  if (selected != null) {
                    setLocal(() {
                      birth = selected;
                      birthChosen = true;
                    });
                  }
                },
                icon: const JantokIcon(Icons.cake_rounded),
                label: Text(
                  birthChosen
                      ? DateFormat.yMMMd(
                          Localizations.localeOf(ctx).languageCode,
                        ).format(birth)
                      : flowText(
                          ctx,
                          'Дата рождения',
                          'Туған күні',
                          'Date of birth',
                        ),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () {
                  if (name.text.trim().isNotEmpty && birthChosen) {
                    Navigator.pop(ctx, true);
                  }
                },
                child: Text(flowText(ctx, 'Сохранить', 'Сақтау', 'Save')),
              ),
            ],
          ),
        ),
      ),
    );
    final firstName = name.text.trim();
    name.dispose();
    if (ok != true || !mounted) return;
    setState(() => busy = true);
    try {
      final api = ref.read(legacy.apiProvider);
      final data = {
        'firstName': firstName,
        if (existing == null)
          'clientId': pendingMemberIds.putIfAbsent(
            '$firstName-${DateFormat('yyyy-MM-dd').format(birth)}',
            newMemberId,
          ),
        'birthDate': DateFormat('yyyy-MM-dd').format(birth),
        if (existing != null) 'version': existing['version'],
      };
      await api.call(
        existing == null ? 'POST' : 'PATCH',
        existing == null
            ? '/household/members'
            : '/household/members/${existing['id']}',
        body: data,
      );
      final h = await api.call('GET', '/household');
      if (!mounted) return;
      setState(() {
        household = h;
        members = (h['members'] as List)
            .whereType<Map<String, dynamic>>()
            .toList();
        for (final m in members) {
          answers.putIfAbsent('${m['id']}', () => initialAnswer(m));
        }
        error = null;
      });
      await persist();
    } catch (e) {
      if (mounted) setState(() => error = flowError(context, e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> removeMember(Map<String, dynamic> target) async {
    final confirmed = await showDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          flowText(
            ctx,
            'Удалить участника?',
            'Қатысушыны жою керек пе?',
            'Remove this member?',
          ),
        ),
        content: Text(
          flowText(
            ctx,
            'Анкета ${target['firstName']} будет удалена из семьи.',
            '${target['firstName']} сауалнамасы отбасынан жойылады.',
            '${target['firstName']} and their profile will be removed from the family.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(flowText(ctx, 'Отмена', 'Бас тарту', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(flowText(ctx, 'Удалить', 'Жою', 'Remove')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    debounce?.cancel();
    setState(() => busy = true);
    try {
      await ref
          .read(legacy.apiProvider)
          .call(
            'DELETE',
            '/household/members/${target['id']}?version=${target['version']}',
          );
      if (!mounted) return;
      setState(() {
        members.removeWhere((m) => m['id'] == target['id']);
        answers.remove('${target['id']}');
        memberIndex = memberIndex.clamp(0, math.max(0, members.length - 1));
        pendingMemberIds.removeWhere((_, id) => id == target['id']);
        error = null;
      });
      await persist();
    } catch (e) {
      if (mounted) setState(() => error = flowError(context, e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String? validate() {
    final a = answer;
    if (stepIndex == 0) {
      final h = double.tryParse('${a['heightCm']}'.replaceAll(',', '.'));
      final w = double.tryParse('${a['weightKg']}'.replaceAll(',', '.'));
      if (h == null ||
          w == null ||
          !h.isFinite ||
          !w.isFinite ||
          h < 30 ||
          h > 260 ||
          w < 2 ||
          w > 500) {
        return flowText(
          context,
          'Укажите рост и вес в допустимом диапазоне.',
          'Бой мен салмақты дұрыс енгізіңіз.',
          'Enter a valid height and weight.',
        );
      }
    }
    if (stepIndex == 2) {
      final hours = double.tryParse(
        '${a['sportHoursPerWeek']}'.replaceAll(',', '.'),
      );
      if (hours == null || !hours.isFinite || hours < 0 || hours > 168) {
        return flowText(
          context,
          'Укажите от 0 до 168 часов спорта в неделю.',
          'Аптасына 0–168 сағат спортты көрсетіңіз.',
          'Enter 0–168 sport hours per week.',
        );
      }
    }
    if (stepIndex == 2 && a['activityLevelId'] == null) {
      return flowText(
        context,
        'Выберите уровень активности',
        'Белсенділік деңгейін таңдаңыз',
        'Choose an activity level',
      );
    }
    if (stepIndex == 3 && a['dietTypeId'] == null) {
      return flowText(
        context,
        'Выберите тип питания',
        'Тамақтану түрін таңдаңыз',
        'Choose your diet',
      );
    }
    if (stepIndex == 4 && a['allergyDeclarationStatus'] == 'NOT_ANSWERED') {
      return flowText(
        context,
        'Отметьте аллергены или «Нет известных аллергий».',
        'Аллергендерді немесе «Белгілі аллергия жоқ» таңдаңыз.',
        'Select allergens or “No known allergies”.',
      );
    }
    return null;
  }

  Future<void> next() async {
    if (busy || draftConflict) return;
    FocusScope.of(context).unfocus();
    debounce?.cancel();
    setState(() => error = null);
    if (phase == 'family') {
      if (members.isEmpty) {
        await addMember();
        return;
      }
      setState(() {
        phase = 'questions';
        memberIndex = 0;
        stepIndex = 0;
      });
      await saveProgress();
      top();
      return;
    }
    final invalid = validate();
    if (invalid != null) {
      setState(() => error = invalid);
      return;
    }
    if (stepIndex < 6) {
      setState(() {
        stepIndex++;
        search = '';
        allergySearch = '';
      });
      await saveProgress();
      top();
      return;
    }
    setState(() => busy = true);
    try {
      final a = answer;
      final savedProfile = await ref
          .read(legacy.apiProvider)
          .call(
            'PUT',
            '/household/members/${member['id']}/questionnaire',
            body: {
              ...a,
              'preferences': <Map<String, dynamic>>[],
              'heightCm': double.parse('${a['heightCm']}'.replaceAll(',', '.')),
              'weightKg': double.parse('${a['weightKg']}'.replaceAll(',', '.')),
              'sportHoursPerWeek':
                  double.tryParse(
                    '${a['sportHoursPerWeek']}'.replaceAll(',', '.'),
                  ) ??
                  0,
            },
          );
      member['profile'] = savedProfile;
      if (widget.editMemberId != null || memberIndex == members.length - 1) {
        await buildPlan();
      } else {
        setState(() {
          memberIndex++;
          stepIndex = 0;
          search = '';
        });
        await persist();
        top();
      }
    } catch (e) {
      if (mounted) setState(() => error = flowError(context, e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> saveProgress() async {
    try {
      await persist();
    } catch (e) {
      if (mounted) setState(() => error = flowError(context, e));
    }
  }

  Future<void> buildPlan() async {
    if (!mounted) return;
    setState(() {
      phase = 'building';
      busy = true;
      error = null;
    });
    try {
      await persist();
      final api = ref.read(legacy.apiProvider);
      final options = await api.call('GET', '/subscriptions/options');
      startDate = '${options['earliestStartDate']}';
      final built = <Map<String, dynamic>>[];
      for (final m in members) {
        built.add(
          await api.call(
            'POST',
            '/members/${m['id']}/recommendations',
            body: {'serviceStartDate': startDate},
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        results = built;
        phase = 'result';
        resultMember = 0;
        resultDay = 0;
      });
      await persist();
    } catch (e) {
      if (mounted) {
        setState(() {
          error = flowError(context, e);
          phase = 'building';
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> back() async {
    if (busy) return;
    if (phase == 'questions') {
      setState(() {
        if (stepIndex > 0) {
          stepIndex--;
        } else if (memberIndex > 0) {
          memberIndex--;
          stepIndex = 6;
        } else {
          phase = 'family';
        }
        error = null;
      });
      await saveProgress();
      top();
    } else if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const stage.MainShell()),
      );
    }
  }

  Widget input(String key, String label, {TextInputType? keyboard}) =>
      TextFormField(
        key: ValueKey('${member['id']}-$key-$inputGeneration'),
        initialValue: '${answer[key] ?? ''}',
        keyboardType: keyboard,
        onChanged: (v) => changed(key, v),
        decoration: InputDecoration(labelText: label),
      );
  Widget choice(
    String label,
    IconData icon,
    bool selected,
    VoidCallback tap, {
    String? detail,
    String? artworkCode,
  }) => AnimatedContainer(
    duration: const Duration(milliseconds: 180),
    decoration: BoxDecoration(
      color: selected ? JantokColors.sageLight : JantokColors.cream,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: selected ? _green : Colors.transparent,
        width: 2,
      ),
      boxShadow: const [
        BoxShadow(
          color: JantokColors.softShadow,
          blurRadius: 10,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: JantokTapTarget(
        hoverDuration: const Duration(milliseconds: 180),
        borderRadius: BorderRadius.circular(24),
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: selected
                          ? JantokColors.sageLight
                          : JantokColors.ivory,
                      shape: BoxShape.circle,
                    ),
                    child: artworkCode == null
                        ? JantokIcon(icon, size: 32, color: JantokColors.muted)
                        : AllergenArtwork(artworkCode),
                  ),
                  if (selected)
                    const Positioned(
                      right: -7,
                      bottom: -2,
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: _green,
                        child: JantokIcon(
                          Icons.check,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: _ink,
                ),
              ),
              if (detail != null) ...[
                const SizedBox(height: 4),
                Text(
                  detail,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: JantokColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
  Widget grid(List<Widget> children) => LayoutBuilder(
    builder: (ctx, c) {
      final width = (c.maxWidth - 12) / 2;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: children
            .map((w) => SizedBox(width: width, child: w))
            .toList(),
      );
    },
  );
  Widget questionBody() {
    final a = answer;
    switch (stepIndex) {
      case 0:
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: input(
                    'heightCm',
                    flowText(context, 'Рост, см', 'Бой, см', 'Height, cm'),
                    keyboard: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: input(
                    'weightKg',
                    flowText(context, 'Вес, кг', 'Салмақ, кг', 'Weight, kg'),
                    keyboard: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in ['FEMALE', 'MALE', 'UNSPECIFIED'])
                  ChoiceChip(
                    selected: a['biologicalSex'] == v,
                    label: Text(
                      v == 'FEMALE'
                          ? flowText(context, 'Женский', 'Әйел', 'Female')
                          : v == 'MALE'
                          ? flowText(context, 'Мужской', 'Ер', 'Male')
                          : flowText(
                              context,
                              'Не указывать',
                              'Көрсетпеу',
                              'Not specified',
                            ),
                    ),
                    onSelected: (_) => changed('biologicalSex', v),
                  ),
              ],
            ),
          ],
        );
      case 1:
        return grid([
          for (final e in [
            (
              'MAINTAIN',
              Icons.balance_rounded,
              flowText(
                context,
                'Сбалансированное · держать вес',
                'Теңгерімді · салмақты сақтау',
                'Balanced · maintain weight',
              ),
            ),
            (
              'LOSE_WEIGHT',
              Icons.spa_rounded,
              flowText(
                context,
                'Лёгкое · снизить вес',
                'Жеңіл · салмақты азайту',
                'Light · lose weight',
              ),
            ),
            (
              'GAIN_WEIGHT',
              Icons.trending_up_rounded,
              flowText(
                context,
                'Сытное · набрать вес',
                'Тойымды · салмақ қосу',
                'Hearty · gain weight',
              ),
            ),
            (
              'SPORT',
              Icons.fitness_center_rounded,
              flowText(
                context,
                'Спортивная цель',
                'Спорттық мақсат',
                'Sport & strength',
              ),
            ),
          ])
            choice(e.$3, e.$2, a['goal'] == e.$1, () => changed('goal', e.$1)),
        ]);
      case 2:
        return Column(
          children: [
            grid([
              for (final item in entries('activityLevels'))
                choice(
                  catalogText(context, item),
                  Icons.directions_walk_rounded,
                  a['activityLevelId'] == item['id'],
                  () => changed('activityLevelId', item['id']),
                ),
            ]),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              initialValue: '${a['sportIntensity']}',
              decoration: InputDecoration(
                labelText: flowText(
                  context,
                  'Тренировки',
                  'Жаттығу',
                  'Training',
                ),
              ),
              items: [
                for (final v in ['NONE', 'LIGHT', 'MODERATE', 'HIGH'])
                  DropdownMenuItem(
                    value: v,
                    child: Text(switch (v) {
                      'NONE' => flowText(
                        context,
                        'Пока без тренировок',
                        'Әзірге жаттығусыз',
                        'No training',
                      ),
                      'LIGHT' => flowText(context, 'Лёгкие', 'Жеңіл', 'Light'),
                      'MODERATE' => flowText(
                        context,
                        'Умеренные',
                        'Орташа',
                        'Moderate',
                      ),
                      _ => flowText(
                        context,
                        'Интенсивные',
                        'Қарқынды',
                        'Intense',
                      ),
                    }),
                  ),
              ],
              onChanged: (v) {
                changed('sportIntensity', v);
                if (v == 'NONE') {
                  changed('sportHoursPerWeek', '0');
                  changed('sportTypeIds', <String>[]);
                }
              },
            ),
            if (a['sportIntensity'] != 'NONE') ...[
              const SizedBox(height: 16),
              input(
                'sportHoursPerWeek',
                flowText(
                  context,
                  'Часов в неделю',
                  'Аптасына сағат',
                  'Hours per week',
                ),
                keyboard: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final s in entries('sportTypes'))
                    FilterChip(
                      label: Text(catalogText(context, s)),
                      selected: (a['sportTypeIds'] as List).contains(s['id']),
                      onSelected: (v) {
                        final ids = List<dynamic>.from(a['sportTypeIds']);
                        v ? ids.add(s['id']) : ids.remove(s['id']);
                        changed('sportTypeIds', ids);
                      },
                    ),
                ],
              ),
            ],
          ],
        );
      case 3:
        return grid([
          for (final d in entries('dietTypes'))
            choice(
              catalogText(context, d),
              Icons.restaurant_rounded,
              a['dietTypeId'] == d['id'],
              () => changed('dietTypeId', d['id']),
            ),
        ]);
      case 4:
        return allergyBody();
      case 5:
        return grid([
          for (final v in ['RECOMMENDED', 'SMALL', 'STANDARD', 'LARGE'])
            choice(
              switch (v) {
                'RECOMMENDED' => flowText(
                  context,
                  'Подобрать автоматически',
                  'Автоматты таңдау',
                  'Choose for me',
                ),
                'SMALL' => flowText(context, 'Небольшая', 'Шағын', 'Small'),
                'STANDARD' => flowText(
                  context,
                  'Стандартная',
                  'Стандартты',
                  'Standard',
                ),
                _ => flowText(context, 'Большая', 'Үлкен', 'Large'),
              },
              v == 'RECOMMENDED'
                  ? Icons.auto_awesome_rounded
                  : Icons.rice_bowl_rounded,
              a['portionPreference'] == v,
              () => changed('portionPreference', v),
            ),
        ]);
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                children: [
                  summaryRow(
                    flowText(
                      context,
                      'Параметры',
                      'Параметрлер',
                      'Measurements',
                    ),
                    '${a['heightCm']} ${flowText(context, 'см', 'см', 'cm')} · ${a['weightKg']} ${flowText(context, 'кг', 'кг', 'kg')}',
                    0,
                  ),
                  summaryRow(
                    flowText(context, 'Тип питания', 'Тамақтану түрі', 'Diet'),
                    catalogText(
                      context,
                      entries('dietTypes')
                              .where((x) => x['id'] == a['dietTypeId'])
                              .firstOrNull ??
                          {},
                    ),
                    3,
                  ),
                  summaryRow(
                    flowText(context, 'Аллергии', 'Аллергия', 'Allergies'),
                    a['allergyDeclarationStatus'] == 'NONE'
                        ? flowText(
                            context,
                            'Нет известных',
                            'Белгілі аллергия жоқ',
                            'None known',
                          )
                        : '${(a['allergies'] as List).length} ${flowText(context, 'выбрано', 'шектеу', 'selected')}',
                    4,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            input(
              'notes',
              flowText(
                context,
                'Что ещё учесть? (необязательно)',
                'Тағы нені ескерейік? (міндетті емес)',
                'Anything else? (optional)',
              ),
            ),
          ],
        );
    }
  }

  Widget summaryRow(String label, String value, int target) => Material(
    color: Colors.transparent,
    child: ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        label,
        style: const TextStyle(fontSize: 14, color: JantokColors.muted),
      ),
      subtitle: Text(
        value,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: _ink,
        ),
      ),
      trailing: const JantokIcon(Icons.edit_rounded, size: 18),
      onTap: () => setState(() => stepIndex = target),
    ),
  );
  Widget allergyBody() {
    final values = List<Map<String, dynamic>>.from(
      (answer['allergies'] as List).map(
        (e) => Map<String, dynamic>.from(e as Map),
      ),
    );
    final ids = values.map((x) => x['allergenId']).toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        choice(
          flowText(
            context,
            'Нет известных аллергий',
            'Белгілі аллергия жоқ',
            'No known allergies',
          ),
          Icons.verified_rounded,
          answer['allergyDeclarationStatus'] == 'NONE',
          () {
            changed('allergies', <Map<String, dynamic>>[]);
            changed('allergyDeclarationStatus', 'NONE');
          },
        ),
        const SizedBox(height: 12),
        grid([
          for (final al in entries('allergens'))
            choice(
              catalogText(context, al),
              allergenIcon('${al['code']}'),
              ids.contains(al['id']),
              () {
                final next = List<Map<String, dynamic>>.from(values);
                if (ids.contains(al['id'])) {
                  next.removeWhere((x) => x['allergenId'] == al['id']);
                } else {
                  next.add({'allergenId': al['id']});
                }
                changed('allergies', next);
                changed(
                  'allergyDeclarationStatus',
                  next.isEmpty ? 'NOT_ANSWERED' : 'DECLARED',
                );
              },
              artworkCode: '${al['code']}',
            ),
        ]),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: findAllergy,
          icon: const JantokIcon(Icons.search),
          label: Text(
            flowText(
              context,
              'Найти по названию или описать',
              'Атауы бойынша табу немесе сипаттау',
              'Search a name or describe',
            ),
          ),
        ),
        for (final value in values.where((v) => v['freeText'] != null))
          Chip(
            label: Text(
              '${value['freeText']} · ${flowText(context, 'на проверке', 'тексерілуде', 'needs review')}',
            ),
            onDeleted: () {
              values.remove(value);
              changed('allergies', values);
              changed(
                'allergyDeclarationStatus',
                values.isEmpty ? 'NOT_ANSWERED' : 'DECLARED',
              );
            },
          ),
      ],
    );
  }

  Future<void> findAllergy() async {
    final controller = TextEditingController();
    List<Map<String, dynamic>> found = [], segments = [];
    final selectedIds = <String>{};
    bool searching = false;
    String searchedText = '';
    String? localError;
    void saveValues(List<Map<String, dynamic>> additions) {
      final values = List<Map<String, dynamic>>.from(
        (answer['allergies'] as List).map(
          (v) => Map<String, dynamic>.from(v as Map),
        ),
      );
      for (final value in additions) {
        if (!values.any(
          (v) => value['allergenId'] != null
              ? v['allergenId'] == value['allergenId']
              : v['freeText']?.toString().toLowerCase() ==
                    value['freeText']?.toString().toLowerCase(),
        )) {
          values.add(value);
        }
      }
      changed('allergies', values);
      changed(
        'allergyDeclarationStatus',
        values.isEmpty ? 'NOT_ANSWERED' : 'DECLARED',
      );
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _paper,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            MediaQuery.viewInsetsOf(ctx).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                flowText(
                  ctx,
                  'Уточним ограничение',
                  'Шектеуді нақтылайық',
                  'Find your restriction',
                ),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                autofocus: true,
                maxLength: 200,
                onChanged: (_) => setLocal(() {
                  found = [];
                  segments = [];
                  selectedIds.clear();
                }),
                decoration: InputDecoration(
                  hintText: flowText(
                    ctx,
                    'Например: молоко, сүт, milk',
                    'Мысалы: сүт, молоко, milk',
                    'For example: milk, сүт, молоко',
                  ),
                ),
              ),
              FilledButton(
                onPressed: searching
                    ? null
                    : () async {
                        final query = controller.text.trim();
                        if (query.isEmpty) return;
                        setLocal(() {
                          searching = true;
                          localError = null;
                        });
                        try {
                          final data = await ref
                              .read(legacy.apiProvider)
                              .call(
                                'GET',
                                '/catalogs/allergy-search?q=${Uri.encodeQueryComponent(query)}',
                              );
                          if (!ctx.mounted || controller.text.trim() != query) {
                            return;
                          }
                          setLocal(() {
                            searchedText = query;
                            found = (data['matches'] as List? ?? [])
                                .whereType<Map<String, dynamic>>()
                                .toList();
                            segments = (data['segments'] as List? ?? [])
                                .whereType<Map<String, dynamic>>()
                                .toList();
                            selectedIds.clear();
                            if (found.isEmpty) {
                              localError = flowText(
                                ctx,
                                'Совпадений нет. Сохраните описание для проверки специалистом.',
                                'Сәйкестік жоқ. Сипаттаманы маман тексеруі үшін сақтаңыз.',
                                'No matches. Save the description for specialist review.',
                              );
                            }
                          });
                        } catch (e) {
                          if (ctx.mounted) {
                            setLocal(() => localError = flowError(ctx, e));
                          }
                        } finally {
                          if (ctx.mounted) setLocal(() => searching = false);
                        }
                      },
                child: Text(flowText(ctx, 'Найти', 'Іздеу', 'Search')),
              ),
              if (localError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(localError!),
                ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final item in found)
                        CheckboxListTile(
                          value: selectedIds.contains(item['id']),
                          title: Text(catalogText(ctx, item)),
                          subtitle: Text(
                            flowText(
                              ctx,
                              'Подтвердите это ограничение',
                              'Осы шектеуді растаңыз',
                              'Confirm this restriction',
                            ),
                          ),
                          onChanged: (value) => setLocal(() {
                            if (value == true) {
                              selectedIds.add('${item['id']}');
                            } else {
                              selectedIds.remove(item['id']);
                            }
                          }),
                        ),
                    ],
                  ),
                ),
              ),
              if (found.isNotEmpty)
                FilledButton(
                  onPressed: selectedIds.isEmpty
                      ? null
                      : () {
                          final selectedCodes = found
                              .where((v) => selectedIds.contains(v['id']))
                              .map((v) => v['code'])
                              .toSet();
                          final additions = <Map<String, dynamic>>[
                            for (final id in selectedIds) {'allergenId': id},
                          ];
                          for (final segment in segments) {
                            if (!(segment['codes'] as List? ?? []).any(
                              selectedCodes.contains,
                            )) {
                              final text = '${segment['text'] ?? ''}'.trim();
                              if (text.isNotEmpty) {
                                additions.add({'freeText': text});
                              }
                            }
                          }
                          if (segments.isEmpty && searchedText.isNotEmpty) {
                            additions.add({'freeText': searchedText});
                          }
                          saveValues(additions);
                          Navigator.pop(ctx);
                        },
                  child: Text(
                    flowText(
                      ctx,
                      'Применить выбранные',
                      'Таңдалғанын қолдану',
                      'Apply selected restrictions',
                    ),
                  ),
                ),
              TextButton(
                onPressed: () {
                  final text = controller.text.trim();
                  if (text.isEmpty) return;
                  saveValues([
                    {'freeText': text},
                  ]);
                  Navigator.pop(ctx);
                },
                child: Text(
                  flowText(
                    ctx,
                    'Сохранить описание для проверки',
                    'Сипаттаманы тексеруге сақтау',
                    'Save description for review',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    controller.dispose();
  }

  String question() => switch (stepIndex) {
    0 => flowText(
      context,
      'Уточним ваши параметры',
      'Параметрлеріңізді нақтылайық',
      'A little about you',
    ),
    1 => flowText(
      context,
      'Какая цель питания?',
      'Тамақтану мақсатыңыз қандай?',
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
      'Какой тип питания подходит?',
      'Қай тамақтану түрі қолайлы?',
      'What kind of diet suits you?',
    ),
    4 => flowText(
      context,
      'Есть ли аллергии?',
      'Аллергия бар ма?',
      'Any food allergies?',
    ),
    5 => flowText(
      context,
      'Какую порцию предпочитаете?',
      'Қандай порцияны қалайсыз?',
      'How big an appetite?',
    ),
    _ => flowText(
      context,
      'Всё верно?',
      'Бәрі дұрыс па?',
      'Does this look right?',
    ),
  };
  Widget resultBody() {
    final result = results[resultMember];
    final days =
        (result['menuProposal'] as List? ?? result['days'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
    final day = days.isEmpty
        ? <String, dynamic>{}
        : days[resultDay.clamp(0, days.length - 1)];
    final meals = (day['meals'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const JantokMascot(height: 135, scene: 'ready'),
        Text(
          flowText(
            context,
            'Ваш рацион готов',
            'Ас мәзіріңіз дайын',
            'Your plan is ready',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          flowText(
            context,
            'Забота о каждом — в каждой тарелке',
            'Әр тәрелкеде — әрқайсысына қамқорлық',
            'A little care in every plate',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(color: JantokColors.muted),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < members.length; i++)
              ChoiceChip(
                label: Text('${members[i]['firstName']}'),
                selected: i == resultMember,
                onSelected: (_) => setState(() {
                  resultMember = i;
                  resultDay = 0;
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < math.min(days.length, 7); i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      '${days[i]['date'] ?? days[i]['serviceDate']}'.substring(
                        5,
                      ),
                    ),
                    selected: i == resultDay,
                    onSelected: (_) => setState(() => resultDay = i),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (preferenceConfirmationNeeded(result))
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: JantokColors.goldLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Text(
                  flowText(
                    context,
                    'В некоторых блюдах есть нелюбимые продукты: подходящих альтернатив пока нет. Проверьте состав перед подтверждением.',
                    'Кейбір тағамдарда ұнамайтын өнімдер бар: балама әзірге жоқ. Растамас бұрын құрамын тексеріңіз.',
                    'Some dishes include foods you dislike because no suitable alternatives are available. Please review the ingredients.',
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    try {
                      await ref
                          .read(legacy.apiProvider)
                          .call(
                            'POST',
                            '/members/${members[resultMember]['id']}/recommendations/confirm',
                            body: {'recommendationId': result['id']},
                          );
                      if (!mounted) return;
                      setState(
                        () => confirmedRecommendations.add('${result['id']}'),
                      );
                    } catch (e) {
                      if (mounted) {
                        setState(() => error = flowError(context, e));
                      }
                    }
                  },
                  child: Text(
                    flowText(
                      context,
                      'Подтвердить этот вариант',
                      'Осы нұсқаны растау',
                      'Confirm this option',
                    ),
                  ),
                ),
              ],
            ),
          ),
        for (final meal in meals)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(25),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (meal['photoUrl'] != null)
                    Image.network(
                      '${meal['photoUrl']}',
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, e, s) => const SizedBox(
                        height: 100,
                        child: Center(
                          child: JantokIcon(Icons.restaurant, size: 40),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          meal['mealType'] == 'BREAKFAST'
                              ? flowText(
                                  context,
                                  'ЗАВТРАК',
                                  'ТАҢҒЫ АС',
                                  'BREAKFAST',
                                )
                              : meal['mealType'] == 'LUNCH'
                              ? flowText(context, 'ОБЕД', 'ТҮСКІ АС', 'LUNCH')
                              : flowText(context, 'УЖИН', 'КЕШКІ АС', 'DINNER'),
                          style: JantokType.overline.copyWith(
                            color: JantokColors.muted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          mealName(meal),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${flowText(context, 'Состав', 'Құрамы', 'Ingredients')}: ${(meal['ingredients'] as List? ?? []).whereType<Map<String, dynamic>>().map((ingredient) => catalogText(context, ingredient)).join(', ')}',
                          style: const TextStyle(fontSize: 14, height: 1.4),
                        ),
                        if (meal['requiresPreferenceConfirmation'] == true)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              flowText(
                                context,
                                'Есть нелюбимые продукты',
                                'Ұнамайтын өнімдер бар',
                                'Includes foods you dislike',
                              ),
                              style: const TextStyle(
                                color: JantokColors.danger,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        const SizedBox(height: 8),
                        Text(
                          '${meal['nutrition']?['caloriesKcal'] ?? meal['caloriesKcal'] ?? '—'} ${flowText(context, 'ккал', 'ккал', 'kcal')}',
                          style: const TextStyle(color: JantokColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (meals.length < 3)
          Text(
            flowText(
              context,
              'Проверьте доступность всех приёмов пищи перед оформлением.',
              'Рәсімдеу алдында барлық ас уақыттарын тексеріңіз.',
              'Check all meal slots before continuing.',
            ),
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed:
              meals.length < 3 ||
                  results.any(preferenceConfirmationNeeded) ||
                  busy ||
                  draftConflict
              ? null
              : () async {
                  setState(() {
                    busy = true;
                    phase = 'complete';
                  });
                  try {
                    await persist();
                    if (mounted) {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const stage.CheckoutScreen(),
                        ),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      setState(() {
                        phase = 'result';
                        error = flowError(context, e);
                      });
                    }
                  } finally {
                    if (mounted) setState(() => busy = false);
                  }
                },
          icon: const JantokIcon(Icons.arrow_forward_rounded),
          label: Text(
            flowText(
              context,
              'Перейти к оформлению',
              'Рәсімдеуге өту',
              'Continue to checkout',
            ),
          ),
        ),
        TextButton(
          onPressed: () => setState(() {
            phase = 'family';
            error = null;
          }),
          child: Text(
            flowText(
              context,
              'Изменить ответы',
              'Жауаптарды өзгерту',
              'Edit answers',
            ),
          ),
        ),
      ],
    );
  }

  String mealName(Map<String, dynamic> meal) {
    final lang = Localizations.localeOf(context).languageCode;
    final t = (meal['translations'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .where((x) => x['locale'] == lang)
        .firstOrNull;
    if (t != null) return '${t['name']}';
    if (meal['name'] is Map) {
      return '${meal['name'][lang] ?? meal['name']['ru']}';
    }
    return catalogText(context, meal);
  }

  @override
  Widget build(BuildContext context) {
    final inQuestions = phase == 'questions' && members.isNotEmpty;
    return Theme(
      data: onboardingTheme(context),
      child: Scaffold(
        backgroundColor: _paper,
        appBar: AppBar(
          backgroundColor: _paper,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          title: const Text(
            'jantok',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: 0,
              color: _ink,
            ),
          ),
          leading: IconButton(
            onPressed: busy ? null : back,
            icon: const JantokIcon(Icons.chevron_left_rounded),
          ),
          actions: [
            if (inQuestions)
              Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: 25,
                  height: 25,
                  child: CircularProgressIndicator(
                    value: (stepIndex + 1) / 7,
                    strokeWidth: 3,
                    backgroundColor: JantokColors.sageLight,
                    color: _green,
                  ),
                ),
              )
            else
              const stage.CompactLanguagePicker(),
          ],
        ),
        body: SafeArea(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      children: [
                        Expanded(
                          child: ListView(
                            controller: scroll,
                            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                            children: [
                              if (phase == 'family') ...[
                                const JantokMascot(
                                  height: 190,
                                  scene: 'family',
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  flowText(
                                    context,
                                    'Для кого подберём питание?',
                                    'Кімге ас мәзірін таңдаймыз?',
                                    'Who are we cooking for?',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    color: _ink,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  flowText(
                                    context,
                                    'Сначала познакомимся со всеми. Затем учтём особенности и ограничения каждого.',
                                    'Алдымен бәрімен танысамыз. Содан кейін әрқайсысының талғамын ескереміз.',
                                    'Meet everyone first, then find the right meals for each person.',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: JantokColors.muted,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                for (var i = 0; i < members.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(24),
                                      ),
                                      child: ListTile(
                                        leading: CircleAvatar(
                                          backgroundColor: const Color(
                                            0xFFEFF3E6,
                                          ),
                                          child: Text(
                                            '${i + 1}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: _ink,
                                            ),
                                          ),
                                        ),
                                        title: Text(
                                          '${members[i]['firstName']}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        subtitle: Text(
                                          members[i]['profile']?['questionnaireCompletedAt'] !=
                                                  null
                                              ? flowText(
                                                  context,
                                                  'Анкета сохранена',
                                                  'Сауалнама сақталды',
                                                  'Profile saved',
                                                )
                                              : flowText(
                                                  context,
                                                  'Познакомимся поближе',
                                                  'Жақынырақ танысайық',
                                                  'Let’s get to know them',
                                                ),
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: flowText(
                                                context,
                                                'Изменить',
                                                'Өзгерту',
                                                'Edit',
                                              ),
                                              icon: const JantokIcon(
                                                Icons.edit_rounded,
                                                size: 19,
                                              ),
                                              onPressed: busy || draftConflict
                                                  ? null
                                                  : () => addMember(members[i]),
                                            ),
                                            IconButton(
                                              tooltip: flowText(
                                                context,
                                                'Удалить',
                                                'Жою',
                                                'Remove',
                                              ),
                                              icon: const JantokIcon(
                                                Icons.person_remove_rounded,
                                                size: 19,
                                              ),
                                              onPressed: busy || draftConflict
                                                  ? null
                                                  : () => removeMember(
                                                      members[i],
                                                    ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                OutlinedButton.icon(
                                  onPressed: busy ? null : () => addMember(),
                                  icon: const JantokIcon(
                                    Icons.person_add_alt_1_rounded,
                                  ),
                                  label: Text(
                                    flowText(
                                      context,
                                      'Добавить человека',
                                      'Адам қосу',
                                      'Add a person',
                                    ),
                                  ),
                                ),
                              ],
                              if (inQuestions) ...[
                                Text(
                                  '${member['firstName']} · ${memberIndex + 1}/${members.length}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: JantokColors.muted,
                                  ),
                                ),
                                JantokMascot(
                                  height: 175,
                                  scene: switch (stepIndex) {
                                    0 => 'measure',
                                    1 => 'goal',
                                    2 => 'active',
                                    3 => 'chef',
                                    4 => 'care',
                                    5 => 'chef',
                                    _ => 'ready',
                                  },
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 16,
                                  ),
                                  decoration: BoxDecoration(
                                    color: JantokColors.cream,
                                    borderRadius: BorderRadius.circular(24),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: JantokColors.lightShadow,
                                        blurRadius: 20,
                                        offset: Offset(0, 5),
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    question(),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      color: _ink,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 230),
                                  child: KeyedSubtree(
                                    key: ValueKey('${member['id']}-$stepIndex'),
                                    child: questionBody(),
                                  ),
                                ),
                              ],
                              if (phase == 'building') ...[
                                const SizedBox(height: 56),
                                CookingMascot(playing: busy, size: 256),
                                const SizedBox(height: 36),
                                Text(
                                  flowText(
                                    context,
                                    'Подбираем рацион\nдля вашей семьи',
                                    'Отбасыңызға ас\nмәзірін таңдаймыз',
                                    'Finding meals\nfor your family',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    color: _ink,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  flowText(
                                    context,
                                    'Учитываем параметры и исключаем аллергены',
                                    'Параметрлерді ескеріп, аллергендерді алып тастаймыз',
                                    'Matching your profile and excluding allergens',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: JantokColors.muted,
                                  ),
                                ),
                                if (!busy) ...[
                                  const SizedBox(height: 20),
                                  FilledButton(
                                    onPressed: buildPlan,
                                    child: Text(
                                      flowText(
                                        context,
                                        'Повторить подбор',
                                        'Қайта таңдау',
                                        'Try again',
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        setState(() => phase = 'family'),
                                    child: Text(
                                      flowText(
                                        context,
                                        'Изменить ответы',
                                        'Жауаптарды өзгерту',
                                        'Edit answers',
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                              if ((phase == 'result' || phase == 'complete') &&
                                  results.isNotEmpty)
                                resultBody(),
                              if (draftConflict)
                                OutlinedButton.icon(
                                  onPressed: busy ? null : reloadDraft,
                                  icon: const JantokIcon(Icons.sync),
                                  label: Text(
                                    flowText(
                                      context,
                                      'Загрузить сохранённые ответы',
                                      'Сақталған жауаптарды жүктеу',
                                      'Load saved answers',
                                    ),
                                  ),
                                ),
                              if (error != null)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: JantokColors.peach,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Text(
                                      error!,
                                      style: const TextStyle(
                                        color: JantokColors.danger,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (phase == 'family' || inQuestions)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                            child: Column(
                              children: [
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    onPressed: busy || draftConflict
                                        ? null
                                        : next,
                                    child: busy
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : Text(
                                            phase == 'family'
                                                ? flowText(
                                                    context,
                                                    'Настроить питание',
                                                    'Ас мәзірін баптау',
                                                    'Find our meals',
                                                  )
                                                : stepIndex == 6
                                                ? (memberIndex ==
                                                          members.length - 1
                                                      ? flowText(
                                                          context,
                                                          'Подобрать рацион',
                                                          'Ас мәзірін таңдау',
                                                          'Build our plan',
                                                        )
                                                      : flowText(
                                                          context,
                                                          'Сохранить и продолжить',
                                                          'Сақтау және жалғастыру',
                                                          'Save and continue',
                                                        ))
                                                : flowText(
                                                    context,
                                                    'Продолжить',
                                                    'Жалғастыру',
                                                    'Continue',
                                                  ),
                                          ),
                                  ),
                                ),
                              ],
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
