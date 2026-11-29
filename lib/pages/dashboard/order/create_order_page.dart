import 'package:flutter/material.dart';
import 'package:shoeclean/services/api.dart';
import 'package:shoeclean/widgets/photo_picker.dart';
import 'package:image_picker/image_picker.dart';

class CreateOrderPage extends StatefulWidget {
  const CreateOrderPage({super.key});

  @override
  State<CreateOrderPage> createState() => _CreateOrderPageState();
}

class _CreateOrderPageState extends State<CreateOrderPage> {
  final customerNameController = TextEditingController();
  final customerPhoneController = TextEditingController();
  final shoeBrandController = TextEditingController();
  final shoeColorController = TextEditingController();
  final notesController = TextEditingController();

  List<dynamic> services = [];
  int? selectedServiceId;
  bool loadingServices = true;
  bool submitting = false;
  XFile? beforePhoto;

  @override
  void initState() {
    super.initState();
    fetchServices();
  }

  Future<void> fetchServices() async {
    try {
      final res = await ApiService.get('/services');
      if (!mounted) return;
      setState(() {
        services = res['data'] ?? [];
        if (services.isNotEmpty) {
          selectedServiceId = services[0]['id_service'];
        }
        loadingServices = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => loadingServices = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> submitOrder() async {
    if (customerNameController.text.trim().isEmpty ||
        shoeBrandController.text.trim().isEmpty ||
        selectedServiceId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mohon lengkapi data pesanan')),
      );
      return;
    }

    if (beforePhoto == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto sebelum dicuci wajib diunggah')),
      );
      return;
    }

    setState(() => submitting = true);
    try {
      await ApiService.postForm(
        '/orders',
        {
          'customer_name': customerNameController.text.trim(),
          'customer_phone': customerPhoneController.text.trim(),
          'shoe_brand': shoeBrandController.text.trim(),
          'shoe_color': shoeColorController.text.trim(),
          'id_service': selectedServiceId.toString(),
          'notes': notesController.text.trim(),
        },
        fileField: beforePhoto != null ? 'before_image' : null,
        filePath: beforePhoto?.path,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Pesanan berhasil dibuat!')));
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  void dispose() {
    customerNameController.dispose();
    customerPhoneController.dispose();
    shoeBrandController.dispose();
    shoeColorController.dispose();
    notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Buat Pesanan Baru',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: loadingServices
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF8B0000)),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: customerNameController,
                    decoration: const InputDecoration(
                      labelText: 'Nama Pelanggan',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: customerPhoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'No. Telepon / WhatsApp',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: shoeBrandController,
                    decoration: const InputDecoration(
                      labelText:
                          'Merek & Tipe Sepatu (Contoh: Nike Air Force 1)',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: shoeColorController,
                    decoration: const InputDecoration(
                      labelText: 'Warna Sepatu (Opsional)',
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Pilih Layanan Cuci',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    initialValue: selectedServiceId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: services.map<DropdownMenuItem<int>>((service) {
                      return DropdownMenuItem<int>(
                        value: service['id_service'],
                        child: Text(
                          '${service['service_name']} (Rp ${service['price']})',
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() => selectedServiceId = value);
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: notesController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText:
                          'Catatan Khusus (Opsional, misal: Noda luntur)',
                    ),
                  ),
                  const SizedBox(height: 16),
                  PhotoPicker(
                    label: 'Foto Sebelum Dicuci (Wajib)',
                    file: beforePhoto,
                    onChanged: (file) => setState(() => beforePhoto = file),
                  ),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8B0000),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: submitting ? null : submitOrder,
                    child: submitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Simpan & Buat Pesanan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ],
              ),
            ),
    );
  }
}
