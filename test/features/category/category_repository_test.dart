import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:blukios_marketplace/core/network/api_client.dart';
import 'package:blukios_marketplace/features/category/data/category_repository.dart';

// `GET /product-category/all/paginated` validates `is_parent` as `boolean`.
// Laravel's rule takes 1, 0, "1" and "0", not the "true" / "false" a Dart bool
// becomes in a query string: the request got a 422 and the seller's product
// form, which loads its categories with it, could never save.

class MockApiClient extends Mock implements ApiClient {}

void main() {
  late MockApiClient api;
  late CategoryRepository repository;

  setUp(() {
    api = MockApiClient();
    repository = CategoryRepository(api);
    when(() => api.get(any(), queryParameters: any(named: 'queryParameters'))).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(),
        data: {
          'success': true,
          'data': {
            'data': <Map<String, dynamic>>[],
            'meta': {'current_page': 1, 'last_page': 1, 'per_page': 100, 'total': 0},
          },
        },
      ),
    );
  });

  Future<Map<String, dynamic>> queryFor({required bool? isParent}) async {
    await repository.getCategoriesPaginated(page: 1, isParent: isParent, rowPerPage: 100);
    return verify(
      () => api.get('/product-category/all/paginated', queryParameters: captureAny(named: 'queryParameters')),
    ).captured.single as Map<String, dynamic>;
  }

  group('getCategoriesPaginated', () {
    test('sends is_parent as 0 for sub-categories', () async {
      final query = await queryFor(isParent: false);

      expect(query['is_parent'], 0);
      expect(query['page'], 1);
      expect(query['row_per_page'], 100);
    });

    test('sends is_parent as 1 for top-level categories', () async {
      expect((await queryFor(isParent: true))['is_parent'], 1);
    });

    test('leaves is_parent out when not asked for', () async {
      expect((await queryFor(isParent: null)).containsKey('is_parent'), isFalse);
    });

    // What goes on the wire: Dio writes the value with toString().
    test('the query string carries no "true" or "false"', () async {
      for (final isParent in const [true, false]) {
        final query = await queryFor(isParent: isParent);
        final uri = RequestOptions(path: '/product-category/all/paginated', queryParameters: query).uri;

        expect(uri.queryParameters['is_parent'], isParent ? '1' : '0');
      }
    });
  });
}
