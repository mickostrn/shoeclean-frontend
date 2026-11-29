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

  bool _refreshing = false;

  bool _isAwaitingPayment(dynamic order) =>
      order['payment_status'] != 'paid' &&
      (order['snap_token'] ?? '').toString().isNotEmpty;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshAfterReturn();
  }

  Future<void> _refreshAfterReturn() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      for (var attempt = 0; attempt < 3; attempt++) {
        final pending = orders.where(_isAwaitingPayment).take(5).toList();

        if (pending.isNotEmpty && (role == 'kasir' || role == 'admin')) {
          for (final order in pending) {
            try {
              await ApiService.get('/orders/${order['id_order']}/payment');
            } catch (_) {}
          }
        }

        await fetchOrders(silent: true);
        if (!mounted || !orders.any(_isAwaitingPayment)) return;
        await Future.delayed(const Duration(seconds: 3));
        if (!mounted) return;
      }
    } finally {
      _refreshing = false;
    }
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
          'Shoeclean Orders',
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
              label: const Text('New Order'),
            )
          : null,
      body: loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF8B0000)),
            )
          : orders.isEmpty
          ? const Center(
              child: Text(
                'No orders yet.',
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
                                    'Receipt: ${order['receipt_number'] ?? '-'}',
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
                                'Customer: ${order['customer_name'] ?? '-'}',
                              ),
                              Text('Shoes: ${order['shoe_brand'] ?? '-'}'),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Total: ${formatRupiah(order['total_amount'])}'
                                    '${order['payment_status'] == 'paid' ? '  •  Paid' : ''}',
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
