import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:perumahan/widgets/label_widget.dart';


class DetailTransaksiWidget extends StatelessWidget {
  const DetailTransaksiWidget({super.key});

  @override
  Widget build(BuildContext context) {
    // Mendapatkan data dari arguments
    final transaksi = Get.arguments as Map<String, dynamic>? ?? {};

    // Dummy data untuk Data Piutang dan Data Pelunasan
    final dataPiutang = [
      {"date": "18 August 2023", "nomor": "IV.001.2308.00007", "nominal": "277.500"},
      {"date": "30 August 2023", "nomor": "IV.001.2308.00008", "nominal": "50.000"},
    ];

    final dataPelunasan = [
      {"date": "20 October 2023", "nomor": "PP.001.2310.00008", "nominal": "100.000", "method": "Kas Harian"},
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text("Detail Transaksi"),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const LabelWidget(icon: Icons.data_exploration_outlined, label: "Detail Transaksi"),
            Container(
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDetailRow("No. Transaksi", transaksi["nomor"] ?? "-"),
                  _buildDetailRow("Pelanggan", transaksi["name"] ?? "-"),
                  _buildDetailRow("Nominal", transaksi["nominal"] ?? "-"),
                  _buildDetailRow("Sisa Piutang", transaksi["sisa"] ?? "-"),
                  _buildDetailRow("Tgl. Jatuh Tempo", transaksi["jatuhTempo"] ?? "-"),
                  _buildDetailRow("Pembuat", transaksi["createdBy"] ?? "-"),
                  _buildDetailRow("Outlet", transaksi["outlet"] ?? "-"),
                  _buildDetailRow("Tanggal Buat", transaksi["createdAt"] ?? "-"),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const LabelWidget(icon: Icons.data_thresholding_outlined, label: "Data Piutang"),
            const Divider(color: Colors.grey),
            _buildDataList(dataPiutang, "Piutang"),
            const SizedBox(height: 16),
            const LabelWidget(icon: Icons.payment_outlined, label: "Data Pelunasan"),
            const Divider(color: Colors.grey),
            _buildDataList(dataPelunasan, "Pelunasan"),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              title,
              style: const TextStyle(fontSize: 14, color: Colors.black87),
            ),
          ),
          Expanded(
            flex: 6,
            child: Text(
              ": $value",
              style: const TextStyle(fontSize: 14, color: Colors.black),
              textAlign: TextAlign.left,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDataList(List<Map<String, String>> data, String type) {
    return Column(
      children: data.map((item) {
        return Container(
          margin: const EdgeInsets.only(bottom: 8.0),
          padding: const EdgeInsets.all(12.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.shade200,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item["date"] ?? "-", style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(item["nomor"] ?? "-", style: const TextStyle(fontSize: 14)),
              const SizedBox(height: 4),
              if (type == "Pelunasan") Text(item["method"] ?? "-", style: const TextStyle(fontSize: 14, color: Colors.grey)),
              Align(
                alignment: Alignment.bottomRight,
                child: Text(
                  item["nominal"] ?? "-",
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
