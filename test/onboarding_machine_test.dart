import 'package:exoncore/services/onboarding_machine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ortam secimi olmadan 4 adimli kurulum ve dizin yetki korumasi calisir',
      () async {
    bool allow = false;
    final OnboardingMachine machine = OnboardingMachine(
      verifyStoragePermission: () async => allow,
    );

    expect(machine.state.totalSteps, 4);
    expect(machine.state.step, OnboardingStep.welcomeLanguage);

    await machine.next();
    expect(machine.state.step, OnboardingStep.storagePermission);
    expect(machine.state.storageVerified, isFalse);

    // Yetki reddedildiginde ilerlememeli
    final bool blocked = await machine.next();
    expect(blocked, isFalse);
    expect(machine.state.step, OnboardingStep.storagePermission);
    expect(machine.state.errorMessage, isNotNull);

    // Yetki acildiginda dogrulanip ilerlemeli
    allow = true;
    final bool passed = await machine.next();
    expect(passed, isTrue);
    expect(machine.state.storageVerified, isTrue);
    expect(machine.state.step, OnboardingStep.controllerCheck);
  });

  test('geri ve atla gecisleri deterministik calisir', () async {
    final OnboardingMachine machine = OnboardingMachine(
      verifyStoragePermission: () async => true,
    );

    await machine.next();
    expect(machine.state.step, OnboardingStep.storagePermission);

    machine.back();
    expect(machine.state.step, OnboardingStep.welcomeLanguage);

    machine.skip();
    expect(machine.state.isCompleted, isTrue);
    expect(machine.state.wasSkipped, isTrue);
  });
}
