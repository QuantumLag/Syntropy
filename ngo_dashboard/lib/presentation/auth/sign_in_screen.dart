import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/services/sync_service.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';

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
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkServer();
  }

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _checkServer() async {
    try {
      final h = await ApiService.health();
      if (mounted) setState(() => _demo = h['demo_logins'] == true);
    } catch (_) {}
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_user.text.trim().isEmpty || _pass.text.isEmpty) {
      setState(() => _error = "Enter your username and password.");
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiService.login(_user.text.trim(), _pass.text);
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

  Future<void> _editServer() async {
    final saved = await showDialog<String>(
        context: context, builder: (_) => _ServerDialog(ApiService.baseUrl));
    if (saved == null) return;
    await ApiService.setServer(saved);
    if (!mounted) return;
    setState(() => _error = null);
    _checkServer();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundSecondary,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: AutofillGroup(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const AppLogo(size: 52),
                  const SizedBox(height: 20),
                  Text("Sign in to Syntropy", style: AppTextStyles.h1),
                  const SizedBox(height: 6),
                  Text("Use the account your coordinator gave you.",
                      style: AppTextStyles.bodySmall),
                  const SizedBox(height: 28),
                  TextField(
                    controller: _user,
                    autofillHints: const [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: "Username"),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _pass,
                    obscureText: _obscure,
                    autofillHints: const [AutofillHints.password],
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: "Password",
                      suffixIcon: IconButton(
                        tooltip: _obscure ? "Show password" : "Hide password",
                        icon: Icon(_obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!,
                        style: AppTextStyles.bodySmall.copyWith(color: AppColors.accentRed)),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: Text(_busy ? "Signing in…" : "Sign in"),
                    ),
                  ),
                  if (_demo) ...[
                    const SizedBox(height: 24),
                    Text(
                        "Demo accounts\nCoordinator: coordinator / syntropy2024\n"
                        "Volunteer: rahul / field2024",
                        style: AppTextStyles.caption),
                  ],
                  if (!kIsWeb) ...[
                    const SizedBox(height: 24),
                    Row(children: [
                      Expanded(
                          child: Text("Server: ${ApiService.baseUrl}",
                              style: AppTextStyles.caption)),
                      TextButton(onPressed: _editServer, child: const Text("Change")),
                    ]),
                  ],
                ]),
              ),
            ),
          ),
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
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text("Your coordinator can find this under Settings, next to the QR code."),
          const SizedBox(height: 16),
          TextField(
            controller: _c,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(hintText: "http://192.168.1.10:8000"),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          FilledButton(onPressed: () => Navigator.pop(context, _c.text), child: const Text("Save")),
        ],
      );
}
