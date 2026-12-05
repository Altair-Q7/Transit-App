import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../core/theme.dart';

class ServerDocument extends StatefulWidget {
  const ServerDocument({
    super.key,
    required this.state,
    required this.document,
  });
  final AppState state;
  final VehicleDocument document;
  @override
  State<ServerDocument> createState() => _ServerDocumentState();
}

class _ServerDocumentState extends State<ServerDocument> {
  late Future<Uint8List> bytes = widget.state.api!.downloadDocument(
    widget.document.id,
  );
  bool busy = false;
  String? error;
  Future<void> upload() async {
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(
          label: 'Certificate image',
          extensions: ['png', 'jpg', 'jpeg'],
          mimeTypes: ['image/png', 'image/jpeg'],
        ),
      ],
    );
    if (file == null) return;
    if (await file.length() > 10 * 1024 * 1024) {
      if (mounted) {
        setState(() => error = 'Choose an image smaller than 10 MB.');
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.state.api!.uploadDocument(
        widget.document.id,
        file.name,
        await file.readAsBytes(),
      );
      widget.state.applyWorkspace(
        Map<String, dynamic>.from(result['workspace'] as Map),
      );
      if (mounted) {
        setState(
          () => bytes = widget.state.api!.downloadDocument(widget.document.id),
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Column(
      children: [
        Expanded(
          child: FutureBuilder<Uint8List>(
            future: bytes,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      snapshot.error.toString(),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.danger),
                    ),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Image.memory(
                  snapshot.data!,
                  fit: BoxFit.contain,
                  errorBuilder: (context, _, stack) => const Center(
                    child: Text(
                      'This document is not an image preview. Use the school web workspace to inspect a PDF.',
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(error!, style: TextStyle(color: p.danger)),
          ),
        if (widget.state.canManageFleet)
          OutlinedButton.icon(
            onPressed: busy ? null : upload,
            icon: const Icon(Icons.upload_file_outlined, size: 18),
            label: Text(busy ? 'Uploading…' : 'Upload certificate image'),
          ),
      ],
    );
  }
}
