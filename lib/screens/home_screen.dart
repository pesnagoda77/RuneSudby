import 'dart:async';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../data/runes.dart';
import '../models/rune.dart';
import '../services/rune_service.dart';
import '../services/billing_service.dart';
import 'collection_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  final RuneService _service = RuneService();
  final BillingService _billing = BillingService();
  Rune? _todayRune;
  bool _isDrawing = false;
  bool _isDark = false;
  bool _isPremium = false;

  late AnimationController _animController;
  late Animation<double> _fadeIn;
  late Animation<Offset> _slideUp;
  StreamSubscription<bool>? _premiumSub;

  static const _lightBg = Color(0xFFF9F0F5);
  static const _lightAccent = Color(0xFFE8A0BF);
  static const _lightCard = Colors.white;
  static const _lightText = Color(0xFF3D2C3A);
  static const _lightTextMid = Color(0xFF8E7F8A);
  static const _darkBg = Color(0xFF0D0D1A);
  static const _darkAccent = Color(0xFFFFD700);
  static const _darkCard = Color(0xFF1A1A2E);
  static const _darkText = Colors.white;
  static const _darkTextMid = Color(0xFF8888AA);

  Color get _bg => _isDark ? _darkBg : _lightBg;
  Color get _accent => _isDark ? _darkAccent : _lightAccent;
  Color get _card => _isDark ? _darkCard : _lightCard;
  Color get _text => _isDark ? _darkText : _lightText;
  Color get _textMid => _isDark ? _darkTextMid : _lightTextMid;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(duration: const Duration(milliseconds: 700), vsync: this);
    _fadeIn = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _slideUp = Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic));
    _isPremium = _billing.isPremium;
    _premiumSub = _billing.premiumStream.listen((premium) {
      if (mounted) setState(() => _isPremium = premium);
    });
    _loadLastRune();
  }

  @override
  void dispose() {
    _premiumSub?.cancel();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _loadLastRune() async {
    await _service.init();
    final last = _service.getLastRune();
    if (last != null && mounted) {
      setState(() => _todayRune = last);
      _animController.forward();
    }
  }

  Future<void> _drawRune() async {
    if (_service.isLimited) {
      _showLimitDialog();
      return;
    }
    setState(() => _isDrawing = true);
    await Future.delayed(const Duration(milliseconds: 900));
    final rune = await _service.drawRune();
    if (!mounted) return;
    setState(() {
      _todayRune = rune;
      _isDrawing = false;
    });
    _animController.reset();
    _animController.forward();
  }

  void _showLimitDialog() {
    final products = _billing.products;
    final dailyProduct = products.firstWhere(
      (p) => p.id == 'rune_premium_daily',
      orElse: () => null as ProductDetails,
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: _card,
        title: Row(children: [
          Icon(Icons.diamond, color: _accent, size: 24),
          const SizedBox(width: 10),
          Text('Руна уже выпала', style: TextStyle(fontSize: 18, color: _text)),
        ]),
        content: Text('Сегодня ты уже получила свою руну.\nХочешь больше? Открой безлимит.',
            style: TextStyle(color: _textMid, height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Позже', style: TextStyle(color: _textMid)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _billing.restorePurchases();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Проверяем покупки...', style: TextStyle(color: _text))),
              );
            },
            child: Text('Восстановить', style: TextStyle(color: _textMid)),
          ),
          if (dailyProduct != null)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _billing.buyPremium('rune_premium_daily');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: _isDark ? _darkBg : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(dailyProduct.price,
                style: TextStyle(fontWeight: FontWeight.bold, color: _isDark ? _darkBg : Colors.white)),
            ),
        ],
      ),
    );
  }

  Color _elementColor(String element) {
    switch (element) {
      case 'огонь': return const Color(0xFFE57373);
      case 'вода': return const Color(0xFF64B5F6);
      case 'воздух': return const Color(0xFF81D4FA);
      case 'земля': return const Color(0xFF81C784);
      default: return const Color(0xFFCE93D8);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(children: [
          _buildHeader(),
          Expanded(
            child: _todayRune == null ? _buildEmptyState() : _buildRuneContent(),
          ),
          if (_todayRune != null) _buildBottomBar(),
          const SizedBox(height: 6),
        ]),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 10, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('МОЯ РУНА',
                style: TextStyle(color: _textMid.withOpacity(0.6), fontSize: 11,
                    fontWeight: FontWeight.w600, letterSpacing: 3)),
            Text('${_service.collectedCount}/${_service.totalCount}',
                style: TextStyle(color: _textMid.withOpacity(0.5), fontSize: 12)),
          ]),
          Row(children: [
            IconButton(
              icon: Icon(_isDark ? Icons.light_mode : Icons.dark_mode,
                  color: _accent.withOpacity(0.7), size: 20),
              onPressed: () => setState(() => _isDark = !_isDark),
            ),
            IconButton(
              icon: Icon(Icons.grid_view_rounded, color: _accent.withOpacity(0.7), size: 20),
              onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const CollectionScreen())),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 80, height: 80,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [_accent.withOpacity(0.25), _accent.withOpacity(0.0)]),
          ),
          child: Icon(Icons.auto_fix_high, size: 40, color: _accent),
        ),
        const SizedBox(height: 16),
        Text('Руна дня', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: _text, letterSpacing: 2)),
        const SizedBox(height: 4),
        Text('Получи своё предсказание на сегодня', style: TextStyle(fontSize: 14, color: _textMid)),
        const SizedBox(height: 28),
        _buildDrawButton(),
      ],
    ));
  }

  Widget _buildRuneContent() {
    final rune = _todayRune!;
    final elemColor = _elementColor(rune.element);
    final isUltraRare = rune.id == 'dagaz';

    return FadeTransition(
      opacity: _fadeIn,
      child: SlideTransition(
        position: _slideUp,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: [
            Expanded(flex: 5, child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(rune.imagePath, fit: BoxFit.cover),
                  Container(decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black.withOpacity(0.05), Colors.black.withOpacity(0.35)],
                    ),
                  )),
                  if (isUltraRare)
                    Positioned(top: 8, right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _accent.withOpacity(0.8),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text('✦ РЕДКАЯ',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold,
                              color: _isDark ? _darkBg : Colors.white)),
                      )),
                  Center(
                    child: Container(
                      width: 60, height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withOpacity(0.35),
                        boxShadow: [BoxShadow(color: const Color(0xFFFFD700).withOpacity(0.4), blurRadius: 16, spreadRadius: 2)],
                      ),
                      child: Center(
                        child: Text(rune.symbol,
                          style: TextStyle(
                            fontSize: 34,
                            color: const Color(0xFFFFD700),
                            fontWeight: FontWeight.w300,
                            shadows: [Shadow(color: const Color(0xFFFFD700), blurRadius: 8)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )),
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: elemColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(rune.element.toUpperCase(),
                  style: TextStyle(color: elemColor, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 1.5)),
              ),
              const SizedBox(width: 8),
              Text(rune.name, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _text, letterSpacing: 1)),
            ]),
            const SizedBox(height: 1),
            Text(rune.title, style: TextStyle(fontSize: 12, color: _textMid.withOpacity(0.7), fontStyle: FontStyle.italic)),
            const SizedBox(height: 6),
            Expanded(flex: 2, child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: _card,
                borderRadius: BorderRadius.circular(14),
                boxShadow: _isDark ? null : [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))],
                border: _isDark ? Border.all(color: Colors.white.withOpacity(0.06)) : null,
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(rune.description, style: TextStyle(fontSize: 14, color: _text, height: 1.45),
                    textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 8),
                Container(height: 1, color: _accent.withOpacity(0.2)),
                const SizedBox(height: 8),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.only(top: 2),
                    child: Icon(Icons.wb_twilight, size: 14, color: _accent)),
                  const SizedBox(width: 6),
                  Expanded(child: Text(rune.advice, style: TextStyle(fontSize: 14, color: _text, height: 1.45),
                      textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis)),
                ]),
              ]),
            )),
          ]),
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    if (_isPremium) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.diamond, size: 14, color: _accent.withOpacity(0.7)),
          const SizedBox(width: 6),
          Text('1 руна в день · Премиум доступен',
              style: TextStyle(fontSize: 12, color: _textMid)),
        ]),
        const SizedBox(height: 6),
        _buildDrawButton(),
      ]),
    );
  }

  Widget _buildDrawButton() {
    return SizedBox(
      width: double.infinity,
      height: 44,
      child: ElevatedButton(
        onPressed: _isDrawing ? null : _drawRune,
        style: ElevatedButton.styleFrom(
          backgroundColor: _accent,
          foregroundColor: _isDark ? _darkBg : Colors.white,
          disabledBackgroundColor: _isDark ? const Color(0xFF3A3A55) : const Color(0xFFE0D0D8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 0,
        ),
        child: _isDrawing
            ? SizedBox(width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: _isDark ? _darkBg : Colors.white))
            : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.auto_fix_high, size: 16),
                const SizedBox(width: 6),
                Text('ПОЛУЧИТЬ РУНУ',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 2,
                      color: _isDark ? _darkBg : Colors.white)),
              ]),
      ),
    );
  }
}
