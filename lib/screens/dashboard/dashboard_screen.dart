// import 'package:flutter/material.dart';
// import 'package:intl/intl.dart';
// import 'package:provider/provider.dart';
// import '../../core/constants/api_constants.dart';
// import '../../core/services/api_service.dart';
// import '../../core/providers/auth_provider.dart';
// import '../../core/providers/language_provider.dart';

// class DashboardScreen extends StatefulWidget {
//   const DashboardScreen({super.key});

//   @override
//   State<DashboardScreen> createState() => _DashboardScreenState();
// }

// class _DashboardScreenState extends State<DashboardScreen> {
//   Map<String, dynamic>? _data;
//   bool _loading = true;

//   final _rpFormat = NumberFormat.currency(
//     locale: 'id_ID',
//     symbol: 'Rp ',
//     decimalDigits: 0,
//   );

//   @override
//   void initState() {
//     super.initState();
//     _fetchDashboard();
//   }

//   Future<void> _fetchDashboard() async {
//     setState(() => _loading = true);
//     try {
//       final res = await ApiService().dio.get(ApiConstants.dashboard);
//       if (mounted) {
//         setState(() => _data = res.data as Map<String, dynamic>);
//       }
//     } finally {
//       if (mounted) setState(() => _loading = false);
//     }
//   }

//   Widget _kpiCard(String title, num value, Color color, IconData icon) {
//     return Card(
//       elevation: 1,
//       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//       child: Padding(
//         padding: const EdgeInsets.all(16),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Row(
//               mainAxisAlignment: MainAxisAlignment.spaceBetween,
//               children: [
//                 Expanded(
//                   child: Text(
//                     title,
//                     style: const TextStyle(
//                       fontSize: 12,
//                       fontWeight: FontWeight.w600,
//                       color: Color(0xFF64748B),
//                     ),
//                   ),
//                 ),
//                 Icon(icon, color: color, size: 20),
//               ],
//             ),
//             const SizedBox(height: 10),
//             Text(
//               _rpFormat.format(value),
//               style: TextStyle(
//                 fontSize: 18,
//                 fontWeight: FontWeight.w800,
//                 color: color,
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     final lang = context.watch<LanguageProvider>();
//     final auth = context.read<AuthProvider>();

//     return Scaffold(
//       appBar: AppBar(
//         title: Text(lang.t('dash.title')),
//         actions: [
//           TextButton(
//             onPressed: () => lang.setLocale(lang.locale == 'id' ? 'en' : 'id'),
//             child: Text(
//               lang.locale.toUpperCase(),
//               style: const TextStyle(fontWeight: FontWeight.bold),
//             ),
//           ),
//           IconButton(
//             icon: const Icon(Icons.logout, color: Colors.red),
//             onPressed: () => auth.logout(),
//           ),
//         ],
//       ),
//       body: RefreshIndicator(
//         onRefresh: _fetchDashboard,
//         child: _loading
//             ? const Center(child: CircularProgressIndicator())
//             : ListView(
//                 padding: const EdgeInsets.all(16),
//                 children: [
//                   _kpiCard(
//                     lang.t('dash.revenue'),
//                     (_data?['pendapatanBulanIni'] ?? 0) as num,
//                     Colors.green.shade700,
//                     Icons.trending_up,
//                   ),
//                   const SizedBox(height: 8),
//                   _kpiCard(
//                     lang.t('dash.expense'),
//                     (_data?['pengeluaranBulanIni'] ?? 0) as num,
//                     Colors.red.shade700,
//                     Icons.trending_down,
//                   ),
//                   const SizedBox(height: 8),
//                   _kpiCard(
//                     lang.t('dash.netProfit'),
//                     (_data?['labaBersih'] ?? 0) as num,
//                     Colors.blue.shade700,
//                     Icons.account_balance_wallet,
//                   ),
//                   const SizedBox(height: 8),
//                   _kpiCard(
//                     lang.t('dash.cashBank'),
//                     (_data?['totalKasBank'] ?? 0) as num,
//                     const Color(0xFF0F172A),
//                     Icons.account_balance,
//                   ),
//                 ],
//               ),
//       ),
//     );
//   }
// }

// lib/screens/dashboard/dashboard_screen.dart
import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/language_provider.dart';
import '../../core/services/api_service.dart';

typedef JsonMap = Map<String, dynamic>;

double _toDouble(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? 0.0;
}

int _toInt(dynamic v) {
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? 0;
}

List<JsonMap> _toMapList(dynamic raw) {
  if (raw is! List) return [];
  return raw
      .where((e) => e is Map)
      .map((e) => JsonMap.from(e as Map))
      .toList();
}

List<String> _toStringList(dynamic raw) {
  if (raw is! List) return [];
  return raw.map((e) => e.toString()).toList();
}

List<double> _toDoubleList(dynamic raw) {
  if (raw is! List) return [];
  return raw.map(_toDouble).toList();
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  JsonMap _data = {};
  bool _loading = true;

  final _rpFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  final _numFormat = NumberFormat.decimalPattern('id_ID');

  static const _bankColors = [
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFF8B5CF6),
    Color(0xFFF59E0B),
    Color(0xFFEC4899),
    Color(0xFF64748B),
  ];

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
    _fetchDashboard();
  }

  String _rp(dynamic val) => _rpFormat.format(_toDouble(val).round());

  String _formatShortDate(String dateStr, String locale, {bool withYear = false}) {
    final dt = DateTime.tryParse(dateStr);
    if (dt == null) return dateStr.isEmpty ? '-' : dateStr;
    final months = locale == 'id' ? _monthsId : _monthsEn;
    final day = dt.day.toString().padLeft(2, '0');
    return withYear
        ? '$day ${months[dt.month - 1]} ${dt.year}'
        : '$day ${months[dt.month - 1]}';
  }

  Future<void> _fetchDashboard() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService().dio.get(ApiConstants.dashboard);
      if (mounted && res.data is Map) {
        setState(() => _data = JsonMap.from(res.data as Map));
      }
    } catch (e) {
      debugPrint('Error fetch dashboard: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // --- MODAL RINCIAN ALERT (OVERDUE / TODAY / UPCOMING) ---
  void _openAlertModal(String type) {
    final lang = context.read<LanguageProvider>();
    final poList = _toMapList(
      type == 'overdue'
          ? _data['poOverdue']
          : type == 'today'
              ? _data['poToday']
              : _data['poUpcoming'],
    );
    final soList = _toMapList(
      type == 'overdue'
          ? _data['soOverdue']
          : type == 'today'
              ? _data['soToday']
              : _data['soUpcoming'],
    );

    final title = type == 'overdue'
        ? lang.t('dash.modalOverdue')
        : type == 'today'
            ? lang.t('dash.modalToday')
            : lang.t('dash.modalUpcoming');

    final accentColor = type == 'overdue'
        ? const Color(0xFFDC2626)
        : type == 'today'
            ? const Color(0xFFEA580C)
            : const Color(0xFF2563EB);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        maxChildSize: 0.9,
        builder: (_, scrollCtrl) => Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: accentColor, width: 4)),
              ),
              child: Row(
                children: [
                  Icon(Icons.notifications_active, color: accentColor, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: accentColor,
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
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.all(16),
                children: [
                  ...poList.map((po) => _alertItemTile(
                        badge: lang.t('dash.poLabel'),
                        badgeBg: const Color(0xFFFEE2E2),
                        badgeFg: const Color(0xFFB91C1C),
                        ref: po['reference_no']?.toString() ?? 'PO #${po['id']}',
                        contact: po['contact_name']?.toString() ?? '-',
                        dueDate: _formatShortDate(
                          po['due_date']?.toString() ?? '',
                          lang.locale,
                          withYear: true,
                        ),
                        total: _rp(po['total']),
                        dueLabel: lang.t('dash.dueLabel'),
                      )),
                  ...soList.map((so) => _alertItemTile(
                        badge: lang.t('dash.soLabel'),
                        badgeBg: const Color(0xFFDBEAFE),
                        badgeFg: const Color(0xFF1D4ED8),
                        ref: so['reference_no']?.toString() ?? 'SO #${so['id']}',
                        contact: so['contact_name']?.toString() ?? '-',
                        dueDate: _formatShortDate(
                          so['due_date']?.toString() ?? '',
                          lang.locale,
                          withYear: true,
                        ),
                        total: _rp(so['total']),
                        dueLabel: lang.t('dash.dueLabel'),
                      )),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _alertItemTile({
    required String badge,
    required Color badgeBg,
    required Color badgeFg,
    required String ref,
    required String contact,
    required String dueDate,
    required String total,
    required String dueLabel,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: badgeFg,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$ref - $contact',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$dueLabel $dueDate',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          Text(
            total,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 14,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _alertBanner({
    required String title,
    required String subtitle,
    required Color bg,
    required Color border,
    required Color fg,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Icon(icon, color: fg, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11, color: fg),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: fg),
          ],
        ),
      ),
    );
  }

  Widget _kpiCard(
    String title,
    String value,
    String subtitle,
    Color color,
    IconData icon, {
    bool dark = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: dark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: dark
                        ? const Color(0xFFCBD5E1)
                        : const Color(0xFF64748B),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, color: dark ? Colors.white70 : color, size: 18),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: dark ? Colors.white : color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 10,
              color: dark ? const Color(0xFF94A3B8) : const Color(0xFF94A3B8),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildCashFlowChart(LanguageProvider lang) {
    final labels = _toStringList(_data['chartLabels']);
    final inflows = _toDoubleList(_data['chartInflows']);
    final outflows = _toDoubleList(_data['chartOutflows']);

    double maxY = 1000000;
    for (final v in [...inflows, ...outflows]) {
      if (v > maxY) maxY = v;
    }
    maxY = maxY * 1.2;

    return Container(
      padding: const EdgeInsets.all(16),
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
              const Icon(Icons.show_chart, color: Color(0xFF2563EB), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  lang.t('dash.cashFlow6M'),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _legendDot(const Color(0xFF22C55E), lang.t('dash.cashIn')),
              const SizedBox(width: 14),
              _legendDot(const Color(0xFFEF4444), lang.t('dash.cashOut')),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 210,
            child: labels.isEmpty
                ? const Center(child: Text('-'))
                : BarChart(
                    BarChartData(
                      maxY: maxY,
                      gridData: const FlGridData(
                        show: true,
                        drawVerticalLine: false,
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 44,
                            getTitlesWidget: (val, _) {
                              if (val == 0) {
                                return const Text('0', style: TextStyle(fontSize: 10));
                              }
                              final label = val >= 1000000
                                  ? '${(val / 1000000).toStringAsFixed(0)}M'
                                  : '${(val / 1000).toStringAsFixed(0)}k';
                              return Text(
                                label,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF64748B),
                                ),
                              );
                            },
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (val, _) {
                              final idx = val.toInt();
                              if (idx < 0 || idx >= labels.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  labels[idx],
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: List.generate(labels.length, (i) {
                        final inVal = i < inflows.length ? inflows[i] : 0.0;
                        final outVal = i < outflows.length ? outflows[i] : 0.0;
                        return BarChartGroupData(
                          x: i,
                          barsSpace: 4,
                          barRods: [
                            BarChartRodData(
                              toY: max(0, inVal),
                              color: const Color(0xFF22C55E),
                              width: 10,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(3),
                              ),
                            ),
                            BarChartRodData(
                              toY: max(0, outVal),
                              color: const Color(0xFFEF4444),
                              width: 10,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(3),
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
        ),
      ],
    );
  }

  Widget _buildDonutCard({
    required String title,
    required Color iconColor,
    required List<PieChartSectionData> sections,
    required List<Widget> legends,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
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
              Icon(Icons.pie_chart_outline, color: iconColor, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 160,
            child: PieChart(
              PieChartData(
                centerSpaceRadius: 42,
                sectionsSpace: 2,
                sections: sections,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 6, children: legends),
        ],
      ),
    );
  }

  Widget _buildListSection({
    required String title,
    required IconData icon,
    required Color headerBg,
    required Color headerFg,
    String? trailingHeader,
    required List<Widget> children,
    required String emptyText,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            color: headerBg,
            child: Row(
              children: [
                Icon(icon, size: 17, color: headerFg),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: headerFg,
                    ),
                  ),
                ),
                if (trailingHeader != null)
                  Text(
                    trailingHeader,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: headerFg,
                    ),
                  ),
              ],
            ),
          ),
          if (children.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                emptyText,
                style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              ),
            )
          else
            ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();
    final auth = context.read<AuthProvider>();

    final totalOverdue = _toInt(_data['totalOverdue']);
    final totalToday = _toInt(_data['totalToday']);
    final totalUpcoming = _toInt(_data['totalUpcoming']);

    final pendapatan = _toDouble(_data['pendapatanBulanIni']);
    final pengeluaran = _toDouble(_data['pengeluaranBulanIni']);
    final pembelian = _toDouble(_data['pembelianBulanIni']);
    final biaya = _toDouble(_data['biayaBulanIni']);
    final labaBersih = _toDouble(_data['labaBersih']);
    final totalKasBank = _toDouble(_data['totalKasBank']);
    final targetPenjualan = _toDouble(_data['targetPenjualan']) > 0
        ? _toDouble(_data['targetPenjualan'])
        : 250000000.0;
    final persentaseTarget =
        _toDouble(_data['persentaseTarget']).clamp(0.0, 100.0);
    final profitMargin = _toDouble(_data['profitMargin']);

    final piutangList = _toMapList(_data['piutangList']);
    final hutangList = _toMapList(_data['hutangList']);
    final lowStocks = _toMapList(_data['lowStocks']);
    final topProducts = _toMapList(_data['topProducts']);
    final topCustomers = _toMapList(_data['topCustomers']);
    final recentActivities = _toMapList(_data['recentActivities']);
    final rekeningDetails = _toMapList(_data['rekeningDetails']);

    // Expense Pie
    final hasExpense = pembelian > 0 || biaya > 0;
    final expenseSections = hasExpense
        ? [
            PieChartSectionData(
              value: pembelian,
              color: const Color(0xFFF97316),
              radius: 26,
              showTitle: false,
            ),
            PieChartSectionData(
              value: biaya,
              color: const Color(0xFFE11D48),
              radius: 26,
              showTitle: false,
            ),
          ]
        : [
            PieChartSectionData(
              value: 1,
              color: const Color(0xFFCBD5E1),
              radius: 26,
              showTitle: false,
            ),
          ];

    // Bank Pie
    final hasBank = rekeningDetails.isNotEmpty;
    final bankSections = hasBank
        ? List.generate(rekeningDetails.length, (i) {
            final bal = max(0.0, _toDouble(rekeningDetails[i]['balance']));
            return PieChartSectionData(
              value: bal > 0 ? bal : 0.01,
              color: _bankColors[i % _bankColors.length],
              radius: 26,
              showTitle: false,
            );
          })
        : [
            PieChartSectionData(
              value: 1,
              color: const Color(0xFFCBD5E1),
              radius: 26,
              showTitle: false,
            ),
          ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          lang.t('dash.title'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton(
            onPressed: () => lang.setLocale(lang.locale == 'id' ? 'en' : 'id'),
            child: Text(
              lang.locale.toUpperCase(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.red),
            onPressed: () => auth.logout(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchDashboard,
        child: _loading
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 10),
                    Text(
                      lang.t('dash.loading'),
                      style: const TextStyle(color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // 1. ALERT BANNERS
                  if (totalOverdue > 0)
                    _alertBanner(
                      title: lang.t('dash.alertOverdueTitle', {
                        'count': totalOverdue,
                      }),
                      subtitle: lang.t('dash.alertOverdueDesc'),
                      bg: const Color(0xFFFEF2F2),
                      border: const Color(0xFFFECACA),
                      fg: const Color(0xFFB91C1C),
                      icon: Icons.cancel_outlined,
                      onTap: () => _openAlertModal('overdue'),
                    ),
                  if (totalToday > 0)
                    _alertBanner(
                      title: lang.t('dash.alertTodayTitle', {
                        'count': totalToday,
                      }),
                      subtitle: lang.t('dash.alertTodayDesc'),
                      bg: const Color(0xFFFFF7ED),
                      border: const Color(0xFFFED7AA),
                      fg: const Color(0xFFC2410C),
                      icon: Icons.error_outline,
                      onTap: () => _openAlertModal('today'),
                    ),
                  if (totalUpcoming > 0)
                    _alertBanner(
                      title: lang.t('dash.alertUpcomingTitle', {
                        'count': totalUpcoming,
                      }),
                      subtitle: lang.t('dash.alertUpcomingDesc'),
                      bg: const Color(0xFFEFF6FF),
                      border: const Color(0xFFBFDBFE),
                      fg: const Color(0xFF1D4ED8),
                      icon: Icons.schedule,
                      onTap: () => _openAlertModal('upcoming'),
                    ),

                  // 2. TARGET PENJUALAN & PROFIT MARGIN
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              lang.t('dash.salesTarget').toUpperCase(),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            Text(
                              '${persentaseTarget.toStringAsFixed(0)}%',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF2563EB),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_rp(pendapatan)} / ${_rp(targetPenjualan)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: persentaseTarget / 100,
                            minHeight: 10,
                            backgroundColor: const Color(0xFFF1F5F9),
                            valueColor: const AlwaysStoppedAnimation(
                              Color(0xFF4F46E5),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF4F46E5), Color(0xFF1D4ED8)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lang.t('dash.netProfitMargin').toUpperCase(),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFE0E7FF),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              lang.t('dash.healthyRatio'),
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFFC7D2FE),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${profitMargin.toStringAsFixed(1)}%',
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 3. KPI GRID 2x2
                  Row(
                    children: [
                      Expanded(
                        child: _kpiCard(
                          lang.t('dash.revenue'),
                          _rp(pendapatan),
                          lang.t('dash.salesThisMonth'),
                          const Color(0xFF16A34A),
                          Icons.trending_up,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _kpiCard(
                          lang.t('dash.expense'),
                          _rp(pengeluaran),
                          lang.t('dash.purchaseAndOp'),
                          const Color(0xFFDC2626),
                          Icons.trending_down,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _kpiCard(
                          lang.t('dash.netProfit'),
                          _rp(labaBersih),
                          lang.t('dash.currentPeriod'),
                          labaBersih >= 0
                              ? const Color(0xFF2563EB)
                              : const Color(0xFFDC2626),
                          Icons.account_balance_wallet,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _kpiCard(
                          lang.t('dash.cashBank'),
                          _rp(totalKasBank),
                          lang.t('dash.activeLiquid'),
                          Colors.white,
                          Icons.account_balance,
                          dark: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // 4. GRAFIK ARUS KAS 6 BULAN
                  _buildCashFlowChart(lang),
                  const SizedBox(height: 14),

                  // 5. PIUTANG, HUTANG, STOK MENIPIS
                  _buildListSection(
                    title: lang.t('dash.receivables'),
                    icon: Icons.description_outlined,
                    headerBg: const Color(0xFFEFF6FF),
                    headerFg: const Color(0xFF1D4ED8),
                    trailingHeader: _rp(_data['totalPiutang']),
                    emptyText: lang.t('dash.noReceivables'),
                    children: piutangList.take(5).map((p) {
                      return ListTile(
                        dense: true,
                        title: Text(
                          p['contact_name']?.toString() ?? '-',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          '${p['reference_no'] ?? '-'} • ${lang.t('dash.dueLabel')} ${_formatShortDate(p['due_date']?.toString() ?? '', lang.locale)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Text(
                          _rp(p['total']),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  _buildListSection(
                    title: lang.t('dash.payables'),
                    icon: Icons.error_outline,
                    headerBg: const Color(0xFFFEF2F2),
                    headerFg: const Color(0xFFB91C1C),
                    trailingHeader: _rp(_data['totalHutang']),
                    emptyText: lang.t('dash.noPayables'),
                    children: hutangList.take(5).map((h) {
                      return ListTile(
                        dense: true,
                        title: Text(
                          h['contact_name']?.toString() ?? '-',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          '${h['reference_no'] ?? '-'} • ${lang.t('dash.dueLabel')} ${_formatShortDate(h['due_date']?.toString() ?? '', lang.locale)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Text(
                          _rp(h['total']),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  _buildListSection(
                    title: lang.t('dash.lowStockAlert'),
                    icon: Icons.warning_amber_rounded,
                    headerBg: const Color(0xFFFFFBEB),
                    headerFg: const Color(0xFFB45309),
                    emptyText: lang.t('dash.stockSafe'),
                    children: lowStocks.take(5).map((ls) {
                      return ListTile(
                        dense: true,
                        title: Text(
                          ls['name']?.toString() ?? '-',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          ls['sku']?.toString() ?? '-',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                          ),
                        ),
                        trailing: Text(
                          '${_toInt(ls['total_stock'])} ${lang.t('dash.remaining')}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            color: Color(0xFFE11D48),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  // 6. PRODUK TERLARIS, PELANGGAN TERBAIK, JURNAL TERBARU
                  _buildListSection(
                    title: lang.t('dash.topProducts'),
                    icon: Icons.emoji_events_outlined,
                    headerBg: const Color(0xFFF8FAFC),
                    headerFg: const Color(0xFF1E293B),
                    emptyText: lang.t('dash.noSalesData'),
                    children: List.generate(topProducts.length, (i) {
                      final tp = topProducts[i];
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 13,
                          backgroundColor: const Color(0xFFFEF3C7),
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                        title: Text(
                          tp['product_name']?.toString() ??
                              tp['product_sku']?.toString() ??
                              '-',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          'SKU: ${tp['product_sku'] ?? '-'}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Text(
                          '${_numFormat.format(_toInt(tp['total_qty']))} ${lang.t('dash.sold')}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),

                  _buildListSection(
                    title: lang.t('dash.topCustomers'),
                    icon: Icons.star_outline,
                    headerBg: const Color(0xFFF8FAFC),
                    headerFg: const Color(0xFF1E293B),
                    emptyText: lang.t('dash.noCustomerTx'),
                    children: topCustomers.map((tc) {
                      final cname = tc['contact_name']?.toString() ??
                          lang.t('dash.generalCustomer');
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 14,
                          backgroundColor: const Color(0xFFDBEAFE),
                          child: Text(
                            cname.isNotEmpty ? cname[0].toUpperCase() : 'U',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                        ),
                        title: Text(
                          cname,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        trailing: Text(
                          _rp(tc['total_spent']),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  _buildListSection(
                    title: lang.t('dash.journalHistory'),
                    icon: Icons.list_alt,
                    headerBg: const Color(0xFFF8FAFC),
                    headerFg: const Color(0xFF1E293B),
                    emptyText: lang.t('dash.noJournal'),
                    children: recentActivities.take(6).map((act) {
                      return ListTile(
                        dense: true,
                        title: Text(
                          act['description']?.toString() ?? '-',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        subtitle: Text(
                          '${act['reference_no'] ?? '-'} • ${_formatShortDate(act['date']?.toString() ?? '', lang.locale, withYear: true)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  // 7. DIAGRAM LINGKARAN (STRUKTUR PENGELUARAN & LIKUIDITAS BANK)
                  _buildDonutCard(
                    title: lang.t('dash.expenseStructure'),
                    iconColor: const Color(0xFFE11D48),
                    sections: expenseSections,
                    legends: hasExpense
                        ? [
                            _legendDot(
                              const Color(0xFFF97316),
                              '${lang.t('dash.poGoods')}: ${_rp(pembelian)}',
                            ),
                            _legendDot(
                              const Color(0xFFE11D48),
                              '${lang.t('dash.opExpense')}: ${_rp(biaya)}',
                            ),
                          ]
                        : [
                            _legendDot(
                              const Color(0xFFCBD5E1),
                              lang.t('dash.noExpenseMonth'),
                            ),
                          ],
                  ),
                  const SizedBox(height: 12),

                  _buildDonutCard(
                    title: lang.t('dash.bankLiquidity'),
                    iconColor: const Color(0xFF0D9488),
                    sections: bankSections,
                    legends: hasBank
                        ? List.generate(rekeningDetails.length, (i) {
                            final b = rekeningDetails[i];
                            return _legendDot(
                              _bankColors[i % _bankColors.length],
                              '${b['name']}: ${_rp(b['balance'])}',
                            );
                          })
                        : [
                            _legendDot(
                              const Color(0xFFCBD5E1),
                              lang.t('dash.noBalance'),
                            ),
                          ],
                  ),
                  const SizedBox(height: 20),
                ],
              ),
      ),
    );
  }
}