import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_theme.dart';
import 'package:syntropy/presentation/auth/login_gateway.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SYNTROPY',
      theme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      debugShowCheckedModeBanner: false,
      home: const LoginGateway(),
    );
  }
}
