import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blukios_marketplace/config/app_theme.dart';
import 'package:blukios_marketplace/core/utils/currency_formatter.dart';
import 'package:blukios_marketplace/features/home/models/product_model.dart';
import 'package:blukios_marketplace/features/recommendation/models/recommended_product_model.dart';
import 'package:blukios_marketplace/features/recommendation/widgets/recommended_product_card.dart';
import 'package:blukios_marketplace/shared/widgets/product_badges.dart';
import 'package:blukios_marketplace/shared/widgets/product_card.dart';
import 'package:blukios_marketplace/shared/widgets/product_grid.dart';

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

/// One card in a box of the given size, on a phone-sized surface. With
/// [inRow] the box is as high as the screens' horizontal rows make it: [size]
/// at the default text size, higher by [productCardExtraHeight] at a larger one.
Future<void> _pumpCard(
  WidgetTester tester,
  Widget card, {
  Size size = const Size(160, 258),
  double textScale = 1,
  bool inRow = false,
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
            child: Builder(
              builder: (context) => SizedBox(
                width: size.width,
                height: size.height + (inRow ? productCardExtraHeight(context) : 0),
                child: card,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The product grid of the home screen (2 columns, 16dp side padding, 12dp
/// gap, [ProductGridDelegate]) on a 320dp-wide screen. Search, store and
/// wishlist use the same delegate with slightly wider cells.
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
          body: Builder(
            builder: (context) => GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              gridDelegate: ProductGridDelegate(
                context,
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemCount: cards.length,
              itemBuilder: (_, index) => cards[index],
            ),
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

/// Both badges are whole, on the card's photo: inside the card and above its
/// text block, neither cut off at the top nor hanging out of the card.
void _expectBadgesOnPhoto(WidgetTester tester, Finder card) {
  final cardRect = tester.getRect(card);
  final nameTop = tester.getRect(find.descendant(of: card, matching: find.text(_longName))).top;
  final box = tester.getRect(find.descendant(of: card, matching: find.byType(ProductBadges)));

  expect(box.top, greaterThanOrEqualTo(cardRect.top));
  expect(box.left, greaterThanOrEqualTo(cardRect.left));
  expect(box.right, lessThanOrEqualTo(cardRect.right));
  expect(box.bottom, lessThanOrEqualTo(nameTop));
  for (final label in const ['Resmi', 'Terlaris']) {
    final rect = tester.getRect(find.descendant(of: card, matching: find.text(label)));
    expect(rect.height, greaterThan(0));
    expect(box.contains(rect.topLeft) && rect.bottom <= box.bottom, isTrue, reason: '$label is outside the badge box');
  }
}

/// Height of [card]'s photo: from the card's top to its text block.
double _photoHeight(WidgetTester tester, Finder card) =>
    tester.getRect(find.descendant(of: card, matching: find.text(_longName))).top - tester.getRect(card).top;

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

    // The grid cell of the home screen on a 320dp phone, at the default system
    // text size, a larger one and Android's largest (2.0x). A layout overflow
    // is a FlutterError; takeException() surfaces it. Font: Flutter's test
    // font, not the app's Plus Jakarta Sans (the app fetches that at run time,
    // which a test cannot). Its glyphs are about twice as wide, so the store
    // name and the old price are squeezed out and the badges wrap sooner;
    // what is checked is that nothing overflows, no line is cut and the
    // badges stay on the photo.
    for (final textScale in const [1.0, 1.3, 2.0]) {
      for (final discounted in const [true, false]) {
        testWidgets(
            'at 320dp and ${textScale}x text a card ${discounted ? 'with' : 'without'} a discount '
            'shows ${discounted ? 'one whole name line' : 'two whole name lines'}, keeps both badges on its photo '
            'and does not overflow',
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
          _expectBadgesOnPhoto(tester, card);
        });
      }
    }

    // The cell grows by what the text block grows, so the photo, and with it
    // the room for the badges, is the same at every text size.
    testWidgets('the photo is as high at 2.0x text as at the default size', (tester) async {
      final card = find.byType(ProductCard);
      final product = _product(name: _longName, isBestSeller: true, isVerified: true);

      await _pumpGridAt320(tester, [ProductCard(product: product)]);
      final photo = _photoHeight(tester, card);
      final cardHeight = tester.getSize(card).height;
      expect(cardHeight, moreOrLessEquals(138 / 0.62, epsilon: 0.01));

      await _pumpGridAt320(tester, [ProductCard(product: product)], textScale: 2);
      expect(tester.takeException(), isNull);
      expect(_photoHeight(tester, card), moreOrLessEquals(photo, epsilon: 0.01));
      expect(tester.getSize(card).height, greaterThan(cardHeight + 50));
    });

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

    // 148 wide in the "Rekomendasi" and "Produk Serupa" rows, whose height
    // follows the text size like the grid's cells.
    for (final textScale in const [1.0, 1.3, 2.0]) {
      testWidgets('fits its row at ${textScale}x text with both badges on its photo and a discount', (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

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
          size: const Size(148, 232),
          textScale: textScale,
          inRow: true,
        );

        expect(tester.takeException(), isNull);
        final card = find.byType(RecommendedProductCard);
        expect(_badges(tester), ['Resmi', 'Terlaris']);
        _expectTextBlockFits(
          tester,
          card,
          nameLines: 1,
          textScale: textScale,
          below: [
            find.text(CurrencyFormatter.formatRupiah(999999999)),
            find.text('-50%'),
            find.text('12 terjual'),
          ],
        );
        _expectBadgesOnPhoto(tester, card);
      });
    }

    testWidgets('shows neither for the payload the service sends today', (tester) async {
      await _pumpCard(tester, RecommendedProductCard(product: _recommended()), size: const Size(148, 232));

      expect(tester.takeException(), isNull);
      expect(_badges(tester), isEmpty);
      expect(find.textContaining('%'), findsNothing);
    });
  });

  group('ProductGridDelegate', () {
    Future<ProductGridDelegate> delegateAt(WidgetTester tester, double textScale) async {
      late ProductGridDelegate delegate;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Builder(
            builder: (context) {
              delegate = ProductGridDelegate(context, crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12);
              return const SizedBox();
            },
          ),
        ),
      );
      return delegate;
    }

    // 288 = a 320dp screen less 16dp padding on both sides.
    const constraints = SliverConstraints(
      axisDirection: AxisDirection.down,
      growthDirection: GrowthDirection.forward,
      userScrollDirection: ScrollDirection.idle,
      scrollOffset: 0,
      precedingScrollExtent: 0,
      overlap: 0,
      remainingPaintExtent: 640,
      crossAxisExtent: 288,
      crossAxisDirection: AxisDirection.right,
      viewportMainAxisExtent: 640,
      remainingCacheExtent: 640,
      cacheOrigin: 0,
    );

    testWidgets('keeps the 0.62 cells at the default text size and below it', (tester) async {
      for (final textScale in const [1.0, 0.85]) {
        final delegate = await delegateAt(tester, textScale);

        expect(delegate.extraHeight, 0);
        final geometry = delegate.getLayout(constraints).getGeometryForChildIndex(3);
        expect(geometry.crossAxisExtent, 138);
        expect(geometry.mainAxisExtent, moreOrLessEquals(138 / 0.62, epsilon: 0.01));
      }
    });

    testWidgets('makes the cells higher, not wider, at a larger text size', (tester) async {
      final normal = (await delegateAt(tester, 1)).getLayout(constraints);
      final delegate = await delegateAt(tester, 2);
      final large = delegate.getLayout(constraints);

      // Two name lines, the price and the "terjual" line, each twice as high.
      expect(delegate.extraHeight, greaterThan(60));
      expect(large.getGeometryForChildIndex(0).crossAxisExtent, 138);
      expect(
        large.getGeometryForChildIndex(0).mainAxisExtent,
        moreOrLessEquals(138 / 0.62 + delegate.extraHeight, epsilon: 0.01),
      );
      // The second row starts one higher cell and the 12dp gap further down.
      expect(
        large.getGeometryForChildIndex(2).scrollOffset - normal.getGeometryForChildIndex(2).scrollOffset,
        moreOrLessEquals(delegate.extraHeight, epsilon: 0.01),
      );
    });
  });
}
