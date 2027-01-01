import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../theme/flexscheme.dart';
import '../../../utils/ui_helpers.dart';
import 'handbook_illustration_viewer.dart';

/// Resolves alle bij een [illustrationId] horende afbeeldingen in `assets/images/`:
/// zowel `<id>.jpg` als een genummerde reeks `<id>_1.jpg`, `<id>_2.jpg`, ...
class HandbookIllustrationResolver {
  static Future<AssetManifest>? _manifestFuture;

  static Future<List<String>> resolveAssets(String illustrationId) async {
    if (illustrationId.isEmpty) return const [];
    try {
      final manifest = await (_manifestFuture ??=
          AssetManifest.loadFromAssetBundle(rootBundle));
      final allAssets = manifest.listAssets();
      final prefix = 'assets/images/$illustrationId';
      final pattern = RegExp(
        '^${RegExp.escape(prefix)}(?:_(\\d+))?\\.(?:jpg|jpeg|png|webp)\$',
      );

      final matches = <({String path, int order})>[];
      for (final asset in allAssets) {
        final match = pattern.firstMatch(asset);
        if (match == null) continue;
        final numStr = match.group(1);
        matches.add((
          path: asset,
          order: numStr == null ? 0 : (int.tryParse(numStr) ?? 999),
        ));
      }

      matches.sort((a, b) => a.order.compareTo(b.order));
      return matches.map((m) => m.path).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }
}

/// Vierkante (1:1) illustratiekaart voor handboekonderwerpen:
/// - 1 plaat: enkele vierkante kaart met tik-om-te-zoomen.
/// - Meerdere platen: officiële Material 3 [CarouselView.weighted] met subtiele
///   peek naar de volgende plaat, `<` / `>` knoppen en fullscreen zoom.
class HandbookIllustrationCard extends StatefulWidget {
  const HandbookIllustrationCard({
    super.key,
    required this.illustrationId,
    required this.title,
  });

  final String? illustrationId;
  final String title;

  @override
  State<HandbookIllustrationCard> createState() =>
      _HandbookIllustrationCardState();
}

class _HandbookIllustrationCardState extends State<HandbookIllustrationCard> {
  Future<List<String>>? _assetsFuture;
  final CarouselController _carouselController = CarouselController();
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadAssets();
  }

  @override
  void didUpdateWidget(covariant HandbookIllustrationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.illustrationId != widget.illustrationId) {
      _currentIndex = 0;
      _loadAssets();
    }
  }

  void _loadAssets() {
    final id = widget.illustrationId;
    _assetsFuture = (id == null || id.isEmpty)
        ? Future.value(const <String>[])
        : HandbookIllustrationResolver.resolveAssets(id);
  }

  void _openViewer(List<String> paths, int index) {
    pushIkRedMePage<void>(
      context,
      HandbookIllustrationViewer(
        assetPaths: paths,
        title: widget.title,
        initialIndex: index,
      ),
    );
  }

  @override
  void dispose() {
    _carouselController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.illustrationId;
    if (id == null || id.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canvasColor = AppTheme.light.canvasColor;

    return FutureBuilder<List<String>>(
      future: _assetsFuture,
      builder: (context, snapshot) {
        final paths = snapshot.data;
        if (paths == null || paths.isEmpty) return const SizedBox.shrink();

        final total = paths.length;

        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (total == 1)
                  AspectRatio(
                    aspectRatio: 1,
                    child: ColoredBox(
                      color: canvasColor,
                      child: InkWell(
                        onTap: () => _openViewer(paths, 0),
                        child: Image.asset(paths.first, fit: BoxFit.contain),
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final itemSide = (constraints.maxWidth * 0.88).clamp(
                          240.0,
                          480.0,
                        );
                        return SizedBox(
                          height: itemSide,
                          child: CarouselView.weighted(
                            controller: _carouselController,
                            flexWeights: const [9, 1],
                            itemSnapping: true,
                            backgroundColor: canvasColor,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            onIndexChanged: (index) {
                              if (mounted && _currentIndex != index) {
                                setState(() => _currentIndex = index);
                              }
                            },
                            onTap: (index) => _openViewer(paths, index),
                            children: [
                              for (final path in paths)
                                ColoredBox(
                                  color: canvasColor,
                                  child: Image.asset(path, fit: BoxFit.contain),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      if (total > 1) ...[
                        IconButton(
                          tooltip: 'Vorige illustratie',
                          visualDensity: VisualDensity.compact,
                          onPressed: _currentIndex > 0
                              ? () => _carouselController.animateToItem(
                                  _currentIndex - 1,
                                  duration: const Duration(milliseconds: 240),
                                  curve: Curves.easeOut,
                                )
                              : null,
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Text(
                          'Plaat ${_currentIndex + 1} van $total',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Volgende illustratie',
                          visualDensity: VisualDensity.compact,
                          onPressed: _currentIndex < total - 1
                              ? () => _carouselController.animateToItem(
                                  _currentIndex + 1,
                                  duration: const Duration(milliseconds: 240),
                                  curve: Curves.easeOut,
                                )
                              : null,
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ] else
                        Expanded(
                          child: Text(
                            'Illustratie • Tik om in te zoomen',
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      if (total > 1) const Spacer(),
                      IconButton(
                        tooltip: 'Vergroot illustratie',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _openViewer(paths, _currentIndex),
                        icon: Icon(
                          Icons.zoom_in_rounded,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
