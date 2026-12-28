import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../models/news_item.dart';
import 'news_image_cache_io.dart'
    if (dart.library.js_interop) 'news_image_cache_web.dart'
    as impl;

/// Downloadt en cachet nieuwsafbeeldingen lokaal zodat ze ook offline in het
/// Nieuws-tabblad zichtbaar blijven, en ruimt oude afbeeldingen op.
Future<List<GovNewsItem>> cacheNewsImages(
  List<GovNewsItem> items, {
  http.Client? client,
}) => impl.cacheNewsImages(items, client: client);

/// Geeft een [ImageProvider] terug met voorkeur voor de lokaal gecachete
/// afbeelding, met fallback naar de netwerk-URL.
ImageProvider? resolveNewsImageProvider({
  String? localImagePath,
  String? imageUrl,
}) => impl.resolveNewsImageProvider(
  localImagePath: localImagePath,
  imageUrl: imageUrl,
);
