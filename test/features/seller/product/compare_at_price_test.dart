import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:blukios_marketplace/core/network/api_client.dart';
import 'package:blukios_marketplace/features/seller/product/data/seller_product_repository.dart';
import 'package:blukios_marketplace/features/seller/product/models/seller_product_form_models.dart';
import 'package:blukios_marketplace/features/seller/product/models/seller_product_model.dart';

// "Harga sebelum diskon" in the seller form: the API's CompareAtPrice rule,
// what the seller's own product payload carries, and what goes on the wire.

class MockApiClient extends Mock implements ApiClient {}

const _mustBeHigher =
    'Harga sebelum diskon harus lebih tinggi dari harga jual. Naikkan atau kosongkan harga sebelum diskon.';
const _maxDiscount = 'Diskon maksimal 90%. Periksa lagi harga sebelum diskon.';
const _aboveMax = 'Harga sebelum diskon tidak boleh lebih besar dari Rp1.000.000.000.000.';

Map<String, dynamic> _productJson([Map<String, dynamic> extra = const {}]) => {
      'id': 'p1',
      'name': 'Produk',
      'slug': 'produk',
      'description': 'd',
      'condition': 'new',
      'price': 100000,
      'weight': 1.0,
      'stock': 10,
      ...extra,
    };

SellerProductPayload _payload({
  int? compareAtPrice,
  bool compareAtPriceChanged = false,
  bool hasVariants = false,
  List<SellerProductVariantModel> variants = const [],
}) {
  return SellerProductPayload(
    storeId: 's1',
    categoryId: 'c1',
    name: 'Produk',
    description: 'd',
    condition: 'new',
    price: 100000,
    compareAtPrice: compareAtPrice,
    compareAtPriceChanged: compareAtPriceChanged,
    weight: 1,
    stock: 10,
    hasVariants: hasVariants,
    variants: variants,
  );
}

void main() {
  group('parseWholeNumber', () {
    test('reads decimal digits, with spaces around them', () {
      expect(parseWholeNumber('100000'), 100000);
      expect(parseWholeNumber(' 100000 '), 100000);
      expect(parseWholeNumber('0'), 0);
    });

    test('reads nothing else: no hexadecimal, decimal point, exponent or empty text', () {
      for (final text in const ['0x186a0', '0X186A0', '100000.5', '100000.0', '1e5', '', '   ', 'abc', '100 000']) {
        expect(parseWholeNumber(text), isNull, reason: '"$text"');
      }
    });
  });

  group('compareAtPriceError (API rule CompareAtPrice)', () {
    test('empty means no harga sebelum diskon', () {
      expect(compareAtPriceError('100000', ''), isNull);
      expect(compareAtPriceError('100000', '   '), isNull);
    });

    test('accepts a value above the price', () {
      expect(compareAtPriceError('100000', '150000'), isNull);
      expect(compareAtPriceError('100000', '100001'), isNull);
    });

    test('rejects a value equal to or below the price', () {
      expect(compareAtPriceError('100000', '100000'), _mustBeHigher);
      expect(compareAtPriceError('100000', '99999'), _mustBeHigher);
      expect(compareAtPriceError('100000', '0'), _mustBeHigher);
    });

    test('rejects a discount above 90% and accepts exactly 90%', () {
      // 10000 against 100000 is exactly 90% off; one rupiah more is above it.
      expect(compareAtPriceError('10000', '100000'), isNull);
      expect(compareAtPriceError('10000', '100001'), _maxDiscount);
      expect(compareAtPriceError('1000', '1000000'), _maxDiscount);
    });

    // Product::MAX_PRICE on the API; checked before the discount, as there.
    test('accepts the maximum price and rejects one rupiah more', () {
      expect(compareAtPriceError('900000000000', '1000000000000'), isNull);
      expect(compareAtPriceError('900000000000', '1000000000001'), _aboveMax);
      // Also when the discount would be above 90%, or the price is not a number.
      expect(compareAtPriceError('1000', '1000000000001'), _aboveMax);
      expect(compareAtPriceError('', '1000000000001'), _aboveMax);
      expect(compareAtPriceError('1000', '1000000000000'), _maxDiscount);
    });

    test('rejects a value that is not a whole number', () {
      expect(compareAtPriceError('100000', '150000.5'), _mustBeHigher);
      expect(compareAtPriceError('100000', 'abc'), _mustBeHigher);
      expect(compareAtPriceError('100000', '-5'), _mustBeHigher);
      // Hexadecimal for 150000.
      expect(compareAtPriceError('100000', '0x249f0'), _mustBeHigher);
    });

    // The price field reports its own error; there is nothing to compare with.
    test('does not compare against a price that is not a whole number', () {
      expect(compareAtPriceError('', '150000'), isNull);
      expect(compareAtPriceError('abc', '150000'), isNull);
    });
  });

  group('seller models', () {
    test('parse compare_at_price on the product and its variants', () {
      final p = SellerProductModel.fromJson(_productJson({
        'compare_at_price': 150000,
        'has_variants': true,
        'variants': [
          {'id': 'v1', 'name': 'A', 'price': 100000, 'stock': 1, 'compare_at_price': 120000},
          {'id': 'v2', 'name': 'B', 'price': 110000, 'stock': 1, 'compare_at_price': null},
          {'id': 'v3', 'name': 'C', 'price': 110000, 'stock': 1},
        ],
      }));

      expect(p.compareAtPrice, 150000);
      expect(p.variants.map((v) => v.compareAtPrice), [120000, null, null]);
      // Loaded rows are untouched until the seller edits them.
      expect(p.variants.map((v) => v.compareAtPriceChanged), everyElement(isFalse));
    });

    test('absent or null compare_at_price means none', () {
      expect(SellerProductModel.fromJson(_productJson()).compareAtPrice, isNull);
      expect(SellerProductModel.fromJson(_productJson({'compare_at_price': null})).compareAtPrice, isNull);
    });

    test('editing other fields of a variant keeps its harga sebelum diskon', () {
      const loaded = SellerProductVariantModel(id: 'v1', name: 'A', price: 100000, compareAtPrice: 120000, stock: 1);

      final renamed = loaded.copyWith(name: 'B');
      expect(renamed.compareAtPrice, 120000);
      expect(renamed.compareAtPriceChanged, isFalse);

      final cleared = renamed.withCompareAtPrice(null, changed: true);
      expect(cleared.name, 'B');
      expect(cleared.id, 'v1');
      expect(cleared.compareAtPrice, isNull);
      expect(cleared.compareAtPriceChanged, isTrue);
    });
  });

  // The API keeps the stored value when the key is absent and clears it on
  // null (ProductRepository::update). Multipart has no null: an empty field
  // is what Laravel's ConvertEmptyStringsToNull turns back into null.
  group('SellerProductRepository wire format', () {
    late MockApiClient api;
    late SellerProductRepository repository;

    setUp(() {
      api = MockApiClient();
      repository = SellerProductRepository(api);
      final ok = Response(requestOptions: RequestOptions(), data: {'data': _productJson()});
      when(() => api.put(any(), data: any(named: 'data'))).thenAnswer((_) async => ok);
      when(() => api.post(any(), data: any(named: 'data'))).thenAnswer((_) async => ok);
    });

    Future<List<MapEntry<String, String>>> updateFields(SellerProductPayload payload) async {
      await repository.updateProduct('p1', payload);
      final form = verify(() => api.put('/product/p1', data: captureAny(named: 'data'))).captured.single as FormData;
      return form.fields;
    }

    Iterable<String> keys(List<MapEntry<String, String>> fields) => fields.map((f) => f.key);

    test('an untouched value is left out of the update, so the API keeps it', () async {
      final fields = await updateFields(_payload(compareAtPrice: 150000));

      expect(keys(fields), isNot(contains('compare_at_price')));
      expect(keys(fields), contains('price'));
    });

    test('a cleared value is sent as an empty field, which the API reads as null', () async {
      final fields = await updateFields(_payload(compareAtPriceChanged: true));

      expect(fields.where((f) => f.key == 'compare_at_price').map((f) => f.value), ['']);
    });

    test('a changed value is sent as a whole number', () async {
      final fields = await updateFields(_payload(compareAtPrice: 150000, compareAtPriceChanged: true));

      expect(fields.where((f) => f.key == 'compare_at_price').map((f) => f.value), ['150000']);
    });

    test('create sends the value the seller entered and nothing when left empty', () async {
      await repository.createProduct(_payload(compareAtPrice: 150000, compareAtPriceChanged: true));
      await repository.createProduct(_payload());

      final forms = verify(() => api.post('/product', data: captureAny(named: 'data'))).captured.cast<FormData>();
      expect(Map.fromEntries(forms[0].fields)['compare_at_price'], '150000');
      expect(keys(forms[1].fields), isNot(contains('compare_at_price')));
    });

    test('each variant sends its own key only when changed', () async {
      final fields = await updateFields(_payload(
        hasVariants: true,
        variants: const [
          // Untouched: keeps its stored 120000.
          SellerProductVariantModel(id: 'v1', name: 'A', price: 100000, compareAtPrice: 120000, stock: 1),
          // Cleared by the seller.
          SellerProductVariantModel(id: 'v2', name: 'B', price: 110000, compareAtPriceChanged: true, stock: 1),
          // Newly set.
          SellerProductVariantModel(
            id: 'v3',
            name: 'C',
            price: 110000,
            compareAtPrice: 130000,
            compareAtPriceChanged: true,
            stock: 1,
          ),
        ],
      ));
      final map = Map.fromEntries(fields);

      expect(map.containsKey('variants[0][compare_at_price]'), isFalse);
      expect(map['variants[0][id]'], 'v1');
      expect(map['variants[1][compare_at_price]'], '');
      expect(map['variants[2][compare_at_price]'], '130000');
    });

    // A variant product takes its harga coret from the variants; the API
    // would still check a product-level value against the product price.
    test('a variant product never sends the product-level key', () async {
      final fields = await updateFields(_payload(
        compareAtPrice: 150000,
        compareAtPriceChanged: true,
        hasVariants: true,
        variants: const [SellerProductVariantModel(id: 'v1', name: 'A', price: 100000, stock: 1)],
      ));

      expect(keys(fields), isNot(contains('compare_at_price')));
    });
  });
}
