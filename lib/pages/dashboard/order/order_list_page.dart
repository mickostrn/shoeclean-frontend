import 'package:flutter/material.dart';
import 'package:shoeclean/pages/dashboard/order/create_order_page.dart';
import 'package:shoeclean/pages/dashboard/order/order_detail_sheet.dart';
import 'package:shoeclean/services/api.dart';
import 'package:shoeclean/utils/format.dart';
import 'package:shoeclean/widgets/detail_sheet.dart';
import 'package:shoeclean/widgets/status_badge.dart';

class OrderListPage extends StatefulWidget {
  const OrderListPage({super.key});

  @override
  State<OrderListPage> createState() => _OrderListPageState();
}

class _OrderListPageState extends State<OrderListPage>
    with WidgetsBindingObserver {
  List<dynamic> orders = [];
  bool loading = true;
  String? role;

  // kasir & admin boleh membuat pesanan
  bool get canCreate => role == 'kasir' || role == 'admin';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    fetchOrders();
    ApiService.getRole().then((value) {
      if (mounted) setState(() => role = value);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // kembali dari browser pembayaran -> segarkan daftar tanpa spinner
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) fetchOrders(silent: true);
  }

  Future<void> openCreateOrder() async {
    final created = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CreateOrderPage()),
    );
    if (created == true) fetchOrders();
  }

  Future<void> fetchOrders({bool silent = false}) async {
    if (!silent) setState(() => loading = true);
    try {
      final res = await ApiService.get('/orders');
      if (!mounted) return;
      setState(() {
        orders = res['data'] ?? [];
      });
    } catch (e) {
      // refresh otomatis saat kembali ke aplikasi tidak perlu memunculkan error
      if (!mounted || silent) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted && !silent) setState(() => loading = false);
    }
  }

  Future<void> _showDetail(dynamic order) async {
    final message = await showSheet<String>(
      context,
      OrderDetailSheet(order: order, role: role),
    );
    if (message == null) return;
    fetchOrders();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Daftar Pesanan Shoeclean',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              backgroundColor: const Color(0xFF8B0000),
              foregroundColor: Colors.white,
              onPressed: openCreateOrder,
              icon: const Icon(Icons.add),
              label: const Text('Pesanan Baru'),
            )
          : null,
      body: loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF8B0000)),
            )
          : orders.isEmpty
          ? const Center(
              child: Text(
                'Belum ada pesanan masuk.',
                style: TextStyle(color: Colors.grey),
              ),
            )
          : RefreshIndicator(
              onRefresh: fetchOrders,
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                itemCount: orders.length,
                itemBuilder: (context, index) {
                  final order = orders[index];
                  final status = (order['order_status'] ?? 'diterima')
                      .toString();

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      child: InkWell(
                        customBorder: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        onTap: () => _showDetail(order),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Resi: ${order['receipt_number'] ?? '-'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  StatusBadge(status),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Pelanggan: ${order['customer_name'] ?? '-'}',
                              ),
                              Text('Sepatu: ${order['shoe_brand'] ?? '-'}'),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Total: ${formatRupiah(order['total_amount'])}'
                                    '${order['payment_status'] == 'paid' ? '  •  Lunas' : ''}',
                                  ),
                                  const Icon(
                                    Icons.chevron_right,
                                    color: Colors.grey,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
