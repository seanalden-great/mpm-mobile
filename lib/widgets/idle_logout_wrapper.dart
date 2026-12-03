// lib/widgets/idle_logout_wrapper.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/providers/auth_provider.dart';

class IdleLogoutWrapper extends StatefulWidget {
  final Widget child;
  final Duration timeout;
  final VoidCallback? onTimeout;

  const IdleLogoutWrapper({
    super.key,
    required this.child,
    this.timeout = const Duration(minutes: 15), // Default 15 menit
    this.onTimeout,
  });

  @override
  State<IdleLogoutWrapper> createState() => _IdleLogoutWrapperState();
}

class _IdleLogoutWrapperState extends State<IdleLogoutWrapper>
    with WidgetsBindingObserver {
  static const String _lastActiveKey = 'mpm_last_active_ms';

  Timer? _idleTimer;
  DateTime _lastRecorded = DateTime.now();
  bool _isLoggingOut = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkExpiredOrStart();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _idleTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // Simpan timestamp terakhir saat aplikasi ke background / layar mati
      _saveLastActiveNow();
    } else if (state == AppLifecycleState.resumed) {
      // Cek apakah selama di background sudah melewati batas idle
      _checkExpiredOrStart();
    }
  }

  Future<void> _saveLastActiveNow() async {
    final now = DateTime.now();
    _lastRecorded = now;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastActiveKey, now.millisecondsSinceEpoch);
  }

  Future<void> _checkExpiredOrStart() async {
    final prefs = await SharedPreferences.getInstance();
    final savedMs = prefs.getInt(_lastActiveKey);

    if (savedMs != null) {
      final elapsed = DateTime.now().millisecondsSinceEpoch - savedMs;
      if (elapsed >= widget.timeout.inMilliseconds) {
        await _handleIdleTimeout();
        return;
      }
      final remainingMs = widget.timeout.inMilliseconds - elapsed;
      _startTimer(Duration(milliseconds: remainingMs));
      return;
    }

    await _saveLastActiveNow();
    _startTimer(widget.timeout);
  }

  void _startTimer(Duration duration) {
    _idleTimer?.cancel();
    _idleTimer = Timer(duration, () {
      _handleIdleTimeout();
    });
  }

  void _onUserInteraction() {
    if (_isLoggingOut) return;
    final now = DateTime.now();
    // Throttle 2 detik agar tidak sering menulis ke SharedPreferences saat scroll
    if (now.difference(_lastRecorded).inSeconds >= 2) {
      _saveLastActiveNow();
    }
    _startTimer(widget.timeout);
  }

  Future<void> _handleIdleTimeout() async {
    if (_isLoggingOut || !mounted) return;
    _isLoggingOut = true;
    _idleTimer?.cancel();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_lastActiveKey);

    if (!mounted) return;
    await context.read<AuthProvider>().logout();
    widget.onTimeout?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _onUserInteraction(),
      onPointerMove: (_) => _onUserInteraction(),
      onPointerUp: (_) => _onUserInteraction(),
      child: widget.child,
    );
  }
}