import 'package:flutter/material.dart';
import 'package:syntropy/core/services/local_db.dart';
import 'package:syntropy/core/services/session.dart';
import 'package:syntropy/core/services/sync_service.dart';
import 'package:syntropy/core/theme/app_theme.dart';
import 'package:syntropy/presentation/auth/sign_in_screen.dart';
import 'package:syntropy/presentation/shell/shell_layout.dart';
import 'package:syntropy/presentation/volunteer_portal/volunteer_portal.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalDb.init();
  Session.instance.restore();
  SyncService.instance.start();
  runApp(const SyntropyApp());
}

class SyntropyApp extends StatelessWidget {
  const SyntropyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Syntropy',
      theme: AppTheme.light,
      debugShowCheckedModeBanner: false,
      home: ListenableBuilder(
        listenable: Session.instance,
        builder: (context, _) {
          final s = Session.instance;
          if (!s.isSignedIn) return const SignInScreen();
          return s.isVolunteer
              ? VolunteerPortal(key: ValueKey(s.volunteerId))
              : ShellLayout(key: ValueKey('${s.workspace}:${s.username}'));
        },
      ),
    );
  }
}
