import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:st_flutter/core/widgets/signature_pad_widget.dart';
import 'package:st_flutter/core/widgets/status_badge.dart';
import 'package:st_flutter/features/driver/data/driver_repository.dart';
import 'package:st_flutter/features/sales/data/sales_repository.dart';

class _RecordingAdapter implements HttpClientAdapter {
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    return ResponseBody.fromString(
      jsonEncode(<String, Object?>{'success': true, 'data': <String, Object?>{}}),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _body(RequestOptions o) => Map<String, Object?>.from(o.data as Map);

void main() {
  late _RecordingAdapter adapter;
  late Dio dio;

  setUp(() {
    adapter = _RecordingAdapter();
    dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'))..httpClientAdapter = adapter;
  });

  test('createOrder sends pjpStopId XOR outletId and unit fields per item', () async {
    final SalesRepository repo = SalesRepository(dio);
    await repo.createOrder(
      pjpStopId: 'stop-1',
      paymentType: 'CASH',
      items: <Map<String, Object?>>[
        <String, Object?>{'productId': 'p1', 'quantity': 2, 'unit': 'pak', 'baseUnit': 'pak', 'unitsPerUnit': 1},
      ],
    );
    final Map<String, Object?> body = _body(adapter.last!);
    expect(adapter.last!.path, '/orders');
    expect(body['pjpStopId'], 'stop-1');
    expect(body.containsKey('outletId'), isFalse);
    expect(body['requestId'], isNotNull);
    final Map<String, Object?> item = Map<String, Object?>.from((body['items'] as List).first as Map);
    expect(item['unit'], 'pak');
    expect(item['unitsPerUnit'], 1);

    await repo.createOrder(
      outletId: 'o1',
      contextReason: 'Permintaan khusus toko',
      paymentType: 'TOP',
      items: <Map<String, Object?>>[
        <String, Object?>{'productId': 'p1', 'quantity': 1},
      ],
    );
    final Map<String, Object?> body2 = _body(adapter.last!);
    expect(body2['outletId'], 'o1');
    expect(body2.containsKey('pjpStopId'), isFalse);
    expect(body2['contextReason'], 'Permintaan khusus toko');
  });

  test('requestUnlock defaults to a valid backend enum', () async {
    await SalesRepository(dio).requestUnlock(outletId: 'o1', reason: 'Butuh unlock');
    expect(_body(adapter.last!)['kind'], 'BOTH');
  });

  test('driver arrive and complete use IN/OUT attendance with result payload', () async {
    final DriverRepository repo = DriverRepository(dio);
    final DateTime now = DateTime.now();
    await repo.submitStopArrive(stopId: 's1', latitude: -6.9, longitude: 107.6, accuracy: 10, observedAt: now);
    expect(adapter.last!.path, '/delivery/stops/s1/attendance');
    expect(_body(adapter.last!)['type'], 'IN');

    await repo.submitStopComplete(
      stopId: 's1',
      latitude: -6.9,
      longitude: 107.6,
      accuracy: 10,
      observedAt: now,
      result: <String, Object?>{
        'status': 'PARTIAL_REJECT',
        'recipientName': 'Bu Yanti',
        'rejectedCartons': 1,
        'rejectedItems': <Map<String, Object?>>[
          <String, Object?>{'lineId': 'l1', 'quantity': 2},
        ],
        'rejectedInvoices': <Map<String, Object?>>[
          <String, Object?>{'invoiceId': 'i1', 'cartons': 1},
        ],
      },
    );
    final Map<String, Object?> body = _body(adapter.last!);
    expect(body['type'], 'OUT');
    expect(Map<String, Object?>.from(body['result'] as Map)['status'], 'PARTIAL_REJECT');
  });

  test('driver start route posts START action with required photo', () async {
    await DriverRepository(dio).startRoute(
      'r1',
      latitude: -6.9,
      longitude: 107.6,
      accuracy: 8,
      observedAt: DateTime.now(),
      photoUrl: 'data:image/jpeg;base64,AAAA',
      odometer: 1000,
    );
    expect(adapter.last!.path, '/delivery/routes/r1/actions');
    final Map<String, Object?> body = _body(adapter.last!);
    expect(body['action'], 'START');
    expect(body['photoUrl'], isNotNull);
  });

  testWidgets('SignaturePadController exports PNG data URI after a stroke', (WidgetTester tester) async {
    final SignaturePadController controller = SignaturePadController();
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: SignaturePadWidget(controller: controller))),
    );
    expect(controller.hasStroke, isFalse);
    final Finder pad = find.byType(CustomPaint).last;
    final Offset c = tester.getCenter(pad);
    final TestGesture g = await tester.startGesture(c);
    await g.moveBy(const Offset(30, 10));
    await g.moveBy(const Offset(20, -15));
    await g.up();
    await tester.pump();
    expect(controller.hasStroke, isTrue);
    final String? uri = await tester.runAsync<String?>(() => controller.toPngDataUri());
    expect(uri, startsWith('data:image/png;base64,'));
  });

  test('StatusBadge maps real backend enums to proper tones', () {
    expect(StatusBadge.fromStatus('VISITED').tone, BadgeTone.success);
    expect(StatusBadge.fromStatus('REGISTERED_ACTIVE').tone, BadgeTone.success);
    expect(StatusBadge.fromStatus('PENDING_APPROVAL').tone, BadgeTone.warning);
    expect(StatusBadge.fromStatus('SPV_APPROVED').tone, BadgeTone.warning);
    expect(StatusBadge.fromStatus('PARTIAL_REJECT').tone, BadgeTone.warning);
    expect(StatusBadge.fromStatus('CLOSED_REPORTED').tone, BadgeTone.error);
    expect(StatusBadge.fromStatus('BROKEN').tone, BadgeTone.error);
  });
}
