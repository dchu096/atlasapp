import '../utils/json.dart';

/// The panel uses `PterodactylSerializer` (an `ArraySerializer` subclass), not
/// the JsonApi serializer named in `config/fractal.php`. Items come back as
/// `{object, attributes}`, collections as `{object: 'list', data: [...]}`, and
/// a handful of endpoints answer a bare `{data: {...}}` instead. Getting these
/// three shapes wrong is the usual way a Pterodactyl client breaks.

Map<String, dynamic> itemAttributes(Map<String, dynamic> body) {
  final attributes = body['attributes'];
  if (attributes is Map) return attributes.cast<String, dynamic>();
  final data = body['data'];
  if (data is Map) return data.cast<String, dynamic>();
  return body;
}

List<Map<String, dynamic>> listItems(Map<String, dynamic> body) {
  final data = body['data'];
  if (data is! List) return const [];
  return data.whereType<Map>().map((row) {
    final typed = row.cast<String, dynamic>();
    final attributes = typed['attributes'];
    return attributes is Map ? attributes.cast<String, dynamic>() : typed;
  }).toList();
}

Map<String, dynamic> envelopeMeta(Map<String, dynamic> body) =>
    asMap(body['meta']);

/// `attributes.relationships.<key>` is where Fractal merges includes. Each
/// entry is itself an `{object, attributes}` wrapper, so it needs the same
/// unwrapping as a top-level item.
List<Map<String, dynamic>> relationshipsItems(
  Map<String, dynamic> attributes,
  String key,
) {
  final relationships = asMap(attributes['relationships']);
  return listItems(asMap(relationships[key]));
}
