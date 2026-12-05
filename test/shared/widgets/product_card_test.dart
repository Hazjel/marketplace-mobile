import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blukios_marketplace/config/app_theme.dart';
import 'package:blukios_marketplace/core/utils/currency_formatter.dart';
import 'package:blukios_marketplace/features/home/models/product_model.dart';
import 'package:blukios_marketplace/features/recommendation/models/recommended_product_model.dart';
import 'package:blukios_marketplace/features/recommendation/widgets/recommended_product_card.dart';
import 'package:blukios_marketplace/shared/widgets/product_card.dart';

// Mirrors the web's ProductCard.test.js (PR #60): badges "Resmi" then
// "Terlaris", and the "-N%" + struck price line only with a discount.

const _longName = 'Kabel Data USB-C ke USB-C 100W Fast Charging Nylon Braided 2 Meter';

ProductModel _product({
  String name = 'Kabel USB-C',
  int price = 100000,
  int? compareAtPrice,
  int? discountPercent,
  bool isBestSeller = false,
  bool isVerified = false,
  bool withStore = true,
}) {
  return ProductModel(
    id: 'p1',
    name: name,
    slug: 'p1',
    price: price,
    compareAtPrice: compareAtPrice,
    discountPercent: discountPercent,
    isBestSeller: isBestSeller,
    stock: 3,
    weight: 1,
    condition: 'new',
    totalSold: 12,
    store: withStore ? StoreMini(id: 's1', name: 'Toko Elektronik Jaya Abadi', isVerified: isVerified) : null,
  );
}

RecommendedProductModel _recommended([Map<String, dynamic> extra = const {}]) {
  return RecommendedProductModel.fromJson({
    'id': 'r1',
    'slug': 'r1',
    'name': _longName,
    'price': 1250000.0,
    'condition': 'new',
    'stock': 3,
    'total_sold': 12,
    'rating': 4.5,
    'category_id': 'c1',
    'category': 'Aksesoris',
    ...extra,
  });
}

/// One card in a box of the given size, on a phone-sized surface.
Future<void> _pumpCard(
  WidgetTester tester,
  Widget card, {
  Size size = const Size(160, 258),
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(width: size.width, height: size.height, child: card),
          ),
        ),
      ),
    ),
  );
}

/// The product grid of home / search / store / wishlist (2 columns, 16dp side
/// padding, 12dp gap, aspect 0.62) on a 320dp-wide screen.
Future<void> _pumpGridAt320(WidgetTester tester, List<Widget> cards) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: GridView.count(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.62,
            children: cards,
          ),
        ),
      ),
    ),
  );
}

List<String> _badges(WidgetTester tester) {
  final found = <(double, String)>[
    for (final label in const ['Resmi', 'Terlaris'])
      if (find.text(label).evaluate().isNotEmpty) (tester.getTopLeft(find.text(label)).dx, label),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final badge in found) badge.$2];
}

Text _struck(WidgetTester tester, int amount) =>
    tester.widget<Text>(find.text(CurrencyFormatter.formatRupiah(amount)));

void main() {
  group('ProductCard', () {
    testWidgets('shows the struck-through old price and the discount label', (tester) async {
      await _pumpCard(tester, ProductCard(product: _product(compareAtPrice: 150000, discountPercent: 33)));

      expect(find.text(CurrencyFormatter.formatRupiah(100000)), findsOneWidget);
      expect(find.text('-33%'), findsOneWidget);
      expect(_struck(tester, 150000).style?.decoration, TextDecoration.lineThrough);
      // Under the price, as on the web.
      expect(
        tester.getTopLeft(find.text('-33%')).dy,
        greaterThan(tester.getTopLeft(find.text(CurrencyFormatter.formatRupiah(100000))).dy),
      );
    });

    testWidgets('shows no old price or label without a discount', (tester) async {
      await _pumpCard(tester, ProductCard(product: _product()));

      expect(find.textContaining('%'), findsNothing);
      expect(
        tester.widgetList<Text>(find.byType(Text)).where((t) => t.style?.decoration == TextDecoration.lineThrough),
        isEmpty,
      );
    });

    // The percent is the server's. A leftover compare_at_price without it is
    // not a discount, and the app must not work one out.
    testWidgets('shows no discount line when only compare_at_price is set', (tester) async {
      await _pumpCard(tester, ProductCard(product: _product(compareAtPrice: 150000)));

      expect(find.textContaining('%'), findsNothing);
      expect(find.text(CurrencyFormatter.formatRupiah(150000)), findsNothing);
    });

    testWidgets('shows Resmi then Terlaris, and nothing when neither applies', (tester) async {
      await _pumpCard(tester, ProductCard(product: _product(isVerified: true, isBestSeller: true)));
      expect(_badges(tester), ['Resmi', 'Terlaris']);

      await _pumpCard(tester, ProductCard(product: _product(isBestSeller: true)));
      expect(_badges(tester), ['Terlaris']);

      await _pumpCard(tester, ProductCard(product: _product(isVerified: true)));
      expect(_badges(tester), ['Resmi']);

      await _pumpCard(tester, ProductCard(product: _product()));
      expect(_badges(tester), isEmpty);
    });

    // A layout overflow is a FlutterError; takeException() surfaces it.
    //
    // No store on these products: the store/"terjual" row, which this feature
    // does not touch, overflows sideways at this width in the test font (every
    // glyph is as wide as the font size, about twice the app font), so a card
    // with a store cannot be checked here. "Resmi" at this width is covered by
    // the RecommendedProductCard test below, which has no such row.
    testWidgets('fits a 320dp screen with a badge, a discount and long texts', (tester) async {
      await _pumpGridAt320(tester, [
        ProductCard(
          product: _product(
            name: _longName,
            price: 999999999,
            compareAtPrice: 1999999999,
            discountPercent: 50,
            isBestSeller: true,
            withStore: false,
          ),
        ),
        ProductCard(product: _product(name: _longName, withStore: false)),
      ]);

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(ProductCard).first).width, 138);
      expect(find.text('-50%'), findsOneWidget);
      expect(_badges(tester), ['Terlaris']);

      // With the discount line there is room for one whole line of the name,
      // without it for two: never a line cut in half.
      final lineHeight = AppTheme.bodySm.fontSize! * AppTheme.bodySm.height!;
      final names = find.text(_longName);
      expect(tester.widget<Text>(names.at(0)).maxLines, 1);
      expect(tester.getSize(names.at(0)).height, greaterThanOrEqualTo(lineHeight));
      expect(tester.widget<Text>(names.at(1)).maxLines, 2);
      expect(tester.getSize(names.at(1)).height, greaterThanOrEqualTo(2 * lineHeight));
    });

    // Height only: the card is as tall as a 320dp grid cell but wider, because
    // at this font size the test font's "terjual" text alone is wider than the
    // real cell.
    testWidgets('the text block still fits a 320dp cell height at 1.3x system font size', (tester) async {
      await _pumpCard(
        tester,
        ProductCard(
          product: _product(
            name: _longName,
            price: 999999999,
            compareAtPrice: 1999999999,
            discountPercent: 50,
            isBestSeller: true,
          ),
        ),
        size: const Size(220, 138 / 0.62),
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('-50%'), findsOneWidget);
    });
  });

  group('RecommendedProductCard', () {
    // The recommendation service sends none of these keys today; the card
    // reads them like the web's shared ProductCard does.
    testWidgets('shows badges and the discount line when the payload has them', (tester) async {
      await _pumpCard(
        tester,
        RecommendedProductCard(
          product: _recommended({
            'compare_at_price': 1500000,
            'discount_percent': 16,
            'is_best_seller': true,
            'store': {'is_verified': true},
          }),
        ),
        // The size these cards get in the home and detail rows.
        size: const Size(148, 232),
      );

      expect(tester.takeException(), isNull);
      expect(_badges(tester), ['Resmi', 'Terlaris']);
      expect(find.text('-16%'), findsOneWidget);
      expect(_struck(tester, 1500000).style?.decoration, TextDecoration.lineThrough);
    });

    testWidgets('fits a 320dp grid cell with both badges and a discount', (tester) async {
      await _pumpCard(
        tester,
        RecommendedProductCard(
          product: _recommended({
            'price': 999999999.0,
            'compare_at_price': 1999999999,
            'discount_percent': 50,
            'is_best_seller': true,
            'store': {'is_verified': true},
          }),
        ),
        // (320 - 2x16 - 12) / 2 wide, at the grid's 0.62 aspect.
        size: const Size(138, 138 / 0.62),
      );

      expect(tester.takeException(), isNull);
      expect(_badges(tester), ['Resmi', 'Terlaris']);
      expect(find.text('-50%'), findsOneWidget);
    });

    testWidgets('shows neither for the payload the service sends today', (tester) async {
      await _pumpCard(tester, RecommendedProductCard(product: _recommended()), size: const Size(148, 232));

      expect(tester.takeException(), isNull);
      expect(_badges(tester), isEmpty);
      expect(find.textContaining('%'), findsNothing);
    });
  });
}
