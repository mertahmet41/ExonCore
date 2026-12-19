import 'package:flutter/foundation.dart';

/// Tekil ve deterministik Kurulum Sihirbazi (Onboarding) State Machine.
/// Ortam secme adimi yoktur; hedef davranisi derleme flavor'indan (mobile/tv/windows)
/// sabit olarak belirlenir.
enum OnboardingStep {
  welcomeLanguage,
  storagePermission,
  controllerCheck,
  catalogSource,
  completed,
}

typedef StoragePermissionVerifier = Future<bool> Function();

class OnboardingState {
  const OnboardingState({
    required this.step,
    required this.languageCode,
    required this.storageVerified,
    required this.isBusy,
    required this.wasSkipped,
    this.catalogUrl = '',
    this.errorMessage,
  });

  final OnboardingStep step;
  final String languageCode;
  final bool storageVerified;
  final bool isBusy;
  final bool wasSkipped;
  final String catalogUrl;
  final String? errorMessage;

  static const List<OnboardingStep> orderedSteps = <OnboardingStep>[
    OnboardingStep.welcomeLanguage,
    OnboardingStep.storagePermission,
    OnboardingStep.controllerCheck,
    OnboardingStep.catalogSource,
  ];

  int get stepIndex {
    final int idx = orderedSteps.indexOf(step);
    return idx < 0 ? orderedSteps.length : idx;
  }

  int get totalSteps => orderedSteps.length;
  bool get canGoBack =>
      !isBusy && stepIndex > 0 && step != OnboardingStep.completed;
  bool get isCompleted => step == OnboardingStep.completed;

  OnboardingState copyWith({
    OnboardingStep? step,
    String? languageCode,
    bool? storageVerified,
    bool? isBusy,
    bool? wasSkipped,
    String? catalogUrl,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OnboardingState(
      step: step ?? this.step,
      languageCode: languageCode ?? this.languageCode,
      storageVerified: storageVerified ?? this.storageVerified,
      isBusy: isBusy ?? this.isBusy,
      wasSkipped: wasSkipped ?? this.wasSkipped,
      catalogUrl: catalogUrl ?? this.catalogUrl,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class OnboardingMachine extends ChangeNotifier {
  OnboardingMachine({
    required StoragePermissionVerifier verifyStoragePermission,
    OnboardingState? initialState,
  })  : _verifyStoragePermission = verifyStoragePermission,
        _state = initialState ??
            const OnboardingState(
              step: OnboardingStep.welcomeLanguage,
              languageCode: 'tr',
              storageVerified: false,
              isBusy: false,
              wasSkipped: false,
            );

  final StoragePermissionVerifier _verifyStoragePermission;
  OnboardingState _state;

  OnboardingState get state => _state;

  void _emit(OnboardingState next) {
    _state = next;
    notifyListeners();
  }

  void setLanguage(String code) {
    if (_state.isBusy) return;
    _emit(_state.copyWith(languageCode: code, clearError: true));
  }

  void setCatalogUrl(String url) {
    if (_state.isBusy) return;
    _emit(_state.copyWith(catalogUrl: url.trim(), clearError: true));
  }

  Future<bool> checkStoragePermission() async {
    if (_state.isBusy) return _state.storageVerified;
    _emit(_state.copyWith(isBusy: true, clearError: true));
    try {
      final bool ok = await _verifyStoragePermission();
      _emit(
        _state.copyWith(
          isBusy: false,
          storageVerified: ok,
          errorMessage: ok
              ? null
              : 'Oyun ve kayit dizinine yazma yetkisi dogrulanamadi. Depolama iznini onaylayip tekrar deneyin.',
        ),
      );
      return ok;
    } catch (_) {
      _emit(
        _state.copyWith(
          isBusy: false,
          storageVerified: false,
          errorMessage: 'Dizin kontrolu sirasinda beklenmeyen bir hata olustu.',
        ),
      );
      return false;
    }
  }

  Future<bool> next() async {
    if (_state.isBusy || _state.isCompleted) return false;

    if (_state.step == OnboardingStep.storagePermission &&
        !_state.storageVerified) {
      final bool ok = await checkStoragePermission();
      if (!ok) return false;
    }

    if (_state.step == OnboardingStep.catalogSource &&
        _state.catalogUrl.isNotEmpty) {
      final Uri? parsed = Uri.tryParse(_state.catalogUrl);
      final bool valid = parsed != null &&
          (parsed.scheme == 'http' || parsed.scheme == 'https') &&
          parsed.host.isNotEmpty;
      if (!valid) {
        _emit(
          _state.copyWith(
            errorMessage:
                'Gecersiz katalog URL bicimi. Bos birakabilir veya gecerli bir https:// adresi girebilirsiniz.',
          ),
        );
        return false;
      }
    }

    final int idx = _state.stepIndex;
    if (idx + 1 >= OnboardingState.orderedSteps.length) {
      _emit(
        _state.copyWith(
          step: OnboardingStep.completed,
          wasSkipped: false,
          clearError: true,
        ),
      );
      return true;
    }

    final OnboardingStep target = OnboardingState.orderedSteps[idx + 1];
    _emit(_state.copyWith(step: target, clearError: true));

    if (target == OnboardingStep.storagePermission && !_state.storageVerified) {
      await checkStoragePermission();
    }
    return true;
  }

  void back() {
    if (!_state.canGoBack) return;
    final int prevIdx = _state.stepIndex - 1;
    _emit(
      _state.copyWith(
        step: OnboardingState.orderedSteps[prevIdx],
        clearError: true,
      ),
    );
  }

  void skip() {
    if (_state.isBusy) return;
    _emit(
      _state.copyWith(
        step: OnboardingStep.completed,
        wasSkipped: true,
        clearError: true,
      ),
    );
  }

  void restart() {
    if (_state.isBusy) return;
    _emit(
      _state.copyWith(
        step: OnboardingStep.welcomeLanguage,
        wasSkipped: false,
        clearError: true,
      ),
    );
  }
}
