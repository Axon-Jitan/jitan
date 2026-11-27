import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_ui/jitan_ui.dart';
import '../l10n/admin_text_keys.dart';
import 'browser_setup_controller.dart';

class BrowserSetupScreen extends StatefulWidget {
  const BrowserSetupScreen({
    super.key,
    required this.token,
    required this.recovery,
    required this.onboarding,
    required this.recoveryApi,
    required this.deviceId,
    required this.onSignIn,
  });
  final String token, deviceId;
  final bool recovery;
  final OnboardingApi onboarding;
  final RecoveryApi recoveryApi;
  final VoidCallback onSignIn;
  @override
  State<BrowserSetupScreen> createState() => _BrowserSetupScreenState();
}

class _BrowserSetupScreenState extends State<BrowserSetupScreen> {
  late BrowserSetupController _controller = _newController();
  BrowserSetupController _newController() => BrowserSetupController(
    token: widget.token,
    recovery: widget.recovery,
    onboarding: widget.onboarding,
    recoveryApi: widget.recoveryApi,
    deviceId: widget.deviceId,
  )..load();
  final _password = TextEditingController(), _confirm = TextEditingController();
  @override
  void didUpdateWidget(covariant BrowserSetupScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.token != widget.token || oldWidget.recovery != widget.recovery) {
      _controller.dispose();
      _password.clear();
      _confirm.clear();
      _controller = _newController();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await _controller.save(_password.text, _confirm.text);
    if (mounted && _controller.done) {
      _password.clear();
      _confirm.clear();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final c = _controller;
      return JitanSignInCard(
        children: [
          Text(context.t(AdminTextKeys.setupTitle), style: JitanTextStyles.tableCellStrong.copyWith(fontSize: 24)),
          const SizedBox(height: 20),
          if (c.done) ...[
            Text(context.t(AdminTextKeys.setupDone)),
            const SizedBox(height: 20),
            JitanPrimaryButton(label: context.t(AdminTextKeys.setupSignIn), onPressed: widget.onSignIn),
          ] else ...[
            Text(context.t(AdminTextKeys.setupInfo)),
            const SizedBox(height: 20),
            if (c.account case final account?) ...[
              Text('${account.firstName ?? ''} ${account.lastName ?? ''} (${account.code})'.trim()),
              const SizedBox(height: 16),
              JitanTextField(label: context.t(AdminTextKeys.setupPassword), controller: _password, obscureText: true),
              const SizedBox(height: 16),
              JitanTextField(label: context.t(AdminTextKeys.setupConfirm), controller: _confirm, obscureText: true),
              const SizedBox(height: 20),
              JitanPrimaryButton(label: context.t(AdminTextKeys.setupSave), busy: c.busy, onPressed: c.busy ? null : _save),
            ] else if (c.busy)
              const Center(child: CircularProgressIndicator()),
            if (c.error case final error?) ...[
              const SizedBox(height: 16),
              Text(context.t(error), style: const TextStyle(color: JitanColors.error)),
              if (c.account == null) TextButton(onPressed: c.busy ? null : c.load, child: Text(context.t(AdminTextKeys.setupRetry))),
            ],
          ],
        ],
      );
    },
  );
}
