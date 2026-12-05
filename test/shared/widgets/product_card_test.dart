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
Future<void> _pumpGridAt320(WidgetTester tester, List<Widget> cards, {double textScale = 1}) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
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

/// Height of one line of the card's name as the text engine lays it out, not
/// as the card works it out.
double _nameLineHeight(double textScale) {
  final painter = TextPainter(
    text: TextSpan(text: _longName, style: AppTheme.bodySm),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(textScale),
    maxLines: 1,
  )..layout();
  final height = painter.height;
  painter.dispose();
  return height;
}

/// The texts of [card] sit one under the other, whole, inside the card: the
/// name gets [nameLines] full lines and nothing is pushed out at the bottom.
void _expectTextBlockFits(
  WidgetTester tester,
  Finder card, {
  required int nameLines,
  required double textScale,
  required List<Finder> below,
}) {
  final name = find.descendant(of: card, matching: find.text(_longName));
  expect(tester.widget<Text>(name).maxLines, nameLines);
  expect(tester.getSize(name).height, greaterThanOrEqualTo(nameLines * _nameLineHeight(textScale)));

  final cardRect = tester.getRect(card);
  var bottom = tester.getRect(name).bottom;
  expect(tester.getRect(name).top, greaterThan(cardRect.top));
  for (final finder in below) {
    final rect = tester.getRect(find.descendant(of: card, matching: finder));
    expect(rect.top, greaterThanOrEqualTo(bottom), reason: '$finder overlaps the text above it');
    expect(rect.height, greaterThan(0));
    bottom = rect.bottom;
  }
  expect(bottom, lessThanOrEqualTo(cardRect.bottom));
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

    // The grid cell of home / search / store / wishlist on a 320dp phone, at
    // the default and at a larger system text size. A layout overflow is a
    // FlutterError; takeException() surfaces it. The test font is about twice
    // as wide as the app's, so the store name and the old price are squeezed
    // out here; what is checked is that nothing overflows and no line is cut.
    for (final textScale in const [1.0, 1.3]) {
      for (final discounted in const [true, false]) {
        testWidgets(
            'at 320dp and ${textScale}x text a card ${discounted ? 'with' : 'without'} a discount '
            'shows ${discounted ? 'one whole name line' : 'two whole name lines'} and does not overflow',
            (tester) async {
          await _pumpGridAt320(
            tester,
            [
              ProductCard(
                product: _product(
                  name: _longName,
                  price: 999999999,
                  compareAtPrice: discounted ? 1999999999 : null,
                  discountPercent: discounted ? 50 : null,
                  isBestSeller: true,
                  isVerified: true,
                ),
              ),
            ],
            textScale: textScale,
          );

          expect(tester.takeException(), isNull);
          final card = find.byType(ProductCard);
          expect(tester.getSize(card).width, 138);
          expect(_badges(tester), ['Resmi', 'Terlaris']);
          expect(find.text('Toko Elektronik Jaya Abadi'), findsOneWidget);
          expect(find.text('-50%'), discounted ? findsOneWidget : findsNothing);

          _expectTextBlockFits(
            tester,
            card,
            nameLines: discounted ? 1 : 2,
            textScale: textScale,
            below: [
              find.text(CurrencyFormatter.formatRupiah(999999999)),
              if (discounted) find.text('-50%'),
              find.text('12 terjual'),
            ],
          );
          // The photo gives up the room, and keeps most of the card.
          expect(tester.getRect(find.text(_longName)).top - tester.getRect(card).top, greaterThan(100));
        });
      }
    }

    // The text block is equally high either way, so the photos of a row line up.
    testWidgets('cards with and without a discount have photos of the same height', (tester) async {
      await _pumpGridAt320(tester, [
        ProductCard(product: _product(name: _longName, compareAtPrice: 150000, discountPercent: 33)),
        ProductCard(product: _product(name: 'Kabel')),
      ]);

      expect(tester.takeException(), isNull);
      expect(
        tester.getTopLeft(find.text(_longName)).dy,
        moreOrLessEquals(tester.getTopLeft(find.text('Kabel')).dy, epsilon: 0.01),
      );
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

    for (final textScale in const [1.0, 1.3]) {
      testWidgets('fits a 320dp grid cell at ${textScale}x text with both badges and a discount', (tester) async {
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
          textScale: textScale,
        );

        expect(tester.takeException(), isNull);
        expect(_badges(tester), ['Resmi', 'Terlaris']);
        _expectTextBlockFits(
          tester,
          find.byType(RecommendedProductCard),
          nameLines: 1,
          textScale: textScale,
          below: [
            find.text(CurrencyFormatter.formatRupiah(999999999)),
            find.text('-50%'),
            find.text('12 terjual'),
          ],
        );
      });
    }

    testWidgets('shows neither for the payload the service sends today', (tester) async {
      await _pumpCard(tester, RecommendedProductCard(product: _recommended()), size: const Size(148, 232));

      expect(tester.takeException(), isNull);
      expect(_badges(tester), isEmpty);
      expect(find.textContaining('%'), findsNothing);
    });
  });
}
