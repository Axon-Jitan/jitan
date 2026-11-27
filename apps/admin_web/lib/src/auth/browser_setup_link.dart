import '../app/admin_routes.dart';

/// The credential stays in the fragment: never sent in a GET or referrer.
/// Uses the current deployment path, including installations below a subpath.
Uri browserSetupLink(Uri base, String token, {bool recovery = false}) => base.replace(
  query: '',
  fragment: Uri(path: AdminRoutes.accountSetup, queryParameters: {'token': token, if (recovery) 'recovery': '1'}).toString(),
);
