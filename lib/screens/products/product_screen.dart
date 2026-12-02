// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import '../../core/providers/language_provider.dart';

// class ProductScreen extends StatelessWidget {
//   const ProductScreen({super.key});

//   @override
//   Widget build(BuildContext context) {
//     final lang = context.watch<LanguageProvider>();
//     return Scaffold(
//       appBar: AppBar(title: Text(lang.t('menu.products'))),
//       body: const Center(child: Text('Product List')),
//     );
//   }
// }

// lib/screens/products/product_screen.dart
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mpm_mobile/screens/products/category_page.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/language_provider.dart';
import '../../core/services/api_service.dart';
import 'product_detail_screen.dart';

class ProductItem {
  final int id;
  final String sku;
  final String name;
  final String category;
  final String unit;
  final double buyPrice;
  final double sellPrice;
  final double hpp;
  final int totalStock;

  ProductItem({
    required this.id,
    required this.sku,
    required this.name,
    required this.category,
    required this.unit,
    required this.buyPrice,
    required this.sellPrice,
    required this.hpp,
    required this.totalStock,
  });

  factory ProductItem.fromJson(Map<String, dynamic> json) {
    return ProductItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      sku: json['sku']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      unit: json['unit']?.toString() ?? 'Pcs',
      buyPrice: (json['buy_price'] as num?)?.toDouble() ?? 0.0,
      sellPrice: (json['sell_price'] as num?)?.toDouble() ?? 0.0,
      hpp: (json['hpp'] as num?)?.toDouble() ?? 0.0,
      totalStock: (json['total_stock'] as num?)?.toInt() ??
          (json['stock'] as num?)?.toInt() ??
          0,
    );
  }
}

class CategoryItem {
  final int id;
  final String name;

  CategoryItem({required this.id, required this.name});

  factory CategoryItem.fromJson(Map<String, dynamic> json) {
    return CategoryItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
    );
  }
}

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key});

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  List<ProductItem> _products = [];
  List<CategoryItem> _categories = [];
  bool _loading = true;
  bool _searching = false;

  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  final _rpFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchCategories();
      _fetchProducts('', isInitial: true);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? const Color(0xFFDC2626) : const Color(0xFF059669),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _fetchCategories() async {
    try {
      final res = await ApiService().dio.get('/categories');
      final list = ((res.data['data'] as List?) ?? [])
          .whereType()
          .map((e) => CategoryItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (mounted) setState(() => _categories = list);
    } catch (_) {
      // Abaikan jika gagal memuat kategori di background
    }
  }

  Future<void> _fetchProducts(String query, {bool isInitial = false}) async {
    if (isInitial) {
      setState(() => _loading = true);
    } else {
      setState(() => _searching = true);
    }

    try {
      final res = await ApiService().dio.get(
        ApiConstants.products,
        queryParameters:
            query.trim().isNotEmpty ? {'search': query.trim()} : null,
      );
      final list = ((res.data['data'] as List?) ?? [])
          .whereType()
          .map((e) => ProductItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      if (mounted) setState(() => _products = list);
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data['error'] ?? 'Gagal memuat data produk.')
          : 'Gagal memuat data produk.';
      _showSnack(msg.toString(), isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _searching = false;
        });
      }
    }
  }

  void _onSearchChanged(String val) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _fetchProducts(val);
    });
  }

  // --- MODAL TAMBAH / EDIT PRODUK ---
  Future<void> _openProductModal({ProductItem? editing}) async {
    final lang = context.read<LanguageProvider>();
    final skuCtrl = TextEditingController(text: editing?.sku ?? '');
    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final unitCtrl = TextEditingController(text: editing?.unit ?? 'Pcs');
    String selectedCategory = editing?.category ?? '';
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
            final catNames = _categories.map((c) => c.name).toList();
            if (selectedCategory.isNotEmpty &&
                !catNames.contains(selectedCategory)) {
              catNames.add(selectedCategory);
            }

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
                                ? lang.t('product.modalEditTitle')
                                : lang.t('product.modalCreateTitle'),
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
                      controller: skuCtrl,
                      textCapitalization: TextCapitalization.characters,
                      maxLength: 50,
                      decoration: InputDecoration(
                        labelText: lang.t('product.skuLabel'),
                        hintText: 'BRG-001',
                        counterText: '',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameCtrl,
                      maxLength: 150,
                      decoration: InputDecoration(
                        labelText: lang.t('product.nameLabel'),
                        counterText: '',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: DropdownButtonFormField<String>(
                            value: selectedCategory.isEmpty
                                ? null
                                : selectedCategory,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: lang.t('product.categoryLabel'),
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            hint: Text(lang.t('product.selectCategory')),
                            items: catNames
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(
                                      c,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() => selectedCategory = v);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: unitCtrl,
                            maxLength: 20,
                            decoration: InputDecoration(
                              labelText: lang.t('product.unitLabel'),
                              hintText: 'Pcs',
                              counterText: '',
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
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 16,
                            color: Color(0xFF1D4ED8),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              lang.t('product.erpInfoDesc'),
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF1E40AF),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: saving
                          ? null
                          : () async {
                              if (skuCtrl.text.trim().isEmpty ||
                                  nameCtrl.text.trim().isEmpty ||
                                  selectedCategory.isEmpty) {
                                _showSnack(
                                  'SKU, Nama Produk, dan Kategori wajib diisi.',
                                  isError: true,
                                );
                                return;
                              }

                              setModalState(() => saving = true);
                              try {
                                final payload = {
                                  'sku': skuCtrl.text.trim().toUpperCase(),
                                  'name': nameCtrl.text.trim(),
                                  'category': selectedCategory,
                                  'unit': unitCtrl.text.trim().isEmpty
                                      ? 'Pcs'
                                      : unitCtrl.text.trim(),
                                };
                                final res = editing != null
                                    ? await ApiService().dio.put(
                                          '${ApiConstants.products}/${editing.id}',
                                          data: payload,
                                        )
                                    : await ApiService().dio.post(
                                          ApiConstants.products,
                                          data: payload,
                                        );

                                if (ctx.mounted) Navigator.pop(ctx);
                                _showSnack(
                                  res.data?['message']?.toString() ??
                                      'Master Produk berhasil disimpan.',
                                );
                                await _fetchProducts(_searchCtrl.text);
                              } on DioException catch (e) {
                                final msg = e.response?.data is Map
                                    ? (e.response?.data['error'] ??
                                        'Gagal menyimpan produk.')
                                    : 'Gagal menyimpan produk.';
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
                      label: Text(lang.t('product.saveMaster')),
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

  // --- DELETE PRODUK ---
  Future<void> _deleteProduct(ProductItem p) async {
    final lang = context.read<LanguageProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(lang.t('common.confirm')),
        content: Text(lang.t('product.confirmDelete', {'name': p.name})),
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
        '${ApiConstants.products}/${p.id}',
      );
      _showSnack(res.data?['message']?.toString() ?? 'Produk berhasil dihapus.');
      await _fetchProducts(_searchCtrl.text);
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data['error'] ?? 'Gagal menghapus produk.')
          : 'Gagal menghapus produk.';
      _showSnack(msg.toString(), isError: true);
    }
  }

  Widget _priceCol(String label, double val, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 2),
          Text(
            _rpFormat.format(val.round()),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();
    final auth = context.watch<AuthProvider>();
    final canCreate = auth.canAction('C', 'Produk');
    final canUpdate = auth.canAction('U', 'Produk');
    final canDelete = auth.canAction('D', 'Produk');

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.inventory_2, color: Color(0xFF2563EB), size: 22),
            const SizedBox(width: 8),
            Text(
              lang.t('product.title'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        // actions: [
        //   IconButton(
        //     onPressed: _loading ? null : () => _fetchProducts(_searchCtrl.text),
        //     icon: const Icon(Icons.refresh),
        //   ),
        // ],

        actions: [
          if (canCreate)
            IconButton(
              tooltip: lang.t('product.manageCategory'),
              icon: const Icon(Icons.sell_outlined, color: Color(0xFF9333EA)),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CategoryPage()),
                );
                // Refresh daftar kategori setelah kembali dari halaman kategori
                _fetchCategories();
              },
            ),
          IconButton(
            onPressed: _loading ? null : () => _fetchProducts(_searchCtrl.text),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () => _openProductModal(),
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: Text(lang.t('product.addProductBtn')),
            )
          : null,
      body: Column(
        children: [
          // LIVE SEARCH BAR
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) {
                setState(() {});
                _onSearchChanged(v);
              },
              decoration: InputDecoration(
                hintText: lang.t('product.searchPlaceholder'),
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searching
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                              _fetchProducts('');
                            },
                            icon: const Icon(Icons.close, size: 18),
                          )
                        : null,
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
              ),
            ),
          ),

          // LIST PRODUK
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _fetchProducts(_searchCtrl.text),
              child: _loading
                  ? Center(
                      child: Text(
                        lang.t('product.loading'),
                        style: const TextStyle(color: Color(0xFF64748B)),
                      ),
                    )
                  : _products.isEmpty
                      ? ListView(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 80),
                              child: Center(
                                child: Text(
                                  _searchCtrl.text.trim().isNotEmpty
                                      ? lang.t('product.notFoundSearch', {
                                          'search': _searchCtrl.text.trim(),
                                        })
                                      : lang.t('product.empty'),
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 84),
                          itemCount: _products.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final p = _products[i];
                            final stockLow = p.totalStock <= 0;

                            return InkWell(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ProductDetailScreen(productId: p.id),
                                  ),
                                );
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          p.sku,
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF2563EB),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        if (p.category.isNotEmpty)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF1F5F9),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: const Color(0xFFE2E8F0),
                                              ),
                                            ),
                                            child: Text(
                                              p.category,
                                              style: const TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF475569),
                                              ),
                                            ),
                                          ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: stockLow
                                                ? const Color(0xFFFEF2F2)
                                                : const Color(0xFFECFDF5),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            '${p.totalStock} ${p.unit}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: stockLow
                                                  ? const Color(0xFFDC2626)
                                                  : const Color(0xFF059669),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      p.name,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        _priceCol(
                                          lang.t('product.colBuyPrice'),
                                          p.buyPrice,
                                          const Color(0xFF475569),
                                        ),
                                        _priceCol(
                                          lang.t('product.colHpp'),
                                          p.hpp,
                                          const Color(0xFFEA580C),
                                        ),
                                        _priceCol(
                                          lang.t('product.colSellPrice'),
                                          p.sellPrice,
                                          const Color(0xFF4F46E5),
                                        ),
                                      ],
                                    ),
                                    const Divider(height: 18),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        TextButton.icon(
                                          onPressed: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    ProductDetailScreen(
                                                  productId: p.id,
                                                ),
                                              ),
                                            );
                                          },
                                          icon: const Icon(
                                            Icons.visibility_outlined,
                                            size: 16,
                                          ),
                                          label: const Text(
                                            'Kartu Stok',
                                            style: TextStyle(fontSize: 12),
                                          ),
                                          style: TextButton.styleFrom(
                                            foregroundColor:
                                                const Color(0xFF4F46E5),
                                            visualDensity: VisualDensity.compact,
                                          ),
                                        ),
                                        if (canUpdate)
                                          IconButton(
                                            onPressed: () =>
                                                _openProductModal(editing: p),
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                              size: 19,
                                              color: Color(0xFF2563EB),
                                            ),
                                            visualDensity: VisualDensity.compact,
                                          ),
                                        if (canDelete)
                                          IconButton(
                                            onPressed: () => _deleteProduct(p),
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              size: 19,
                                              color: Color(0xFFEF4444),
                                            ),
                                            visualDensity: VisualDensity.compact,
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}