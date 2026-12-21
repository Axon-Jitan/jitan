import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../device/device_settings.dart';
import '../l10n/employee_text_keys.dart';
import '../l10n/language_names.dart';
import '../widgets/mobile_widgets.dart';
import '../widgets/phone_widgets.dart';
import 'onboarding_controller.dart';
import '../widgets/phone_step_page.dart';

// The onboarding screens, drawn in Figma `1591:356` (2026-11-13).

JitanMobileButton _button(String label, VoidCallback? onPressed, {bool busy = false}) =>
    JitanMobileButton(label: label, onPressed: onPressed, busy: busy, size: JitanMobileButtonSize.phone);

/// Welcome. "Already set up? Sign in" is for an employee who finished setup
/// before, on a new phone or after a reinstall.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.controller, required this.onSignIn});

  final OnboardingController controller;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) => PhoneStepPage(
    large: true,
    fillsRoom: true,
    title: context.t(EmployeeTextKeys.welcomeTitle),
    subtitle: context.t(EmployeeTextKeys.welcomeText),
    action: _button(context.t(EmployeeTextKeys.welcomeAction), controller.getStarted),
    link: PhoneQuietLink(label: context.t(EmployeeTextKeys.welcomeSignIn), onPressed: onSignIn),
    // The picture fills the room to the button (Figma 1881:20); 8 + the
    // page's 16 make 24 above the button.
    children: const [
      Expanded(child: FillingIllustration(asset: 'assets/illustrations/welcome.png')),
      SizedBox(height: 8),
    ],
  );
}

/// Join your workplace: opens the scanner.
class JoinScreen extends StatelessWidget {
  const JoinScreen({super.key, required this.controller, required this.onScan});

  final OnboardingController controller;

  /// Opens the camera; the scanned value goes to [OnboardingController.submitQr].
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) => PhoneStepPage(
    showBack: true,
    onBack: controller.back,
    title: context.t(EmployeeTextKeys.joinTitle),
    subtitle: context.t(EmployeeTextKeys.joinText),
    action: _button(context.t(EmployeeTextKeys.joinAction), onScan, busy: controller.busy),
    fillsRoom: true,
    // The picture fills the room to the button (Figma 1882:4).
    children: const [
      Expanded(child: FillingIllustration(asset: 'assets/illustrations/join_workplace.png')),
      SizedBox(height: 8),
    ],
  );
}

/// Step 1, "Is this you?": the account the setup QR belongs to.
class ConfirmScreen extends StatelessWidget {
  const ConfirmScreen({super.key, required this.controller});

  final OnboardingController controller;

  @override
  Widget build(BuildContext context) {
    final account = controller.account;
    final name = [account?.firstName, account?.lastName].whereType<String>().where((n) => n.isNotEmpty).join(' ');
    final displayName = name.isEmpty ? (account?.code ?? '') : name;
    final details = [...?account?.companies, ?account?.code].join(' · ');
    return PhoneStepPage(
      showBack: true,
      onBack: controller.back,
      step: 1,
      above: Row(
        spacing: 6,
        children: [
          // Ink, as brand colours only (product owner, 2026-12-21).
          const Icon(Icons.check, size: 16, color: JitanColors.ink),
          Text(
            context.t(EmployeeTextKeys.confirmVerified),
            style: JitanMobileTextStyles.label.copyWith(color: JitanColors.ink, fontWeight: FontWeight.w500),
          ),
        ],
      ),
      title: context.t(EmployeeTextKeys.confirmTitle),
      subtitle: context.t(EmployeeTextKeys.confirmText),
      action: _button(context.t(EmployeeTextKeys.confirmAction), controller.confirmAccount),
      link: PhoneQuietLink(
        label: '${context.t(EmployeeTextKeys.confirmNotYou)} ${context.t(EmployeeTextKeys.confirmGoBack)}',
        onPressed: controller.rejectAccount,
      ),
      fillsRoom: true,
      // The person, not a box: initials on a large white disc, the name and
      // "company · code" under it, centred in the room (Figma 1887:33).
      children: [
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PhoneInitials(of: displayName, size: 120, fontSize: 40),
                const SizedBox(height: 20),
                Text(
                  displayName,
                  textAlign: TextAlign.center,
                  style: JitanMobileTextStyles.pageTitle.copyWith(fontSize: 24, height: 30 / 24, letterSpacing: -0.4),
                ),
                if (details.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(details, textAlign: TextAlign.center, style: JitanMobileTextStyles.pageSubtitle),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Step 2, the registration method (stays on the phone, GAP-07).
class MethodScreen extends StatelessWidget {
  const MethodScreen({super.key, required this.controller});

  final OnboardingController controller;

  @override
  Widget build(BuildContext context) {
    Widget option(RegistrationMethod method, String title, String text) {
      final selected = controller.method == method;
      return PhoneListRow(
        leading: PhoneRowIcon(switch (method) {
          RegistrationMethod.automatic => Icons.location_on_outlined,
          RegistrationMethod.qr => Icons.qr_code,
          RegistrationMethod.manual => Icons.smartphone_outlined,
        }),
        title: title,
        detail: text,
        selected: selected,
        trailing: selected ? const PhoneCheck() : null,
        onTap: () => controller.chooseMethod(method),
      );
    }

    return PhoneStepPage(
      showBack: true,
      onBack: controller.back,
      step: 2,
      title: context.t(EmployeeTextKeys.methodTitle),
      subtitle: context.t(EmployeeTextKeys.methodText),
      action: _button(context.t(CommonTextKeys.continueAction), controller.confirmMethod),
      // Plain rows with a line icon each (Figma 1889:35).
      children: [
        PhoneListCard.plain(
          lineStart: PhoneRowIcon.wordsStart,
          children: [
            option(
              RegistrationMethod.automatic,
              context.t(EmployeeTextKeys.methodAutomaticTitle),
              context.t(EmployeeTextKeys.methodAutomaticText),
            ),
            option(
              RegistrationMethod.qr,
              context.t(EmployeeTextKeys.methodQrTitle),
              context.t(EmployeeTextKeys.methodQrText),
            ),
            option(
              RegistrationMethod.manual,
              context.t(EmployeeTextKeys.methodManualTitle),
              context.t(EmployeeTextKeys.methodManualText),
            ),
          ],
        ),
      ],
    );
  }
}

/// Step 3: what the phone will ask for. "Continue" shows the system prompts;
/// location only for Automatic.
class PermissionsScreen extends StatelessWidget {
  const PermissionsScreen({super.key, required this.controller});

  final OnboardingController controller;

  @override
  Widget build(BuildContext context) => PhoneStepPage(
    showBack: true,
    onBack: controller.busy ? null : controller.back,
    step: 3,
    title: context.t(EmployeeTextKeys.permissionsTitle),
    subtitle: context.t(EmployeeTextKeys.permissionsText),
    action: _button(context.t(CommonTextKeys.continueAction), controller.requestPermissions, busy: controller.busy),
    // Plain rows with a line icon each, the note 24 under them (Figma 1891:30).
    children: [
      PhoneListCard.plain(
        lineStart: PhoneRowIcon.wordsStart,
        children: [
          if (controller.method == RegistrationMethod.automatic)
            PhoneListRow(
              leading: const PhoneRowIcon(Icons.location_on_outlined),
              title: context.t(EmployeeTextKeys.permissionsLocationTitle),
              detail: context.t(EmployeeTextKeys.permissionsLocationText),
            ),
          PhoneListRow(
            leading: const PhoneRowIcon(Icons.notifications_none),
            title: context.t(EmployeeTextKeys.permissionsNotificationsTitle),
            detail: context.t(EmployeeTextKeys.permissionsNotificationsText),
          ),
        ],
      ),
      const SizedBox(height: 24),
      Text(context.t(EmployeeTextKeys.permissionsNote), style: JitanMobileTextStyles.detail),
    ],
  );
}

/// Step 4, the language. Languages come from `tblLanguage` (any number);
/// English is built in and always first. Each row shows the language's own
/// name and, when a translation exists, its name in the current language.
class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key, required this.controller});

  final OnboardingController controller;

  @override
  Widget build(BuildContext context) => PhoneStepPage(
    showBack: true,
    onBack: controller.back,
    step: 4,
    title: context.t(EmployeeTextKeys.languageTitle),
    subtitle: context.t(EmployeeTextKeys.languageText),
    action: _button(context.t(CommonTextKeys.continueAction), controller.confirmLanguage),
    // Plain rows, as Profile → Language (Figma 1892:39).
    children: [
      PhoneListCard.plain(
        children: [
          for (final language in controller.languages)
            PhoneListRow(
              title: LanguageNames.own(context, language),
              titleStyle: JitanMobileTextStyles.rowTitle.copyWith(fontWeight: FontWeight.w500),
              detail: LanguageNames.translated(context, language),
              selected: controller.languageCode == language.code,
              trailing: controller.languageCode == language.code ? const PhoneCheck() : null,
              onTap: () => controller.chooseLanguage(language.code),
            ),
        ],
      ),
      if (controller.languageInvalid || controller.languagesFailed) ...[
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(
            context.t(controller.languageInvalid ? EmployeeTextKeys.languageInvalid : EmployeeTextKeys.languageLoadFailed),
            style: JitanMobileTextStyles.detail.copyWith(
              color: controller.languageInvalid ? JitanColors.errorStrong : JitanColors.inkMuted,
            ),
          ),
        ),
      ],
    ],
  );
}

/// Step 5, the password. Mandatory: there is no "Set this later" (decision
/// 2026-10-07, ONB-01). "Finish setup" completes onboarding and signs in.
class PasswordScreen extends StatefulWidget {
  const PasswordScreen({super.key, required this.controller});

  final OnboardingController controller;

  @override
  State<PasswordScreen> createState() => _PasswordScreenState();
}

class _PasswordScreenState extends State<PasswordScreen> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _submit() => widget.controller.submitPassword(_password.text, _confirmation.text);

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final problem = controller.passwordProblem;
    final passwordError = switch (problem) {
      PasswordProblem.tooShort => context.t(EmployeeTextKeys.passwordErrorTooShort),
      PasswordProblem.tooLong => context.t(EmployeeTextKeys.passwordErrorTooLong),
      PasswordProblem.rejected => context.t(EmployeeTextKeys.passwordErrorRejected),
      _ => null,
    };
    final showLabel = context.t(EmployeeTextKeys.passwordShow);
    final hideLabel = context.t(EmployeeTextKeys.passwordHide);
    return PhoneStepPage(
      showBack: true,
      onBack: controller.busy ? null : controller.back,
      step: 5,
      title: context.t(EmployeeTextKeys.passwordTitle),
      subtitle: context.t(EmployeeTextKeys.passwordText),
      action: _button(context.t(EmployeeTextKeys.passwordAction), _submit, busy: controller.busy),
      children: [
        AutofillGroup(
          child: Column(
            children: [
              PasswordField(
                phone: true,
                lined: true,
                controller: _password,
                label: context.t(EmployeeTextKeys.passwordLabel),
                hint: context.t(EmployeeTextKeys.passwordHint),
                showLabel: showLabel,
                hideLabel: hideLabel,
                error: passwordError,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
              ),
              const SizedBox(height: 20),
              PasswordField(
                phone: true,
                lined: true,
                controller: _confirmation,
                label: context.t(EmployeeTextKeys.passwordConfirmLabel),
                hint: context.t(EmployeeTextKeys.passwordConfirmHint),
                showLabel: showLabel,
                hideLabel: hideLabel,
                error: problem == PasswordProblem.mismatch ? context.t(EmployeeTextKeys.passwordErrorMismatch) : null,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                autofillHints: const [AutofillHints.newPassword],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(context.t(EmployeeTextKeys.passwordNote), style: JitanMobileTextStyles.detail),
      ],
    );
  }
}

/// Ready: the phone is signed in. Shows what was set up; "Start Jitan" opens
/// the app.
class ReadyScreen extends StatelessWidget {
  const ReadyScreen({super.key, required this.controller, required this.onStart});

  final OnboardingController controller;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final companies = controller.account?.companies ?? const <String>[];
    final language = controller.languageCode == englishLanguageCode
        ? context.t(EmployeeTextKeys.languageEnglish)
        : controller.languages.where((l) => l.code == controller.languageCode).firstOrNull?.name;
    final method = context.t(switch (controller.method) {
      RegistrationMethod.automatic => EmployeeTextKeys.methodAutomaticTitle,
      RegistrationMethod.qr => EmployeeTextKeys.methodQrTitle,
      RegistrationMethod.manual => EmployeeTextKeys.methodManualTitle,
    });
    return PhoneStepPage(
      large: true,
      title: context.t(EmployeeTextKeys.readyTitle),
      subtitle: context.t(EmployeeTextKeys.readyText),
      action: _button(context.t(EmployeeTextKeys.readyAction), onStart),
      fillsRoom: true,
      // The picture fills the room down to the summary, which stands on the
      // page as plain rows (Figma 1882:22).
      children: [
        const Expanded(child: FillingIllustration(asset: 'assets/illustrations/ready.png')),
        const SizedBox(height: 24),
        PhoneListCard.plain(
          children: [
            if (companies.isNotEmpty) _SummaryRow(label: context.t(EmployeeTextKeys.readyWorkplace), value: companies.join(', ')),
            _SummaryRow(label: context.t(EmployeeTextKeys.readyMethod), value: method),
            if (language != null) _SummaryRow(label: context.t(EmployeeTextKeys.readyLanguage), value: language),
          ],
        ),
        if (controller.locationMissing) ...[
          const SizedBox(height: 12),
          Text(
            context.t(EmployeeTextKeys.readyLocationMissing),
            style: JitanMobileTextStyles.detail.copyWith(color: JitanColors.warning),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}

/// "Registration    Automatic".
class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Row(
      spacing: 12,
      children: [
        Text(label, style: JitanMobileTextStyles.rowText.copyWith(color: JitanColors.inkMuted)),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JitanMobileTextStyles.rowText,
          ),
        ),
      ],
    ),
  );
}
