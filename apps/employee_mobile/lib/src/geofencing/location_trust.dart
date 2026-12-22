import 'package:geolocator/geolocator.dart';
import 'package:logging/logging.dart';

/// Whether the phone's location can be believed: an app that fakes it
/// (Android's mock locations) can make the phone "arrive" anywhere. Jitan
/// refuses nothing for it; HR sees "Location may be faked" on the
/// registration (product owner, 2026-12-22). The only place that knows the
/// location plugin.
abstract interface class LocationTrust {
  /// Whether the phone's latest location came from an app that fakes it.
  /// `false` when the phone can't tell (iPhones before iOS 15, no location).
  Future<bool> lastLocationFaked();
}

class NativeLocationTrust implements LocationTrust {
  const NativeLocationTrust();

  @override
  Future<bool> lastLocationFaked() async {
    try {
      // The geofence event was just raised from this location.
      return (await Geolocator.getLastKnownPosition())?.isMocked ?? false;
    } on Exception catch (e) {
      Logger('geofencing').warning('Whether the location is faked could not be read: ${e.runtimeType}');
      return false;
    }
  }
}
