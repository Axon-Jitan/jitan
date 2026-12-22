// Builds what IT installs (DEPLOYMENT_CONFIGURATION), into build/release/:
//
// - jitan-server: the Linux x64 API with both websites built in, the HR
//   website at `/` and the employee website at `/employees/`, so the websites
//   and the API share one address and an update stays one file.
// - jitan-first-hr: sets up the very first HR person in one step (Linux x64).
// - jitan-employee.apk: the employee app (phone and tablet), talking to --api-url.
// - jitan-terminal.apk: the terminal app (the shared tablet), the same way.
// - SHA256SUMS: to check the files arrived whole.
// - jitan-<version>.zip: all of the above with IT_INSTALL_GUIDE.md, to send.
//
// The version is lib/src/version.dart's: the APKs and the websites carry it
// (--build-name), and the server writes it in its log at start.
//
//   dart run tool/build_release.dart --api-url https://10.1.101.65:8080 [--trust-cert agapp05.crt] [--only-apk]
//
// --trust-cert: the server's certificate when no public authority issued it
// (IT's is self-signed). Its SHA-256 fingerprint goes into both APKs
// (JITAN_API_CERT_SHA256), which then accept exactly that certificate, and
// only from the API's address (CertificatePin). The fingerprint is printed, to
// confirm with IT. A new certificate on the server needs new APKs.
//
// --only-apk: builds the APKs alone; the server and the websites stay as built.
//
// The websites reach the API on their own address (`/`). A Mapbox public
// token (`pk.…`) for its map comes from the JITAN_MAPBOX_PUBLIC_TOKEN
// environment variable, never from the command line or the repository;
// without it the map says it is not set up. Any other kind of token is
// refused: the website is public (review L7). The server's own
// JITAN_MAPBOX_TOKEN is never built into it.
//
// lib/src/web/embedded_web_assets.dart is filled for the compile and put back
// to its empty form afterwards, also when a step fails.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:jitan_api/src/version.dart';

const _assetsFile = 'lib/src/web/embedded_web_assets.dart';

Future<void> main(List<String> args) async {
  try {
    await _build(args);
  } on _StepFailed catch (e) {
    stderr.writeln(e);
    exitCode = 1;
  }
}

Future<void> _build(List<String> args) async {
  final apiUrl = _option(args, '--api-url');
  if (apiUrl == null || Uri.tryParse(apiUrl)?.scheme != 'https') {
    stderr.writeln('Usage: dart run tool/build_release.dart --api-url https://<server>:<port> [--trust-cert <file.crt>] [--only-apk]');
    exit(64);
  }
  final certPath = _option(args, '--trust-cert');
  final trustCert = certPath == null ? null : File(certPath);
  if (args.contains('--trust-cert') && (trustCert == null || !trustCert.existsSync())) {
    stderr.writeln('--trust-cert needs the certificate file (PEM).');
    exit(64);
  }

  final server = Directory.current;
  final root = server.parent.parent;
  final adminWeb = Directory('${root.path}/apps/admin_web');
  final employeeWeb = Directory('${root.path}/apps/employee_web');
  final mobile = Directory('${root.path}/apps/employee_mobile');
  final terminal = Directory('${root.path}/apps/terminal');
  final out = Directory('${server.path}/build/release')..createSync(recursive: true);

  if (!args.contains('--only-apk')) {
    final mapbox = Platform.environment['JITAN_MAPBOX_PUBLIC_TOKEN']?.trim() ?? '';
    if (mapbox.isNotEmpty && !mapbox.startsWith('pk.')) {
      stderr.writeln('JITAN_MAPBOX_PUBLIC_TOKEN must be a Mapbox public token (pk.…): the website is public.');
      exit(64);
    }
    await _serverAndWebsites(server, adminWeb, employeeWeb, out, mapbox);
  }

  final pin = trustCert == null ? null : _fingerprint(trustCert);
  if (pin != null) stdout.writeln('Both apps pinned to the certificate with SHA-256 $pin, for ${Uri.parse(apiUrl).host} only');
  for (final (step, app, name) in [('5/6 Employee app', mobile, 'jitan-employee.apk'), ('6/6 Terminal app', terminal, 'jitan-terminal.apk')]) {
    stdout.writeln(step);
    await _run('flutter', [
      'build',
      'apk',
      '--release',
      '--dart-define=JITAN_API_BASE_URL=$apiUrl',
      '--build-name=$jitanVersion',
      '--build-number=${_buildNumber(jitanVersion)}',
      if (pin != null) '--dart-define=JITAN_API_CERT_SHA256=$pin',
    ], app);
    File('${app.path}/build/app/outputs/flutter-apk/app-release.apk').copySync('${out.path}/$name');
  }

  File('tool/install_release.sh').copySync('${out.path}/install.sh');
  final sums = [
    for (final name in ['jitan-server', 'jitan-first-hr', 'jitan-employee.apk', 'jitan-terminal.apk', 'install.sh'])
      if (File('${out.path}/$name').existsSync()) '${sha256.convert(File('${out.path}/$name').readAsBytesSync())}  $name',
  ];
  File('${out.path}/SHA256SUMS').writeAsStringSync('${sums.join('\n')}\n');
  File('${root.path}/docs/IT_INSTALL_GUIDE.md').copySync('${out.path}/IT_INSTALL_GUIDE.md');
  final zip = File('${out.path}/jitan-$jitanVersion.zip');
  if (zip.existsSync()) zip.deleteSync();
  final contents = ['jitan-server', 'jitan-first-hr', 'jitan-employee.apk', 'jitan-terminal.apk', 'install.sh', 'SHA256SUMS', 'IT_INSTALL_GUIDE.md'];
  // Windows' own tar writes zip files (-a); Git's tar, often first on the path, can't.
  final tar = Platform.isWindows ? '${Platform.environment['SystemRoot'] ?? r'C:\Windows'}\\System32\\tar.exe' : 'tar';
  await _run(tar, ['-a', '-cf', 'jitan-$jitanVersion.zip', for (final name in contents) if (File('${out.path}/$name').existsSync()) name], out);
  stdout.writeln('Done: ${zip.path} (release $jitanVersion)\n${sums.join('\n')}');
}

/// Android installs a new APK over the old one only when its build number is
/// higher: 0.0.2 → 2, 0.1.0 → 100, 1.0.0 → 10000.
int _buildNumber(String version) {
  final [major, minor, patch] = [for (final part in version.split('.')) int.parse(part)];
  return major * 10000 + minor * 100 + patch;
}

String? _option(List<String> args, String name) {
  final i = args.indexOf(name);
  return i < 0 || i + 1 >= args.length ? null : args[i + 1];
}

/// Both websites, built into the Linux server, and the first-HR command.
Future<void> _serverAndWebsites(Directory server, Directory adminWeb, Directory employeeWeb, Directory out, String mapbox) async {
  stdout.writeln('1/6 HR website');
  await _run(
    'flutter',
    [
      'build',
      'web',
      '--release',
      '--no-web-resources-cdn',
      '--dart-define=JITAN_API_BASE_URL=/',
      '--build-name=$jitanVersion',
      if (mapbox.isNotEmpty) '--dart-define=JITAN_MAPBOX_PUBLIC_TOKEN=$mapbox',
    ],
    adminWeb,
    secret: mapbox,
  );
  if (mapbox.isEmpty) stdout.writeln('   (no JITAN_MAPBOX_PUBLIC_TOKEN: the Locations map will say it is not set up)');

  stdout.writeln('2/6 Employee website');
  await _run('flutter', [
    'build',
    'web',
    '--release',
    '--no-web-resources-cdn',
    '--base-href=/employees/',
    '--dart-define=JITAN_API_BASE_URL=/',
    '--build-name=$jitanVersion',
  ], employeeWeb);

  final stub = File(_assetsFile).readAsStringSync();
  try {
    stdout.writeln('3/6 Built into the server');
    File(_assetsFile).writeAsStringSync(
      _embedded([(Directory('${adminWeb.path}/build/web'), ''), (Directory('${employeeWeb.path}/build/web'), 'employees/')], stub),
    );

    stdout.writeln('4/6 Linux x64 executables');
    for (final (source, name) in [('bin/server.dart', 'jitan-server'), ('bin/first_hr.dart', 'jitan-first-hr')]) {
      await _run('dart', ['compile', 'exe', '--target-os', 'linux', '--target-arch', 'x64', source, '-o', '${out.path}/$name'], server);
    }
  } finally {
    File(_assetsFile).writeAsStringSync(stub);
  }
}

/// The SHA-256 fingerprint of a PEM certificate, as `AB:CD:…`.
String _fingerprint(File certificate) {
  final pem = certificate.readAsStringSync();
  final der = base64.decode(const LineSplitter().convert(pem).where((l) => l.isNotEmpty && !l.startsWith('-----')).join());
  return _colons(sha256.convert(der).toString());
}

String _colons(String hex) => [for (var i = 0; i < hex.length; i += 2) hex.substring(i, i + 2).toUpperCase()].join(':');

/// The assets file with every file of each website, under its prefix,
/// gzip-compressed and base64-encoded. Debug symbols (`*.symbols`) stay out:
/// browsers never ask for them.
String _embedded(List<(Directory, String)> websites, String stub) {
  final entries = <String>[];
  for (final (web, prefix) in websites) {
    final files = web.listSync(recursive: true).whereType<File>().where((f) => !f.path.endsWith('.symbols')).toList()..sort((a, b) => a.path.compareTo(b.path));
    for (final file in files) {
      final path = prefix + file.path.substring(web.path.length + 1).replaceAll(r'\', '/');
      entries.add("  '$path': '${base64.encode(gzip.encode(file.readAsBytesSync()))}',");
    }
  }
  final header = stub.substring(0, stub.indexOf('const embeddedWebAssets'));
  return '${header}const embeddedWebAssets = <String, String>{\n${entries.join('\n')}\n};\n';
}

/// Runs [command] in [directory]; stops the build when it fails. [secret]
/// never appears in what is printed.
Future<void> _run(String command, List<String> args, Directory directory, {String secret = ''}) async {
  final process = await Process.start(command, args, workingDirectory: directory.path, runInShell: true);
  String clean(String s) => secret.isEmpty ? s : s.replaceAll(secret, '***');
  process.stdout.transform(utf8.decoder).listen((s) => stdout.write(clean(s)));
  process.stderr.transform(utf8.decoder).listen((s) => stderr.write(clean(s)));
  final code = await process.exitCode;
  if (code != 0) throw _StepFailed('$command ${args.first} failed ($code)');
}

class _StepFailed implements Exception {
  _StepFailed(this.message);

  final String message;

  @override
  String toString() => message;
}
