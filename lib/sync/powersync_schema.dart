import 'package:powersync/powersync.dart';

/// Mirrors [db/init.sql] Postgres tables. PowerSync adds `id` automatically.
const Schema weatherSchema = Schema([
  Table('saved_cities', [
    Column.text('name'),
    Column.text('region'),
    Column.text('country'),
    Column.real('latitude'),
    Column.real('longitude'),
    Column.integer('sort_order'),
    Column.integer('is_current'),
    Column.integer('is_hidden_from_chart'),
    Column.text('created_at'),
    Column.text('updated_at'),
    Column.integer('is_deleted'),
  ]),
]);
