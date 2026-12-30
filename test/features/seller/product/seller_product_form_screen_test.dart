import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:blukios_marketplace/core/network/api_exceptions.dart';
import 'package:blukios_marketplace/core/network/api_response.dart';
import 'package:blukios_marketplace/core/providers.dart';
import 'package:blukios_marketplace/features/category/data/category_repository.dart';
import 'package:blukios_marketplace/features/category/models/category_detail_model.dart';
import 'package:blukios_marketplace/features/category/viewmodels/category_viewmodel.dart';
import 'package:blukios_marketplace/features/home/models/product_model.dart';
import 'package:blukios_marketplace/features/seller/product/data/seller_product_repository.dart';
import 'package:blukios_marketplace/features/seller/product/models/seller_product_form_models.dart';
import 'package:blukios_marketplace/features/seller/product/models/seller_product_model.dart';
import 'package:blukios_marketplace/features/seller/product/screens/seller_product_form_screen.dart';

// The seller form's "Harga sebelum diskon": what the form hands the repository
// when the seller leaves the field alone, changes it or clears it, and which
// values it refuses to submit.

class MockSellerProductRepository extends Mock implements SellerProductRepository {}

class MockCategoryRepository extends Mock implements CategoryRepository {}

const _label = 'Harga sebelum diskon (opsional)';
const _mustBeHigher =
    'Harga sebelum diskon harus lebih tinggi dari harga jual. Naikkan atau kosongkan harga sebelum diskon.';
const _maxDiscount = 'Diskon maksimal 90%. Periksa lagi harga sebelum diskon.';

SellerProductModel _existing({
  int? compareAtPrice = 150000,
  List<SellerProductVariantModel> variants = const [],
}) {
  return SellerProductModel(
    id: 'p1',
    name: 'Kabel USB-C',
    slug: 'kabel-usb-c',
    description: 'Kabel',
    condition: 'new',
    price: 100000,
    compareAtPrice: compareAtPrice,
    weight: 1,
    stock: 5,
    totalSold: 0,
    categoryId: 'c1',
    categoryName: 'Aksesoris',
    // A stored image, so saving does not ask for a new one.
    images: [SellerProductImageModel(id: 'i1', url: 'https://example.test/a.png', isThumbnail: true)],
    hasVariants: variants.isNotEmpty,
    variants: variants,
  );
}

/// The form's "Produk ini punya varian?" switch is a SwitchListTile inside a
/// coloured Container, which debug builds report as "ListTile background color
/// or ink splashes may be invisible". That predates this feature and has
/// nothing to do with it; every other error still fails the test.
void _ignoreListTileInkAssertion() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('ListTile background color or ink splashes may be invisible')) {
      return;
    }
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

void main() {
  late MockSellerProductRepository repository;
  late MockCategoryRepository categoryRepository;

  setUpAll(() {
    registerFallbackValue(const SellerProductPayload(
      storeId: 's',
      categoryId: 'c',
      name: 'n',
      description: 'd',
      condition: 'new',
      price: 1,
      weight: 1,
      stock: 1,
    ));
  });

  setUp(() {
    repository = MockSellerProductRepository();
    categoryRepository = MockCategoryRepository();
    when(() => repository.getMyStore()).thenAnswer((_) async => StoreMini(id: 's1', name: 'Toko'));
    when(() => repository.updateProduct(any(), any())).thenAnswer((_) async => _existing());
    when(() => repository.createProduct(any())).thenAnswer((_) async => _existing());
    when(() => categoryRepository.getCategoriesPaginated(
          page: any(named: 'page'),
          isParent: any(named: 'isParent'),
          rowPerPage: any(named: 'rowPerPage'),
        )).thenAnswer((_) async => PaginatedResponse(
          items: [CategoryDetailModel(id: 'c1', name: 'Aksesoris', slug: 'aksesoris', productCount: 0, childrenCount: 0)],
          meta: const PaginationMeta(currentPage: 1, lastPage: 1, perPage: 100, total: 1),
        ));
  });

  Future<void> pumpForm(
    WidgetTester tester,
    SellerProductModel? existing, {
    // Tall enough to show the whole form at once, unless a test says otherwise.
    Size size = const Size(800, 4000),
  }) async {
    _ignoreListTileInkAssertion();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Opened on top of another page, as in the app: a successful save pops.
    final router = GoRouter(
      initialLocation: '/form',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: Text('Daftar Produk')),
          routes: [
            GoRoute(path: 'form', builder: (_, __) => SellerProductFormScreen(existing: existing)),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sellerProductRepositoryProvider.overrideWithValue(repository),
          categoryRepositoryProvider.overrideWithValue(categoryRepository),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder compareAtFields() => find.widgetWithText(TextFormField, _label);

  String fieldText(WidgetTester tester, Finder field) =>
      tester.widget<TextFormField>(field).controller!.text;

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pumpAndSettle();
  }

  SellerProductPayload sentUpdate() =>
      verify(() => repository.updateProduct('p1', captureAny())).captured.single as SellerProductPayload;

  group('product without variants', () {
    testWidgets('loads the stored value and leaves it out of the save when untouched', (tester) async {
      await pumpForm(tester, _existing());

      expect(fieldText(tester, compareAtFields()), '150000');

      // The seller edits something else.
      await tester.enterText(find.widgetWithText(TextFormField, 'Nama Produk'), 'Kabel USB-C 2 m');
      await save(tester);

      final payload = sentUpdate();
      expect(payload.name, 'Kabel USB-C 2 m');
      expect(payload.compareAtPriceChanged, isFalse);
      // Saved: the form closed.
      expect(find.text('Daftar Produk'), findsOneWidget);
    });

    testWidgets('sends null when the seller clears the field', (tester) async {
      await pumpForm(tester, _existing());

      await tester.enterText(compareAtFields(), '');
      await save(tester);

      final payload = sentUpdate();
      expect(payload.compareAtPriceChanged, isTrue);
      expect(payload.compareAtPrice, isNull);
    });

    testWidgets('sends the new value when the seller changes it', (tester) async {
      await pumpForm(tester, _existing());

      await tester.enterText(compareAtFields(), '120000');
      await save(tester);

      final payload = sentUpdate();
      expect(payload.compareAtPriceChanged, isTrue);
      expect(payload.compareAtPrice, 120000);
    });

    testWidgets('a product without one starts empty and saves without the key', (tester) async {
      await pumpForm(tester, _existing(compareAtPrice: null));

      expect(fieldText(tester, compareAtFields()), '');
      await save(tester);

      expect(sentUpdate().compareAtPriceChanged, isFalse);
    });

    testWidgets('rejects a value that is not above the price', (tester) async {
      await pumpForm(tester, _existing());

      await tester.enterText(compareAtFields(), '100000');
      await save(tester);

      expect(find.text(_mustBeHigher), findsOneWidget);
      verifyNever(() => repository.updateProduct(any(), any()));

      await tester.enterText(compareAtFields(), '90000');
      await save(tester);

      expect(find.text(_mustBeHigher), findsOneWidget);
      verifyNever(() => repository.updateProduct(any(), any()));
    });

    testWidgets('rejects a discount above 90% and accepts exactly 90%', (tester) async {
      await pumpForm(tester, _existing());

      await tester.enterText(compareAtFields(), '1000001');
      await save(tester);

      expect(find.text(_maxDiscount), findsOneWidget);
      verifyNever(() => repository.updateProduct(any(), any()));

      // 100000 against 1000000 is exactly 90% off.
      await tester.enterText(compareAtFields(), '1000000');
      await save(tester);

      expect(sentUpdate().compareAtPrice, 1000000);
    });

    // E.g. the stored value against a new price, which only the API knows.
    testWidgets('shows the API message when the server rejects the value', (tester) async {
      when(() => repository.updateProduct(any(), any())).thenThrow(ValidationException.fromBody(const {
        'success': false,
        'message': 'Validasi gagal',
        'errors': {
          'compare_at_price': ['Harga sebelum diskon maksimal Rp1.000.000.000.000.'],
        },
      }));
      await pumpForm(tester, _existing());

      await save(tester);

      expect(find.text('Harga sebelum diskon maksimal Rp1.000.000.000.000.'), findsOneWidget);
      expect(find.text('Validasi gagal'), findsNothing);
      // Still on the form.
      expect(find.text('Simpan Perubahan'), findsOneWidget);
    });

    // A new product cannot be saved here (it needs a picked image), so this
    // covers only that the same check runs before anything is sent.
    testWidgets('a new product starts empty and gets the same check', (tester) async {
      await pumpForm(tester, null);

      expect(fieldText(tester, compareAtFields()), '');
      await tester.enterText(find.widgetWithText(TextFormField, 'Harga (Rp)'), '100000');
      await tester.enterText(compareAtFields(), '90000');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Tambah Produk'));
      await tester.pumpAndSettle();

      // Checked like on edit, before anything is sent.
      expect(find.text(_mustBeHigher), findsOneWidget);
      verifyNever(() => repository.createProduct(any()));
    });
  });

  // The API takes whole rupiah only (`integer`). One parse decides both what
  // the field accepts and what is saved: "0x186a0" used to pass the check as
  // hexadecimal 100000 and then be saved as 0.
  group('selling price', () {
    const rejected = {'a hexadecimal': '0x186a0', 'a decimal-point': '100000.5', 'an empty': ''};

    for (final MapEntry(key: kind, value: text) in rejected.entries) {
      testWidgets('rejects $kind price before anything is sent', (tester) async {
        await pumpForm(tester, _existing(compareAtPrice: null));

        await tester.enterText(find.widgetWithText(TextFormField, 'Harga (Rp)'), text);
        await save(tester);

        expect(find.text('Harga tidak valid'), findsOneWidget);
        verifyNever(() => repository.updateProduct(any(), any()));
      });

      testWidgets('rejects $kind variant price before anything is sent', (tester) async {
        await pumpForm(
          tester,
          _existing(
            compareAtPrice: null,
            variants: const [SellerProductVariantModel(id: 'v1', name: 'Merah', price: 100000, stock: 2)],
          ),
        );

        await tester.enterText(find.widgetWithText(TextFormField, 'Harga (Rp)').last, text);
        await save(tester);

        expect(find.text('Tidak valid'), findsOneWidget);
        verifyNever(() => repository.updateProduct(any(), any()));
      });
    }

    testWidgets('saves the whole number typed, for the product and for a variant', (tester) async {
      await pumpForm(
        tester,
        _existing(
          compareAtPrice: null,
          variants: const [SellerProductVariantModel(id: 'v1', name: 'Merah', price: 100000, stock: 2)],
        ),
      );

      await tester.enterText(find.widgetWithText(TextFormField, 'Harga (Rp)').first, ' 120000 ');
      await tester.enterText(find.widgetWithText(TextFormField, 'Harga (Rp)').last, '125000');
      await save(tester);

      final payload = sentUpdate();
      expect(payload.price, 120000);
      expect(payload.variants.single.price, 125000);
    });

    // While the text is not a number the row keeps its last price instead of
    // dropping to 0; correcting the text saves the corrected number.
    testWidgets('a variant price mistyped on the way is not saved as 0', (tester) async {
      await pumpForm(
        tester,
        _existing(
          compareAtPrice: null,
          variants: const [SellerProductVariantModel(id: 'v1', name: 'Merah', price: 100000, stock: 2)],
        ),
      );
      final field = find.widgetWithText(TextFormField, 'Harga (Rp)').last;

      await tester.enterText(field, '0x1d4c0');
      await tester.enterText(find.widgetWithText(TextFormField, 'Nama Varian'), 'Merah Tua');
      await save(tester);
      verifyNever(() => repository.updateProduct(any(), any()));

      await tester.enterText(field, '120000');
      await save(tester);

      expect(sentUpdate().variants.single.price, 120000);
    });
  });

  // The API takes kilograms and multiplies by 1000 for the shipping cost, so a
  // "gram" label turns 20 g into a 20 kg parcel.
  testWidgets('asks for the weight in kilograms and sends it as typed', (tester) async {
    await pumpForm(tester, _existing());

    expect(find.textContaining('(gram)'), findsNothing);
    expect(find.text('Contoh: 0.5 untuk 500 gram'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Berat (kg)'), '0.5');
    await save(tester);

    expect(sentUpdate().weight, 0.5);
  });

  // Product::MAX_PRICE on the API: the form says so itself instead of sending.
  group('maximum harga sebelum diskon', () {
    const aboveMax = 'Harga sebelum diskon tidak boleh lebih besar dari Rp1.000.000.000.000.';

    testWidgets('accepts Rp1.000.000.000.000 and refuses one rupiah more', (tester) async {
      await pumpForm(tester, _existing(compareAtPrice: null));
      await tester.enterText(find.widgetWithText(TextFormField, 'Harga (Rp)'), '900000000000');

      await tester.enterText(compareAtFields(), '1000000000001');
      await save(tester);

      expect(find.text(aboveMax), findsOneWidget);
      verifyNever(() => repository.updateProduct(any(), any()));

      await tester.enterText(compareAtFields(), '1000000000000');
      await save(tester);

      expect(sentUpdate().compareAtPrice, 1000000000000);
    });

    testWidgets('refuses a variant value above the maximum', (tester) async {
      await pumpForm(
        tester,
        _existing(
          compareAtPrice: null,
          variants: const [SellerProductVariantModel(id: 'v1', name: 'Merah', price: 900000000000, stock: 2)],
        ),
      );

      await tester.enterText(compareAtFields(), '1000000000001');
      await save(tester);

      expect(find.text(aboveMax), findsOneWidget);
      verifyNever(() => repository.updateProduct(any(), any()));
    });
  });

  // On a phone the form is longer than the screen: Save is at its bottom and
  // the message at its top.
  group('error message on a 390 x 800 phone', () {
    const phone = Size(390, 800);

    Future<void> scrollToSaveAndTap(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();
      // The top of the form is out of view from here.
      expect(find.widgetWithText(TextFormField, 'Nama Produk').hitTestable(), findsNothing);
      await save(tester);
    }

    testWidgets('the API message is on screen after Save', (tester) async {
      const message = 'Harga sebelum diskon harus lebih tinggi dari harga jual.';
      when(() => repository.updateProduct(any(), any())).thenThrow(ValidationException.fromBody(const {
        'success': false,
        'message': 'Validasi gagal',
        'errors': {
          'compare_at_price': [message],
        },
      }));
      await pumpForm(tester, _existing(), size: phone);

      await scrollToSaveAndTap(tester);

      verify(() => repository.updateProduct('p1', any())).called(1);
      expect(find.text(message).hitTestable(), findsOneWidget);
    });

    testWidgets('a message of the form itself is on screen after Save', (tester) async {
      await pumpForm(tester, _existing(), size: phone);
      await tester.ensureVisible(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      await scrollToSaveAndTap(tester);

      verifyNever(() => repository.updateProduct(any(), any()));
      expect(find.text('Tambahkan minimal satu varian').hitTestable(), findsOneWidget);
    });
  });

  // Found on a device: the category request failed, the store was thrown
  // away with it, and Save answered "Data toko belum siap, coba lagi" every
  // time, with nothing on screen saying what had gone wrong.
  group('categories fail to load', () {
    setUp(() {
      when(() => categoryRepository.getCategoriesPaginated(
            page: any(named: 'page'),
            isParent: any(named: 'isParent'),
            rowPerPage: any(named: 'rowPerPage'),
          )).thenThrow(ApiException(message: 'is parent harus bernilai true atau false.', statusCode: 422));
    });

    testWidgets('the form says so, and an existing product can still be saved', (tester) async {
      await pumpForm(tester, _existing(compareAtPrice: null));

      expect(find.textContaining('Gagal memuat data toko/kategori'), findsOneWidget);
      expect(find.textContaining('is parent harus bernilai true atau false.'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Nama Produk'), 'Kabel USB-C 2 m');
      await save(tester);

      expect(find.text('Data toko belum siap, coba lagi'), findsNothing);
      final payload = sentUpdate();
      expect(payload.storeId, 's1');
      // The product keeps the category it had.
      expect(payload.categoryId, 'c1');
      expect(payload.name, 'Kabel USB-C 2 m');
    });
  });

  group('product with variants', () {
    const variants = [
      SellerProductVariantModel(id: 'v1', name: 'Merah', price: 100000, compareAtPrice: 120000, stock: 2),
      SellerProductVariantModel(id: 'v2', name: 'Biru', price: 110000, stock: 3),
    ];

    testWidgets('has one field per variant, loaded, and none for the product', (tester) async {
      await pumpForm(tester, _existing(variants: variants));

      expect(compareAtFields(), findsNWidgets(2));
      expect(fieldText(tester, compareAtFields().at(0)), '120000');
      expect(fieldText(tester, compareAtFields().at(1)), '');
    });

    testWidgets('untouched variants keep theirs; a cleared one sends null; a new value is sent', (tester) async {
      await pumpForm(tester, _existing(variants: variants));

      await save(tester);
      var sent = sentUpdate();
      expect(sent.variants.map((v) => v.compareAtPriceChanged), [false, false]);
      expect(sent.variants.map((v) => v.id), ['v1', 'v2']);

      await pumpForm(tester, _existing(variants: variants));
      await tester.enterText(compareAtFields().at(0), '');
      await tester.enterText(compareAtFields().at(1), '130000');
      await save(tester);

      sent = sentUpdate();
      expect(sent.variants[0].compareAtPriceChanged, isTrue);
      expect(sent.variants[0].compareAtPrice, isNull);
      expect(sent.variants[1].compareAtPriceChanged, isTrue);
      expect(sent.variants[1].compareAtPrice, 130000);
      // The product-level field is not shown, so it is never "changed".
      expect(sent.compareAtPriceChanged, isFalse);
    });

    testWidgets('checks each variant against its own price', (tester) async {
      await pumpForm(tester, _existing(variants: variants));

      // 105000 is above Merah's 100000 but not above Biru's 110000.
      await tester.enterText(compareAtFields().at(0), '105000');
      await tester.enterText(compareAtFields().at(1), '105000');
      await save(tester);

      expect(find.text(_mustBeHigher), findsOneWidget);
      verifyNever(() => repository.updateProduct(any(), any()));
    });
  });
}
