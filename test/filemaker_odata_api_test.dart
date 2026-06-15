import 'dart:convert';

import 'package:filemaker_odata_api/filemaker_odata_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );

ODataClient _client(MockClient mock) => ODataClient(
      host: 'https://fms.example.com',
      database: 'Contacts',
      username: 'admin',
      password: 'secret',
      httpClient: mock,
    );

void main() {
  group('Filter', () {
    test('quotes strings and escapes single quotes', () {
      expect(
        Filter.equals('name', "O'Brien").toExpression(),
        "name eq 'O''Brien'",
      );
    });

    test('emits numbers and bools unquoted', () {
      expect(Filter.greaterThan('age', 21).toExpression(), 'age gt 21');
      expect(Filter.equals('active', true).toExpression(), 'active eq true');
    });

    test('combines with and / or with parentheses', () {
      final f = Filter.equals('state', 'NSW')
          .and(Filter.greaterThan('age', 21))
          .or(Filter.equals('vip', true));
      expect(
        f.toExpression(),
        "((state eq 'NSW') and (age gt 21)) or (vip eq true)",
      );
    });

    test('string functions render correctly', () {
      expect(
        Filter.contains('name', 'an').toExpression(),
        "contains(name,'an')",
      );
      expect(
        Filter.startsWith('name', 'Jo').toExpression(),
        "startswith(name,'Jo')",
      );
    });
  });

  group('query', () {
    test('builds query options and parses rows + count', () async {
      late Uri captured;
      final mock = MockClient((req) async {
        captured = req.url;
        expect(req.headers['Authorization'], startsWith('Basic '));
        return _json({
          '@odata.count': 2,
          'value': [
            {'id': '1', 'name': 'John'},
            {'id': '2', 'name': 'Jane'},
          ],
        });
      });

      final result = await _client(mock).query(
        table: 'Contacts',
        filter: Filter.equals('state', 'NSW'),
        select: ['id', 'name'],
        orderBy: [const OrderBy('name', OrderDirection.desc)],
        top: 50,
        count: true,
      );

      expect(result.rows.length, 2);
      expect(result.count, 2);
      expect(result.rows.first['name'], 'John');

      // System query options must use a literal `$`, not percent-encoded
      // `%24`, or FileMaker silently ignores them.
      final raw = captured.toString();
      expect(raw, contains(r'$filter='));
      expect(raw, contains(r'$select='));
      expect(raw, contains(r'$orderby='));
      expect(raw, contains(r'$top=50'));
      expect(raw, contains(r'$count=true'));
      // System option keys must keep a literal `$`, never percent-encoded.
      expect(raw, isNot(contains('%24')));
      // Spaces in values must encode as %20, not + (OData rejects +).
      expect(raw, isNot(contains('+')));
      expect(raw, contains('%20'));
    });

    test('empty result set', () async {
      final mock = MockClient((req) async => _json({'value': []}));
      final result = await _client(mock).query(table: 'Contacts');
      expect(result.isEmpty, isTrue);
    });
  });

  group('writes', () {
    test('create returns the created entity', () async {
      final mock = MockClient((req) async {
        expect(req.method, 'POST');
        final sent = jsonDecode(req.body) as Map;
        expect(sent['name'], 'New Person');
        return _json({'id': '99', 'name': 'New Person'}, 201);
      });

      final created = await _client(mock)
          .create(table: 'Contacts', fields: {'name': 'New Person'});
      expect(created['id'], '99');
    });

    test('delete sends DELETE to the keyed URL', () async {
      late String method;
      late String path;
      final mock = MockClient((req) async {
        method = req.method;
        path = req.url.path;
        return http.Response('', 204);
      });

      await _client(mock).delete(table: 'Contacts', id: '42');
      expect(method, 'DELETE');
      expect(path, contains("Contacts('42')"));
    });
  });

  group('errors', () {
    test('401 throws ODataAuthException', () async {
      final mock = MockClient(
        (req) async => _json(
          {
            'error': {'code': '401', 'message': 'Unauthorized'},
          },
          401,
        ),
      );
      expect(
        () => _client(mock).query(table: 'Contacts'),
        throwsA(isA<ODataAuthException>()),
      );
    });

    test('404 throws ODataNotFoundException', () async {
      final mock = MockClient(
        (req) async => _json(
          {
            'error': {'code': '404', 'message': 'Not found'},
          },
          404,
        ),
      );
      expect(
        () => _client(mock).getById(table: 'Contacts', id: 'nope'),
        throwsA(isA<ODataNotFoundException>()),
      );
    });
  });
}
