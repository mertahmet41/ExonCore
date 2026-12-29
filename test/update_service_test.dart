import 'package:exoncore/config/build_target.dart';
import 'package:exoncore/services/update_service.dart';
import 'package:exoncore/theme/exon_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Linux desktop uses Linux packages and physical controls', () {
    final config = BuildTargetConfig.resolve(override: ExonBuildTarget.linux);
    expect(config.scaleMode, UiScaleMode.desktop);
    expect(config.enableTouchVirtualControls, isFalse);
    expect(config.releaseAssetName,
        anyOf('exoncore-linux-amd64.deb', 'exoncore-linux-x64.tar.gz'));
  });
  test('semantik surum karsilastirmasi dogru calisir', () {
    expect(UpdateService.compareSemVer('v0.2.0', '0.1.0'), greaterThan(0));
    expect(UpdateService.compareSemVer('v1.0.0', '0.9.9'), greaterThan(0));
    expect(UpdateService.compareSemVer('v0.1.0', '0.1.0'), 0);
    expect(UpdateService.compareSemVer('v0.1.0', '0.1.1'), lessThan(0));
  });

  test('her build flavor dogru release paketi ve arayuz kuralina sabitlenir',
      () {
    final BuildTargetConfig mobile =
        BuildTargetConfig.resolve(override: ExonBuildTarget.mobile);
    final BuildTargetConfig tv =
        BuildTargetConfig.resolve(override: ExonBuildTarget.tv);
    final BuildTargetConfig win =
        BuildTargetConfig.resolve(override: ExonBuildTarget.windows);

    expect(mobile.releaseAssetName, 'exoncore-mobile.apk');
    expect(mobile.enableTouchVirtualControls, isTrue);

    expect(tv.releaseAssetName, 'exoncore-tv.apk');
    expect(tv.scaleMode, UiScaleMode.tvTenFoot);
    expect(tv.enableTouchVirtualControls, isFalse);

    expect(win.releaseAssetName, 'exoncore-windows-setup.exe');
    expect(win.enableTouchVirtualControls, isFalse);
  });
}
