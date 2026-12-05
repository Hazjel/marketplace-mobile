import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:blukios_marketplace/features/seller/product/viewmodels/seller_product_form_viewmodel.dart';

class MockSellerProductRepository extends Mock implements SellerProductRepository {}

class MockCategoryRepository extends Mock implements CategoryRepository {}

const _payload = SellerProductPayload(
  storeId: 's1',
  categoryId: 'c1',
  name: 'Kaos',
  description: 'Kaos katun',
  condition: 'new',
  price: 50000,
  weight: 200,
  stock: 3,
);

void main() {
  late MockSellerProductRepository repository;
  late ProviderContainer container;

  setUpAll(() => registerFallbackValue(_payload));

  setUp(() {
    repository = MockSellerProductRepository();
    container = ProviderContainer(
      overrides: [sellerProductRepositoryProvider.overrideWithValue(repository)],
    );
    // Keep the auto-dispose notifier alive for the whole test.
    container.listen(sellerProductFormProvider, (_, __) {});
  });

  tearDown(() => container.dispose());

  SellerProductFormNotifier notifier() => container.read(sellerProductFormProvider.notifier);
  String? error() => container.read(sellerProductFormProvider).errorMessage;

  // `ProductUpdateRequest` (bb7f0bf) puts the variant ownership failure in
  // `errors`; the top-level message is the generic one.
  final unknownVariant = ValidationException.fromBody(const {
    'success': false,
    'message': 'Validasi gagal',
    'errors': {
      'variants.0.id': ['Varian tidak ditemukan pada produk ini.'],
    },
  });

  test('update shows the variant validation error, not "Validasi gagal"', () async {
    when(() => repository.updateProduct('p1', any())).thenThrow(unknownVariant);

    expect(await notifier().submitUpdate('p1', _payload), isNull);
    expect(error(), 'Varian tidak ditemukan pada produk ini.');
    expect(container.read(sellerProductFormProvider).isSaving, isFalse);
  });

  test('create shows the first validation error', () async {
    when(() => repository.createProduct(any())).thenThrow(unknownVariant);

    expect(await notifier().submitCreate(_payload), isNull);
    expect(error(), 'Varian tidak ditemukan pada produk ini.');
  });

  test('a 403 shows the server message', () async {
    when(() => repository.updateProduct('p1', any())).thenThrow(
      ApiException(message: 'Tidak diizinkan mengubah produk toko lain', statusCode: 403),
    );

    expect(await notifier().submitUpdate('p1', _payload), isNull);
    expect(error(), 'Tidak diizinkan mengubah produk toko lain');
  });

  // The form needs the seller's store to save and the categories to pick
  // from. A category list that fails to load used to throw the store away
  // with it, and Save then answered "Data toko belum siap" for ever.
  group('init', () {
    late MockCategoryRepository categoryRepository;
    late ProviderContainer container;

    setUp(() {
      categoryRepository = MockCategoryRepository();
      container = ProviderContainer(
        overrides: [
          sellerProductRepositoryProvider.overrideWithValue(repository),
          categoryRepositoryProvider.overrideWithValue(categoryRepository),
        ],
      );
      container.listen(sellerProductFormProvider, (_, __) {});
      when(() => repository.getMyStore()).thenAnswer((_) async => StoreMini(id: 's1', name: 'Toko'));
    });

    tearDown(() => container.dispose());

    When<Future<PaginatedResponse<CategoryDetailModel>>> categoriesCall() =>
        when(() => categoryRepository.getCategoriesPaginated(page: 1, isParent: false, rowPerPage: 100));

    test('loads the store and the sub-categories', () async {
      categoriesCall().thenAnswer((_) async => PaginatedResponse(
            items: [CategoryDetailModel(id: 'c1', name: 'Aksesoris', slug: 'aksesoris', productCount: 0, childrenCount: 0)],
            meta: const PaginationMeta(currentPage: 1, lastPage: 1, perPage: 100, total: 1),
          ));

      await container.read(sellerProductFormProvider.notifier).init();

      final state = container.read(sellerProductFormProvider);
      expect(state.store?.id, 's1');
      expect(state.categories.map((c) => c.id), ['c1']);
      expect(state.isLoadingCategories, isFalse);
      expect(state.errorMessage, isNull);
    });

    test('keeps the store and reports the failure when the categories fail to load', () async {
      categoriesCall().thenThrow(ApiException(message: 'is parent harus bernilai true atau false.', statusCode: 422));

      await container.read(sellerProductFormProvider.notifier).init();

      final state = container.read(sellerProductFormProvider);
      expect(state.store?.id, 's1');
      expect(state.categories, isEmpty);
      expect(state.isLoadingCategories, isFalse);
      expect(state.errorMessage, startsWith('Gagal memuat data toko/kategori: '));
      expect(state.errorMessage, contains('is parent harus bernilai true atau false.'));
    });

    test('has no store and reports the failure when the store fails to load', () async {
      when(() => repository.getMyStore()).thenThrow(ApiException(message: 'Tidak ada koneksi', statusCode: 0));

      await container.read(sellerProductFormProvider.notifier).init();

      final state = container.read(sellerProductFormProvider);
      expect(state.store, isNull);
      expect(state.isLoadingCategories, isFalse);
      expect(state.errorMessage, startsWith('Gagal memuat data toko/kategori: '));
      verifyNever(() => categoryRepository.getCategoriesPaginated(
            page: any(named: 'page'),
            isParent: any(named: 'isParent'),
            rowPerPage: any(named: 'rowPerPage'),
          ));
    });
  });
}
