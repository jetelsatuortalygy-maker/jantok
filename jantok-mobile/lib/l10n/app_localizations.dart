import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_kk.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('kk'),
    Locale('ru'),
  ];

  /// No description provided for @empty.
  ///
  /// In kk, this message translates to:
  /// **'Әзірге бос'**
  String get empty;

  /// No description provided for @save.
  ///
  /// In kk, this message translates to:
  /// **'Сақтау'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In kk, this message translates to:
  /// **'Бас тарту'**
  String get cancel;

  /// No description provided for @home.
  ///
  /// In kk, this message translates to:
  /// **'Басты бет'**
  String get home;

  /// No description provided for @menu.
  ///
  /// In kk, this message translates to:
  /// **'Мәзір'**
  String get menu;

  /// No description provided for @delivery.
  ///
  /// In kk, this message translates to:
  /// **'Жеткізу'**
  String get delivery;

  /// No description provided for @profile.
  ///
  /// In kk, this message translates to:
  /// **'Профиль'**
  String get profile;

  /// No description provided for @language.
  ///
  /// In kk, this message translates to:
  /// **'Тіл'**
  String get language;

  /// No description provided for @kazakh.
  ///
  /// In kk, this message translates to:
  /// **'Қазақша'**
  String get kazakh;

  /// No description provided for @russian.
  ///
  /// In kk, this message translates to:
  /// **'Русский'**
  String get russian;

  /// No description provided for @english.
  ///
  /// In kk, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @nextDelivery.
  ///
  /// In kk, this message translates to:
  /// **'Келесі жеткізу'**
  String get nextDelivery;

  /// No description provided for @payments.
  ///
  /// In kk, this message translates to:
  /// **'Төлемдер'**
  String get payments;

  /// No description provided for @support.
  ///
  /// In kk, this message translates to:
  /// **'Қолдау'**
  String get support;

  /// No description provided for @addresses.
  ///
  /// In kk, this message translates to:
  /// **'Мекенжайлар'**
  String get addresses;

  /// No description provided for @mealDetails.
  ///
  /// In kk, this message translates to:
  /// **'Тағам туралы'**
  String get mealDetails;

  /// No description provided for @etaUnavailable.
  ///
  /// In kk, this message translates to:
  /// **'Келу уақыты жеткізу алдында көрсетіледі'**
  String get etaUnavailable;

  /// No description provided for @trackingUnavailable.
  ///
  /// In kk, this message translates to:
  /// **'Курьер туралы ақпарат жеткізу алдында көрсетіледі.'**
  String get trackingUnavailable;

  /// No description provided for @callCourier.
  ///
  /// In kk, this message translates to:
  /// **'Курьерге қоңырау шалу'**
  String get callCourier;

  /// No description provided for @contactSupport.
  ///
  /// In kk, this message translates to:
  /// **'Мәселе туралы хабарлау'**
  String get contactSupport;

  /// No description provided for @invitedFriends.
  ///
  /// In kk, this message translates to:
  /// **'Шақырылған достар'**
  String get invitedFriends;

  /// No description provided for @progress.
  ///
  /// In kk, this message translates to:
  /// **'Келесі деңгейге дейінгі жол'**
  String get progress;

  /// No description provided for @sessions.
  ///
  /// In kk, this message translates to:
  /// **'Кірген құрылғылар'**
  String get sessions;

  /// No description provided for @logout.
  ///
  /// In kk, this message translates to:
  /// **'Шығу'**
  String get logout;

  /// No description provided for @serviceNotifications.
  ///
  /// In kk, this message translates to:
  /// **'Жеткізу мен мәзір туралы хабарландырулар'**
  String get serviceNotifications;

  /// No description provided for @marketingNotifications.
  ///
  /// In kk, this message translates to:
  /// **'Жаңалықтар мен жеңілдіктер'**
  String get marketingNotifications;

  /// No description provided for @savedMethods.
  ///
  /// In kk, this message translates to:
  /// **'Сақталған төлем әдістері'**
  String get savedMethods;

  /// No description provided for @paymentHistory.
  ///
  /// In kk, this message translates to:
  /// **'Төлем тарихы'**
  String get paymentHistory;

  /// No description provided for @autoRenew.
  ///
  /// In kk, this message translates to:
  /// **'Автоматты ұзарту'**
  String get autoRenew;

  /// No description provided for @newRequest.
  ///
  /// In kk, this message translates to:
  /// **'Жаңа өтініш'**
  String get newRequest;

  /// No description provided for @myReviews.
  ///
  /// In kk, this message translates to:
  /// **'Менің пікірлерім'**
  String get myReviews;

  /// No description provided for @attachPhoto.
  ///
  /// In kk, this message translates to:
  /// **'Фото тіркеу'**
  String get attachPhoto;

  /// No description provided for @photoReady.
  ///
  /// In kk, this message translates to:
  /// **'Фото жіберуге дайын'**
  String get photoReady;

  /// No description provided for @refund.
  ///
  /// In kk, this message translates to:
  /// **'Қайтаруды сұрау'**
  String get refund;

  /// No description provided for @refundReason.
  ///
  /// In kk, this message translates to:
  /// **'Қайтару себебі'**
  String get refundReason;

  /// No description provided for @receipts.
  ///
  /// In kk, this message translates to:
  /// **'Түбіртектер'**
  String get receipts;

  /// No description provided for @refunds.
  ///
  /// In kk, this message translates to:
  /// **'Қайтарулар'**
  String get refunds;

  /// No description provided for @createReview.
  ///
  /// In kk, this message translates to:
  /// **'Пікір қалдыру'**
  String get createReview;

  /// No description provided for @rating.
  ///
  /// In kk, this message translates to:
  /// **'Баға'**
  String get rating;

  /// No description provided for @comment.
  ///
  /// In kk, this message translates to:
  /// **'Пікір'**
  String get comment;

  /// No description provided for @noDeliveredMeals.
  ///
  /// In kk, this message translates to:
  /// **'Пікір қалдыруға болатын жеткізілген тағам жоқ'**
  String get noDeliveredMeals;

  /// No description provided for @whatsappSupport.
  ///
  /// In kk, this message translates to:
  /// **'WhatsApp-қа жазу'**
  String get whatsappSupport;

  /// No description provided for @openCourierMap.
  ///
  /// In kk, this message translates to:
  /// **'Курьер картасын ашу'**
  String get openCourierMap;

  /// No description provided for @deliveryDayBefore.
  ///
  /// In kk, this message translates to:
  /// **'кешке'**
  String get deliveryDayBefore;

  /// No description provided for @deleteAccount.
  ///
  /// In kk, this message translates to:
  /// **'Аккаунтты жою'**
  String get deleteAccount;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In kk, this message translates to:
  /// **'Аккаунтты жою керек пе?'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountBody.
  ///
  /// In kk, this message translates to:
  /// **'Атыңызды, телефоныңызды, мекенжайларыңызды, сауалнамаңыз бен аллергияңызды жоямыз. Чектер мен төлем тарихы заң бойынша сақталады, бірақ сіздің деректеріңізсіз. Кейін қалпына келтіру мүмкін емес.'**
  String get deleteAccountBody;

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In kk, this message translates to:
  /// **'Жою'**
  String get deleteAccountConfirm;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'kk', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'kk':
      return AppLocalizationsKk();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
