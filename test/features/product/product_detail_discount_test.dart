import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:blukios_marketplace/core/providers.dart';
import 'package:blukios_marketplace/core/utils/currency_formatter.dart';
import 'package:blukios_marketplace/features/cart/data/cart_repository.dart';
import 'package:blukios_marketplace/features/home/data/product_repository.dart';
import 'package:blukios_marketplace/features/home/models/product_model.dart';
import 'package:blukios_marketplace/features/product/screens/product_detail_screen.dart';
import 'package:blukios_marketplace/features/product/viewmodels/product_detail_viewmodel.dart';
import 'package:blukios_marketplace/features/recommendation/data/recommendation_repository.dart';
import 'package:blukios_marketplace/features/recommendation/viewmodels/recommendation_viewmodel.dart';

// The detail page shows the harga coret of the price on screen, as the web's
// `displayedDiscount` (ProductDetail.vue): the selected variant's, else the
// product's.

class MockProductRepository extends Mock implements ProductRepository {}

class MockCartRepository extends Mock implements CartRepository {}

class MockRecommendationRepository extends Mock implements RecommendationRepository {}

final _discounted = ProductVariantModel(
  id: 'v1',
  name: 'Merah',
  price: 80000,
  compareAtPrice: 100000,
  discountPercent: 20,
  stock: 5,
);
final _plain = ProductVariantModel(id: 'v2', name: 'Biru', price: 90000, stock: 5);

ProductModel _product({
  int? compareAtPrice,
  int? discountPercent,
  List<ProductVariantModel> variants = const [],
  bool isBestSeller = false,
  bool isVerified = false,
}) {
  return ProductModel(
    id: 'prod-1',
    name: 'Kaos Variasi',
    slug: 'kaos',
    price: 100000,
    compareAtPrice: compareAtPrice,
    discountPercent: discountPercent,
    isBestSeller: isBestSeller,
    stock: 10,
    weight: 200,
    condition: 'new',
    totalSold: 3,
    hasVariants: variants.isNotEmpty,
    variants: variants,
    store: StoreMini(id: 's1', name: 'Toko', isVerified: isVerified),
  );
}

String _rp(int amount) => CurrencyFormatter.formatRupiah(amount);

// AppScaffold asks GoRouter whether it can pop.
GoRouter _router() => GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, __) => const ProductDetailScreen(slug: 'kaos')),
      ],
    );

void main() {
  group('ProductDetailData displayed discount', () {
    final product = _product(compareAtPrice: 150000, discountPercent: 33);

    test('uses the product discount when no variant is selected', () {
      final state = ProductDetailData(product: product);

      expect(state.effectiveDiscountPercent, 33);
      expect(state.effectiveCompareAtPrice, 150000);
    });

    test('uses the selected variant discount instead of the product one', () {
      final state = ProductDetailData(product: product, selectedVariant: _discounted);

      expect(state.effectiveDiscountPercent, 20);
      expect(state.effectiveCompareAtPrice, 100000);
    });

    // The product's discount is the cheapest variant's: showing it next to
    // another variant's price would advertise a discount that variant lacks.
    test('shows none for a selected variant without a discount', () {
      final state = ProductDetailData(product: product, selectedVariant: _plain);

      expect(state.effectiveDiscountPercent, isNull);
      expect(state.effectiveCompareAtPrice, isNull);
    });

    test('is empty before the product loads', () {
      expect(const ProductDetailData().effectiveDiscountPercent, isNull);
    });
  });

  group('ProductDetailScreen', () {
    late MockProductRepository productRepository;
    late MockRecommendationRepository recommendationRepository;

    setUp(() {
      productRepository = MockProductRepository();
      recommendationRepository = MockRecommendationRepository();
      when(() => recommendationRepository.trackView(
            productId: any(named: 'productId'),
            userId: any(named: 'userId'),
          )).thenAnswer((_) async {});
      when(() => recommendationRepository.fetchSimilar(any())).thenAnswer((_) async => []);
    });

    Future<void> pumpDetail(WidgetTester tester, ProductModel product) async {
      when(() => productRepository.getProductBySlug('kaos')).thenAnswer((_) async => product);
      tester.view.physicalSize = const Size(360, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            productRepositoryProvider.overrideWithValue(productRepository),
            cartRepositoryProvider.overrideWithValue(MockCartRepository()),
            recommendationRepositoryProvider.overrideWithValue(recommendationRepository),
          ],
          child: MaterialApp.router(routerConfig: _router()),
        ),
      );
      await tester.pumpAndSettle();
    }

    Iterable<Text> struck(WidgetTester tester) => tester
        .widgetList<Text>(find.byType(Text))
        .where((t) => t.style?.decoration == TextDecoration.lineThrough);

    testWidgets('shows the product discount for a product without variants', (tester) async {
      await pumpDetail(tester, _product(compareAtPrice: 150000, discountPercent: 33));

      expect(find.text(_rp(100000)), findsOneWidget);
      expect(find.text('-33%'), findsOneWidget);
      expect(struck(tester).map((t) => t.data), [_rp(150000)]);
    });

    testWidgets('shows nothing without a discount', (tester) async {
      await pumpDetail(tester, _product());

      expect(find.textContaining('%'), findsNothing);
      expect(struck(tester), isEmpty);
    });

    testWidgets('shows the selected variant discount and follows the selection', (tester) async {
      await pumpDetail(
        tester,
        _product(compareAtPrice: 150000, discountPercent: 33, variants: [_discounted, _plain]),
      );

      // The first variant is selected on open.
      expect(find.text(_rp(80000)), findsOneWidget);
      expect(find.text('-20%'), findsOneWidget);
      expect(struck(tester).map((t) => t.data), [_rp(100000)]);
      expect(find.text('-33%'), findsNothing);

      await tester.tap(find.text('Biru'));
      await tester.pumpAndSettle();

      expect(find.text(_rp(90000)), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(struck(tester), isEmpty);

      await tester.tap(find.text('Merah'));
      await tester.pumpAndSettle();

      expect(find.text('-20%'), findsOneWidget);
    });

    testWidgets('shows Resmi and Terlaris only when they apply', (tester) async {
      await pumpDetail(tester, _product(isVerified: true, isBestSeller: true));
      expect(find.text('Resmi'), findsOneWidget);
      expect(find.text('Terlaris'), findsOneWidget);
    });

    testWidgets('shows only the badge that applies', (tester) async {
      await pumpDetail(tester, _product(isBestSeller: true));
      expect(find.text('Resmi'), findsNothing);
      expect(find.text('Terlaris'), findsOneWidget);
    });

    testWidgets('shows no badge when neither applies', (tester) async {
      await pumpDetail(tester, _product());
      expect(find.text('Resmi'), findsNothing);
      expect(find.text('Terlaris'), findsNothing);
    });

    // 320dp wide, long amounts: the old price wraps below instead of overflowing.
    testWidgets('fits a 320dp screen with a discount and both badges', (tester) async {
      when(() => productRepository.getProductBySlug('kaos')).thenAnswer(
        (_) async => ProductModel(
          id: 'prod-1',
          name: 'Kaos Variasi',
          slug: 'kaos',
          price: 999999999,
          compareAtPrice: 1999999999,
          discountPercent: 50,
          isBestSeller: true,
          stock: 10,
          weight: 200,
          condition: 'new',
          totalSold: 3,
          store: StoreMini(id: 's1', name: 'Toko', isVerified: true),
        ),
      );
      tester.view.physicalSize = const Size(320, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            productRepositoryProvider.overrideWithValue(productRepository),
            cartRepositoryProvider.overrideWithValue(MockCartRepository()),
            recommendationRepositoryProvider.overrideWithValue(recommendationRepository),
          ],
          child: MaterialApp.router(routerConfig: _router()),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('-50%'), findsOneWidget);
      expect(find.text(_rp(1999999999)), findsOneWidget);
    });
  });
}
