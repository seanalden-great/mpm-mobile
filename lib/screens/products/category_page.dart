// lib/screens/products/category_page.dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/language_provider.dart';
import '../../core/services/api_service.dart';

class CategoryModel {
  final int id;
  final String name;
  final String description;

  CategoryModel({
    required this.id,
    required this.name,
    required this.description,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
    );
  }
}

class CategoryPage extends StatefulWidget {
  const CategoryPage({super.key});

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  List<CategoryModel> _categories = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchCategories());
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
    setState(() => _loading = true);
    try {
      final res = await ApiService().dio.get('/categories');
      final rawList = (res.data['data'] as List?) ?? [];
      final list = rawList
          .where((e) => e is Map)
          .map((e) => CategoryModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      if (mounted) setState(() => _categories = list);
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data['error'] ?? 'Gagal memuat data kategori.')
          : 'Gagal memuat data kategori.';
      _showSnack(msg.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // --- MODAL TAMBAH / EDIT KATEGORI ---
  Future<void> _openCategoryModal({CategoryModel? editing}) async {
    final lang = context.read<LanguageProvider>();
    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final descCtrl = TextEditingController(text: editing?.description ?? '');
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
                              ? lang.t('category.modalEditTitle')
                              : lang.t('category.modalCreateTitle'),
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
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: lang.t('category.nameLabel'),
                      hintText: lang.t('category.namePlaceholder'),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: lang.t('category.descLabel'),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: saving ? null : () => Navigator.pop(ctx),
                        child: Text(lang.t('common.cancel')),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF9333EA),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                        ),
                        onPressed: saving
                            ? null
                            : () async {
                                if (nameCtrl.text.trim().isEmpty) {
                                  _showSnack(
                                    'Nama kategori wajib diisi.',
                                    isError: true,
                                  );
                                  return;
                                }

                                setModalState(() => saving = true);
                                try {
                                  final payload = {
                                    'name': nameCtrl.text.trim(),
                                    'description': descCtrl.text.trim(),
                                  };
                                  final res = editing != null
                                      ? await ApiService().dio.put(
                                            '/categories/${editing.id}',
                                            data: payload,
                                          )
                                      : await ApiService().dio.post(
                                            '/categories',
                                            data: payload,
                                          );

                                  if (ctx.mounted) Navigator.pop(ctx);
                                  _showSnack(
                                    res.data?['message']?.toString() ??
                                        'Kategori berhasil disimpan.',
                                  );
                                  await _fetchCategories();
                                } on DioException catch (e) {
                                  final msg = e.response?.data is Map
                                      ? (e.response?.data['error'] ??
                                          'Gagal menyimpan kategori.')
                                      : 'Gagal menyimpan kategori.';
                                  _showSnack(msg.toString(), isError: true);
                                } finally {
                                  if (ctx.mounted) {
                                    setModalState(() => saving = false);
                                  }
                                }
                              },
                        child: Text(
                          saving
                              ? lang.t('category.saving')
                              : lang.t('category.saveBtn'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // --- HAPUS KATEGORI ---
  Future<void> _deleteCategory(CategoryModel cat) async {
    final lang = context.read<LanguageProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(lang.t('common.confirm')),
        content: Text(lang.t('category.confirmDelete', {'name': cat.name})),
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
      final res = await ApiService().dio.delete('/categories/${cat.id}');
      _showSnack(
        res.data?['message']?.toString() ?? 'Kategori berhasil dihapus.',
      );
      await _fetchCategories();
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data['error'] ?? 'Gagal menghapus kategori.')
          : 'Gagal menghapus kategori.';
      _showSnack(msg.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.sell_outlined, color: Color(0xFF9333EA), size: 22),
            const SizedBox(width: 8),
            Text(
              lang.t('category.title'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _loading ? null : _fetchCategories,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCategoryModal(),
        backgroundColor: const Color(0xFF9333EA),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(lang.t('category.addBtn')),
      ),
      body: RefreshIndicator(
        onRefresh: _fetchCategories,
        child: _loading
            ? Center(
                child: Text(
                  lang.t('category.loading'),
                  style: const TextStyle(color: Color(0xFF64748B)),
                ),
              )
            : _categories.isEmpty
                ? ListView(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 80),
                        child: Center(
                          child: Text(
                            lang.t('category.empty'),
                            style: const TextStyle(color: Color(0xFF64748B)),
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                    itemCount: _categories.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final cat = _categories[i];
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3E8FF),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF7E22CE),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    cat.name,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    cat.description.isEmpty
                                        ? '-'
                                        : cat.description,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () =>
                                  _openCategoryModal(editing: cat),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 20,
                                color: Color(0xFF2563EB),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                            IconButton(
                              onPressed: () => _deleteCategory(cat),
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: Color(0xFFEF4444),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}