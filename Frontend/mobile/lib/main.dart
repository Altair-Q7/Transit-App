import 'package:flutter/material.dart';
import 'app.dart';
import 'data/app_state.dart';
import 'data/api_client.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const base = String.fromEnvironment('SARATHY_API_BASE_URL');
  const offline = bool.fromEnvironment('SARATHY_OFFLINE_DEMO');
  final AppState state;
  try {
    state = offline || base.isEmpty
        ? await AppState.loadOfflineDemo()
        : AppState(api: SarathyApi(base));
  } catch (_) {
    runApp(_DemoStorageRecovery(onRetry: main));
    return;
  }
  runApp(SarathyApp(state: state));
  if (state.serverMode) state.initialiseConnection();
}

class _DemoStorageRecovery extends StatelessWidget {
  const _DemoStorageRecovery({required this.onRetry});
  final Future<void> Function() onRetry;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.storage_rounded, size: 42),
                const SizedBox(height: 20),
                const Text('Your saved demo could not be opened.'),
                const SizedBox(height: 12),
                const Text(
                  'Your existing data has been kept. Check available device '
                  'storage and try again.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: onRetry,
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
