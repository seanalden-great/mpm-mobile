// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import '../../core/providers/language_provider.dart';

// class ProfileScreen extends StatelessWidget {
//   const ProfileScreen({super.key});

//   @override
//   Widget build(BuildContext context) {
//     final lang = context.watch<LanguageProvider>();
//     return Scaffold(
//       appBar: AppBar(title: Text(lang.t('menu.profile'))),
//       body: const Center(child: Text('User Profile')),
//     );
//   }
// }

// lib/screens/profile/profile_screen.dart
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/api_constants.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/language_provider.dart';
import '../../core/services/api_service.dart';

typedef JsonMap = Map<String, dynamic>;

class LoginActivityLog {
  final int id;
  final String ipAddress;
  final String userAgent;
  final String createdAt;

  LoginActivityLog({
    required this.id,
    required this.ipAddress,
    required this.userAgent,
    required this.createdAt,
  });

  factory LoginActivityLog.fromJson(JsonMap json) {
    return LoginActivityLog(
      id: (json['id'] is num)
          ? (json['id'] as num).toInt()
          : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      ipAddress: json['ip_address']?.toString() ?? '-',
      userAgent: json['user_agent']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _loading = true;
  bool _saving = false;

  String _role = 'Staff';
  bool _emailNotifications = true;
  List<String> _validationErrors = [];
  List<LoginActivityLog> _loginLogs = [];

  final _fullNameCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _passwordConfirmCtrl = TextEditingController();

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchProfile());
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _passwordConfirmCtrl.dispose();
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

  String _formatDateTimeWIB(String isoString, String locale) {
    if (isoString.isEmpty) return '-';
    final parsed = DateTime.tryParse(isoString);
    if (parsed == null) return isoString;
    // Konversi ke UTC+7 (WIB)
    final wib = parsed.toUtc().add(const Duration(hours: 7));
    final months = locale == 'id' ? _monthsId : _monthsEn;
    final pad = (int n) => n.toString().padLeft(2, '0');
    return '${pad(wib.day)} ${months[wib.month - 1]} ${wib.year} '
        '${pad(wib.hour)}:${pad(wib.minute)} WIB';
  }

  bool _isMobileUserAgent(String ua) {
    final lower = ua.toLowerCase();
    return lower.contains('mobile') ||
        lower.contains('android') ||
        lower.contains('iphone') ||
        lower.contains('dart');
  }

  Future<void> _fetchProfile() async {
    final lang = context.read<LanguageProvider>();
    setState(() => _loading = true);

    try {
      final res = await ApiService().dio.get(ApiConstants.profile);
      final data = res.data is Map ? JsonMap.from(res.data as Map) : <String, dynamic>{};

      if (data['user'] is Map) {
        final u = JsonMap.from(data['user'] as Map);
        _role = u['role']?.toString() ?? 'Staff';
        _fullNameCtrl.text = u['full_name']?.toString() ?? '';
        _nameCtrl.text = u['name']?.toString() ?? '';
        _phoneCtrl.text = u['phone']?.toString() ?? '';
        _emailCtrl.text = u['email']?.toString() ?? '';
        _usernameCtrl.text = u['username']?.toString() ?? '';
        _emailNotifications = u['email_notifications'] != null
            ? u['email_notifications'] == true
            : true;
      }

      final rawLogs = data['login_logs'];
      final parsedLogs = rawLogs is List
          ? rawLogs
              .where((e) => e is Map)
              .map((e) => LoginActivityLog.fromJson(JsonMap.from(e as Map)))
              .toList()
          : <LoginActivityLog>[];

      if (!mounted) return;
      setState(() {
        _loginLogs = parsedLogs;
      });
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data['error'] ?? lang.t('profile.errLoad'))
          : lang.t('profile.errLoad');
      _showSnack(msg.toString(), isError: true);
    } catch (_) {
      _showSnack(lang.t('profile.errLoad'), isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleSubmit() async {
    final lang = context.read<LanguageProvider>();
    final errs = <String>[];

    if (_nameCtrl.text.trim().isEmpty) {
      errs.add(lang.t('profile.errDisplayNameRequired'));
    }
    if (_usernameCtrl.text.trim().isEmpty) {
      errs.add(lang.t('profile.errUsernameRequired'));
    }
    if (_passwordCtrl.text.isNotEmpty) {
      if (_passwordCtrl.text.length < 6) {
        errs.add(lang.t('profile.errPassMin'));
      }
      if (_passwordCtrl.text != _passwordConfirmCtrl.text) {
        errs.add(lang.t('profile.errPassMismatch'));
      }
    }

    if (errs.isNotEmpty) {
      setState(() => _validationErrors = errs);
      return;
    }

    setState(() {
      _validationErrors = [];
      _saving = true;
    });

    try {
      final res = await ApiService().dio.put(
        ApiConstants.profile,
        data: {
          'full_name': _fullNameCtrl.text.trim(),
          'name': _nameCtrl.text.trim(),
          'username': _usernameCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'email_notifications': _emailNotifications,
          'password': _passwordCtrl.text,
          'password_confirmation': _passwordConfirmCtrl.text,
        },
      );

      final data = res.data is Map ? JsonMap.from(res.data as Map) : <String, dynamic>{};
      final prefs = await SharedPreferences.getInstance();
      if (data['token'] != null && data['token'].toString().isNotEmpty) {
        await prefs.setString('token', data['token'].toString());
      }
      if (data['user'] is Map) {
        await prefs.setString('user', jsonEncode(data['user']));
      }

      if (!mounted) return;
      await context.read<AuthProvider>().init();

      _passwordCtrl.clear();
      _passwordConfirmCtrl.clear();

      _showSnack(
        data['message']?.toString() ?? lang.t('profile.successUpdate'),
      );
      setState(() {});
    } on DioException catch (e) {
      final errData = e.response?.data;
      final serverErrs = <String>[];

      if (errData is Map) {
        if (errData['errors'] is List && (errData['errors'] as List).isNotEmpty) {
          serverErrs.addAll(
            (errData['errors'] as List).map((x) => x.toString()),
          );
        } else if (errData['error'] != null) {
          serverErrs.add(errData['error'].toString());
        }
      }

      if (serverErrs.isEmpty) {
        serverErrs.add(lang.t('profile.errUpdateGeneric'));
      }

      if (mounted) {
        setState(() => _validationErrors = serverErrs);
      }
      _showSnack(serverErrs.first, isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _sectionHeader(String title, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: const Color(0xFF475569)),
                const SizedBox(width: 6),
              ],
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
            ],
          ),
          const Divider(height: 12),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();
    final auth = context.read<AuthProvider>();

    final displayName = _fullNameCtrl.text.trim().isNotEmpty
        ? _fullNameCtrl.text.trim()
        : (_nameCtrl.text.trim().isNotEmpty
            ? _nameCtrl.text.trim()
            : (_usernameCtrl.text.trim().isNotEmpty
                ? _usernameCtrl.text.trim()
                : 'User'));
    final avatarInitial = displayName.substring(0, 1).toUpperCase();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.person_outline, color: Color(0xFF2563EB), size: 22),
            const SizedBox(width: 8),
            Text(
              lang.t('profile.title'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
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
            tooltip: lang.t('menu.logout'),
            icon: const Icon(Icons.logout, color: Color(0xFFDC2626)),
            onPressed: () => auth.logout(),
          ),
        ],
      ),
      body: _loading
          ? Center(
              child: Text(
                lang.t('profile.loading'),
                style: const TextStyle(color: Color(0xFF64748B)),
              ),
            )
          : RefreshIndicator(
              onRefresh: _fetchProfile,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // HEADER IDENTITAS AVATAR
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: const Color(0xFF2563EB),
                            child: Text(
                              avatarInitial,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayName,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$_role / ${_usernameCtrl.text}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // INFORMASI PERSONAL
                    _sectionHeader(lang.t('profile.personalInfo')),
                    TextField(
                      controller: _fullNameCtrl,
                      decoration: InputDecoration(
                        labelText: lang.t('profile.fullNameLabel'),
                        filled: true,
                        fillColor: Colors.white,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        labelText: lang.t('profile.displayNameLabel'),
                        filled: true,
                        fillColor: Colors.white,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: lang.t('profile.phoneLabel'),
                        hintText: '08...',
                        filled: true,
                        fillColor: Colors.white,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: lang.t('profile.emailLabel'),
                        hintText: lang.t('profile.emailPlaceholder'),
                        filled: true,
                        fillColor: Colors.white,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),

                    // KREDENSIAL & KEAMANAN
                    _sectionHeader(lang.t('profile.credentialsTitle')),
                    TextField(
                      controller: _usernameCtrl,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        labelText: lang.t('profile.usernameLabel'),
                        filled: true,
                        fillColor: const Color(0xFFF1F5F9),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),

                    // PREFERENSI SISTEM
                    _sectionHeader(lang.t('profile.preferencesTitle')),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: SwitchListTile(
                        value: _emailNotifications,
                        activeColor: const Color(0xFF2563EB),
                        onChanged: (v) =>
                            setState(() => _emailNotifications = v),
                        title: Row(
                          children: [
                            const Icon(
                              Icons.mail_outline,
                              size: 18,
                              color: Color(0xFF2563EB),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                lang.t('profile.emailNotifTitle'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            lang.t('profile.emailNotifDesc'),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // GANTI KATA SANDI
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEFCE8),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFEF08A)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                size: 18,
                                color: Color(0xFF854D0E),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  lang.t('profile.changePassTitle'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF854D0E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _passwordCtrl,
                            obscureText: true,
                            decoration: InputDecoration(
                              hintText: lang.t('profile.newPassPlaceholder'),
                              filled: true,
                              fillColor: Colors.white,
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _passwordConfirmCtrl,
                            obscureText: true,
                            decoration: InputDecoration(
                              hintText:
                                  lang.t('profile.confirmPassPlaceholder'),
                              filled: true,
                              fillColor: Colors.white,
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // VALIDATION ERRORS
                    if (_validationErrors.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: _validationErrors
                              .map(
                                (err) => Padding(
                                  padding: const EdgeInsets.only(bottom: 2),
                                  child: Text(
                                    '• $err',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFFB91C1C),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    // TOMBOL SIMPAN
                    FilledButton.icon(
                      onPressed: _saving ? null : _handleSubmit,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_outlined),
                      label: Text(
                        _saving
                            ? lang.t('profile.saving')
                            : lang.t('profile.saveBtn'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),

                    // RIWAYAT AKTIVITAS LOGIN
                    _sectionHeader(
                      lang.t('profile.loginHistoryTitle'),
                      icon: Icons.history,
                    ),
                    if (_loginLogs.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Text(
                          lang.t('profile.emptyLogs'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      )
                    else
                      ..._loginLogs.map((log) {
                        final isMobile = _isMobileUserAgent(log.userAgent);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                isMobile
                                    ? Icons.smartphone
                                    : Icons.desktop_windows_outlined,
                                size: 20,
                                color: isMobile
                                    ? const Color(0xFF2563EB)
                                    : const Color(0xFF64748B),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _formatDateTimeWIB(
                                            log.createdAt,
                                            lang.locale,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF1E293B),
                                          ),
                                        ),
                                        Text(
                                          log.ipAddress,
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 11,
                                            color: Color(0xFF475569),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      log.userAgent.isNotEmpty
                                          ? log.userAgent
                                          : lang.t('profile.unknownDevice'),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),

                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 14,
                          color: Color(0xFF2563EB),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            lang.t('profile.securityNote'),
                            style: const TextStyle(
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }
}