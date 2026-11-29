import 'package:flutter/material.dart';
import 'package:shoeclean/services/api.dart';
import 'package:shoeclean/utils/format.dart';
import 'package:shoeclean/widgets/status_badge.dart';

// urutan status pengerjaan
const _flow = ['diterima', 'dicuci', 'dikeringkan', 'dicek', 'selesai'];

// halaman publik: pelanggan memasukkan nomor resi untuk melihat status dan kondisi sepatunya
class TrackPage extends StatefulWidget {
  const TrackPage({super.key});

  @override
  State<TrackPage> createState() => _TrackPageState();
}

class _TrackPageState extends State<TrackPage> {
  static const _red = Color(0xFF8B0000);

  final receiptController = TextEditingController();
  Map? order;
  String? error;
  bool loading = false;

  @override
  void dispose() {
    receiptController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final receipt = receiptController.text.trim().toUpperCase();
    if (receipt.isEmpty) {
      setState(() => error = 'Masukkan nomor resi terlebih dahulu');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      loading = true;
      error = null;
      order = null;
    });

    try {
      final res = await ApiService.get('/track/${Uri.encodeComponent(receipt)}');
      if (!mounted) return;
      setState(() => order = res['data']);
    } catch (e) {
      if (!mounted) return;
      setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String _text(dynamic value) {
    final text = value?.toString() ?? '';
    return text.isEmpty ? '-' : text;
  }

  // ketuk foto untuk memperbesar
  void _zoom(String url) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: InteractiveViewer(child: Image.network(url, fit: BoxFit.contain)),
      ),
    );
  }

  Widget _photo(String label, dynamic url, String emptyText) {
    final placeholder = Container(
      height: 150,
      width: double.infinity,
      color: Colors.grey.shade100,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: Text(
        emptyText,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.grey, fontSize: 12),
      ),
    );

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: url == null
                ? placeholder
                : GestureDetector(
                    onTap: () => _zoom(url.toString()),
                    child: Image.network(
                      url.toString(),
                      height: 150,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          Container(
                            height: 150,
                            color: Colors.grey.shade100,
                            alignment: Alignment.center,
                            child: const Text(
                              'Gagal dimuat',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // lima langkah pengerjaan, langkah yang sudah dicapai diberi warna
  Widget _progress(String status) {
    final current = _flow.indexOf(status);
    return Row(
      children: List.generate(_flow.length, (i) {
        final done = i <= current;
        return Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 3,
                      color: i == 0
                          ? Colors.transparent
                          : (done ? _red : Colors.grey.shade300),
                    ),
                  ),
                  CircleAvatar(
                    radius: 11,
                    backgroundColor: done ? _red : Colors.grey.shade300,
                    child: done
                        ? const Icon(Icons.check, size: 14, color: Colors.white)
                        : null,
                  ),
                  Expanded(
                    child: Container(
                      height: 3,
                      color: i == _flow.length - 1
                          ? Colors.transparent
                          : (i < current ? _red : Colors.grey.shade300),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                statusLabel(_flow[i]),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: i == current ? FontWeight.bold : FontWeight.normal,
                  color: done ? Colors.black87 : Colors.grey,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(color: Colors.grey)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _result(Map data) {
    final status = (data['order_status'] ?? '').toString();
    final paid = data['payment_status'] == 'paid';
    final finished = status == 'selesai';

    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _text(data['receipt_number']),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.black87,
                  ),
                ),
              ),
              StatusBadge(status),
            ],
          ),
          const SizedBox(height: 16),
          _progress(status),
          const SizedBox(height: 16),
          _row('Pelanggan', _text(data['customer_name'])),
          _row('Layanan', _text(data['service_name'])),
          _row('Merek sepatu', _text(data['shoe_brand'])),
          _row('Warna', _text(data['shoe_color'])),
          _row('Catatan', _text(data['notes'])),
          _row('Total', formatRupiah(data['total_amount'])),
          _row('Pembayaran', paid ? 'Lunas' : 'Belum dibayar'),
          _row('Tanggal masuk', formatTanggal(data['created_at'])),
          const SizedBox(height: 16),
          const Text(
            'Kondisi sepatu',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _photo('Sebelum dicuci', data['before_image_url'], 'Belum ada foto'),
              const SizedBox(width: 12),
              _photo(
                'Sesudah dicuci',
                data['after_image_url'],
                finished ? 'Belum ada foto' : 'Foto muncul setelah pesanan selesai',
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Ketuk foto untuk memperbesar.',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Lacak Pesanan',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Masukkan nomor resi dari struk Anda untuk melihat status dan kondisi sepatu.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: receiptController,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: const InputDecoration(
              labelText: 'Nomor resi',
              hintText: 'SC-20261128-001',
              prefixIcon: Icon(Icons.receipt_long),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: loading ? null : _search,
            child: loading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Cari',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                error!,
                style: const TextStyle(color: _red, fontWeight: FontWeight.w600),
              ),
            ),
          if (order != null) _result(order!),
        ],
      ),
    );
  }
}
