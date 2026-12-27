import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../core/theme.dart';

class ConnectionBanner extends StatelessWidget {
  const ConnectionBanner({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) {
    if (state.offlineDemo) {
      final p = AppPalette.of(context);
      return Material(
        color: state.offlineStorageError != null
            ? p.dangerSurface
            : p.surfaceRaised,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.offline_bolt_outlined,
                  size: 16,
                  color: state.offlineStorageError != null
                      ? p.danger
                      : p.warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    state.offlineStorageError ??
                        state.offlineRecoveryNotice ??
                        'OFFLINE DEMO · Saved on this device · Simulated location',
                    style: TextStyle(fontSize: 10, color: p.text),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (!state.serverMode || state.role == null) return const SizedBox.shrink();
    final p = AppPalette.of(context);
    return Material(
      color: state.serverError != null ? p.dangerSurface : p.surfaceRaised,
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Icon(
                    state.connected
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_off_outlined,
                    size: 15,
                    color: state.serverError != null ? p.danger : p.success,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.serverError ??
                          (state.persistentDemo
                              ? 'ST. CARLOS · PERMANENT DEMO DATABASE'
                              : 'CONNECTED SCHOOL WORKSPACE'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: state.serverError != null ? p.danger : p.muted,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Refresh school data',
                    onPressed: state.serverBusy ? null : state.refreshWorkspace,
                    icon: Icon(Icons.refresh, size: 18, color: p.text),
                  ),
                ],
              ),
            ),
            if (state.serverBusy) const LinearProgressIndicator(minHeight: 2),
          ],
        ),
      ),
    );
  }
}
