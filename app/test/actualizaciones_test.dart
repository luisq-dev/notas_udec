import 'package:flutter_test/flutter_test.dart';
import 'package:notas_udec/actualizaciones.dart';

void main() {
  test('acepta solo un APK oficial, verificable y de una versión superior', () {
    final digest = 'sha256:${'a' * 64}';
    final asset = {
      'browser_download_url': 'https://github.com/luisq-dev/notas_udec/releases/download/v2.10.0/Notas-UdeC-2.10.0.apk',
      'state': 'uploaded',
      'digest': digest,
    };
    final release = {
      'tag_name': 'v2.10.0',
      'draft': false,
      'prerelease': false,
      'assets': [asset],
    };

    expect(actualizacionDesdeRelease(release, '2.3.0')?.version, '2.10.0');
    expect(actualizacionDesdeRelease(release, '2.10.0'), isNull);
    expect(actualizacionDesdeRelease(release, '3.0.0'), isNull);
    expect(
      actualizacionDesdeRelease({...release, 'prerelease': true}, '2.3.0'),
      isNull,
    );
    asset['digest'] = 'sha256:invalido';
    expect(actualizacionDesdeRelease(release, '2.3.0'), isNull);
    asset['digest'] = digest;
    asset['browser_download_url'] = 'https://otro.test/Notas-UdeC-2.10.0.apk';
    expect(actualizacionDesdeRelease(release, '2.3.0'), isNull);
  });
}
