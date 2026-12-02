// lib/screens/products/product_detail_screen.dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/providers/language_provider.dart';
import '../../core/services/api_service.dart';

typedef JsonRow = Map<String, dynamic>;

class ProductDetailScreen extends StatefulWidget {
  final int productId;

  const ProductDetailScreen({super.key, required this.productId});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  // Map<String, dynamic>? _product;
  // List _stocks = [];
  // List _saleHistory = [];
  // List _purchaseHistory = [];
  // List _adjustments = [];

  JsonRow? _product;
  List<JsonRow> _stocks = [];
  List<JsonRow> _saleHistory = [];
  List<JsonRow> _purchaseHistory = [];
  List<JsonRow> _adjustments = [];

  bool _loading = true;

  final _rpFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    _fetchDetail();
  }

  String _formatDateDMY(String dateStr) {
    if (dateStr.isEmpty) return '-';
    final parts = dateStr.split('T').first.split('-');
    if (parts.length == 3) return '${parts[2]}/${parts[1]}/${parts[0]}';
    return dateStr;
  }

  String _rp(dynamic val) =>
      _rpFormat.format(((val as num?)?.toDouble() ?? 0.0).round());

  Future<void> _fetchDetail() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService().dio.get(
        '${ApiConstants.products}/${widget.productId}',
      );
      final data = res.data as Map<String, dynamic>;

      // List toList(dynamic raw) =>
      //     ((raw as List?) ?? [])
      //         .whereType()
      //         .map((e) => Map<String, dynamic>.from(e))
      //         .toList();

      List<JsonRow> toList(dynamic raw) {
        if (raw is! List) return [];
        return raw
            .where((e) => e is Map)
            .map((e) => JsonRow.from(e as Map))
            .toList();
      }

      if (!mounted) return;
      setState(() {
        _product = data['product'] is Map
            ? Map<String, dynamic>.from(data['product'] as Map)
            : null;
        _stocks = toList(data['stocks']);
        _saleHistory = toList(data['saleHistory']);
        _purchaseHistory = toList(data['purchaseHistory']);
        _adjustments = toList(data['adjustments']);
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.response?.data?['error']?.toString() ??
                  'Gagal memuat kartu stok.',
            ),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _metricCard(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildTxList(
    List<JsonRow> items,
    String emptyText,
    Color qtyColor,
  ) {
    if (items.isEmpty) {
      return Center(
        child: Text(emptyText, style: const TextStyle(color: Color(0xFF64748B))),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final row = items[i];
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row['contact_name']?.toString() ?? '-',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_formatDateDMY(row['date']?.toString() ?? '')} • ${row['reference_no'] ?? '-'}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Qty: ${row['quantity'] ?? 0}',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: qtyColor,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    _rp(row['price']),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(lang.t('productDetail.title'))),
        body: Center(child: Text(lang.t('productDetail.loading'))),
      );
    }

    if (_product == null) {
      return Scaffold(
        appBar: AppBar(title: Text(lang.t('productDetail.title'))),
        body: Center(child: Text(lang.t('productDetail.notFound'))),
      );
    }

    final totalStock = (_product!['total_stock'] as num?)?.toInt() ?? 0;
    final unit = _product!['unit']?.toString() ?? '';

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _product!['name']?.toString() ?? '-',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                'SKU: ${_product!['sku'] ?? '-'} • ${_product!['category'] ?? '-'}',
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            // METRIC GRID 2x2
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _metricCard(
                          lang.t('productDetail.totalStock'),
                          '$totalStock $unit',
                          totalStock <= 0
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF059669),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _metricCard(
                          lang.t('productDetail.hppLabel'),
                          _rp(_product!['hpp']),
                          const Color(0xFFEA580C),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _metricCard(
                          lang.t('productDetail.sellPriceLabel'),
                          _rp(_product!['sell_price']),
                          const Color(0xFF4F46E5),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _metricCard(
                          lang.t('productDetail.buyPriceLabel'),
                          _rp(_product!['buy_price']),
                          const Color(0xFF334155),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // PETA LOKASI GUDANG
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: Color(0xFF475569),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        lang.t('productDetail.warehouseMap'),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_stocks.isEmpty)
                    Text(
                      lang.t('productDetail.noWarehouseStock'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _stocks.map((st) {
                        return Chip(
                          backgroundColor: const Color(0xFFECFDF5),
                          side: const BorderSide(color: Color(0xFFA7F3D0)),
                          label: Text(
                            '${st['warehouse_name'] ?? 'Gudang'}: ${st['quantity'] ?? 0} $unit',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF047857),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),

            // TAB RIWAYAT TRANSAKSI
            TabBar(
              indicatorColor: const Color(0xFF2563EB),
              labelColor: const Color(0xFF2563EB),
              tabs: [
                Tab(text: lang.t('productDetail.tabSales')),
                Tab(text: lang.t('productDetail.tabPurchases')),
                Tab(text: lang.t('productDetail.tabOpname')),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildTxList(
                    _saleHistory,
                    lang.t('productDetail.emptySales'),
                    const Color(0xFF4F46E5),
                  ),
                  _buildTxList(
                    _purchaseHistory,
                    lang.t('productDetail.emptyPurchases'),
                    const Color(0xFFEA580C),
                  ),
                  _adjustments.isEmpty
                      ? Center(
                          child: Text(
                            lang.t('productDetail.emptyAdjustments'),
                            style: const TextStyle(color: Color(0xFF64748B)),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _adjustments.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final adj = _adjustments[i];
                            final isAdd = adj['type'] == 'Penambahan';
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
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
                                        Text(
                                          adj['warehouse_name']?.toString() ??
                                              '-',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                        Text(
                                          _formatDateDMY(
                                            adj['date']?.toString() ?? '',
                                          ),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                        if ((adj['reason']?.toString() ?? '')
                                            .isNotEmpty)
                                          Text(
                                            adj['reason'].toString(),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontStyle: FontStyle.italic,
                                              color: Color(0xFF475569),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${isAdd ? '+' : '-'}${adj['quantity'] ?? 0}',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: isAdd
                                          ? const Color(0xFF0D9488)
                                          : const Color(0xFFDC2626),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}