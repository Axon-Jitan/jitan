import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import '../widgets/phone_widgets.dart';
import 'onboarding_controller.dart';
import '../widgets/phone_step_page.dart';

/// When onboarding can't go on (Figma `1591:294`, `1591:316`, `1591:335`):
/// a small icon, the title, one sentence and a quiet line of help, then what
/// to do. "Sign in" opens sign-in.
class OnboardingErrorScreen extends StatelessWidget {
  const OnboardingErrorScreen({
    super.key,
    required this.controller,
    required this.onSignIn,
  });

  final OnboardingController controller;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final problem = controller.problem ?? OnboardingProblem.serverUnavailable;
    void retry() => controller.retry();
    void back() => controller.back();
    final (tone, title, text, help, actionKey, onAction, withBack) = switch (problem) {
      OnboardingProblem.invalidQr => (
        PhoneTone.error,
        EmployeeTextKeys.errorInvalidQrTitle,
        EmployeeTextKeys.errorInvalidQrText,
        EmployeeTextKeys.errorInvalidQrHelp,
        EmployeeTextKeys.errorScanAgain,
        retry,
        true,
      ),
      OnboardingProblem.qrExpired => (
        PhoneTone.error,
        EmployeeTextKeys.errorQrExpiredTitle,
        EmployeeTextKeys.errorQrExpiredText,
        EmployeeTextKeys.errorQrExpiredHelp,
        EmployeeTextKeys.errorScanAgain,
        retry,
        true,
      ),
      OnboardingProblem.wrongQr => (
        PhoneTone.warning,
        EmployeeTextKeys.errorWrongQrTitle,
        EmployeeTextKeys.errorWrongQrText,
        EmployeeTextKeys.errorWrongQrHelp,
        EmployeeTextKeys.errorScanAgain,
        retry,
        true,
      ),
      OnboardingProblem.alreadyActivated => (
        PhoneTone.warning,
        EmployeeTextKeys.errorAlreadyActivatedTitle,
        EmployeeTextKeys.errorAlreadyActivatedText,
        EmployeeTextKeys.errorAlreadyActivatedHelp,
        EmployeeTextKeys.errorSignIn,
        onSignIn,
        false,
      ),
      OnboardingProblem.accountUnavailable => (
        PhoneTone.warning,
        EmployeeTextKeys.errorUnavailableTitle,
        EmployeeTextKeys.errorUnavailableText,
        EmployeeTextKeys.errorUnavailableHelp,
        CommonTextKeys.back,
        back,
        false,
      ),
      OnboardingProblem.activatedElsewhere => (
        PhoneTone.warning,
        EmployeeTextKeys.errorActivatedElsewhereTitle,
        EmployeeTextKeys.errorActivatedElsewhereText,
        EmployeeTextKeys.errorActivatedElsewhereHelp,
        EmployeeTextKeys.errorSignIn,
        onSignIn,
        true,
      ),
      OnboardingProblem.networkFailure => (
        PhoneTone.retry,
        EmployeeTextKeys.errorNetworkTitle,
        EmployeeTextKeys.errorNetworkText,
        EmployeeTextKeys.errorNetworkHelp,
        CommonTextKeys.retry,
        retry,
        true,
      ),
      OnboardingProblem.serverUnavailable => (
        PhoneTone.retry,
        EmployeeTextKeys.errorServerTitle,
        EmployeeTextKeys.errorServerText,
        EmployeeTextKeys.errorServerHelp,
        CommonTextKeys.retry,
        retry,
        true,
      ),
      OnboardingProblem.sessionRecovery => (
        PhoneTone.retry,
        EmployeeTextKeys.errorSessionRecoveryTitle,
        EmployeeTextKeys.errorSessionRecoveryText,
        EmployeeTextKeys.errorSessionRecoveryHelp,
        EmployeeTextKeys.errorSessionRecoveryAction,
        retry,
        true,
      ),
    };
    final busy = controller.busy;
    return PhoneStepPage(
      showBack: true,
      onBack: busy ? null : back,
      fillsRoom: true,
      action: JitanMobileButton(
        label: context.t(actionKey),
        busy: busy,
        onPressed: onAction,
        size: JitanMobileButtonSize.phone,
      ),
      link: withBack ? PhoneQuietLink(label: context.t(CommonTextKeys.back), onPressed: busy ? null : back) : null,
      children: [
        Expanded(
          child: PhoneCentredMessage(
            tone: tone,
            title: context.t(title),
            text: context.t(text),
            help: context.t(help),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
