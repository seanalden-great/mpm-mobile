// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import '../../core/providers/language_provider.dart';

// class InventoryScreen extends StatelessWidget {
//   const InventoryScreen({super.key});

//   @override
//   Widget build(BuildContext context) {
//     final lang = context.watch<LanguageProvider>();
//     final isId = lang.locale == 'id';

//     return DefaultTabController(
//       length: 2,
//       child: Scaffold(
//         appBar: AppBar(
//           title: Text(lang.t('menu.inventory')),
//           bottom: TabBar(
//             tabs: [
//               Tab(
//                 icon: const Icon(Icons.swap_horiz, size: 18),
//                 text: isId ? 'Manajemen Stok' : 'Stock Management',
//               ),
//               Tab(
//                 icon: const Icon(Icons.store_mall_directory_outlined, size: 18),
//                 text: isId ? 'Gudang' : 'Warehouses',
//               ),
//             ],
//           ),
//         ),
//         body: TabBarView(
//           children: [
//             Center(
//               child: Text(isId ? 'Daftar Stock Opname & Mutasi' : 'Stock Opname & Transfers'),
//             ),
//             Center(
//               child: Text(isId ? 'Daftar Master Gudang' : 'Master Warehouses List'),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

// lib/screens/inventory/inventory_screen.dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/language_provider.dart';
import '../../core/services/api_service.dart';

typedef JsonMap = Map<String, dynamic>;

int _toInt(dynamic v) {
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? 0;
}

double _toDouble(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? 0.0;
}

// ==========================================
// MODELS
// ==========================================
class WarehouseModel {
  final int id;
  final String code;
  final String name;
  final String location;

  WarehouseModel({
    required this.id,
    required this.code,
    required this.name,
    required this.location,
  });

  factory WarehouseModel.fromJson(Map<String, dynamic> json) {
    return WarehouseModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
    );
  }
}

class ProductModel {
  final int id;
  final String sku;
  final String name;
  final String unit;
  final double hpp;

  ProductModel({
    required this.id,
    required this.sku,
    required this.name,
    required this.unit,
    required this.hpp,
  });

  // factory ProductModel.fromJson(Map<String, dynamic> json) {
  //   return ProductModel(
  //     id: (json['id'] as num?)?.toInt() ?? 0,
  //     sku: json['sku']?.toString() ?? '',
  //     name: json['name']?.toString() ?? '',
  //     unit: json['unit']?.toString() ?? '',
  //     hpp: (json['hpp'] as num?)?.toDouble() ?? 0.0,
  //   );
  // }

  factory ProductModel.fromJson(JsonMap json) {
    return ProductModel(
      id: _toInt(json['id']),
      sku: json['sku']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      unit: json['unit']?.toString() ?? '',
      hpp: _toDouble(json['hpp']),
    );
  }
}

class AdjustmentModel {
  final int id;
  final String date;
  final String? createdAt;
  final int warehouseId;
  final String productSku;
  final String type; // "Penambahan" | "Pengurangan"
  final double quantity;
  final String reason;
  final double totalValue;
  final WarehouseModel? warehouse;
  final ProductModel? product;

  AdjustmentModel({
    required this.id,
    required this.date,
    this.createdAt,
    required this.warehouseId,
    required this.productSku,
    required this.type,
    required this.quantity,
    required this.reason,
    required this.totalValue,
    this.warehouse,
    this.product,
  });

  factory AdjustmentModel.fromJson(Map<String, dynamic> json) {
    return AdjustmentModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      date: json['date']?.toString() ?? '',
      createdAt: json['created_at']?.toString(),
      warehouseId: (json['warehouse_id'] as num?)?.toInt() ?? 0,
      productSku: json['product_sku']?.toString() ?? '',
      type: json['type']?.toString() ?? 'Penambahan',
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0.0,
      reason: json['reason']?.toString() ?? '',
      totalValue: (json['total_value'] as num?)?.toDouble() ?? 0.0,
      warehouse: json['warehouse'] is Map
          ? WarehouseModel.fromJson(
              Map<String, dynamic>.from(json['warehouse'] as Map),
            )
          : null,
      product: json['product'] is Map
          ? ProductModel.fromJson(
              Map<String, dynamic>.from(json['product'] as Map),
            )
          : null,
    );
  }
}

class _SelectOption {
  final String value;
  final String label;
  const _SelectOption(this.value, this.label);
}

// ==========================================
// MAIN SCREEN (2 TABS: STOK + GUDANG)
// ==========================================
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  List<AdjustmentModel> _adjustments = [];
  List<ProductModel> _products = [];
  List<WarehouseModel> _warehouses = [];
  bool _loading = true;
  String _searchTerm = '';

  final _rpFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  final _numFormat = NumberFormat.decimalPattern('id_ID');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchAll());
  }

  String _todayIso() {
    final now = DateTime.now();
    final y = now.year.toString();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatDateTimeDMY(String? iso, String fallbackDate) {
    final src = (iso != null && iso.isNotEmpty) ? iso : fallbackDate;
    final dt = DateTime.tryParse(src);
    if (dt == null) return src.isEmpty ? '-' : src;
    final local = dt.toLocal();
    final pad = (int n) => n.toString().padLeft(2, '0');
    return '${pad(local.day)}/${pad(local.month)}/${local.year} '
        '${pad(local.hour)}:${pad(local.minute)}';
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? const Color(0xFFDC2626)
            : const Color(0xFF059669),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // Future<void> _fetchAll() async {
  //   setState(() => _loading = true);
  //   try {
  //     final results = await Future.wait([
  //       ApiService().dio.get(ApiConstants.inventoryAdjustments),
  //       ApiService().dio.get(ApiConstants.products),
  //       ApiService().dio.get(ApiConstants.warehouses),
  //     ]);

  //     final adjList = ((results[0].data['data'] as List?) ?? [])
  //         .whereType()
  //         .map((e) => AdjustmentModel.fromJson(Map<String, dynamic>.from(e)))
  //         .toList();

  //     final prodList = ((results[1].data['data'] as List?) ?? [])
  //         .whereType()
  //         .map((e) => ProductModel.fromJson(Map<String, dynamic>.from(e)))
  //         .toList();

  //     final whList = ((results[2].data['data'] as List?) ?? [])
  //         .whereType()
  //         .map((e) => WarehouseModel.fromJson(Map<String, dynamic>.from(e)))
  //         .toList();

  //     if (!mounted) return;
  //     setState(() {
  //       _adjustments = adjList;
  //       _products = prodList;
  //       _warehouses = whList;
  //     });
  //   } on DioException catch (e) {
  //     final msg = e.response?.data is Map
  //         ? (e.response?.data['error'] ?? 'Gagal mengambil data inventori.')
  //         : 'Gagal mengambil data inventori.';
  //     _showSnack(msg.toString(), isError: true);
  //   } finally {
  //     if (mounted) setState(() => _loading = false);
  //   }
  // }

  List<JsonMap> _extractList(dynamic body) {
    final raw = (body is Map) ? body['data'] : body;
    if (raw is! List) return [];
    return raw
        .where((e) => e is Map)
        .map((e) => JsonMap.from(e as Map))
        .toList();
  }

  Future<void> _fetchAll() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService()
            .dio
            .get(ApiConstants.inventoryAdjustments)
            .catchError((_) => Response(requestOptions: RequestOptions())),
        ApiService()
            .dio
            .get(ApiConstants.products)
            .catchError((_) => Response(requestOptions: RequestOptions())),
        ApiService()
            .dio
            .get(ApiConstants.warehouses)
            .catchError((_) => Response(requestOptions: RequestOptions())),
      ]);

      final adjList = _extractList(results[0].data)
          .map(AdjustmentModel.fromJson)
          .toList();
      final prodList = _extractList(results[1].data)
          .map(ProductModel.fromJson)
          .toList();
      final whList = _extractList(results[2].data)
          .map(WarehouseModel.fromJson)
          .toList();

      if (!mounted) return;
      setState(() {
        _adjustments = adjList;
        _products = prodList;
        _warehouses = whList;
      });
    } catch (e) {
      debugPrint('Error _fetchAll inventory: $e');
      _showSnack('Gagal memuat data inventori: $e', isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // --- SEARCHABLE PICKER BOTTOM SHEET ---
  Future<String?> _showSearchablePicker({
    required String title,
    required List<_SelectOption> options,
    required String selectedValue,
  }) async {
    final lang = context.read<LanguageProvider>();
    String query = '';

    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final filtered = options
                .where(
                  (o) => o.label.toLowerCase().contains(query.toLowerCase()),
                )
                .toList()
              ..sort((a, b) => a.label.compareTo(b.label));

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.65,
              maxChildSize: 0.9,
              builder: (_, scrollCtrl) => Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    // child: TextField(
                    //   autofocus: true,
                    //   onChanged: (v) => setModalState(() => query = v),

                    child: TextField(
                      autofocus: false,
                      onChanged: (v) => setModalState(() => query = v),
                      decoration: InputDecoration(
                        hintText: lang.t('inventory.dropdownSearch'),
                        prefixIcon: const Icon(Icons.search, size: 20),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              lang.t('inventory.dropdownNoResult'),
                              style: const TextStyle(color: Color(0xFF94A3B8)),
                            ),
                          )
                        : ListView.builder(
                            controller: scrollCtrl,
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final opt = filtered[i];
                              final isSelected = opt.value == selectedValue;
                              return ListTile(
                                title: Text(
                                  opt.label,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: isSelected
                                        ? const Color(0xFF0D9488)
                                        : const Color(0xFF1E293B),
                                  ),
                                ),
                                trailing: isSelected
                                    ? const Icon(
                                        Icons.check,
                                        color: Color(0xFF0D9488),
                                      )
                                    : null,
                                onTap: () => Navigator.pop(ctx, opt.value),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // MODAL 1: STOCK OPNAME (CREATE & EDIT)
  // ==========================================
  Future<void> _openOpnameModal({AdjustmentModel? editing}) async {
    if (_products.isEmpty || _warehouses.isEmpty) {
      await _fetchAll();
    }

    final lang = context.read<LanguageProvider>();

    if (editing != null && editing.reason.contains('[MUTASI')) {
      _showSnack(lang.t('inventory.cantEditTransfer'), isError: true);
      return;
    }

    String dateVal =
        editing != null ? editing.date.split('T').first : _todayIso();
    String whId = editing != null ? editing.warehouseId.toString() : '';
    String prodSku = editing != null ? editing.productSku : '';
    String adjType = editing != null ? editing.type : 'Penambahan';
    final qtyCtrl = TextEditingController(
      text: editing != null ? editing.quantity.round().toString() : '',
    );
    final reasonCtrl = TextEditingController(text: editing?.reason ?? '');
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final whOptions = _warehouses
                .map((w) => _SelectOption(w.id.toString(), '[${w.code}] ${w.name}'))
                .toList();
            final prodOptions = _products
                .map((p) => _SelectOption(p.sku, '[${p.sku}] ${p.name}'))
                .toList();

            String whLabel = whOptions
                .firstWhere(
                  (o) => o.value == whId,
                  orElse: () =>
                      _SelectOption('', lang.t('inventory.selectWarehouse')),
                )
                .label;
            String prodLabel = prodOptions
                .firstWhere(
                  (o) => o.value == prodSku,
                  orElse: () => _SelectOption(
                    '',
                    lang.t('inventory.selectProductPlaceholder'),
                  ),
                )
                .label;

            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            editing != null
                                ? lang.t('inventory.modalOpnameEdit')
                                : lang.t('inventory.modalOpnameCreate'),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 8),

                    // Tanggal
                    Text(
                      lang.t('inventory.colDate'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate:
                              DateTime.tryParse(dateVal) ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          setModalState(() {
                            dateVal =
                                '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                          });
                        }
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          isDense: true,
                          suffixIcon: const Icon(Icons.calendar_today, size: 18),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(dateVal),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Lokasi Gudang + Quick Add
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          lang.t('inventory.warehouseLocLabel'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final created = await _openWarehouseModal();
                            if (created != null) {
                              setModalState(() => whId = created.id.toString());
                            }
                          },
                          icon: const Icon(Icons.add, size: 16),
                          label: Text(
                            lang.t('inventory.addNewBtn'),
                            style: const TextStyle(fontSize: 12),
                          ),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                    InkWell(
                      onTap: () async {
                        final selected = await _showSearchablePicker(
                          title: lang.t('inventory.warehouseLocLabel'),
                          options: whOptions,
                          selectedValue: whId,
                        );
                        if (selected != null) {
                          setModalState(() => whId = selected);
                        }
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          isDense: true,
                          suffixIcon: const Icon(Icons.arrow_drop_down),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          whLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Pilih Produk
                    Text(
                      lang.t('inventory.selectProductLabel'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final selected = await _showSearchablePicker(
                          title: lang.t('inventory.selectProductLabel'),
                          options: prodOptions,
                          selectedValue: prodSku,
                        );
                        if (selected != null) {
                          setModalState(() => prodSku = selected);
                        }
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          isDense: true,
                          suffixIcon: const Icon(Icons.arrow_drop_down),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          prodLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Tipe & Qty
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: adjType,
                            decoration: InputDecoration(
                              labelText: lang.t('inventory.adjTypeLabel'),
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            items: [
                              DropdownMenuItem(
                                value: 'Penambahan',
                                child: Text(lang.t('inventory.adjTypeAdd')),
                              ),
                              DropdownMenuItem(
                                value: 'Pengurangan',
                                child: Text(lang.t('inventory.adjTypeSub')),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) setModalState(() => adjType = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 120,
                          child: TextField(
                            controller: qtyCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            textAlign: TextAlign.center,
                            decoration: InputDecoration(
                              labelText: lang.t('inventory.qtyDiffLabel'),
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Alasan
                    TextField(
                      controller: reasonCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: lang.t('inventory.reasonLabel'),
                        hintText: lang.t('inventory.reasonPlaceholder'),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: saving
                          ? null
                          : () async {
                              final qtyNum = int.tryParse(qtyCtrl.text) ?? 0;
                              if (whId.isEmpty ||
                                  prodSku.isEmpty ||
                                  qtyNum < 1 ||
                                  reasonCtrl.text.trim().isEmpty) {
                                _showSnack(
                                  'Lengkapi gudang, produk, qty (>= 1), dan alasan.',
                                  isError: true,
                                );
                                return;
                              }

                              setModalState(() => saving = true);
                              try {
                                final payload = {
                                  'date': dateVal,
                                  'warehouse_id': int.parse(whId),
                                  'product_sku': prodSku,
                                  'type': adjType,
                                  'quantity': qtyNum,
                                  'reason': reasonCtrl.text.trim(),
                                };
                                final res = editing != null
                                    ? await ApiService().dio.put(
                                          '/inventory/${editing.id}',
                                          data: payload,
                                        )
                                    : await ApiService().dio.post(
                                          '/inventory/adjust',
                                          data: payload,
                                        );

                                if (ctx.mounted) Navigator.pop(ctx);
                                _showSnack(
                                  res.data?['message']?.toString() ??
                                      'Stok berhasil disesuaikan.',
                                );
                                await _fetchAll();
                              } on DioException catch (e) {
                                final msg = e.response?.data is Map
                                    ? (e.response?.data['error'] ??
                                        'Gagal menyimpan penyesuaian stok.')
                                    : 'Gagal menyimpan penyesuaian stok.';
                                _showSnack(msg.toString(), isError: true);
                              } finally {
                                if (ctx.mounted) {
                                  setModalState(() => saving = false);
                                }
                              }
                            },
                      icon: saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_outlined),
                      label: Text(lang.t('inventory.saveAndJournal')),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // MODAL 2: MUTASI ANTAR GUDANG (TRANSFER)
  // ==========================================
  Future<void> _openTransferModal() async {
    if (_products.isEmpty || _warehouses.isEmpty) {
      await _fetchAll();
    }

    final lang = context.read<LanguageProvider>();
    String fromWh = '';
    String toWh = '';
    String prodSku = '';
    final qtyCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final whOptions = _warehouses
                .map((w) => _SelectOption(w.id.toString(), '[${w.code}] ${w.name}'))
                .toList();
            final prodOptions = _products
                .map((p) => _SelectOption(p.sku, '[${p.sku}] ${p.name}'))
                .toList();

            String labelFor(List<_SelectOption> list, String val, String ph) =>
                list
                    .firstWhere(
                      (o) => o.value == val,
                      orElse: () => _SelectOption('', ph),
                    )
                    .label;

            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.repeat, color: Color(0xFF2563EB)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            lang.t('inventory.modalTransferTitle'),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 8),

                    // Gudang Asal
                    Text(
                      lang.t('inventory.fromWarehouseLabel'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF9F1239),
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final sel = await _showSearchablePicker(
                          title: lang.t('inventory.fromWarehouseLabel'),
                          options: whOptions,
                          selectedValue: fromWh,
                        );
                        if (sel != null) setModalState(() => fromWh = sel);
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          isDense: true,
                          suffixIcon: const Icon(Icons.arrow_drop_down),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          labelFor(
                            whOptions,
                            fromWh,
                            lang.t('inventory.selectWarehouse'),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Gudang Tujuan
                    Text(
                      lang.t('inventory.toWarehouseLabel'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF065F46),
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final sel = await _showSearchablePicker(
                          title: lang.t('inventory.toWarehouseLabel'),
                          options: whOptions,
                          selectedValue: toWh,
                        );
                        if (sel != null) setModalState(() => toWh = sel);
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          isDense: true,
                          suffixIcon: const Icon(Icons.arrow_drop_down),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          labelFor(
                            whOptions,
                            toWh,
                            lang.t('inventory.selectWarehouse'),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Produk & Qty
                    Text(
                      lang.t('inventory.selectProductLabel'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final sel = await _showSearchablePicker(
                          title: lang.t('inventory.selectProductLabel'),
                          options: prodOptions,
                          selectedValue: prodSku,
                        );
                        if (sel != null) setModalState(() => prodSku = sel);
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          isDense: true,
                          suffixIcon: const Icon(Icons.arrow_drop_down),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          labelFor(
                            prodOptions,
                            prodSku,
                            lang.t('inventory.selectProductPlaceholder'),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: lang.t('inventory.transferQtyLabel'),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: lang.t('inventory.transferNotesLabel'),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Text(
                        lang.t('inventory.transferInfoDesc'),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF1E40AF),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: saving
                          ? null
                          : () async {
                              final qtyNum = int.tryParse(qtyCtrl.text) ?? 0;
                              if (fromWh.isEmpty || toWh.isEmpty) {
                                _showSnack(
                                  'Pilih Gudang Asal dan Gudang Tujuan.',
                                  isError: true,
                                );
                                return;
                              }
                              if (fromWh == toWh) {
                                _showSnack(
                                  'Gudang Asal dan Tujuan harus berbeda.',
                                  isError: true,
                                );
                                return;
                              }
                              if (prodSku.isEmpty || qtyNum < 1) {
                                _showSnack(
                                  'Pilih produk dan isi jumlah minimal 1.',
                                  isError: true,
                                );
                                return;
                              }

                              setModalState(() => saving = true);
                              try {
                                final res = await ApiService().dio.post(
                                  '/inventory/transfer',
                                  data: {
                                    'date': _todayIso(),
                                    'from_warehouse_id': int.parse(fromWh),
                                    'to_warehouse_id': int.parse(toWh),
                                    'product_sku': prodSku,
                                    'quantity': qtyNum,
                                    'notes': notesCtrl.text.trim(),
                                  },
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                _showSnack(
                                  res.data?['message']?.toString() ??
                                      'Mutasi antar gudang berhasil!',
                                );
                                await _fetchAll();
                              } on DioException catch (e) {
                                final msg = e.response?.data is Map
                                    ? (e.response?.data['error'] ??
                                        'Gagal memproses mutasi stok.')
                                    : 'Gagal memproses mutasi stok.';
                                _showSnack(msg.toString(), isError: true);
                              } finally {
                                if (ctx.mounted) {
                                  setModalState(() => saving = false);
                                }
                              }
                            },
                      icon: const Icon(Icons.repeat),
                      label: Text(lang.t('inventory.processTransferBtn')),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // MODAL 3: TAMBAH / EDIT GUDANG
  // ==========================================
  Future<WarehouseModel?> _openWarehouseModal({WarehouseModel? editing}) async {
    final lang = context.read<LanguageProvider>();
    final codeCtrl = TextEditingController(text: editing?.code ?? '');
    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final locCtrl = TextEditingController(text: editing?.location ?? '');
    bool saving = false;

    return showModalBottomSheet<WarehouseModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) => Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          editing != null
                              ? lang.t('warehouse.modalEditTitle')
                              : lang.t('warehouse.modalCreateTitle'),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  TextField(
                    controller: codeCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: lang.t('warehouse.colCode'),
                      hintText: 'WH-002',
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: lang.t('warehouse.colName'),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: locCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: lang.t('warehouse.locationLabel'),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF4F46E5),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: saving
                        ? null
                        : () async {
                            if (codeCtrl.text.trim().isEmpty ||
                                nameCtrl.text.trim().isEmpty) {
                              _showSnack(
                                'Kode dan Nama Gudang wajib diisi.',
                                isError: true,
                              );
                              return;
                            }
                            setModalState(() => saving = true);
                            try {
                              final payload = {
                                'code': codeCtrl.text.trim().toUpperCase(),
                                'name': nameCtrl.text.trim(),
                                'location': locCtrl.text.trim(),
                              };
                              final res = editing != null
                                  ? await ApiService().dio.put(
                                        '${ApiConstants.warehouses}/${editing.id}',
                                        data: payload,
                                      )
                                  : await ApiService().dio.post(
                                        ApiConstants.warehouses,
                                        data: payload,
                                      );

                              final rawWh =
                                  res.data?['warehouse'] ?? res.data?['data'];
                              final savedWh = rawWh is Map
                                  ? WarehouseModel.fromJson(
                                      Map<String, dynamic>.from(rawWh),
                                    )
                                  : null;

                              await _fetchAll();
                              _showSnack(
                                res.data?['message']?.toString() ??
                                    'Data gudang berhasil disimpan.',
                              );
                              if (ctx.mounted) Navigator.pop(ctx, savedWh);
                            } on DioException catch (e) {
                              final msg = e.response?.data is Map
                                  ? (e.response?.data['error'] ??
                                      'Gagal menyimpan data gudang.')
                                  : 'Gagal menyimpan data gudang.';
                              _showSnack(msg.toString(), isError: true);
                            } finally {
                              if (ctx.mounted) {
                                setModalState(() => saving = false);
                              }
                            }
                          },
                    icon: const Icon(Icons.save_outlined),
                    label: Text(lang.t('warehouse.saveBtn')),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // --- DELETE ADJUSTMENT (ROLLBACK) ---
  Future<void> _deleteAdjustment(AdjustmentModel adj) async {
    final lang = context.read<LanguageProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(lang.t('common.confirm')),
        content: Text(lang.t('inventory.confirmCancelOpname')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(lang.t('common.cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(lang.t('common.delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final res = await ApiService().dio.delete('/inventory/${adj.id}');
      _showSnack(
        res.data?['message']?.toString() ?? 'Penyesuaian stok dibatalkan.',
      );
      await _fetchAll();
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data['error'] ?? 'Gagal membatalkan penyesuaian.')
          : 'Gagal membatalkan penyesuaian.';
      _showSnack(msg.toString(), isError: true);
    }
  }

  // --- DELETE WAREHOUSE ---
  Future<void> _deleteWarehouse(WarehouseModel wh) async {
    if (wh.id == 1) return;
    final lang = context.read<LanguageProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(lang.t('common.confirm')),
        content: Text(lang.t('warehouse.confirmDelete', {'name': wh.name})),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(lang.t('common.cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(lang.t('common.delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final res = await ApiService().dio.delete(
        '${ApiConstants.warehouses}/${wh.id}',
      );
      _showSnack(res.data?['message']?.toString() ?? 'Gudang berhasil dihapus.');
      await _fetchAll();
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data['error'] ?? 'Gagal menghapus gudang.')
          : 'Gagal menghapus gudang.';
      _showSnack(msg.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();
    final auth = context.watch<AuthProvider>();
    final canCreate = auth.canAction('C', 'Inventori');
    final canUpdate = auth.canAction('U', 'Inventori');
    final canDelete = auth.canAction('D', 'Inventori');

    final filteredAdj = _adjustments.where((a) {
      final q = _searchTerm.trim().toLowerCase();
      if (q.isEmpty) return true;
      return (a.product?.name ?? '').toLowerCase().contains(q) ||
          a.productSku.toLowerCase().contains(q) ||
          (a.warehouse?.name ?? '').toLowerCase().contains(q) ||
          a.reason.toLowerCase().contains(q);
    }).toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: Text(
            lang.t('menu.inventory'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              onPressed: _loading ? null : _fetchAll,
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: TabBar(
            indicatorColor: const Color(0xFF0D9488),
            labelColor: const Color(0xFF0D9488),
            tabs: [
              Tab(
                icon: const Icon(Icons.swap_horiz, size: 18),
                text: lang.t('inventory.tabStock'),
              ),
              Tab(
                icon: const Icon(Icons.warehouse_outlined, size: 18),
                text: lang.t('inventory.tabWarehouse'),
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // TAB 1: MANAJEMEN STOK (STOCK OPNAME & MUTASI)
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    children: [
                      if (canCreate) ...[
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _openTransferModal,
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF2563EB),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                ),
                                icon: const Icon(Icons.repeat, size: 18),
                                label: Text(
                                  lang.t('inventory.transferBtn'),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => _openOpnameModal(),
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF0D9488),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                ),
                                icon: const Icon(Icons.add, size: 18),
                                label: Text(
                                  lang.t('inventory.opnameBtn'),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextField(
                        onChanged: (v) => setState(() => _searchTerm = v),
                        decoration: InputDecoration(
                          hintText: lang.t('inventory.searchPlaceholder'),
                          prefixIcon: const Icon(Icons.search, size: 20),
                          filled: true,
                          fillColor: Colors.white,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFFCBD5E1),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _fetchAll,
                    child: _loading
                        ? Center(
                            child: Text(
                              lang.t('inventory.loading'),
                              style: const TextStyle(color: Color(0xFF64748B)),
                            ),
                          )
                        : filteredAdj.isEmpty
                            ? ListView(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 80),
                                    child: Center(
                                      child: Text(
                                        lang.t('inventory.empty'),
                                        style: const TextStyle(
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  4,
                                  16,
                                  16,
                                ),
                                itemCount: filteredAdj.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, i) {
                                  final adj = filteredAdj[i];
                                  final isAdd = adj.type == 'Penambahan';
                                  return Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isAdd
                                                    ? const Color(0xFFDCFCE7)
                                                    : const Color(0xFFFEE2E2),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                isAdd
                                                    ? '+ ${lang.t('inventory.badgeAdd')}'
                                                    : '- ${lang.t('inventory.badgeSub')}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: isAdd
                                                      ? const Color(0xFF15803D)
                                                      : const Color(0xFFB91C1C),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                adj.warehouse?.name ?? '-',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF4338CA),
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            Text(
                                              _formatDateTimeDMY(
                                                adj.createdAt,
                                                adj.date,
                                              ),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFF64748B),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          '[${adj.productSku}] ${adj.product?.name ?? '-'}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          adj.reason,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontStyle: FontStyle.italic,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Row(
                                          children: [
                                            Text(
                                              '${_numFormat.format(adj.quantity.round())} ${adj.product?.unit ?? ''}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                _rpFormat.format(adj.totalValue),
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  color: Color(0xFF475569),
                                                ),
                                              ),
                                            ),
                                            if (canUpdate)
                                              IconButton(
                                                onPressed: () => _openOpnameModal(
                                                  editing: adj,
                                                ),
                                                icon: const Icon(
                                                  Icons.edit_outlined,
                                                  size: 19,
                                                  color: Color(0xFF2563EB),
                                                ),
                                                visualDensity:
                                                    VisualDensity.compact,
                                              ),
                                            if (canDelete)
                                              IconButton(
                                                onPressed: () =>
                                                    _deleteAdjustment(adj),
                                                icon: const Icon(
                                                  Icons.delete_outline,
                                                  size: 19,
                                                  color: Color(0xFFEF4444),
                                                ),
                                                visualDensity:
                                                    VisualDensity.compact,
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
                ),
              ],
            ),

            // TAB 2: MASTER GUDANG
            Column(
              children: [
                if (canCreate)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _openWarehouseModal(),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF4F46E5),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        icon: const Icon(Icons.add),
                        label: Text(lang.t('warehouse.addBtn')),
                      ),
                    ),
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _fetchAll,
                    child: _loading
                        ? Center(
                            child: Text(
                              lang.t('warehouse.loading'),
                              style: const TextStyle(color: Color(0xFF64748B)),
                            ),
                          )
                        : _warehouses.isEmpty
                            ? ListView(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 80),
                                    child: Center(
                                      child: Text(
                                        lang.t('warehouse.empty'),
                                        style: const TextStyle(
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  4,
                                  16,
                                  16,
                                ),
                                itemCount: _warehouses.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, i) {
                                  final wh = _warehouses[i];
                                  return Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Text(
                                                    wh.code,
                                                    style: const TextStyle(
                                                      fontFamily: 'monospace',
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Color(0xFF4F46E5),
                                                    ),
                                                  ),
                                                  if (wh.id == 1) ...[
                                                    const SizedBox(width: 8),
                                                    Container(
                                                      padding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: const Color(
                                                          0xFFE0E7FF,
                                                        ),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(4),
                                                      ),
                                                      child: Text(
                                                        lang.t(
                                                          'warehouse.defaultBadge',
                                                        ),
                                                        style: const TextStyle(
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: Color(
                                                            0xFF3730A3,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                wh.name,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                wh.location.isEmpty
                                                    ? '-'
                                                    : wh.location,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: Color(0xFF64748B),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (canUpdate)
                                          IconButton(
                                            onPressed: () =>
                                                _openWarehouseModal(
                                              editing: wh,
                                            ),
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                              color: Color(0xFF2563EB),
                                            ),
                                          ),
                                        if (canDelete)
                                          IconButton(
                                            onPressed: wh.id == 1
                                                ? null
                                                : () => _deleteWarehouse(wh),
                                            icon: Icon(
                                              Icons.delete_outline,
                                              color: wh.id == 1
                                                  ? const Color(0xFFCBD5E1)
                                                  : const Color(0xFFEF4444),
                                            ),
                                          ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}