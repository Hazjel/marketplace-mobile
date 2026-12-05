import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:blukios_marketplace/core/providers.dart';
import 'package:blukios_marketplace/core/utils/currency_formatter.dart';
import 'package:blukios_marketplace/features/home/models/product_model.dart';
import 'package:blukios_marketplace/features/seller/product/data/seller_product_repository.dart';
import 'package:blukios_marketplace/features/seller/product/models/seller_product_model.dart';
import 'package:blukios_marketplace/features/seller/product/screens/seller_product_list_screen.dart';

// "Produk Saya" lists the same ProductResource as the buyer's cards, so it
// shows the same harga coret and badges.

class MockSellerProductRepository extends Mock implements SellerProductRepository {}

Map<String, dynamic> _json(String id, String name, [Map<String, dynamic> extra = const {}]) => {
      'id': id,
      'name': name,
      'slug': id,
      'description': 'd',
      'condition': 'new',
      'price': 100000,
      'weight': 1.0,
      'stock': 5,
      'total_sold': 2,
      ...extra,
    };

final _sale = _json('p1', 'Kabel Diskon', {
  'compare_at_price': 150000,
  'discount_percent': 33,
  'is_best_seller': true,
  'store': {'id': 's1', 'name': 'Toko', 'is_verified': true},
});
final _plain = _json('p2', 'Kabel Biasa', {
  'compare_at_price': null,
  'discount_percent': null,
  'is_best_seller': false,
  'store': {'id': 's1', 'name': 'Toko', 'is_verified': false},
});

void main() {
  group('SellerProductModel', () {
    test('parses the discount percent and the badge flags', () {
      final p = SellerProductModel.fromJson(_sale);

      expect(p.compareAtPrice, 150000);
      expect(p.discountPercent, 33);
      expect(p.isBestSeller, isTrue);
      expect(p.isVerified, isTrue);
    });

    test('absent or null fields mean no discount and no badge', () {
      for (final json in [_plain, _json('p3', 'Tanpa Field')]) {
        final p = SellerProductModel.fromJson(json);

        expect(p.discountPercent, isNull);
        expect(p.isBestSeller, isFalse);
        expect(p.isVerified, isFalse);
      }
    });
  });

  group('SellerProductListScreen', () {
    Future<void> pumpList(WidgetTester tester, List<Map<String, dynamic>> products) async {
      final repository = MockSellerProductRepository();
      when(() => repository.getMyStore()).thenAnswer((_) async => StoreMini(id: 's1', name: 'Toko'));
      when(() => repository.getMyProducts(storeId: 's1'))
          .thenAnswer((_) async => products.map(SellerProductModel.fromJson).toList());

      // A phone: 360dp wide.
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sellerProductRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp.router(
            // AppScaffold asks GoRouter whether it can pop.
            routerConfig: GoRouter(
              routes: [GoRoute(path: '/', builder: (_, __) => const SellerProductListScreen())],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Iterable<String?> struck(WidgetTester tester) => tester
        .widgetList<Text>(find.byType(Text))
        .where((t) => t.style?.decoration == TextDecoration.lineThrough)
        .map((t) => t.data);

    testWidgets('shows the harga coret and the badges on a product on sale only', (tester) async {
      await pumpList(tester, [_sale, _plain]);

      expect(tester.takeException(), isNull);
      expect(find.text(CurrencyFormatter.formatRupiah(100000)), findsNWidgets(2));
      expect(find.text('-33%'), findsOneWidget);
      expect(struck(tester), [CurrencyFormatter.formatRupiah(150000)]);
      expect(find.text('Resmi'), findsOneWidget);
      expect(find.text('Terlaris'), findsOneWidget);

      // All of it on the first card: above the second product's name.
      final secondCard = tester.getTopLeft(find.text('Kabel Biasa')).dy;
      for (final label in const ['-33%', 'Resmi', 'Terlaris']) {
        expect(tester.getTopLeft(find.text(label)).dy, lessThan(secondCard));
        expect(tester.getTopLeft(find.text(label)).dy, greaterThan(tester.getTopLeft(find.text('Kabel Diskon')).dy));
      }
    });

    testWidgets('shows only the selling price on a product without a discount', (tester) async {
      await pumpList(tester, [_plain]);

      expect(tester.takeException(), isNull);
      expect(find.text(CurrencyFormatter.formatRupiah(100000)), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(struck(tester), isEmpty);
      expect(find.text('Resmi'), findsNothing);
      expect(find.text('Terlaris'), findsNothing);
    });
  });
}
