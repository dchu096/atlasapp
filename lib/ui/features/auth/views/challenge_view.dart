import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../session/session_view_model.dart';

class ChallengeView extends StatefulWidget {
  const ChallengeView({super.key, required this.session});

  final SessionViewModel session;

  @override
  State<ChallengeView> createState() => _ChallengeViewState();
}

class _ChallengeViewState extends State<ChallengeView> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _recovery = TextEditingController();
  bool _useRecovery = false;

  @override
  void dispose() {
    _code.dispose();
    _recovery.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    try {
      await widget.session.submitSecondFactor(
        code: _useRecovery ? null : _code.text,
        recoveryToken: _useRecovery ? _recovery.text : null,
      );
    } on Object {
      // Failure text arrives through session.notice.
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return Scaffold(
      appBar: AppBar(title: const Text('Two-factor verification')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _useRecovery
                          ? 'Enter one of your recovery codes. Each works once.'
                          : 'Enter the 6-digit code from your authenticator app.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 20),
                    if (session.notice != null) ...[
                      _Notice(message: session.notice!),
                      const SizedBox(height: 16),
                    ],
                    if (_useRecovery)
                      TextFormField(
                        controller: _recovery,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Recovery code',
                        ),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? 'Required'
                            : null,
                      )
                    else
                      TextFormField(
                        controller: _code,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        maxLength: 6,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(letterSpacing: 8),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Authenticator code',
                          counterText: '',
                        ),
                        validator: (value) =>
                            (value == null || value.length != 6)
                            ? 'Enter all 6 digits'
                            : null,
                      ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: session.isBusy ? null : _submit,
                      child: session.isBusy
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Verify'),
                    ),
                    TextButton(
                      onPressed: session.isBusy
                          ? null
                          : () => setState(() => _useRecovery = !_useRecovery),
                      child: Text(
                        _useRecovery
                            ? 'Use an authenticator code'
                            : 'Use a recovery code',
                      ),
                    ),
                    TextButton(
                      onPressed: session.isBusy ? null : session.backToPassword,
                      child: const Text('Use a different account'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
    );
  }
}
