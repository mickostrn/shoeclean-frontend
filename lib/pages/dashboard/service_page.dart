import 'package:flutter/material.dart';
import 'package:shoeclean/services/api.dart';
import 'package:shoeclean/utils/format.dart';
import 'package:shoeclean/widgets/detail_sheet.dart';

class ServicePage extends StatefulWidget {
  const ServicePage({super.key});

  @override
  State<ServicePage> createState() => _ServicePageState();
}

class _ServicePageState extends State<ServicePage> {
  static const _red = Color(0xFF8B0000);

  List<dynamic> services = [];
  bool loading = true;
  String? role;

  bool get isAdmin => role == 'admin';

  @override
  void initState() {
    super.initState();
    fetchServices();
    ApiService.getRole().then((value) {
      if (mounted) setState(() => role = value);
    });
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> fetchServices() async {
    setState(() => loading = true);
    try {
      final res = await ApiService.get('/services');
      if (!mounted) return;
      setState(() {
        services = res['data'] ?? [];
      });
    } catch (e) {
      if (!mounted) return;
      _snack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _openForm([Map? service]) async {
    final message = await showSheet<String>(
      context,
      _ServiceForm(service: service),
    );
    if (message == null) return;
    fetchServices();
    if (!mounted) return;
    _snack(message);
  }

  Future<void> _delete(Map service) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete service'),
        content: Text('Delete "${service['service_name']}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: _red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await ApiService.delete('/services/${service['id_service']}');
      if (!mounted) return;
      _snack('Service deleted successfully');
      fetchServices();
    } catch (e) {
      if (!mounted) return;
      _snack(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _showDetail(dynamic service) {
    final description = (service['description'] ?? '').toString();
    final days = service['estimated_days'];

    showDetailSheet(
      context,
      children: [
        Text(
          service['service_name'] ?? '-',
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          formatRupiah(service['price']),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: _red,
          ),
        ),
        const Divider(height: 28),
        DetailRow(
          icon: Icons.schedule,
          label: 'Estimated time',
          value: days != null ? '$days days' : '-',
        ),
        DetailRow(
          icon: Icons.description_outlined,
          label: 'Description',
          value: description.isEmpty ? 'No description' : description,
        ),
        if (isAdmin) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.black87,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    _openForm(service);
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _red,
                    side: const BorderSide(color: _red),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    _delete(service);
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Shoeclean Services',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              backgroundColor: _red,
              foregroundColor: Colors.white,
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text('Add Service'),
            )
          : null,
      body: loading
          ? const Center(child: CircularProgressIndicator(color: _red))
          : services.isEmpty
          ? const Center(
              child: Text(
                'No services available yet.',
                style: TextStyle(color: Colors.grey),
              ),
            )
          : RefreshIndicator(
              onRefresh: fetchServices,
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                itemCount: services.length,
                itemBuilder: (context, index) {
                  final service = services[index];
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
                        onTap: () => _showDetail(service),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      service['service_name'] ?? '-',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black87,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      service['description'] ??
                                          'No description',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                formatRupiah(service['price']),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: _red,
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                color: Colors.grey,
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

class _ServiceForm extends StatefulWidget {
  final Map? service;

  const _ServiceForm({this.service});

  @override
  State<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<_ServiceForm> {
  late final nameController = TextEditingController(
    text: (widget.service?['service_name'] ?? '').toString(),
  );
  late final descController = TextEditingController(
    text: (widget.service?['description'] ?? '').toString(),
  );
  late final priceController = TextEditingController(
    text: widget.service == null
        ? ''
        : (double.tryParse(widget.service!['price'].toString())?.round() ?? '')
              .toString(),
  );
  late final daysController = TextEditingController(
    text: (widget.service?['estimated_days'] ?? 2).toString(),
  );
  bool saving = false;
  String? error;

  bool get isEdit => widget.service != null;

  @override
  void dispose() {
    nameController.dispose();
    descController.dispose();
    priceController.dispose();
    daysController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    setState(() => error = message);
  }

  Future<void> _save() async {
    final name = nameController.text.trim();
    final price = double.tryParse(priceController.text.trim());
    final days = int.tryParse(daysController.text.trim());

    if (name.length < 3) {
      _showError('Service name must be at least 3 characters');
      return;
    }
    if (price == null || price <= 0) {
      _showError('Price must be a number greater than 0');
      return;
    }
    if (days == null || days <= 0) {
      _showError('Estimated days must be a number greater than 0');
      return;
    }

    final body = {
      'service_name': name,
      'description': descController.text.trim(),
      'price': price,
      'estimated_days': days,
    };

    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (isEdit) {
        await ApiService.put(
          '/services/${widget.service!['id_service']}',
          body,
        );
      } else {
        await ApiService.post('/services', body);
      }
      if (!mounted) return;
      Navigator.pop(
        context,
        isEdit ? 'Service updated successfully' : 'Service added successfully',
      );
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isEdit ? 'Edit Service' : 'Add Service',
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: nameController,
          decoration: const InputDecoration(labelText: 'Service Name'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: descController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Description (Optional)',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: priceController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Price',
            prefixText: 'Rp ',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: daysController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Estimated Time',
            suffixText: 'days',
          ),
        ),
        if (error != null) ErrorBanner(error!),
        const SizedBox(height: 20),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF8B0000),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: saving ? null : _save,
          child: saving
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text(
                  'Save',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
        ),
      ],
    );
  }
}
