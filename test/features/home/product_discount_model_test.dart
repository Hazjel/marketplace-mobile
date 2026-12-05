import 'package:flutter_test/flutter_test.dart';
import 'package:blukios_marketplace/features/home/models/product_model.dart';

// Harga coret, "Terlaris" and "Resmi" as ProductResource / ProductVariantResource
// / StoreResource send them since web PR #60.
Map<String, dynamic> _product([Map<String, dynamic> extra = const {}]) => {
      'id': 'p1',
      'name': 'Kabel USB-C',
      'slug': 'kabel-usb-c',
      'price': 100000,
      ...extra,
    };

void main() {
  group('ProductModel.fromJson conversion fields', () {
    test('parses compare_at_price, discount_percent, is_best_seller and store.is_verified', () {
      final p = ProductModel.fromJson(_product({
        'compare_at_price': 150000,
        'discount_percent': 33,
        'is_best_seller': true,
        'store': {'id': 's1', 'name': 'Toko', 'is_verified': true},
      }));

      expect(p.compareAtPrice, 150000);
      expect(p.discountPercent, 33);
      expect(p.isBestSeller, isTrue);
      expect(p.store!.isVerified, isTrue);
    });

    // is_best_seller is sent with `$this->when(...)`: cart and transaction
    // payloads have no such key at all.
    test('absent fields mean no discount, not best seller, not verified', () {
      final p = ProductModel.fromJson(_product({
        'store': {'id': 's1', 'name': 'Toko'},
      }));

      expect(p.compareAtPrice, isNull);
      expect(p.discountPercent, isNull);
      expect(p.isBestSeller, isFalse);
      expect(p.store!.isVerified, isFalse);
    });

    test('null fields mean no discount, not best seller, not verified', () {
      final p = ProductModel.fromJson(_product({
        'compare_at_price': null,
        'discount_percent': null,
        'is_best_seller': null,
        'store': {'id': 's1', 'name': 'Toko', 'is_verified': null},
      }));

      expect(p.compareAtPrice, isNull);
      expect(p.discountPercent, isNull);
      expect(p.isBestSeller, isFalse);
      expect(p.store!.isVerified, isFalse);
    });

    test('is_best_seller false and is_verified false stay false', () {
      final p = ProductModel.fromJson(_product({
        'is_best_seller': false,
        'store': {'id': 's1', 'name': 'Toko', 'is_verified': false},
      }));

      expect(p.isBestSeller, isFalse);
      expect(p.store!.isVerified, isFalse);
    });

    // The app never computes the percent: a price pair without the server's
    // discount_percent shows no discount.
    test('does not derive a discount when discount_percent is missing', () {
      final p = ProductModel.fromJson(_product({'compare_at_price': 150000}));

      expect(p.discountPercent, isNull);
    });

    test('a zero or non-integer discount_percent reads as no discount', () {
      expect(ProductModel.fromJson(_product({'discount_percent': 0})).discountPercent, isNull);
      expect(ProductModel.fromJson(_product({'discount_percent': '33'})).discountPercent, isNull);
    });

    // compare_at_price is whole rupiah under the same money contract as price.
    test('throws on a decimal-string compare_at_price instead of truncating', () {
      expect(
        () => ProductModel.fromJson(_product({'compare_at_price': '150000.00'})),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('ProductVariantModel.fromJson conversion fields', () {
    Map<String, dynamic> variant([Map<String, dynamic> extra = const {}]) => {
          'id': 'v1',
          'name': 'Merah/S',
          'price': 80000,
          'stock': 2,
          ...extra,
        };

    test('parses compare_at_price and discount_percent', () {
      final v = ProductVariantModel.fromJson(variant({
        'compare_at_price': 100000,
        'discount_percent': 20,
      }));

      expect(v.compareAtPrice, 100000);
      expect(v.discountPercent, 20);
    });

    test('absent or null fields mean no discount', () {
      final absent = ProductVariantModel.fromJson(variant());
      final nulls = ProductVariantModel.fromJson(variant({
        'compare_at_price': null,
        'discount_percent': null,
      }));

      expect(absent.compareAtPrice, isNull);
      expect(absent.discountPercent, isNull);
      expect(nulls.compareAtPrice, isNull);
      expect(nulls.discountPercent, isNull);
    });
  });

  test('a product parses its variants with their own discounts', () {
    final p = ProductModel.fromJson(_product({
      'has_variants': true,
      'variants': [
        {'id': 'v1', 'name': 'A', 'price': 80000, 'stock': 1, 'compare_at_price': 100000, 'discount_percent': 20},
        {'id': 'v2', 'name': 'B', 'price': 90000, 'stock': 1},
      ],
    }));

    expect(p.variants[0].discountPercent, 20);
    expect(p.variants[1].discountPercent, isNull);
  });
}
