import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../app/app_state.dart';
import '../../core/models/paraat_models.dart';
import '../../core/widgets/paraat_common_widgets.dart';

class PdfViewerPage extends StatefulWidget {
  const PdfViewerPage({super.key, required this.document});

  final ParaatDocument document;

  @override
  State<PdfViewerPage> createState() => _PdfViewerPageState();
}

class _PdfViewerPageState extends State<PdfViewerPage> {
  final PdfViewerController _controller = PdfViewerController();
  Future<Uint8List>? _bytesFuture;
  int _currentPage = 1;
  int _pageCount = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bytesFuture ??= ParaatScope.of(context).storage
        .readBytes(widget.document.relativePath);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.document.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (_pageCount > 0)
              Text(
                'Pagina $_currentPage van $_pageCount • Offline PDF',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Uitzoomen',
            onPressed: () {
              if (_controller.isReady) {
                _controller.zoomDown();
              }
            },
            icon: const Icon(Icons.zoom_out_rounded),
          ),
          IconButton(
            tooltip: 'Inzoomen',
            onPressed: () {
              if (_controller.isReady) {
                _controller.zoomUp();
              }
            },
            icon: const Icon(Icons.zoom_in_rounded),
          ),
          const ParaatHomeActionButton(),
          const SizedBox(width: 4),
        ],
      ),
      body: FutureBuilder<Uint8List>(
        future: _bytesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const ParaatLoadingView(message: 'PDF-handboek openen...');
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.picture_as_pdf_rounded,
                      size: 56,
                      color: scheme.error,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Kon PDF-document niet openen',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Bestand: ${widget.document.relativePath}\n${snapshot.error ?? ''}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            );
          }

          return PdfViewer.data(
            snapshot.data!,
            sourceName: widget.document.relativePath,
            controller: _controller,
            params: PdfViewerParams(
              backgroundColor: scheme.surfaceContainerLowest,
              onViewerReady: (document, controller) {
                if (mounted) {
                  setState(() {
                    _pageCount = document.pages.length;
                  });
                }
              },
              onPageChanged: (pageNumber) {
                if (mounted && pageNumber != null) {
                  setState(() {
                    _currentPage = pageNumber;
                  });
                }
              },
            ),
          );
        },
      ),
    );
  }
}
