import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:blukios_marketplace/core/network/api_client.dart';
import 'package:blukios_marketplace/core/network/api_exceptions.dart';
import 'package:blukios_marketplace/core/network/api_response.dart';
import 'package:blukios_marketplace/core/providers.dart';
import 'package:blukios_marketplace/features/auth/models/user_model.dart';
import 'package:blukios_marketplace/features/auth/viewmodels/auth_viewmodel.dart';
import 'package:blukios_marketplace/features/cart/data/cart_repository.dart';
import 'package:blukios_marketplace/features/home/data/product_repository.dart';
import 'package:blukios_marketplace/features/home/models/product_model.dart';
import 'package:blukios_marketplace/features/home/screens/home_screen.dart';
import 'package:blukios_marketplace/features/home/viewmodels/home_viewmodel.dart';
import 'package:blukios_marketplace/features/product/viewmodels/product_detail_viewmodel.dart';
import 'package:blukios_marketplace/features/recommendation/data/recommendation_repository.dart';
import 'package:blukios_marketplace/features/recommendation/viewmodels/recommendation_viewmodel.dart';
import 'package:blukios_marketplace/features/search/data/search_repository.dart';
import 'package:blukios_marketplace/features/search/models/search_filters.dart';
import 'package:blukios_marketplace/features/search/viewmodels/search_viewmodel.dart'
    show searchRepositoryProvider;
import 'package:blukios_marketplace/shared/widgets/product_card.dart';
import 'package:blukios_marketplace/shared/widgets/state_views.dart';

// "Lanjut cek ini, yuk" (web: RecentlyViewed.vue, PR #60): signed-in only,
// hidden when empty, and a failed call never shows an error on the home screen.

class MockApiClient extends Mock implements ApiClient {}

class MockProductRepository extends Mock implements ProductRepository {}

class MockSearchRepository extends Mock implements SearchRepository {}

class MockCartRepository extends Mock implements CartRepository {}

class MockRecommendationRepository extends Mock implements RecommendationRepository {}

class _FakeAuth extends AuthNotifier {
  final String? userId;

  _FakeAuth(this.userId);

  @override
  AuthData build() => AuthData(
        currentUser: userId == null
            ? null
            : UserModel(id: userId!, name: 'U', email: 'u@x.id', role: 'buyer'),
      );
}

ProductModel _product(String id, String name) {
  return ProductModel(
    id: id,
    name: name,
    slug: 'slug-$id',
    price: 10000,
    stock: 5,
    weight: 1,
    condition: 'new',
    totalSold: 0,
  );
}

const _title = 'Lanjut cek ini, yuk';

void main() {
  late MockProductRepository productRepository;
  late MockSearchRepository searchRepository;
  late MockCartRepository cartRepository;
  late MockRecommendationRepository recommendationRepository;

  setUpAll(() => registerFallbackValue(SearchFilters.empty));

  setUp(() {
    productRepository = MockProductRepository();
    searchRepository = MockSearchRepository();
    cartRepository = MockCartRepository();
    recommendationRepository = MockRecommendationRepository();

    when(() => cartRepository.getCart()).thenAnswer((_) async => []);
    when(() => productRepository.getCategories()).thenAnswer((_) async => []);
    when(() => searchRepository.searchProducts(filters: any(named: 'filters'), page: any(named: 'page')))
        .thenAnswer((_) async => PaginatedResponse(
              items: [_product('feed-1', 'Produk Feed')],
              meta: const PaginationMeta(currentPage: 1, lastPage: 1, perPage: 12, total: 1),
            ));
    when(() => recommendationRepository.fetchPersonalized(any()))
        .thenAnswer((_) async => PersonalizedRecommendations.empty);
    when(() => recommendationRepository.fetchSimilar(any())).thenAnswer((_) async => []);
    when(() => recommendationRepository.trackView(
          productId: any(named: 'productId'),
          userId: any(named: 'userId'),
        )).thenAnswer((_) async {});
  });

  List<Override> overrides(String? userId) => [
        authProvider.overrideWith(() => _FakeAuth(userId)),
        productRepositoryProvider.overrideWithValue(productRepository),
        searchRepositoryProvider.overrideWithValue(searchRepository),
        cartRepositoryProvider.overrideWithValue(cartRepository),
        recommendationRepositoryProvider.overrideWithValue(recommendationRepository),
      ];

  Future<void> pumpHome(
    WidgetTester tester, {
    required String? userId,
    double height = 1600,
  }) async {
    // Wide like the default test surface (the test font is about twice as
    // wide as the app's and would overflow the header at phone width), tall
    // enough that the product feed below the row is built too.
    tester.view.physicalSize = Size(800, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(userId),
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('home row', () {
    testWidgets('shows the viewed products in a horizontal row for a signed-in user', (tester) async {
      when(() => productRepository.getRecentlyViewed()).thenAnswer(
        (_) async => [_product('rv-1', 'Kabel USB-C'), _product('rv-2', 'Charger 20W')],
      );

      await pumpHome(tester, userId: 'user-1');

      expect(find.text(_title), findsOneWidget);
      expect(find.text('Kabel USB-C'), findsOneWidget);
      expect(find.text('Charger 20W'), findsOneWidget);

      // Both cards sit in one horizontal list, newest (first) on the left.
      final row = find.ancestor(of: find.text('Kabel USB-C'), matching: find.byType(ListView));
      expect(tester.widget<ListView>(row).scrollDirection, Axis.horizontal);
      expect(find.descendant(of: row, matching: find.byType(ProductCard)), findsNWidgets(2));
      expect(
        tester.getTopLeft(find.text('Kabel USB-C')).dx,
        lessThan(tester.getTopLeft(find.text('Charger 20W')).dx),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('is hidden for a guest, and the endpoint is not called', (tester) async {
      when(() => productRepository.getRecentlyViewed())
          .thenAnswer((_) async => [_product('rv-1', 'Kabel USB-C')]);

      await pumpHome(tester, userId: null);

      expect(find.text(_title), findsNothing);
      expect(find.text('Kabel USB-C'), findsNothing);
      expect(find.text('Produk Feed'), findsOneWidget);
      verifyNever(() => productRepository.getRecentlyViewed());
    });

    testWidgets('is hidden when the list is empty', (tester) async {
      when(() => productRepository.getRecentlyViewed()).thenAnswer((_) async => []);

      await pumpHome(tester, userId: 'user-1');

      expect(find.text(_title), findsNothing);
      expect(find.text('Produk Feed'), findsOneWidget);
      verify(() => productRepository.getRecentlyViewed()).called(1);
    });

    testWidgets('is hidden when the call fails, and the home screen shows no error', (tester) async {
      when(() => productRepository.getRecentlyViewed())
          .thenThrow(ApiException(message: 'Terjadi kesalahan', statusCode: 500));

      await pumpHome(tester, userId: 'user-1');

      expect(find.text(_title), findsNothing);
      expect(find.byType(ErrorState), findsNothing);
      expect(find.text('Terjadi kesalahan'), findsNothing);
      expect(find.text('Produk Feed'), findsOneWidget);
      expect(tester.takeException(), isNull);
      verify(() => productRepository.getRecentlyViewed()).called(1);
    });

    testWidgets('pull to refresh fetches the row again', (tester) async {
      var calls = 0;
      when(() => productRepository.getRecentlyViewed()).thenAnswer(
        (_) async => ++calls == 1 ? [] : [_product('rv-1', 'Kabel USB-C')],
      );

      // Shorter than the content, so the list can be dragged at all.
      await pumpHome(tester, userId: 'user-1', height: 500);
      expect(find.text(_title), findsNothing);

      await tester.fling(find.byType(CustomScrollView), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();

      expect(find.text(_title), findsOneWidget);
      expect(find.text('Kabel USB-C'), findsOneWidget);
    });
  });

  group('recentlyViewedProvider', () {
    test('turns a failed call into an empty list', () async {
      when(() => productRepository.getRecentlyViewed()).thenThrow(const FormatException('bad payload'));
      final container = ProviderContainer(overrides: overrides('user-1'));
      addTearDown(container.dispose);

      expect(await container.read(recentlyViewedProvider('user-1').future), isEmpty);
    });

    // The home screen stays mounted under the product page, so the row has to
    // be refetched once the view is recorded, not only on the next app start.
    test('is refetched after a signed-in user opens a product', () async {
      var calls = 0;
      when(() => productRepository.getRecentlyViewed()).thenAnswer(
        (_) async => ++calls == 1 ? [] : [_product('rv-1', 'Kabel USB-C')],
      );
      when(() => productRepository.getProductBySlug('slug-rv-1'))
          .thenAnswer((_) async => _product('rv-1', 'Kabel USB-C'));
      final container = ProviderContainer(overrides: overrides('user-1'));
      addTearDown(container.dispose);
      container.listen(recentlyViewedProvider('user-1'), (_, __) {});
      container.listen(productDetailProvider('slug-rv-1'), (_, __) {});
      expect(await container.read(recentlyViewedProvider('user-1').future), isEmpty);

      await container.read(productDetailProvider('slug-rv-1').notifier).loadProduct();
      await pumpEventQueue();

      verify(() => recommendationRepository.trackView(productId: 'rv-1', userId: 'user-1')).called(1);
      final refreshed = await container.read(recentlyViewedProvider('user-1').future);
      expect(refreshed.map((p) => p.id), ['rv-1']);
    });

    // Back on the home screen before the view POST has finished: the detail
    // page is gone, the row still has to pick the view up.
    test('is refetched when the user left the product page before the view was recorded', () async {
      var calls = 0;
      when(() => productRepository.getRecentlyViewed()).thenAnswer(
        (_) async => ++calls == 1 ? [] : [_product('rv-1', 'Kabel USB-C')],
      );
      when(() => productRepository.getProductBySlug('slug-rv-1'))
          .thenAnswer((_) async => _product('rv-1', 'Kabel USB-C'));
      final viewRecorded = Completer<void>();
      when(() => recommendationRepository.trackView(productId: 'rv-1', userId: 'user-1'))
          .thenAnswer((_) => viewRecorded.future);
      final container = ProviderContainer(overrides: overrides('user-1'));
      addTearDown(container.dispose);
      container.listen(recentlyViewedProvider('user-1'), (_, __) {});
      expect(await container.read(recentlyViewedProvider('user-1').future), isEmpty);

      var pageDisposed = false;
      final page = container.listen(productDetailProvider('slug-rv-1'), (_, __) {});
      final notifier = container.read(productDetailProvider('slug-rv-1').notifier);
      notifier.ref.onDispose(() => pageDisposed = true);
      await notifier.loadProduct();

      // The user goes back; the POST is still on its way.
      page.close();
      await pumpEventQueue();
      expect(pageDisposed, isTrue);
      expect(calls, 1);

      viewRecorded.complete();
      await pumpEventQueue();

      final refreshed = await container.read(recentlyViewedProvider('user-1').future);
      expect(refreshed.map((p) => p.id), ['rv-1']);
      expect(calls, 2);
    });

    test('is not fetched when a guest opens a product', () async {
      when(() => productRepository.getProductBySlug('slug-rv-1'))
          .thenAnswer((_) async => _product('rv-1', 'Kabel USB-C'));
      final container = ProviderContainer(overrides: overrides(null));
      addTearDown(container.dispose);
      container.listen(productDetailProvider('slug-rv-1'), (_, __) {});

      await container.read(productDetailProvider('slug-rv-1').notifier).loadProduct();
      await pumpEventQueue();

      verifyNever(() => productRepository.getRecentlyViewed());
    });
  });

  group('ProductRepository.getRecentlyViewed', () {
    test('GETs product/recently-viewed and parses the product cards', () async {
      final api = MockApiClient();
      when(() => api.get('/product/recently-viewed')).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(),
          data: {
            'success': true,
            'data': [
              {
                'id': 'p1',
                'name': 'Kabel USB-C',
                'slug': 'kabel-usb-c',
                'price': 100000,
                'compare_at_price': 150000,
                'discount_percent': 33,
                'is_best_seller': true,
                'store': {'id': 's1', 'name': 'Toko', 'is_verified': true},
              },
            ],
          },
        ),
      );

      final products = await ProductRepository(api).getRecentlyViewed();

      expect(products.single.id, 'p1');
      expect(products.single.discountPercent, 33);
      expect(products.single.isBestSeller, isTrue);
      expect(products.single.store!.isVerified, isTrue);
      verify(() => api.get('/product/recently-viewed')).called(1);
    });
  });
}
