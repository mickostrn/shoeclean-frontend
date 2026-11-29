import 'package:flutter/material.dart';
import 'package:shoeclean/services/api.dart';
import 'package:shoeclean/utils/format.dart';
import 'package:shoeclean/widgets/detail_sheet.dart';
import 'package:shoeclean/widgets/photo_picker.dart';
import 'package:shoeclean/widgets/status_badge.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

// urutan status pengerjaan
const orderFlow = ['diterima', 'dicuci', 'dikeringkan', 'dicek', 'selesai'];

// siapa yang boleh memajukan pesanan ke status tertentu.
// 'selesai' = pengecekan akhir + foto sesudah, hanya admin (supaya tidak bisa dilewati washer)
const stepRoles = {
  'dicuci': ['washer', 'admin'],
  'dikeringkan': ['washer', 'admin'],
  'dicek': ['washer', 'admin'],
  'selesai': ['admin'],
};

// Isi bottom sheet detail pesanan. Ditutup dengan pesan sukses (String) kalau ada perubahan.
class OrderDetailSheet extends StatefulWidget {
  final Map order;
  final String? role;

  const OrderDetailSheet({super.key, required this.order, required this.role});

  @override
  State<OrderDetailSheet> createState() => _OrderDetailSheetState();
}

class _OrderDetailSheetState extends State<OrderDetailSheet>
    with WidgetsBindingObserver {
  static const _red = Color(0xFF8B0000);

  List<dynamic> logs = [];
  bool loadingLogs = true;
  bool busy = false;
  String? error;
  XFile? afterPhoto;

  // pembayaran midtrans: true setelah halaman pembayaran dibuka di browser
  bool waitingPayment = false;
  bool checkingPayment = false;
  String? info;

  Map get order => widget.order;

  // kasir/admin: pembayaran
  bool get canPay => widget.role == 'admin' || widget.role == 'kasir';

  String get status => (order['order_status'] ?? 'diterima').toString();
  bool get paid => order['payment_status'] == 'paid';
  bool get hasAfter => order['after_image_url'] != null;

  String? get nextStatus {
    final i = orderFlow.indexOf(status);
    return (i >= 0 && i < orderFlow.length - 1) ? orderFlow[i + 1] : null;
  }

  // role saat ini boleh memajukan ke status berikutnya?
  bool get canAdvance {
    final next = nextStatus;
    return next != null && (stepRoles[next]?.contains(widget.role) ?? false);
  }

  // foto sesudah hanya diunggah saat pengecekan akhir (dicek -> selesai)
  bool get needsPhoto => nextStatus == 'selesai';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    fetchLogs();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // pengguna kembali dari browser -> cek status pembayaran ke server
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && waitingPayment) {
      _checkPayment();
    }
  }

  // snackbar akan tertutup sheet, jadi error ditampilkan di dalam sheet
  void _showError(String message) {
    setState(() => error = message);
  }

  Future<void> fetchLogs() async {
    try {
      final res = await ApiService.get('/orders/${order['id_order']}/logs');
      if (!mounted) return;
      setState(() => logs = res['data'] ?? []);
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loadingLogs = false);
    }
  }

  Future<void> _updateStatus() async {
    final next = nextStatus;
    if (next == null) return;

    if (next == 'selesai' && !hasAfter && afterPhoto == null) {
      _showError('Foto sesudah wajib diunggah sebelum pesanan diselesaikan');
      return;
    }

    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ApiService.putForm(
        '/orders/${order['id_order']}/status',
        {'order_status': next},
        fileField: afterPhoto != null ? 'after_image' : null,
        filePath: afterPhoto?.path,
      );
      if (!mounted) return;
      Navigator.pop(context, 'Status diubah ke ${statusLabel(next)}');
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _markPaid() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tandai lunas'),
        content: Text(
          'Terima pembayaran ${formatRupiah(order['total_amount'])} untuk pesanan ini?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: _red),
            child: const Text('Ya, lunas'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ApiService.put('/orders/${order['id_order']}/status', {
        'payment_status': 'paid',
      });
      if (!mounted) return;
      Navigator.pop(context, 'Pembayaran dicatat lunas');
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // membuat transaksi midtrans lalu membuka halaman pembayarannya di browser
  Future<void> _payWithMidtrans() async {
    setState(() {
      busy = true;
      error = null;
      info = null;
    });
    try {
      final res = await ApiService.post('/orders/${order['id_order']}/pay', {});
      final url = res['data']?['redirect_url']?.toString();
      if (url == null || url.isEmpty) {
        throw Exception('Tautan pembayaran tidak diterima dari server');
      }

      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      if (!opened) {
        _showError('Tidak dapat membuka halaman pembayaran');
        return;
      }
      setState(() {
        waitingPayment = true;
        info =
            'Selesaikan pembayaran di browser, lalu kembali ke aplikasi. Status akan diperiksa otomatis.';
      });
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // status diambil dari server (yang bertanya langsung ke midtrans), bukan dari browser
  Future<void> _checkPayment() async {
    if (checkingPayment) return;
    setState(() {
      checkingPayment = true;
      error = null;
    });
    try {
      final res = await ApiService.get('/orders/${order['id_order']}/payment');
      if (!mounted) return;
      if (res['data']?['payment_status'] == 'paid') {
        Navigator.pop(context, 'Pembayaran berhasil, pesanan lunas');
        return;
      }
      setState(() {
        info =
            'Pembayaran belum terkonfirmasi. Jika sudah membayar, tunggu beberapa detik lalu periksa lagi.';
      });
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => checkingPayment = false);
    }
  }

  String _buttonLabel(String next) {
    if (next == 'dicek') return 'Kirim ke Pengecekan';
    if (next == 'selesai') return 'Selesaikan Pesanan';
    return 'Lanjut ke: ${statusLabel(next)}';
  }

  String _text(dynamic value) {
    final text = value?.toString() ?? '';
    return text.isEmpty ? '-' : text;
  }

  Widget _photo(String label, dynamic url) {
    final placeholder = Container(
      height: 120,
      width: double.infinity,
      color: Colors.grey.shade100,
      alignment: Alignment.center,
      child: Text(
        url == null ? 'Belum ada' : 'Gagal dimuat',
        style: const TextStyle(color: Colors.grey),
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
                : Image.network(
                    url.toString(),
                    height: 120,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => placeholder,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w900,
          color: Colors.black87,
        ),
      ),
    );
  }

  Widget _spinner() {
    return const SizedBox(
      height: 20,
      width: 20,
      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shoe = [
      order['shoe_brand'],
      order['shoe_color'],
    ].where((e) => e != null && e.toString().isNotEmpty).join(' • ');
    final notes = (order['notes'] ?? '').toString();
    final days = order['estimated_days'];
    final hasPhoto =
        order['before_image_url'] != null || order['after_image_url'] != null;
    final next = nextStatus;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                _text(order['receipt_number']),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: Colors.black87,
                ),
              ),
            ),
            StatusBadge(status),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          paid
              ? (order['payment_method'] != null
                    ? 'Lunas via ${order['payment_method']}'
                    : 'Lunas')
              : 'Belum dibayar',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: paid ? Colors.green : Colors.red,
          ),
        ),
        const Divider(height: 28),
        DetailRow(
          icon: Icons.person_outline,
          label: 'Pelanggan',
          value: _text(order['customer_name']),
        ),
        DetailRow(
          icon: Icons.phone_outlined,
          label: 'No. Telepon',
          value: _text(order['customer_phone']),
        ),
        DetailRow(
          icon: Icons.local_laundry_service_outlined,
          label: 'Layanan',
          value: _text(order['service_name']),
        ),
        DetailRow(icon: Icons.hiking, label: 'Sepatu', value: _text(shoe)),
        DetailRow(
          icon: Icons.schedule,
          label: 'Estimasi pengerjaan',
          value: days != null ? '$days hari' : '-',
        ),
        DetailRow(
          icon: Icons.payments_outlined,
          label: 'Total',
          value: formatRupiah(order['total_amount']),
        ),
        DetailRow(
          icon: Icons.badge_outlined,
          label: 'Kasir',
          value: _text(order['kasir_name']),
        ),
        DetailRow(
          icon: Icons.event_outlined,
          label: 'Tanggal masuk',
          value: formatTanggal(order['created_at']),
        ),
        if (notes.isNotEmpty)
          DetailRow(icon: Icons.notes_outlined, label: 'Catatan', value: notes),
        if (hasPhoto) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              _photo('Sebelum', order['before_image_url']),
              const SizedBox(width: 12),
              _photo('Sesudah', order['after_image_url']),
            ],
          ),
        ],

        if (error != null) ErrorBanner(error!),

        // ---- aksi washer / admin: lanjutkan status pengerjaan ----
        if (canAdvance) ...[
          _sectionTitle('Perbarui pengerjaan'),
          if (needsPhoto) ...[
            PhotoPicker(
              label: hasAfter
                  ? 'Foto sesudah dicuci (opsional, sudah ada)'
                  : 'Foto sesudah dicuci (wajib)',
              file: afterPhoto,
              onChanged: (file) => setState(() => afterPhoto = file),
            ),
            const SizedBox(height: 12),
          ],
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: busy ? null : _updateStatus,
            child: busy
                ? _spinner()
                : Text(
                    _buttonLabel(next!),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
          ),
        ],

        // ---- menunggu pengecekan akhir oleh admin ----
        if (!canAdvance && next == 'selesai') ...[
          _sectionTitle('Pengecekan akhir'),
          const Text(
            'Menunggu pengecekan akhir oleh admin sebelum pesanan diselesaikan.',
            style: TextStyle(color: Colors.grey),
          ),
        ],

        // ---- aksi kasir / admin: pembayaran ----
        if (canPay && !paid) ...[
          _sectionTitle('Pembayaran'),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: busy || checkingPayment ? null : _payWithMidtrans,
            icon: busy ? _spinner() : const Icon(Icons.qr_code_2),
            label: Text(
              waitingPayment ? 'Buka Lagi Halaman Pembayaran' : 'Bayar via Midtrans',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          if (info != null) ...[
            const SizedBox(height: 8),
            Text(info!, style: const TextStyle(color: Colors.grey)),
          ],
          if (waitingPayment)
            TextButton(
              onPressed: checkingPayment ? null : _checkPayment,
              style: TextButton.styleFrom(foregroundColor: _red),
              child: Text(
                checkingPayment ? 'Memeriksa...' : 'Periksa status pembayaran',
              ),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: _red,
              side: const BorderSide(color: _red),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: busy || checkingPayment ? null : _markPaid,
            icon: const Icon(Icons.payments_outlined),
            label: const Text(
              'Tandai Lunas',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],

        // ---- riwayat status ----
        _sectionTitle('Riwayat status'),
        if (loadingLogs)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(color: _red),
            ),
          )
        else if (logs.isEmpty)
          const Text('Belum ada riwayat.', style: TextStyle(color: Colors.grey))
        else
          ...logs.map((log) {
            final logStatus = (log['status'] ?? '').toString();
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Icon(
                      Icons.circle,
                      size: 10,
                      color: statusColor(logStatus),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          statusLabel(logStatus),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'oleh ${_text(log['changed_by_name'])} • ${formatTanggal(log['created_at'])}',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}
