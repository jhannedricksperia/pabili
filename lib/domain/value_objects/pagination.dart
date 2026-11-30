/// Pagination value objects

class Pagination {
  final int page;
  final int limit;
  final int? total;

  const Pagination({
    required this.page,
    required this.limit,
    this.total,
  });

  int get offset => (page - 1) * limit;
  int get totalPages => total != null ? (total! / limit).ceil() : 0;
  bool get hasNext => total != null && page < totalPages;
  bool get hasPrevious => page > 1;

  Pagination copyWith({int? page, int? limit, int? total}) {
    return Pagination(
      page: page ?? this.page,
      limit: limit ?? this.limit,
      total: total ?? this.total,
    );
  }

  Pagination nextPage() => copyWith(page: page + 1);
  Pagination previousPage() => copyWith(page: page - 1);

  static const Pagination first = Pagination(page: 1, limit: 20);

  @override
  String toString() => 'Pagination(page: $page, limit: $limit, total: $total)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Pagination && runtimeType == other.runtimeType && page == other.page && limit == other.limit;

  @override
  int get hashCode => Object.hash(page, limit);
}

class CursorPagination {
  final String? cursor;
  final int limit;
  final bool hasMore;

  const CursorPagination({
    this.cursor,
    required this.limit,
    this.hasMore = true,
  });

  CursorPagination copyWith({String? cursor, int? limit, bool? hasMore}) {
    return CursorPagination(
      cursor: cursor ?? this.cursor,
      limit: limit ?? this.limit,
      hasMore: hasMore ?? this.hasMore,
    );
  }

  static const CursorPagination first = CursorPagination(cursor: null, limit: 20);

  @override
  String toString() => 'CursorPagination(cursor: $cursor, limit: $limit, hasMore: $hasMore)';
}

/// Sorting
enum SortOrder { asc, desc }

class Sort<T> {
  final String field;
  final SortOrder order;

  const Sort({required this.field, this.order = SortOrder.asc});

  String get sqlOrder => '$field ${order == SortOrder.asc ? 'ASC' : 'DESC'}';

  @override
  String toString() => 'Sort(field: $field, order: $order)';
}

/// Filter
class Filter {
  final String field;
  final FilterOperator operator;
  final dynamic value;

  const Filter({required this.field, required this.operator, required this.value});

  String get sqlWhere {
    switch (operator) {
      case FilterOperator.eq:
        return '$field = ?';
      case FilterOperator.ne:
        return '$field != ?';
      case FilterOperator.gt:
        return '$field > ?';
      case FilterOperator.gte:
        return '$field >= ?';
      case FilterOperator.lt:
        return '$field < ?';
      case FilterOperator.lte:
        return '$field <= ?';
      case FilterOperator.like:
        return '$field LIKE ?';
      case FilterOperator.inList:
        return '$field IN (${(value as List).map((_) => '?').join(',')})';
      case FilterOperator.notIn:
        return '$field NOT IN (${(value as List).map((_) => '?').join(',')})';
      case FilterOperator.isNull:
        return '$field IS NULL';
      case FilterOperator.isNotNull:
        return '$field IS NOT NULL';
    }
  }

  List<dynamic> get sqlValues {
    switch (operator) {
      case FilterOperator.inList:
      case FilterOperator.notIn:
        return value as List;
      case FilterOperator.isNull:
      case FilterOperator.isNotNull:
        return [];
      default:
        return [value];
    }
  }

  @override
  String toString() => 'Filter(field: $field, operator: $operator, value: $value)';
}

enum FilterOperator {
  eq,
  ne,
  gt,
  gte,
  lt,
  lte,
  like,
  inList,
  notIn,
  isNull,
  isNotNull,
}

/// Query builder for complex queries
class QueryOptions {
  final Pagination? pagination;
  final CursorPagination? cursorPagination;
  final List<Sort> sorts;
  final List<Filter> filters;

  const QueryOptions({
    this.pagination,
    this.cursorPagination,
    this.sorts = const [],
    this.filters = const [],
  });

  QueryOptions copyWith({
    Pagination? pagination,
    CursorPagination? cursorPagination,
    List<Sort>? sorts,
    List<Filter>? filters,
  }) {
    return QueryOptions(
      pagination: pagination ?? this.pagination,
      cursorPagination: cursorPagination ?? this.cursorPagination,
      sorts: sorts ?? this.sorts,
      filters: filters ?? this.filters,
    );
  }

  static QueryOptions empty() => const QueryOptions();
}