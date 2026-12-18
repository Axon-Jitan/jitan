import 'package:jitan_api_client/jitan_api_client.dart';

/// What a page shows, kept in this browser under [key]: the names of the
/// choices switched on, comma-separated. Not in the database: IT's tables
/// have no place for a person's page settings. Nothing is kept while the
/// page shows its defaults.
class KeptChoices<T extends Enum> {
  const KeptChoices(this.key, this.values, this.defaults);

  final String key;

  /// Every choice, in the page's order.
  final List<T> values;
  final Set<T> defaults;

  /// What [store] has switched on; the defaults when nothing is kept. A name
  /// this website doesn't know (an older or newer choice) is ignored.
  Set<T> read(SessionStore store) {
    final kept = store.read(key);
    if (kept == null) return {...defaults};
    final names = kept.split(',').toSet();
    return {for (final value in values) if (names.contains(value.name)) value};
  }

  void save(SessionStore store, Set<T> on) {
    if (on.length == defaults.length && on.containsAll(defaults)) {
      store.delete(key);
    } else {
      store.write(key, [for (final value in values) if (on.contains(value)) value.name].join(','));
    }
  }

  /// [on] in the page's order.
  List<T> ordered(Set<T> on) => [for (final value in values) if (on.contains(value)) value];
}
