import 'package:flutter/material.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/widgets/common.dart';

class NetworkNotice extends StatelessWidget {
  const NetworkNotice({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (app.isOffline && app.hasCachedData) {
      return ErrorNotice(
        'You’re offline. Showing saved stop and route information. Live arrivals will return when the connection does.',
        onRetry: () => app.refreshHome(),
      );
    }
    if (app.error != null) {
      return ErrorNotice(app.error!, onRetry: () => app.refreshHome());
    }
    return const SizedBox.shrink();
  }
}
