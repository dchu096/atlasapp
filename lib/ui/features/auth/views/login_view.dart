import 'package:material_ui/material_ui.dart';

import '../../../../config/atlas_env.dart';
import '../../../core/widgets/atlas_logo.dart';
import '../../session/session_view_model.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key, required this.session});

  final SessionViewModel session;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _user = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    try {
      final needsSecondFactor = await widget.session.submitCredentials(
        user: _user.text,
        password: _password.text,
      );
      if (!mounted) return;
      if (!needsSecondFactor) widget.session.clearNotice();
    } on Object {
      // The failure text is already in session.notice; the banner shows it.
    } finally {
      _password.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: AtlasWordmark(size: 44)),
                    const SizedBox(height: 10),
                    Center(
                      child: Text(
                        'Sign in with your panel account.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(height: 32),
                    if (session.notice != null)
                      _ErrorBanner(message: session.notice!),
                    if (session.notice != null) const SizedBox(height: 16),
                    TextFormField(
                      controller: _user,
                      autofillHints: const [AutofillHints.username],
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email or username',
                      ),
                      validator: (value) =>
                          (value == null || value.trim().isEmpty)
                          ? 'Required'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure ? Icons.visibility_off : Icons.visibility,
                          ),
                        ),
                      ),
                      validator: (value) =>
                          (value == null || value.isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: session.isBusy ? null : _submit,
                      child: session.isBusy
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Sign in'),
                    ),
                    if (AtlasEnv.allowsManualToken) ...[
                      const SizedBox(height: 28),
                      _ManualTokenSection(session: session),
                    ],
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

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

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
      child: Row(
        children: [
          Icon(Icons.error_outline, color: scheme.onErrorContainer, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

/// Debug-only: paste an existing `ptlc_` account key to exercise the rest of
/// the app while `/api/mobile/auth/*` is still missing from the panel.
class _ManualTokenSection extends StatelessWidget {
  const _ManualTokenSection({required this.session});

  final SessionViewModel session;

  Future<void> _prompt(BuildContext context) async {
    final controller = TextEditingController();
    final token = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Use an existing API key'),
        content: SizedBox(
          height: 120,
          child: TextField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'ptlc_ key'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Store'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (token == null || token.trim().isEmpty) return;
    await session.useManualToken(token);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        TextButton.icon(
          onPressed: session.isBusy ? null : () => _prompt(context),
          icon: const Icon(Icons.construction_outlined, size: 18),
          label: const Text('Debug: paste an API key'),
        ),
      ],
    );
  }
}
