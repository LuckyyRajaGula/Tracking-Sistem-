import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../network/api_client.dart';
import '../theme/app_theme.dart';

/// Fetches protected `/api/v1/evidence/...` images using authenticated `Dio`
/// so Bearer tokens are never exposed in query strings.
class AuthenticatedEvidenceImage extends ConsumerStatefulWidget {
  const AuthenticatedEvidenceImage({
    super.key,
    required this.evidencePath,
    this.height = 160,
  });

  final String evidencePath;
  final double height;

  @override
  ConsumerState<AuthenticatedEvidenceImage> createState() => _AuthenticatedEvidenceImageState();
}

class _AuthenticatedEvidenceImageState extends ConsumerState<AuthenticatedEvidenceImage> {
  Uint8List? _bytes;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final String path = widget.evidencePath.trim();
    if (path.isEmpty) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
      return;
    }

    try {
      final Dio dio = ref.read(apiClientProvider);
      final String normalizedPath = path.startsWith('/api/v1')
          ? path.substring('/api/v1'.length)
          : path;
      final Response<List<int>> response = await dio.get<List<int>>(
        normalizedPath,
        options: Options(responseType: ResponseType.bytes),
      );
      if (mounted && response.data != null) {
        setState(() {
          _bytes = Uint8List.fromList(response.data!);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Container(
        height: widget.height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTheme.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const CircularProgressIndicator(strokeWidth: 2),
      );
    }
    if (_failed || _bytes == null) {
      return Container(
        height: widget.height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTheme.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Text(
          'Bukti foto tidak dapat dimuat',
          style: TextStyle(color: AppTheme.onSurfaceVariant, fontSize: 12),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.memory(
        _bytes!,
        height: widget.height,
        width: double.infinity,
        fit: BoxFit.cover,
      ),
    );
  }
}
