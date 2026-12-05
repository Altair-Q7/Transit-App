import 'package:flutter/material.dart';
import 'app.dart';
import 'data/app_state.dart';
import 'data/api_client.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const base = String.fromEnvironment('SARATHY_API_BASE_URL');
  final state = AppState(api: base.isEmpty ? null : SarathyApi(base));
  runApp(SarathyApp(state: state));
  if (state.serverMode) state.initialiseConnection();
}
