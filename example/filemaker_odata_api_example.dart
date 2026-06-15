import 'package:filemaker_odata_api/filemaker_odata_api.dart';

Future<void> main() async {
  final od = ODataClient(
    host: 'https://fms.example.com',
    database: 'Contacts',
    username: 'admin',
    password: 'secret',
  );

  try {
    // List tables.
    print('Tables: ${await od.tables()}');

    // Query with a filter, projection, sort and paging.
    final result = await od.query(
      table: 'Contacts',
      filter: Filter.equals('state', 'NSW').and(Filter.greaterThan('age', 21)),
      select: ['id', 'name', 'state'],
      orderBy: [const OrderBy('name')],
      top: 50,
      count: true,
    );
    print('${result.rows.length} of ${result.count}');
    for (final row in result.rows) {
      print('  ${row['id']}: ${row['name']}');
    }

    // Create.
    final created = await od.create(
      table: 'Contacts',
      fields: {'name': 'Jane Doe', 'state': 'NSW'},
    );
    final Object id = created['id'] as Object;

    // Update.
    await od.update(table: 'Contacts', id: id, fields: {'state': 'QLD'});

    // Delete.
    await od.delete(table: 'Contacts', id: id);
  } on ODataAuthException catch (e) {
    print('Auth failed: $e');
  } on ODataException catch (e) {
    print('OData error: $e');
  } finally {
    od.close();
  }
}
