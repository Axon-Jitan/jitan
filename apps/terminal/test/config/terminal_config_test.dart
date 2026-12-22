import 'package:flutter_test/flutter_test.dart';
import 'package:terminal/src/config/terminal_config.dart';

/// The terminal reaches IT's server, whose certificate is self-signed: the
/// release build pins it, as it does for the phone app.
void main() {
  const pin = 'B6:CB:0A:74:75:BF:EA:46:21:B7:15:68:F9:32:86:BA:69:F8:78:CB:7B:09:7D:E7:04:EB:2B:A2:F8:83:BF:C4';

  test('the build sets the pin; without it the tablet\'s usual checks apply', () {
    expect(TerminalConfig.parse('https://10.1.101.65:8080', certificateSha256: pin)!.certificateSha256, pin);
    expect(TerminalConfig.parse('https://10.1.101.65:8080', certificateSha256: '  ')!.certificateSha256, isNull);
    expect(TerminalConfig.parse('https://10.1.101.65:8080')!.certificateSha256, isNull);
  });

  test('an address that is not absolute is refused', () {
    expect(TerminalConfig.parse(''), isNull);
    expect(TerminalConfig.parse('/'), isNull);
    expect(TerminalConfig.parse('https://10.1.101.65:8080')!.apiBaseUri.toString(), 'https://10.1.101.65:8080/');
  });
}
