import 'package:flutter/material.dart';
import 'data/app_controller.dart';
import 'features/passenger/screens/passenger_shell.dart';
import 'shared/app_scope.dart';
import 'shared/theme/app_theme.dart';

class SarathyApp extends StatelessWidget {
  const SarathyApp({super.key, required this.controller});
  final AppController controller;
  @override
  Widget build(BuildContext context) => AppScope(
    controller: controller,
    child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) => MaterialApp(
        title: 'Sarathy',
        debugShowCheckedModeBanner: false,
        theme: SarathyTheme.build(Brightness.light),
        darkTheme: SarathyTheme.build(Brightness.dark),
        themeMode: controller.themeMode,
        home: const PassengerShell(),
      ),
    ),
  );
}
