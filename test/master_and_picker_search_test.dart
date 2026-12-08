import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:st_flutter/core/widgets/app_search_bar.dart';
import 'package:st_flutter/features/admin/data/admin_repository.dart';
import 'package:st_flutter/features/admin/presentation/admin_master_screen.dart';

class _FakeAdminRepository extends AdminRepository {
  _FakeAdminRepository() : super(Dio());

  @override
  Future<List<Map<String, Object?>>> getUsers() async => <Map<String, Object?>>[
        <String, Object?>{
          'id': 'u1',
          'name': 'Rina Hartati',
          'email': 'admin@sinaranugrah.com',
          'role': 'ADMIN',
          'staffCode': 'ADM01',
        },
        <String, Object?>{
          'id': 'u2',
          'name': 'Cahya Pratama',
          'email': 'cahya@sinaranugrah.com',
          'role': 'SALES',
          'staffCode': 'SLD514',
        },
      ];

  @override
  Future<List<Map<String, Object?>>> getOutlets() async => <Map<String, Object?>>[
        <String, Object?>{
          'id': 'o1',
          'name': 'Borma Toserba Permata Cimahi',
          'outletCode': 'BFI9002536',
          'address': 'Jl. Permata Raya No. II, Ngamprah',
          'ownerName': 'Hendra Saputra',
          'cluster': <String, Object?>{'name': 'MT Cimahi & Padalarang'},
        },
        <String, Object?>{
          'id': 'o2',
          'name': 'Toko Frozen Lembang Asri',
          'outletCode': 'BFI2401021',
          'address': 'Jl. Raya Lembang No. 142, Bandung Barat',
          'ownerName': 'Bu Yanti',
          'cluster': <String, Object?>{'name': 'GT Lembang & Parongpong'},
        },
        <String, Object?>{
          'id': 'o3',
          'name': 'Yogya Riau Junction',
          'outletCode': 'BFI2402001',
          'address': 'Jl. Martadinata No. 17, Kota Bandung',
          'ownerName': 'Dedi Kurniawan',
          'cluster': <String, Object?>{'name': 'MT Bandung Utara'},
        },
      ];

  @override
  Future<List<Map<String, Object?>>> getProducts() async => <Map<String, Object?>>[
        <String, Object?>{
          'id': 'p1',
          'name': 'Nugget Ayam Klasik 500 g',
          'sku': 'BF-NUG-500',
          'code': 'BF-P01',
          'price': 35000,
          'stock': 220,
        },
        <String, Object?>{
          'id': 'p2',
          'name': 'Sosis Ayam 375 g',
          'sku': 'BF-SOS-375',
          'code': 'BF-P02',
          'price': 24000,
          'stock': 240,
        },
        <String, Object?>{
          'id': 'p3',
          'name': 'Royal Chicken Nugget 500 g',
          'sku': 'BF-RYL-500',
          'code': 'BF-P04',
          'price': 42000,
          'stock': 160,
        },
      ];
}

Widget _wrapWithProviders(Widget child) {
  return ProviderScope(
    overrides: <Override>[
      adminRepositoryProvider.overrideWithValue(_FakeAdminRepository()),
    ],
    child: MaterialApp(
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('AdminMasterScreen filters outlets by name, code, address and clears query',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapWithProviders(const AdminMasterScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Outlet (3)'));
    await tester.pumpAndSettle();

    expect(find.text('Borma Toserba Permata Cimahi'), findsOneWidget);
    expect(find.text('Toko Frozen Lembang Asri'), findsOneWidget);
    expect(find.text('Yogya Riau Junction'), findsOneWidget);

    final Finder searchField = find.byType(TextField);
    await tester.enterText(searchField, 'BFI2401021');
    await tester.pumpAndSettle();
    expect(find.text('Toko Frozen Lembang Asri'), findsOneWidget);
    expect(find.text('Borma Toserba Permata Cimahi'), findsNothing);
    expect(find.text('Menampilkan 1 dari 3 outlet'), findsOneWidget);

    await tester.enterText(searchField, 'martadinata');
    await tester.pumpAndSettle();
    expect(find.text('Yogya Riau Junction'), findsOneWidget);
    expect(find.text('Toko Frozen Lembang Asri'), findsNothing);

    await tester.enterText(searchField, 'tidak-ada-toko');
    await tester.pumpAndSettle();
    expect(find.text('Data tidak ditemukan'), findsOneWidget);

    await tester.tap(find.byTooltip('Hapus pencarian'));
    await tester.pumpAndSettle();
    expect(find.text('Borma Toserba Permata Cimahi'), findsOneWidget);
    expect(find.text('Toko Frozen Lembang Asri'), findsOneWidget);
    expect(find.text('Yogya Riau Junction'), findsOneWidget);
  });

  testWidgets('AdminMasterScreen filters products by name and SKU',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapWithProviders(const AdminMasterScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Produk (3)'));
    await tester.pumpAndSettle();

    final Finder searchField = find.byType(TextField);
    await tester.enterText(searchField, 'BF-SOS-375');
    await tester.pumpAndSettle();
    expect(find.text('Sosis Ayam 375 g'), findsOneWidget);
    expect(find.text('Nugget Ayam Klasik 500 g'), findsNothing);

    await tester.enterText(searchField, 'royal 500');
    await tester.pumpAndSettle();
    expect(find.text('Royal Chicken Nugget 500 g'), findsOneWidget);
    expect(find.text('Sosis Ayam 375 g'), findsNothing);
  });

  testWidgets('showSearchablePickerSheet filters multi-word query and returns tapped option',
      (WidgetTester tester) async {
    SearchablePickerOption? picked;
    const List<SearchablePickerOption> options = <SearchablePickerOption>[
      SearchablePickerOption(
        id: '1',
        title: 'Borma Toserba Permata Cimahi',
        subtitle: 'Jl. Permata Raya No. II',
        trailing: 'BFI9002536',
        searchText: 'Borma Toserba Permata Cimahi BFI9002536',
      ),
      SearchablePickerOption(
        id: '2',
        title: 'Borma Setiabudi',
        subtitle: 'Jl. Dr. Setiabudi No. 156',
        trailing: 'BFI7000714',
        searchText: 'Borma Setiabudi BFI7000714',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext ctx) => ElevatedButton(
              onPressed: () async {
                picked = await showSearchablePickerSheet(
                  context: ctx,
                  title: 'Pilih Outlet',
                  searchHint: 'Cari outlet...',
                  options: options,
                  selectedId: '1',
                );
              },
              child: const Text('Buka Picker'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka Picker'));
    await tester.pumpAndSettle();

    expect(find.text('Borma Toserba Permata Cimahi'), findsOneWidget);
    expect(find.text('Borma Setiabudi'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'borma setiabudi');
    await tester.pumpAndSettle();

    expect(find.text('Borma Setiabudi'), findsOneWidget);
    expect(find.text('Borma Toserba Permata Cimahi'), findsNothing);

    await tester.tap(find.text('Borma Setiabudi'));
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(picked!.id, '2');
  });
}
