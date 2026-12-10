import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../data/models/account.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/atlas_logo.dart';
import '../../../core/widgets/state_view.dart';
import '../security_view_model.dart';

class SecurityView extends StatefulWidget {
  const SecurityView({
    super.key,
    required this.viewModel,
    required this.account,
  });

  final SecurityViewModel viewModel;
  final Account? account;

  @override
  State<SecurityView> createState() => _SecurityViewState();
}

class _SecurityViewState extends State<SecurityView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final account = widget.account;
      if (account != null) widget.viewModel.load(account: account);
    });
  }

  @override
  void didUpdateWidget(SecurityView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final account = widget.account;
    if (account != null && account.id != oldWidget.account?.id) {
      widget.viewModel.load(account: account);
    }
  }

  SecurityViewModel get _vm => widget.viewModel;

  Future<void> _confirmTwoFactor() async {
    final code = TextEditingController();
    final password = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm two-factor'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: '6-digit code'),
            ),
            TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Account password'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Enable'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _vm.confirmTwoFactor(code: code.text, password: password.text);
    }
    code.dispose();
    password.dispose();
  }

  Future<void> _disableTwoFactor() async {
    final password = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Disable two-factor?'),
        content: TextField(
          controller: password,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Account password'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Disable'),
          ),
        ],
      ),
    );
    if (ok == true) await _vm.disableTwoFactor(password: password.text);
    password.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Security')),
        body: RefreshIndicator(
          onRefresh: () async {
            final account = widget.account;
            if (account != null) await _vm.load(account: account, silent: true);
          },
          child: StateView(
            state: _vm.state,
            message: _vm.errorMessage,
            onRetry: () {
              final account = widget.account;
              if (account != null) _vm.load(account: account);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                if (_vm.notice != null) ...[
                  _Notice(text: _vm.notice!, onDismiss: _vm.clearNotice),
                  const SizedBox(height: 12),
                ],
                _Section(
                  title: 'Two-factor authentication',
                  child: _twoFactor(context),
                ),
                if (_vm.recoveryTokens.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _RecoveryCodes(
                    tokens: _vm.recoveryTokens,
                    onDone: _vm.dismissRecoveryTokens,
                  ),
                ],
                const SizedBox(height: 14),
                _Section(
                  title: 'Active sessions',
                  trailing: _vm.sessions.length > 1
                      ? TextButton(
                          onPressed: _vm.isBusy
                              ? null
                              : _vm.revokeOtherSessions,
                          child: const Text('Revoke others'),
                        )
                      : null,
                  child: _sessions(context),
                ),
                const SizedBox(height: 14),
                _Section(title: 'API keys & devices', child: _keys(context)),
                const SizedBox(height: 24),
                const Center(
                  child: AtlasLogo(size: 28, color: AtlasColors.graphite300),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _twoFactor(BuildContext context) {
    final setup = _vm.setup;
    if (_vm.twoFactorEnabled && setup == null) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(
          Icons.verified_user_rounded,
          color: AtlasColors.success,
        ),
        title: const Text('Enabled'),
        subtitle: const Text(
          'Codes from your authenticator app are required to sign in.',
        ),
        trailing: TextButton(
          onPressed: _vm.isBusy ? null : _disableTwoFactor,
          child: const Text('Disable'),
        ),
      );
    }

    if (setup != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AtlasRadius.lg),
              ),
              child: QrImageView(
                data: setup.otpauthUri,
                size: 180,
                backgroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Or enter this key manually:',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 6),
          SelectableText(
            setup.secret,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 14,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _vm.isBusy ? null : () => setState(() {}),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _vm.isBusy ? null : _confirmTwoFactor,
                  child: const Text('Verify & enable'),
                ),
              ),
            ],
          ),
        ],
      );
    }

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(
        Icons.phonelink_lock_outlined,
        color: AtlasColors.warning,
      ),
      title: const Text('Not enabled'),
      subtitle: const Text(
        'Without two-factor, anyone holding your password and this device can sign in.',
      ),
      trailing: FilledButton.tonal(
        onPressed: _vm.isBusy ? null : _vm.beginTwoFactorSetup,
        child: const Text('Set up'),
      ),
    );
  }

  Widget _sessions(BuildContext context) {
    if (_vm.sessions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'No other sessions recorded.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    return Column(
      children: [
        for (final session in _vm.sessions)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              session.isCurrent
                  ? Icons.phone_android
                  : Icons.devices_other_outlined,
              color: session.isCurrent
                  ? AtlasColors.teal400
                  : AtlasColors.graphite600,
            ),
            title: Text(session.label),
            subtitle: Text(
              [
                ?session.ipAddress,
                ?session.location,
                if (session.lastUsedAt != null)
                  'last seen ${_ago(session.lastUsedAt!)}',
              ].where((e) => e.trim().isNotEmpty).join(' · '),
              style: Theme.of(context).textTheme.labelSmall,
            ),
            trailing: session.isCurrent
                ? null
                : IconButton(
                    icon: const Icon(Icons.logout_rounded),
                    tooltip: 'Revoke session',
                    onPressed: _vm.isBusy
                        ? null
                        : () => _vm.revokeSession(session.id),
                  ),
          ),
      ],
    );
  }

  Widget _keys(BuildContext context) {
    if (_vm.apiKeys.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'No API keys issued.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    return Column(
      children: [
        for (final key in _vm.apiKeys)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              key.isMobile ? Icons.smartphone_rounded : Icons.key_rounded,
              color: key.isMobile
                  ? AtlasColors.teal400
                  : AtlasColors.graphite600,
            ),
            title: Text(
              key.description?.isNotEmpty == true
                  ? key.description!
                  : key.identifier,
            ),
            subtitle: Text(
              [
                key.identifier,
                if (key.expiresAt != null) 'expires ${_date(key.expiresAt!)}',
                if (key.lastUsedAt != null) 'used ${_ago(key.lastUsedAt!)}',
              ].join(' · '),
              style: Theme.of(context).textTheme.labelSmall,
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Revoke key',
              onPressed: _vm.isBusy
                  ? null
                  : () => _vm.revokeApiKey(key.identifier),
            ),
          ),
      ],
    );
  }

  static String _date(DateTime value) =>
      '${value.toLocal().year}-${value.toLocal().month.toString().padLeft(2, '0')}-${value.toLocal().day.toString().padLeft(2, '0')}';

  static String _ago(DateTime value) {
    final diff = DateTime.now().toUtc().difference(value.toUtc());
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 6),
            child,
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.onDismiss});

  final String text;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return MaterialBanner(
      backgroundColor: AtlasColors.graphite100,
      leading: const Icon(Icons.info_outline, color: AtlasColors.teal400),
      content: Text(text),
      actions: [TextButton(onPressed: onDismiss, child: const Text('Dismiss'))],
    );
  }
}

class _RecoveryCodes extends StatelessWidget {
  const _RecoveryCodes({required this.tokens, required this.onDone});

  final List<String> tokens;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AtlasRadius.xl),
        side: const BorderSide(color: AtlasColors.warning, width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: AtlasColors.warning,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Recovery codes — shown once',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Each code works once if you lose your authenticator. Store them somewhere safe.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final token in tokens)
                  Chip(
                    label: SelectableText(
                      token,
                      style: const TextStyle(fontFamily: 'monospace'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: onDone,
                child: const Text('I saved them'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
