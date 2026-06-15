## 0.1.0

- Initial release.
- HTTP Basic authentication (no session token to manage).
- Fluent `Filter` builder for `$filter` with comparison operators, string
  functions (`contains`, `startswith`, `endswith`), `and`/`or`/`not`, and
  automatic quoting and single-quote escaping.
- `query` with `$filter`, `$select`, `$orderby`, `$top`, `$skip`, `$count`,
  and `$expand`. System query options are sent with a literal `$` (not the
  percent-encoded `%24`, which FileMaker ignores).
- Single-entity fetch by primary key (`getById`).
- Writes: `create` (POST), `update` (PATCH), `delete` (DELETE).
- Metadata: `tables` (entity set names) and raw `$metadata` (EDM XML).
- Typed exceptions: `ODataException`, `ODataAuthException`,
  `ODataNotFoundException`, `ODataTransportException`.
