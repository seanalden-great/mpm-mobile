// lib/screens/auth/register_screen.dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/providers/language_provider.dart';
import '../../core/services/api_service.dart';

class _RoleOption {
  final String value;
  final String label;
  const _RoleOption(this.value, this.label);
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  String _selectedRole = 'Admin';
  bool _isLoading = false;
  String? _errorMsg;
  String? _successMsg;

  static const List<_RoleOption> _roles = [
    _RoleOption('Admin', 'Admin (Pengelola Transaksi & Keuangan)'),
    _RoleOption('Direktur', 'Direktur (Pemantau & Laporan Penuh)'),
    _RoleOption('HEAD/SPV', 'HEAD/SPV (Supervisor & Pengawas Operasional)'),
    _RoleOption('Purchasing', 'Purchasing (Pengelola Pembelian & Supplier)'),
    _RoleOption('Gudang', 'Gudang (Pengelola Stok & Inventori)'),
    _RoleOption('Developer', 'Developer (Pengelola Sistem IT)'),
  ];

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    final lang = context.read<LanguageProvider>();
    setState(() {
      _isLoading = true;
      _errorMsg = null;
      _successMsg = null;
    });

    try {
      final res = await ApiService().dio.post(
        ApiConstants.register,
        data: {
          'full_name': _fullNameCtrl.text.trim(),
          'username': _usernameCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'password': _passwordCtrl.text,
          'role': _selectedRole,
        },
      );

      final message = (res.data is Map && res.data['message'] != null)
          ? res.data['message'].toString()
          : lang.t('register.successDefault');

      if (!mounted) return;
      setState(() => _successMsg = message);

      await Future.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;
      Navigator.pop(context, message);
    } on DioException catch (e) {
      final errMsg = (e.response?.data is Map && e.response?.data['error'] != null)
          ? e.response!.data['error'].toString()
          : lang.t('register.errDefault');
      if (mounted) setState(() => _errorMsg = errMsg);
    } catch (_) {
      if (mounted) setState(() => _errorMsg = lang.t('register.errDefault'));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
          child: Card(
            elevation: 6,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // HEADER
                Container(
                  width: double.infinity,
                  color: const Color(0xFF0F172A),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Text(
                        lang.t('app.title'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFEF4444),
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        lang.t('register.subtitle'),
                        style: const TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),

                // FORM
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          lang.t('register.heading'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 20),

                        if (_errorMsg != null)
                          Container(
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFFECACA)),
                            ),
                            child: Text(
                              _errorMsg!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFDC2626),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),

                        if (_successMsg != null)
                          Container(
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFBBF7D0)),
                            ),
                            child: Text(
                              _successMsg!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFF15803D),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),

                        // Nama Lengkap
                        TextFormField(
                          controller: _fullNameCtrl,
                          maxLength: 100,
                          decoration: InputDecoration(
                            labelText: lang.t('register.fullName'),
                            hintText: lang.t('register.fullNameHint'),
                            counterText: '',
                            prefixIcon: const Icon(Icons.credit_card_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? lang.t('register.errRequired')
                              : null,
                        ),
                        const SizedBox(height: 14),

                        // Username
                        TextFormField(
                          controller: _usernameCtrl,
                          maxLength: 50,
                          decoration: InputDecoration(
                            labelText: lang.t('register.username'),
                            hintText: lang.t('register.usernameHint'),
                            counterText: '',
                            prefixIcon: const Icon(Icons.person_outline),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? lang.t('register.errRequired')
                              : null,
                        ),
                        const SizedBox(height: 14),

                        // Email (Opsional)
                        TextFormField(
                          controller: _emailCtrl,
                          maxLength: 255,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: lang.t('register.email'),
                            hintText: lang.t('register.emailHint'),
                            counterText: '',
                            prefixIcon: const Icon(Icons.mail_outline),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (v) {
                            final val = v?.trim() ?? '';
                            if (val.isEmpty) return null;
                            if (!val.contains('@') || !val.contains('.')) {
                              return lang.t('register.errEmail');
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        // Password
                        TextFormField(
                          controller: _passwordCtrl,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: lang.t('register.password'),
                            hintText: lang.t('register.passwordHint'),
                            prefixIcon: const Icon(Icons.lock_outline),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (v) {
                            if (v == null || v.isEmpty) {
                              return lang.t('register.errRequired');
                            }
                            if (v.length < 6) {
                              return lang.t('register.errMinPass');
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        // Jabatan / Role
                        DropdownButtonFormField<String>(
                          value: _selectedRole,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: lang.t('register.role'),
                            prefixIcon: const Icon(Icons.work_outline),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          items: _roles
                              .map(
                                (r) => DropdownMenuItem(
                                  value: r.value,
                                  child: Text(
                                    r.label,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedRole = v);
                          },
                        ),
                        const SizedBox(height: 20),

                        // Tombol Submit
                        FilledButton(
                          onPressed: _isLoading ? null : _handleRegister,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  lang.t('register.submitBtn'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 18),

                        // Link kembali ke Login
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              lang.t('register.hasAccount'),
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF475569),
                              ),
                            ),
                            TextButton(
                              onPressed: _isLoading
                                  ? null
                                  : () => Navigator.pop(context),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              child: Text(
                                lang.t('register.loginLink'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF2563EB),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}