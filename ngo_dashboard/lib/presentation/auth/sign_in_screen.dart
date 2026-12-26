import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/services/sync_service.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';
import 'package:syntropy/presentation/shell/widgets/data_bar.dart';

/// One sign-in for volunteers and coordinators; the account decides which app opens.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  bool _demo = false;
  Map<String, dynamic> _health = const {};
  String? _error;

  // Only used to set up a new server.
  final _organisation = TextEditingController();
  final _name = TextEditingController();
  final _code = TextEditingController();
  bool get _setup => _health['needs_setup'] == true;

  @override
  void initState() {
    super.initState();
    _checkServer();
  }

  @override
  void dispose() {
    for (final c in [_user, _pass, _organisation, _name, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _checkServer() async {
    try {
      final h = await ApiService.health();
      if (mounted) setState(() => _health = h);
    } catch (_) {}
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      SyncService.instance.flush();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is ApiException
            ? e.message
            : "Can't reach the server. Check your connection"
                  "${kIsWeb ? '.' : ' and the server address below.'}";
      });
    }
  }

  void _submit() {
    if (_user.text.trim().isEmpty || _pass.text.isEmpty) {
      setState(() => _error = "Enter your username and password.");
    } else if (!_setup) {
      _run(() => ApiService.login(_user.text.trim(), _pass.text));
    } else if (_organisation.text.trim().isEmpty || _name.text.trim().isEmpty) {
      setState(() => _error = "Enter the name of your organisation and your own name.");
    } else {
      _run(
        () => ApiService.setUp({
          'organisation': _organisation.text,
          'name': _name.text,
          'username': _user.text,
          'password': _pass.text,
          'code': _code.text,
        }),
      );
    }
  }

  Future<void> _editServer() async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _ServerDialog(ApiService.baseUrl),
    );
    if (saved == null) return;
    await ApiService.setServer(saved);
    if (!mounted) return;
    setState(() => _error = null);
    _checkServer();
  }

  Widget _field(TextEditingController c, String label, {String? hint, String? helper}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: c,
      autofillHints: hint == null ? null : [hint],
      textInputAction: TextInputAction.next,
      autocorrect: false,
      decoration: InputDecoration(labelText: label, helperText: helper, helperMaxLines: 3),
    ),
  );

  List<Widget> _account() => [
    Text(_setup ? "Set up Syntropy" : "Sign in to Syntropy", style: AppTextStyles.h1),
    const SizedBox(height: 6),
    Text(
      _setup
          ? "Create the first account. It can add other coordinators and volunteers."
          : "Use the account your coordinator gave you.",
      style: AppTextStyles.bodySmall,
    ),
    const SizedBox(height: 28),
    if (_setup) ...[
      _field(_organisation, "Organisation", hint: AutofillHints.organizationName),
      _field(_name, "Your name", hint: AutofillHints.name),
    ],
    _field(_user, "Username", hint: AutofillHints.username),
    TextField(
      controller: _pass,
      obscureText: _obscure,
      autofillHints: [_setup ? AutofillHints.newPassword : AutofillHints.password],
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        labelText: "Password",
        helperText: _setup ? "At least 8 characters" : null,
        suffixIcon: IconButton(
          tooltip: _obscure ? "Show password" : "Hide password",
          icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
    ),
    if (_setup && _health['setup_code_required'] == true) ...[
      const SizedBox(height: 14),
      _field(
        _code,
        "Setup code",
        helper:
            "Shown in the window where the server runs. It isn't needed in a browser on that computer.",
      ),
    ],
    if (_error != null) ...[const SizedBox(height: 12), ErrorText(_error!)],
    const SizedBox(height: 20),
    SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: _busy ? null : _submit,
        child: Text(
          _setup ? (_busy ? "Setting up…" : "Create account") : (_busy ? "Signing in…" : "Sign in"),
        ),
      ),
    ),
    if (!_setup) ...[
      const SizedBox(height: 16),
      Text(
        "Forgot your password? A coordinator can give you a new one.",
        style: AppTextStyles.caption,
      ),
    ],
  ];

  List<Widget> _demoChoices() => [
    Text("Try the demo", style: AppTextStyles.h1),
    const SizedBox(height: 6),
    Text(
      "Sample incidents around Bengaluru with fictional volunteers. It's shared by everyone who opens it and has no connection to real data.",
      style: AppTextStyles.bodySmall,
    ),
    const SizedBox(height: 28),
    SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: _busy ? null : () => _run(ApiService.openDemo),
        child: const Text("Open as a coordinator"),
      ),
    ),
    const SizedBox(height: 12),
    SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: _busy ? null : () => _run(() => ApiService.openDemo(volunteer: true)),
        child: const Text("Open as a volunteer"),
      ),
    ),
    if (_error != null) ...[const SizedBox(height: 12), ErrorText(_error!)],
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundSecondary,
      body: SafeArea(
        child: Column(
          children: [
            if (_health['demo'] == true)
              Padding(
                padding: const EdgeInsets.all(16),
                child: DataToggle(
                  demo: _demo,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() {
                          _demo = v;
                          _error = null;
                        }),
                ),
              ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const AppLogo(size: 52),
                          const SizedBox(height: 20),
                          ..._demo ? _demoChoices() : _account(),
                          if (!kIsWeb) ...[
                            const SizedBox(height: 24),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    "Server: ${ApiService.baseUrl}",
                                    style: AppTextStyles.caption,
                                  ),
                                ),
                                TextButton(onPressed: _editServer, child: const Text("Change")),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServerDialog extends StatefulWidget {
  final String current;
  const _ServerDialog(this.current);

  @override
  State<_ServerDialog> createState() => _ServerDialogState();
}

class _ServerDialogState extends State<_ServerDialog> {
  late final _c = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text("Server address"),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text("Your coordinator can find this under Settings, next to the QR code."),
        const SizedBox(height: 16),
        TextField(
          controller: _c,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(hintText: "http://192.168.1.10:8000"),
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
      FilledButton(onPressed: () => Navigator.pop(context, _c.text), child: const Text("Save")),
    ],
  );
}
