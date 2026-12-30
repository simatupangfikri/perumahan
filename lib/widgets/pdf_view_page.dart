import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';

import 'route_guard.dart';

class PDFViewPage extends StatelessWidget {
  final String path;

  const PDFViewPage({super.key, required this.path});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pratinjau PDF'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, size: 16),
          onPressed: () => context.popIfCurrent(),
        ),
        // actions: [
        //   IconButton(
        //     icon: Icon(Icons.download),
        //     onPressed: () {},
        //   )
        // ],
      ),
      body: PDFView(
        filePath: path,
        autoSpacing: false,
        pageSnap: true,
        pageFling: true,
        nightMode: false,
      ),
    );
  }
}
