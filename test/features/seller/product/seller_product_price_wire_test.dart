import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:blukios_marketplace/core/network/api_client.dart';
import 'package:blukios_marketplace/features/seller/product/data/seller_product_repository.dart';
import 'package:blukios_marketplace/features/seller/product/models/seller_product_form_models.dart';
import 'package:blukios_marketplace/features/seller/product/models/seller_product_model.dart';

// ProductStoreRequest / ProductUpdateRequest validate `price` and
// `variants.*.price` as `integer`. Laravel checks that with FILTER_VALIDATE_INT,
// which rejects "100000.0", the text a Dart double becomes in a multipart
// field: every save from the app got a 422 on price.

class MockApiClient extends Mock implements ApiClient {}

const _payload = SellerProductPayload(
  storeId: 's1',
  categoryId: 'c1',
  name: 'Produk',
  description: 'd',
  condition: 'new',
  price: 100000,
  weight: 1.5,
  stock: 10,
  hasVariants: true,
  variants: [
    SellerProductVariantModel(id: 'v1', name: 'A', price: 100000, stock: 4),
    SellerProductVariantModel(name: 'B', price: 125000, stock: 6),
  ],
);

void main() {
  late MockApiClient api;
  late SellerProductRepository repository;

  setUp(() {
    api = MockApiClient();
    repository = SellerProductRepository(api);
    final ok = Response(
      requestOptions: RequestOptions(),
      data: {
        'data': {
          'id': 'p1',
          'name': 'Produk',
          'slug': 'produk',
          'description': 'd',
          'condition': 'new',
          'price': 100000,
          'weight': 1.5,
          'stock': 10,
        },
      },
    );
    when(() => api.put(any(), data: any(named: 'data'))).thenAnswer((_) async => ok);
    when(() => api.post(any(), data: any(named: 'data'))).thenAnswer((_) async => ok);
  });

  void expectWholeRupiah(FormData form) {
    final fields = Map.fromEntries(form.fields);
    expect(fields['price'], '100000');
    expect(fields['variants[0][price]'], '100000');
    expect(fields['variants[1][price]'], '125000');
    // Not money, and `numeric` on the API: a decimal is fine here.
    expect(fields['weight'], '1.5');
  }

  test('update sends the product and variant prices as whole rupiah', () async {
    await repository.updateProduct('p1', _payload);

    expectWholeRupiah(
      verify(() => api.put('/product/p1', data: captureAny(named: 'data'))).captured.single as FormData,
    );
  });

  test('create sends the product and variant prices as whole rupiah', () async {
    await repository.createProduct(_payload);

    expectWholeRupiah(
      verify(() => api.post('/product', data: captureAny(named: 'data'))).captured.single as FormData,
    );
  });
}
