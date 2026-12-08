/// Type-safe JSON parsing helpers to eliminate unsafe `dynamic` calls.
Map<String, Object?> asJsonMap(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    final Map<String, Object?> out = <String, Object?>{};
    for (final MapEntry<Object?, Object?> entry in value.entries) {
      if (entry.key != null) {
        out[entry.key.toString()] = entry.value;
      }
    }
    return out;
  }
  return const <String, Object?>{};
}

List<Map<String, Object?>> asJsonList(Object? value) {
  if (value is! List) return const <Map<String, Object?>>[];
  final List<Map<String, Object?>> out = <Map<String, Object?>>[];
  for (final Object? item in value) {
    if (item is Map) {
      out.add(asJsonMap(item));
    }
  }
  return out;
}

/// Unwraps standard backend payloads `{ data: ... }` or `{ data: { items: [...] } }`.
Object? unwrapApiData(Object? raw) {
  final Map<String, Object?> map = asJsonMap(raw);
  if (map.containsKey('data')) {
    return map['data'];
  }
  return raw;
}

List<Map<String, Object?>> unwrapApiList(Object? raw, {List<String> nestedKeys = const <String>['items', 'rows', 'data']}) {
  final Object? payload = unwrapApiData(raw);
  if (payload is List) return asJsonList(payload);
  final Map<String, Object?> map = asJsonMap(payload);
  for (final String key in nestedKeys) {
    if (map[key] is List) {
      return asJsonList(map[key]);
    }
  }
  return const <Map<String, Object?>>[];
}

String readString(Map<String, Object?> map, String key, {String fallback = ''}) {
  final Object? val = map[key];
  if (val == null) return fallback;
  return val.toString();
}

int readInt(Map<String, Object?> map, String key, {int fallback = 0}) {
  final Object? val = map[key];
  if (val is int) return val;
  if (val is num) return val.toInt();
  if (val is String) return int.tryParse(val) ?? fallback;
  return fallback;
}

double? readDoubleOrNull(Map<String, Object?> map, String key) {
  final Object? val = map[key];
  if (val is num) return val.toDouble();
  if (val is String) return double.tryParse(val);
  return null;
}

bool readBool(Map<String, Object?> map, String key, {bool fallback = false}) {
  final Object? val = map[key];
  if (val is bool) return val;
  if (val is String) {
    if (val.toLowerCase() == 'true') return true;
    if (val.toLowerCase() == 'false') return false;
  }
  return fallback;
}
