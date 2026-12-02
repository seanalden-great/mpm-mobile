// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import '../../core/providers/language_provider.dart';

// class ApprovalScreen extends StatelessWidget {
//   const ApprovalScreen({super.key});

//   @override
//   Widget build(BuildContext context) {
//     final lang = context.watch<LanguageProvider>();
//     return Scaffold(
//       appBar: AppBar(title: Text(lang.t('menu.approvals'))),
//       body: const Center(child: Text('Approval Center')),
//     );
//   }
// }

// lib/screens/approvals/approval_screen.dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/providers/language_provider.dart';
import '../../core/services/api_service.dart';

class PendingDocument {
  final int id;
  final String key;
  final String type; // "sale" | "purchase"
  final String docType;
  final String date;
  final String referenceNo;
  final String person;
  final double amount;
  final String approveUrl;
  final String rejectUrl;

  PendingDocument({
    required this.id,
    required this.key,
    required this.type,
    required this.docType,
    required this.date,
    required this.referenceNo,
    required this.person,
    required this.amount,
    required this.approveUrl,
    required this.rejectUrl,
  });

  factory PendingDocument.fromJson(Map<String, dynamic> json) {
    return PendingDocument(
      id: (json['id'] as num?)?.toInt() ?? 0,
      key: json['key']?.toString() ?? '',
      type: json['type']?.toString() ?? 'sale',
      docType: json['doc_type']?.toString() ?? '',
      date: json['date']?.toString() ?? '',
      referenceNo: json['reference_no']?.toString() ?? '',
      person: json['person']?.toString() ?? '-',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      approveUrl: json['approve_url']?.toString() ?? '',
      rejectUrl: json['reject_url']?.toString() ?? '',
    );
  }
}

class _FeedbackState {
  final bool isSuccess;
  final String message;

  const _FeedbackState({required this.isSuccess, required this.message});
}

class ApprovalScreen extends StatefulWidget {
  const ApprovalScreen({super.key});

  @override
  State<ApprovalScreen> createState() => _ApprovalScreenState();
}

class _ApprovalScreenState extends State<ApprovalScreen> {
  List<PendingDocument> _docs = [];
  final Set<String> _selectedKeys = {};
  bool _loading = true;
  bool _processing = false;
  _FeedbackState? _feedback;

  final _rpFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static const _monthsId = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  static const _monthsEn = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchApprovals();
    });
  }

  String _formatDate(String dateStr, String locale) {
    final parsed = DateTime.tryParse(dateStr);
    if (parsed == null) return dateStr;
    final months = locale == 'id' ? _monthsId : _monthsEn;
    final day = parsed.day.toString().padLeft(2, '0');
    return '$day ${months[parsed.month - 1]} ${parsed.year}';
  }

  String _formatRp(double val) => _rpFormat.format(val.round());

  Future<void> _fetchApprovals() async {
    final lang = context.read<LanguageProvider>();
    setState(() => _loading = true);

    try {
      final res = await ApiService().dio.get(ApiConstants.approvals);
      final rawList = (res.data['data'] as List?) ?? [];
      final parsed = rawList
          .whereType()
          .map((e) => PendingDocument.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      if (!mounted) return;
      setState(() {
        _docs = parsed;
        _selectedKeys.clear();
      });
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = e.response?.data is Map
          ? (e.response?.data['error'] ??
              e.response?.data['message'] ??
              lang.t('approvals.errLoad'))
          : lang.t('approvals.errLoad');
      setState(() {
        _feedback = _FeedbackState(isSuccess: false, message: msg.toString());
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _feedback = _FeedbackState(
          isSuccess: false,
          message: lang.t('approvals.errGeneral'),
        );
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // --- LOGIKA CHECKBOX ---
  bool get _isAllChecked =>
      _docs.isNotEmpty && _selectedKeys.length == _docs.length;

  void _toggleAll(bool? checked) {
    setState(() {
      if (checked == true) {
        _selectedKeys
          ..clear()
          ..addAll(_docs.map((d) => d.key));
      } else {
        _selectedKeys.clear();
      }
    });
  }

  void _toggleOne(String key) {
    setState(() {
      if (_selectedKeys.contains(key)) {
        _selectedKeys.remove(key);
      } else {
        _selectedKeys.add(key);
      }
    });
  }

  Future<bool> _confirmDialog({
    required String message,
    required bool isApprove,
  }) async {
    final lang = context.read<LanguageProvider>();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          lang.t('approvals.confirmTitle'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(lang.t('approvals.cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: isApprove
                  ? const Color(0xFF059669)
                  : const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              isApprove ? lang.t('approvals.approve') : lang.t('approvals.reject'),
            ),
          ),
        ],
      ),
    );
    return result == true;
  }

  // --- AKSI TUNGGAL ---
  Future<void> _processSingle(String action, PendingDocument doc) async {
    final lang = context.read<LanguageProvider>();
    final isApprove = action == 'approve';
    final refLabel = doc.referenceNo.isNotEmpty ? doc.referenceNo : '#${doc.id}';

    final confirmed = await _confirmDialog(
      message: isApprove
          ? lang.t('approvals.confirmApproveSingle', {'ref': refLabel})
          : lang.t('approvals.confirmRejectSingle', {'ref': refLabel}),
      isApprove: isApprove,
    );
    if (!confirmed) return;

    setState(() {
      _processing = true;
      _feedback = null;
    });

    try {
      final url = isApprove ? doc.approveUrl : doc.rejectUrl;
      final res = await ApiService().dio.post(url);
      final msg = res.data is Map && res.data['message'] != null
          ? res.data['message'].toString()
          : lang.t('approvals.successProcess');

      if (!mounted) return;
      setState(() {
        _feedback = _FeedbackState(isSuccess: true, message: msg);
      });
      await _fetchApprovals();
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = e.response?.data is Map
          ? (e.response?.data['error'] ??
              e.response?.data['message'] ??
              lang.t('approvals.errProcess'))
          : lang.t('approvals.errNetwork');
      setState(() {
        _feedback = _FeedbackState(isSuccess: false, message: msg.toString());
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _feedback = _FeedbackState(
          isSuccess: false,
          message: lang.t('approvals.errNetwork'),
        );
      });
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  // --- AKSI MASSAL (BULK) ---
  Future<void> _processBulk(String action) async {
    final lang = context.read<LanguageProvider>();
    if (_selectedKeys.isEmpty) {
      setState(() {
        _feedback = _FeedbackState(
          isSuccess: false,
          message: lang.t('approvals.selectAtLeastOne'),
        );
      });
      return;
    }

    final isApprove = action == 'approve';
    final confirmed = await _confirmDialog(
      message: isApprove
          ? lang.t('approvals.confirmApproveBulk', {'count': _selectedKeys.length})
          : lang.t('approvals.confirmRejectBulk', {'count': _selectedKeys.length}),
      isApprove: isApprove,
    );
    if (!confirmed) return;

    setState(() {
      _processing = true;
      _feedback = null;
    });

    final targets = _docs.where((d) => _selectedKeys.contains(d.key)).toList();
    int successCount = 0;
    int failCount = 0;

    for (final doc in targets) {
      final url = isApprove ? doc.approveUrl : doc.rejectUrl;
      try {
        final res = await ApiService().dio.post(url);
        if (res.statusCode != null &&
            res.statusCode! >= 200 &&
            res.statusCode! < 300) {
          successCount++;
        } else {
          failCount++;
        }
      } catch (_) {
        failCount++;
      }
    }

    if (!mounted) return;
    setState(() {
      _feedback = _FeedbackState(
        isSuccess: failCount == 0,
        message: lang.t('approvals.bulkResult', {
          'success': successCount,
          'fail': failCount,
        }),
      );
    });
    await _fetchApprovals();
    if (mounted) setState(() => _processing = false);
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.check_box, color: Color(0xFF059669), size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                lang.t('approvals.title'),
                style: const TextStyle(fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: (_loading || _processing) ? null : _fetchApprovals,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          // FEEDBACK BANNER
          if (_feedback != null)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _feedback!.isSuccess
                    ? const Color(0xFFDCFCE7)
                    : const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _feedback!.isSuccess
                      ? const Color(0xFF4ADE80)
                      : const Color(0xFFF87171),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _feedback!.isSuccess
                        ? Icons.check_circle_outline
                        : Icons.error_outline,
                    color: _feedback!.isSuccess
                        ? const Color(0xFF166534)
                        : const Color(0xFF991B1B),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _feedback!.message,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _feedback!.isSuccess
                            ? const Color(0xFF166534)
                            : const Color(0xFF991B1B),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _feedback = null),
                    child: Icon(
                      Icons.close,
                      size: 18,
                      color: _feedback!.isSuccess
                          ? const Color(0xFF166534)
                          : const Color(0xFF991B1B),
                    ),
                  ),
                ],
              ),
            ),

          // QUEUE SUMMARY + SELECT ALL BAR
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                if (_docs.isNotEmpty)
                  Checkbox(
                    value: _isAllChecked,
                    onChanged: _processing ? null : _toggleAll,
                    activeColor: const Color(0xFF059669),
                    visualDensity: VisualDensity.compact,
                  )
                else
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: Icon(
                      Icons.inbox_outlined,
                      size: 20,
                      color: Color(0xFF64748B),
                    ),
                  ),
                Expanded(
                  child: Text(
                    '${lang.t('approvals.pendingQueue')} (${_docs.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Color(0xFF334155),
                    ),
                  ),
                ),
                if (_selectedKeys.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: Text(
                      lang.t('approvals.selectedCount', {
                        'count': _selectedKeys.length,
                      }),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF047857),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // LIST DOKUMEN
          Expanded(
            child: RefreshIndicator(
              onRefresh: _fetchApprovals,
              child: _loading
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(
                            color: Color(0xFF059669),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            lang.t('approvals.loading'),
                            style: const TextStyle(color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    )
                  : _docs.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.5,
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_circle_outline,
                                        size: 56,
                                        color: const Color(0xFF34D399)
                                            .withOpacity(0.7),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        lang.t('approvals.emptyTitle'),
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF334155),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        lang.t('approvals.emptyDesc'),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                          itemCount: _docs.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final doc = _docs[index];
                            final isSale = doc.type == 'sale';
                            final isChecked = _selectedKeys.contains(doc.key);

                            return _ApprovalCard(
                              doc: doc,
                              isSale: isSale,
                              isChecked: isChecked,
                              processing: _processing,
                              formattedDate: _formatDate(doc.date, lang.locale),
                              formattedAmount: _formatRp(doc.amount),
                              docTypeLabel: isSale
                                  ? lang.t('approvals.docTypeSO')
                                  : lang.t('approvals.docTypePO'),
                              approveLabel: lang.t('approvals.approve'),
                              rejectLabel: lang.t('approvals.reject'),
                              onToggle: () => _toggleOne(doc.key),
                              onApprove: () => _processSingle('approve', doc),
                              onReject: () => _processSingle('reject', doc),
                            );
                          },
                        ),
            ),
          ),

          // BULK ACTION BAR (MUNCUL SAAT ADA DOKUMEN)
          if (_docs.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed:
                          _processing ? null : () => _processBulk('reject'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        backgroundColor: const Color(0xFFFEF2F2),
                        side: const BorderSide(color: Color(0xFFFECACA)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: Text(
                        lang.t('approvals.rejectSelected'),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed:
                          _processing ? null : () => _processBulk('approve'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: Text(
                        lang.t('approvals.approveSelected'),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ApprovalCard extends StatelessWidget {
  final PendingDocument doc;
  final bool isSale;
  final bool isChecked;
  final bool processing;
  final String formattedDate;
  final String formattedAmount;
  final String docTypeLabel;
  final String approveLabel;
  final String rejectLabel;
  final VoidCallback onToggle;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _ApprovalCard({
    required this.doc,
    required this.isSale,
    required this.isChecked,
    required this.processing,
    required this.formattedDate,
    required this.formattedAmount,
    required this.docTypeLabel,
    required this.approveLabel,
    required this.rejectLabel,
    required this.onToggle,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: processing ? null : onToggle,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isChecked ? const Color(0xFFECFDF5) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isChecked
                ? const Color(0xFF6EE7B7)
                : const Color(0xFFE2E8F0),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Baris 1: Checkbox + Badge Tipe + Tanggal
            Row(
              children: [
                SizedBox(
                  width: 28,
                  height: 28,
                  child: Checkbox(
                    value: isChecked,
                    onChanged: processing ? null : (_) => onToggle(),
                    activeColor: const Color(0xFF059669),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isSale
                        ? const Color(0xFFE0E7FF)
                        : const Color(0xFFFFEDD5),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isSale
                          ? const Color(0xFFC7D2FE)
                          : const Color(0xFFFED7AA),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isSale
                            ? Icons.shopping_bag_outlined
                            : Icons.shopping_cart_outlined,
                        size: 13,
                        color: isSale
                            ? const Color(0xFF4338CA)
                            : const Color(0xFFC2410C),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        docTypeLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isSale
                              ? const Color(0xFF4338CA)
                              : const Color(0xFFC2410C),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  formattedDate,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Baris 2: No. Referensi & Pihak Terkait
            Padding(
              padding: const EdgeInsets.only(left: 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doc.referenceNo.isNotEmpty ? doc.referenceNo : '-',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    doc.person,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Baris 3: Nilai Transaksi + Aksi Kilat (Approve & Reject)
            Padding(
              padding: const EdgeInsets.only(left: 36),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      formattedAmount,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: processing ? null : onReject,
                    tooltip: rejectLabel,
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFFEF2F2),
                      foregroundColor: const Color(0xFFEF4444),
                    ),
                    icon: const Icon(Icons.cancel_outlined, size: 20),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: processing ? null : onApprove,
                    tooltip: approveLabel,
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFECFDF5),
                      foregroundColor: const Color(0xFF059669),
                    ),
                    icon: const Icon(Icons.check_circle_outline, size: 20),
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