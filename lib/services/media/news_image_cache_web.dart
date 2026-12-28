import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../models/news_item.dart';

Future<List<GovNewsItem>> cacheNewsImages(
  List<GovNewsItem> items, {
  http.Client? client,
}) async => items;

ImageProvider? resolveNewsImageProvider({
  String? localImagePath,
  String? imageUrl,
}) {
  if (imageUrl != null && imageUrl.startsWith('https://')) {
    return NetworkImage(imageUrl);
  }
  return null;
}
