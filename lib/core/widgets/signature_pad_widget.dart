import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';

class SignaturePadController extends ChangeNotifier {
  final List<List<Offset>> _strokes = <List<Offset>>[];
  Size _canvasSize = const Size(320, 140);

  bool get hasStroke => _strokes.any((List<Offset> s) => s.length >= 2);

  void _startStroke(Offset pos) {
    _strokes.add(<Offset>[pos, Offset(pos.dx + 0.5, pos.dy + 0.5)]);
    notifyListeners();
  }

  void _appendPoint(Offset pos) {
    if (_strokes.isEmpty) return;
    _strokes.last.add(pos);
    notifyListeners();
  }

  void clear() {
    _strokes.clear();
    notifyListeners();
  }

  Future<String?> toPngDataUri() async {
    if (!hasStroke) return null;
    const double targetW = 360;
    const double targetH = 140;
    final double scaleX = _canvasSize.width > 0 ? targetW / _canvasSize.width : 1.0;
    final double scaleY = _canvasSize.height > 0 ? targetH / _canvasSize.height : 1.0;

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, targetW, targetH));
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, targetW, targetH),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    final Paint strokePaint = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (final List<Offset> stroke in _strokes) {
      if (stroke.length < 2) continue;
      final Path path = Path()..moveTo(stroke.first.dx * scaleX, stroke.first.dy * scaleY);
      for (int i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx * scaleX, stroke[i].dy * scaleY);
      }
      canvas.drawPath(path, strokePaint);
    }

    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(targetW.toInt(), targetH.toInt());
    final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) return null;
    final Uint8List pngBytes = byteData.buffer.asUint8List();
    return 'data:image/png;base64,${base64Encode(pngBytes)}';
  }
}

class SignaturePadWidget extends StatelessWidget {
  const SignaturePadWidget({
    super.key,
    required this.controller,
    this.height = 140,
  });

  final SignaturePadController controller;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext ctx, Widget? _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Tanda Tangan Penerima',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton.icon(
                  onPressed: controller.hasStroke ? controller.clear : null,
                  icon: const Icon(Icons.cleaning_services_outlined, size: 16),
                  label: const Text('Hapus'),
                ),
              ],
            ),
            Container(
              height: height,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: controller.hasStroke ? AppTheme.primary : AppTheme.outline,
                ),
              ),
              child: LayoutBuilder(
                builder: (BuildContext boxCtx, BoxConstraints constraints) {
                  controller._canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: GestureDetector(
                      onPanStart: (DragStartDetails d) => controller._startStroke(d.localPosition),
                      onPanUpdate: (DragUpdateDetails d) => controller._appendPoint(d.localPosition),
                      child: CustomPaint(
                        painter: _SignaturePainter(controller._strokes),
                        child: controller.hasStroke
                            ? const SizedBox.expand()
                            : const Center(
                                child: Text(
                                  'Tanda tangan di area ini',
                                  style: TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                                ),
                              ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SignaturePainter extends CustomPainter {
  const _SignaturePainter(this.strokes);

  final List<List<Offset>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (final List<Offset> stroke in strokes) {
      if (stroke.length < 2) continue;
      final Path path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (int i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
