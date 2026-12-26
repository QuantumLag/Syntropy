import 'package:flutter/material.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';

Future<void> showChangePassword(BuildContext context) async {
  final done = await showDialog<bool>(context: context, builder: (_) => const _ChangePassword());
  if (done == true && context.mounted) showToast(context, "Password changed");
}

class _ChangePassword extends StatefulWidget {
  const _ChangePassword();

  @override
  State<_ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends State<_ChangePassword> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_next.text != _again.text) {
      setState(() => _error = "The new passwords don't match.");
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiService.changePassword(_current.text, _next.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = "$e";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget field(String label, TextEditingController c, String hint) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: TextField(
        controller: c,
        obscureText: true,
        autofillHints: [hint],
        decoration: InputDecoration(labelText: label),
      ),
    );
    return AlertDialog(
      title: const Text("Change password"),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("You'll be signed out on your other devices.", style: AppTextStyles.bodySmall),
              field("Current password", _current, AutofillHints.password),
              field("New password (at least 8 characters)", _next, AutofillHints.newPassword),
              field("New password again", _again, AutofillHints.newPassword),
              if (_error != null)
                Padding(padding: const EdgeInsets.only(top: 12), child: ErrorText(_error!)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
        FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? "Saving…" : "Save")),
      ],
    );
  }
}
