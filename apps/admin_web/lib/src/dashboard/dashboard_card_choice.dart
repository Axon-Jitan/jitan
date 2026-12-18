import 'package:jitan_api_client/jitan_api_client.dart';

/// A Dashboard card HR may switch off (Figma `1801:2`). Right now is not one:
/// it is always shown, so the page never opens empty. In the page's order.
enum DashboardCardChoice { timeline, needs, birthdays, worked, overUnder, shares, projects, where, company, changes }

/// The cards switched off, kept in this browser like the folded ones, under
/// `jitan.dashboard.hidden` (their names, comma-separated). Not in the
/// database: IT's tables have no place for a person's page settings.
abstract final class DashboardCardChoices {
  static const _key = 'jitan.dashboard.hidden';

  /// The cards [store] has switched off; a name this website doesn't know
  /// (an older or newer card) is ignored.
  static Set<DashboardCardChoice> hiddenIn(SessionStore store) {
    final names = (store.read(_key) ?? '').split(',').toSet();
    return {for (final card in DashboardCardChoice.values) if (names.contains(card.name)) card};
  }

  static void save(SessionStore store, Set<DashboardCardChoice> hidden) {
    if (hidden.isEmpty) {
      store.delete(_key);
    } else {
      store.write(_key, [for (final card in DashboardCardChoice.values) if (hidden.contains(card)) card.name].join(','));
    }
  }
}
