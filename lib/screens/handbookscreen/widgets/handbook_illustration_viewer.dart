import 'package:material_ui/material_ui.dart';

import '../../../theme/flexscheme.dart';

/// Volledig scherm zoombare weergave voor een handboek-illustratie (of reeks).
class HandbookIllustrationViewer extends StatefulWidget {
  const HandbookIllustrationViewer({
    super.key,
    required this.assetPaths,
    required this.title,
    this.initialIndex = 0,
  });

  final List<String> assetPaths;
  final String title;
  final int initialIndex;

  @override
  State<HandbookIllustrationViewer> createState() =>
      _HandbookIllustrationViewerState();
}

class _HandbookIllustrationViewerState
    extends State<HandbookIllustrationViewer> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.assetPaths.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          total > 1
              ? '${widget.title} (${_currentIndex + 1}/$total)'
              : widget.title,
        ),
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: total,
        onPageChanged: (index) => setState(() => _currentIndex = index),
        itemBuilder: (context, index) {
          return Center(
            child: InteractiveViewer(
              minScale: 1.0,
              maxScale: 4.0,
              child: ColoredBox(
                color: AppTheme.light.canvasColor,
                child: Image.asset(
                  widget.assetPaths[index],
                  fit: BoxFit.contain,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
