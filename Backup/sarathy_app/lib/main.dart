import 'dart:async';
import 'package:flutter/material.dart';
import 'app.dart';
import 'data/api_client.dart';
import 'data/app_controller.dart';
import 'data/preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = AppController(
    api: ApiClient(),
    preferences: await AppPreferences.load(),
  );
  runApp(SarathyApp(controller: controller));
  unawaited(controller.initialize());
}
