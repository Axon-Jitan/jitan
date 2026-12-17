/// `tblTranslation.translationUIName` keys shared by every Jitan app.
///
/// Keys only. English texts live in `builtInEnglish`; other languages in
/// `tblTranslation`. Keys describe meaning, not copy. Plural keys are bases:
/// the texts are `<base>.one` and `<base>.other` (see `Translations.plural`).
abstract final class CommonTextKeys {
  /// A language's name in the UI language ("Dutch"), per `tblLanguage` code.
  /// Optional: look it up with `tOrNull`; languages without one show only
  /// their own name.
  static String languageName(String languageCode) => 'language.name.$languageCode';

  static const signInTitle = 'hr.signIn.title';
  static const signInText = 'hr.signIn.text';
  static const signInCode = 'hr.signIn.code';
  static const signInCodeHint = 'hr.signIn.codeHint';
  static const signInPassword = 'hr.signIn.password';
  static const signInPasswordHint = 'hr.signIn.passwordHint';
  static const signInShowPassword = 'hr.signIn.showPassword';
  static const signInHidePassword = 'hr.signIn.hidePassword';
  static const signInAction = 'hr.signIn.action';
  static const signInErrorCredentials = 'hr.signIn.error.credentials';
  static const signInErrorTooMany = 'hr.signIn.error.tooMany';
  static const signInErrorNetwork = 'hr.signIn.error.network';
  static const signInErrorServer = 'hr.signIn.error.server';

  static const retry = 'common.retry';
  static const back = 'common.back';
  static const continueAction = 'common.continue';
  static const cancel = 'common.cancel';

  /// The label above a list page's search field.
  static const searchLabel = 'common.search.label';
  static const searchClear = 'common.search.clear';
  static const valueUnavailable = 'common.value.unavailable';

  static const statusActive = 'common.status.active';
  static const statusInactive = 'common.status.inactive';

  static const dateToday = 'common.date.today';
  static const dateYesterday = 'common.date.yesterday';
  static const dateDaysAgo = 'common.date.daysAgo';
  static const dateWeeksAgo = 'common.date.weeksAgo';
  static const dateMonthsAgo = 'common.date.monthsAgo';
  static const dateYearsAgo = 'common.date.yearsAgo';

  static const errorNetworkTitle = 'common.error.network.title';
  static const errorNetworkMessage = 'common.error.network.message';
  static const errorUnauthenticatedTitle = 'common.error.unauthenticated.title';
  static const errorUnauthenticatedMessage = 'common.error.unauthenticated.message';
  static const errorForbiddenTitle = 'common.error.forbidden.title';
  static const errorForbiddenMessage = 'common.error.forbidden.message';
  static const errorDatabaseTitle = 'common.error.database.title';
  static const errorDatabaseMessage = 'common.error.database.message';
  static const errorNotFoundTitle = 'common.error.notFound.title';
  static const errorNotFoundMessage = 'common.error.notFound.message';
  static const errorUnexpectedTitle = 'common.error.unexpected.title';
  static const errorUnexpectedMessage = 'common.error.unexpected.message';

  /// The greeting on the person's birthday, in the employee app and website
  /// (Figma `1773:603`). Argument `{name}`; the name on the second line.
  static const birthdayGreeting = 'common.birthday.greeting';
  static const birthdayGreetingNoName = 'common.birthday.greetingNoName';

  /// Month and weekday names (index 0 = January / Monday), shared by every
  /// app so a translation covers them all.
  static const monthShort = ['date.month.short.1', 'date.month.short.2', 'date.month.short.3', 'date.month.short.4', 'date.month.short.5', 'date.month.short.6', 'date.month.short.7', 'date.month.short.8', 'date.month.short.9', 'date.month.short.10', 'date.month.short.11', 'date.month.short.12'];
  static const monthLong = ['date.month.long.1', 'date.month.long.2', 'date.month.long.3', 'date.month.long.4', 'date.month.long.5', 'date.month.long.6', 'date.month.long.7', 'date.month.long.8', 'date.month.long.9', 'date.month.long.10', 'date.month.long.11', 'date.month.long.12'];
  static const weekdayLong = ['date.weekday.long.1', 'date.weekday.long.2', 'date.weekday.long.3', 'date.weekday.long.4', 'date.weekday.long.5', 'date.weekday.long.6', 'date.weekday.long.7'];
  static const weekdayShort = ['date.weekday.short.1', 'date.weekday.short.2', 'date.weekday.short.3', 'date.weekday.short.4', 'date.weekday.short.5', 'date.weekday.short.6', 'date.weekday.short.7'];
}
