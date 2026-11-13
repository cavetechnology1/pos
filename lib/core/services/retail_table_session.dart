/// One admitted legacy table bill, not permission to start another restaurant
/// bill. Completion revokes the table context before asynchronous receipt work.
class RetailTableSession {
  RetailTableSession(this._table);
  String? _table;
  String? get table => _table;
  void complete() => _table = null;
}
