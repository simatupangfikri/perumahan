import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';

import 'package:get/get.dart';

class PDFViewPage extends StatelessWidget {
  final String path;

  const PDFViewPage({Key? key, required this.path}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Pratinjau PDF'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, size: 16),
          onPressed: () => Get.back(),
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
