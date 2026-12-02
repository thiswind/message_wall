import 'package:flutter/material.dart';

import '../api/prefs.dart';
import '../api/wall_api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'scan_page.dart';

/// 加入一面墙：扫码、输墙号，或者新建一面。
class JoinPage extends StatefulWidget {
  const JoinPage({
    super.key,
    required this.prefs,
    required this.api,
    required this.onJoined,
    required this.onPrefsChanged,
  });

  final Prefs prefs;
  final WallApi api;
  final ValueChanged<String> onJoined;
  final VoidCallback onPrefsChanged;

  @override
  State<JoinPage> createState() => _JoinPageState();
}

class _JoinPageState extends State<JoinPage> {
  final _pin = TextEditingController();
  bool _busy = false;
  String _error = '';

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _join(String raw) async {
    final pin = raw.replaceAll(RegExp(r'\D'), '');
    if (pin.length != 4) {
      setState(() => _error = '墙号是 4 位数字');
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await widget.api.fetchWall(pin);
      await widget.prefs.setLastPin(pin);
      if (!mounted) return;
      widget.onJoined(pin);
    } on WallException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } on Exception {
      if (!mounted) return;
      setState(() => _error = '连不上服务器，检查一下服务端地址');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final created = await widget.api.createWall();
      await widget.prefs.setLastPin(created.pin);
      // 管理口令只在建墙时发一次，记在这台手机上；"大屏"面板会用它拼出管理链接。
      if (created.adminKey.isNotEmpty) {
        await widget.prefs.setAdminKey(created.pin, created.adminKey);
      }
      if (!mounted) return;
      widget.onJoined(created.pin);
    } on WallException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } on Exception {
      if (!mounted) return;
      setState(() => _error = '连不上服务器，检查一下服务端地址');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 从二维码里取出墙号：支持整条网址，也支持裸的 4 位数字。
  static String? _pinFromCode(String code) {
    final digits = code.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 4) return digits;
    final m = RegExp(r'[?&]pin=(\d{4})').firstMatch(code);
    return m?.group(1);
  }

  @override
  Widget build(BuildContext context) {
    final p = WallPalette.of(context);
    final server = widget.prefs.serverUrl;
    return Scaffold(
      appBar: AppBar(
        title: Text('留言墙', style: WallText.title.copyWith(color: p.ink)),
        actions: [
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.settings_outlined),
            onPressed: widget.onPrefsChanged,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text('扫码加入，或者输入墙号', style: WallText.callout.copyWith(color: p.inkSoft)),
            gap16,
            if (server.isEmpty) _needServer() else _joinCard(),
            if (widget.prefs.lastPin.isNotEmpty && server.isNotEmpty) ...[
              gap16,
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _join(widget.prefs.lastPin),
                icon: const Icon(Icons.history_outlined),
                label: Text('回到上次的墙 ${widget.prefs.lastPin}'),
              ),
            ],
            if (_error.isNotEmpty) ...[
              gap16,
              ErrorNote(_error),
            ],
          ],
        ),
      ),
    );
  }

  Widget _needServer() {
    final p = WallPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: p.accentWash,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('先填服务端地址', style: WallText.headline.copyWith(color: p.ink)),
          gap8,
          Text(
            '这个 App 只负责扫码和发留言，留言存在服务器上。'
            '到设置页填上服务端地址，再回来加入。',
            style: WallText.callout.copyWith(color: p.inkSoft),
          ),
          gap16,
          FilledButton(onPressed: widget.onPrefsChanged, child: const Text('去设置')),
        ],
      ),
    );
  }

  Widget _joinCard() {
    final p = WallPalette.of(context);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _pin,
            keyboardType: TextInputType.number,
            maxLength: 4,
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600, letterSpacing: 8, color: p.ink),
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              counterText: '',
              hintText: '0000',
              hintStyle: TextStyle(color: p.line, letterSpacing: 8),
            ),
          ),
          gap16,
          FilledButton(
            onPressed: _busy ? null : () => _join(_pin.text),
            child: const Text('加入这面墙'),
          ),
          gap12,
          OutlinedButton.icon(
            onPressed: _busy ? null : _create,
            icon: const Icon(Icons.add_home_outlined),
            label: const Text('新建一面墙'),
          ),
          gap12,
          OutlinedButton.icon(
            onPressed: _busy ? null : _scan,
            icon: const Icon(Icons.qr_code_scanner_outlined),
            label: const Text('扫码加入'),
          ),
        ],
      ),
    );
  }

  Future<void> _scan() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const ScanPage()),
    );
    if (!mounted || code == null || code.isEmpty) return;
    final pin = _pinFromCode(code);
    if (pin == null) {
      setState(() => _error = '这个二维码不是留言墙的');
      return;
    }
    _pin.text = pin;
    await _join(pin);
  }
}
