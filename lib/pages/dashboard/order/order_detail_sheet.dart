import 'package:flutter/material.dart';
import 'package:shoeclean/services/api.dart';
import 'package:shoeclean/utils/format.dart';
import 'package:shoeclean/widgets/detail_sheet.dart';
import 'package:shoeclean/widgets/photo_picker.dart';
import 'package:shoeclean/widgets/status_badge.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

const orderFlow = ['diterima', 'dicuci', 'dikeringkan', 'dicek', 'selesai'];

const stepRoles = {
  'dicuci': ['washer', 'admin'],
  'dikeringkan': ['washer', 'admin'],
  'dicek': ['washer', 'admin'],
  'selesai': ['admin'],
};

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

  bool waitingPayment = false;
  bool checkingPayment = false;
  String? info;

  Map get order => widget.order;

  bool get canPay => widget.role == 'admin' || widget.role == 'kasir';

  String get status => (order['order_status'] ?? 'diterima').toString();
  bool get paid => order['payment_status'] == 'paid';
  bool get hasAfter => order['after_image_url'] != null;

  String? get nextStatus {
    final i = orderFlow.indexOf(status);
    return (i >= 0 && i < orderFlow.length - 1) ? orderFlow[i + 1] : null;
  }

  bool get canAdvance {
    final next = nextStatus;
    return next != null && (stepRoles[next]?.contains(widget.role) ?? false);
  }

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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && waitingPayment) {
      _checkPayment(attempts: 5);
    }
  }

  bool _isPaidResponse(dynamic res) {
    final data = res is Map ? (res['data'] ?? res) : null;
    if (data is! Map) return false;
    final paymentStatus = (data['payment_status'] ?? '')
        .toString()
        .toLowerCase();
    final transaction =
        (data['transaction_status'] ?? data['midtrans_status'] ?? '')
            .toString()
            .toLowerCase();
    return paymentStatus == 'paid' ||
        paymentStatus == 'lunas' ||
        transaction == 'settlement' ||
        transaction == 'success';
  }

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
      _showError(
        'The after-wash photo is required before the order can be completed',
      );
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
      Navigator.pop(context, 'Status changed to ${statusLabel(next)}');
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
        title: const Text('Mark as Paid'),
        content: Text(
          'Accept payment of ${formatRupiah(order['total_amount'])} for this order?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: _red),
            child: const Text('Yes, Paid'),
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
      Navigator.pop(context, 'Payment recorded as paid');
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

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
        throw Exception('Payment link was not received from the server');
      }

      setState(() {
        waitingPayment = true;
        info = 'Complete the payment in your browser, then return to the app. The status is checked automatically.';
      });

      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      if (!opened) {
        setState(() => waitingPayment = false);
        _showError('Unable to open the payment page');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => waitingPayment = false);
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _checkPayment({int attempts = 1}) async {
    if (checkingPayment) return;
    setState(() {
      checkingPayment = true;
      error = null;
      info = 'Checking payment status...';
    });
    try {
      for (var i = 0; i < attempts; i++) {
        final res = await ApiService.get(
          '/orders/${order['id_order']}/payment',
        );
        if (!mounted) return;
        if (_isPaidResponse(res)) {
          Navigator.pop(context, 'Payment successful, the order is now paid');
          return;
        }
        if (i < attempts - 1) {
          await Future.delayed(const Duration(seconds: 2));
          if (!mounted) return;
        }
      }
      setState(() {
        info = 'Payment is not confirmed yet. If you have already paid, wait a few seconds and check again.';
      });
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => checkingPayment = false);
    }
  }

  String _buttonLabel(String next) {
    if (next == 'dicek') return 'Send to Inspection';
    if (next == 'selesai') return 'Complete Order';
    return 'Continue to: ${statusLabel(next)}';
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
        url == null ? 'None yet' : 'Failed to load',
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
                    ? 'Paid via ${order['payment_method']}'
                    : 'Paid')
              : 'Unpaid',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: paid ? Colors.green : Colors.red,
          ),
        ),
        const Divider(height: 28),
        DetailRow(
          icon: Icons.person_outline,
          label: 'Customer',
          value: _text(order['customer_name']),
        ),
        DetailRow(
          icon: Icons.phone_outlined,
          label: 'Phone',
          value: _text(order['customer_phone']),
        ),
        DetailRow(
          icon: Icons.local_laundry_service_outlined,
          label: 'Service',
          value: _text(order['service_name']),
        ),
        DetailRow(icon: Icons.hiking, label: 'Shoes', value: _text(shoe)),
        DetailRow(
          icon: Icons.schedule,
          label: 'Estimated time',
          value: days != null ? '$days days' : '-',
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
          label: 'Date received',
          value: formatTanggal(order['created_at']),
        ),
        if (notes.isNotEmpty)
          DetailRow(icon: Icons.notes_outlined, label: 'Notes', value: notes),
        if (hasPhoto) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              _photo('Before', order['before_image_url']),
              const SizedBox(width: 12),
              _photo('After', order['after_image_url']),
            ],
          ),
        ],

        if (error != null) ErrorBanner(error!),

        if (canAdvance) ...[
          _sectionTitle('Update Progress'),
          if (needsPhoto) ...[
            PhotoPicker(
              label: hasAfter
                  ? 'After-wash photo (optional, already uploaded)'
                  : 'After-wash photo (required)',
              file: afterPhoto,
              onChanged: (file) => setState(() => afterPhoto = file),
            ),
            const SizedBox(height: 12),
          ],
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                vertical: 10,
                horizontal: 6.5,
              ),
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

        if (!canAdvance && next == 'selesai') ...[
          _sectionTitle('Final Inspection'),
          const Text(
            'Waiting for the final inspection by an admin before the order can be completed.',
            style: TextStyle(color: Colors.grey),
          ),
        ],

        if (canPay && !paid) ...[
          _sectionTitle('Payment'),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                vertical: 10,
                horizontal: 6.5,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: busy || checkingPayment ? null : _payWithMidtrans,
            icon: busy ? _spinner() : const Icon(Icons.qr_code_2),
            label: Text(
              waitingPayment ? 'Reopen Payment Page' : 'Pay with Midtrans',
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
                checkingPayment ? 'Checking...' : 'Check payment status',
              ),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: _red,
              side: const BorderSide(color: _red),
              padding: const EdgeInsets.symmetric(
                vertical: 10,
                horizontal: 6.5,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: busy || checkingPayment ? null : _markPaid,
            icon: const Icon(Icons.payments_outlined),
            label: const Text(
              'Mark as Paid',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],

        _sectionTitle('Status History'),
        if (loadingLogs)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(color: _red),
            ),
          )
        else if (logs.isEmpty)
          const Text('No history yet.', style: TextStyle(color: Colors.grey))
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
                          'by ${_text(log['changed_by_name'])} • ${formatTanggal(log['created_at'])}',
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
