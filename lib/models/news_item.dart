class GovNewsItem {
  const GovNewsItem({
    required this.title,
    required this.summary,
    required this.publishedAt,
    required this.url,
    required this.sourceLabel,
    this.fullContent = '',
    this.imageUrl,
    this.localImagePath,
  });

  final String title;
  final String summary;
  final String fullContent;
  final String publishedAt;
  final String url;
  final String sourceLabel;
  final String? imageUrl;
  final String? localImagePath;

  /// Geeft de volledige artikeltekst terug (met fallback naar [summary] voor oudere caches).
  String get readableBody =>
      fullContent.trim().isNotEmpty ? fullContent : summary;

  GovNewsItem copyWith({String? localImagePath}) => GovNewsItem(
    title: title,
    summary: summary,
    fullContent: fullContent,
    publishedAt: publishedAt,
    url: url,
    sourceLabel: sourceLabel,
    imageUrl: imageUrl,
    localImagePath: localImagePath ?? this.localImagePath,
  );

  Map<String, dynamic> toJson() => {
    'title': title,
    'summary': summary,
    'fullContent': fullContent,
    'publishedAt': publishedAt,
    'url': url,
    'sourceLabel': sourceLabel,
    'imageUrl': imageUrl,
    'localImagePath': localImagePath,
  };

  factory GovNewsItem.fromJson(Map<String, dynamic> json) {
    return GovNewsItem(
      title: json['title'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      fullContent: json['fullContent'] as String? ?? '',
      publishedAt: json['publishedAt'] as String? ?? '',
      url: json['url'] as String? ?? 'https://nos.nl',
      sourceLabel: json['sourceLabel'] as String? ?? 'NOS Binnenland',
      imageUrl: json['imageUrl'] as String?,
      localImagePath: json['localImagePath'] as String?,
    );
  }
}
