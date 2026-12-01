import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/prefs.dart';
import '../api/wall_api.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// 一面墙：便签流 + 底部发留言。
///
/// 每 3 秒拉一次最新留言（轮询）。课堂几十个人同时用，这个频率足够了。
class WallPage extends StatefulWidget {
  const WallPage({
    super.key,
    required this.pin,
    required this.prefs,
    required this.api,
    required this.onLeave,
    required this.onOpenProfile,
  });

  final String pin;
  final Prefs prefs;
  final WallApi api;
  final VoidCallback onLeave;
  final VoidCallback onOpenProfile;

  @override
  State<WallPage> createState() => _WallPageState();
}

class _WallPageState extends State<WallPage> {
  Wall? _wall;
  bool _loading = true;
  bool _sending = false;
  String _error = '';
  Timer? _timer;
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _refresh(quiet: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _refresh({bool quiet = false}) async {
    try {
      final wall = await widget.api.fetchWall(widget.pin);
      if (!mounted) return;
      setState(() {
        _wall = wall;
        _loading = false;
        _error = '';
      });
    } on WallException catch (e) {
      if (!mounted || quiet) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } on Exception {
      if (!mounted || quiet) return;
      setState(() {
        _loading = false;
        _error = '连不上服务器';
      });
    }
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _sending = true);
    try {
      final wall = await widget.api.postNote(
        pin: widget.pin,
        nick: widget.prefs.nick.isEmpty ? '同学' : widget.prefs.nick,
        text: text,
        color: widget.prefs.color,
      );
      _text.clear();
      if (!mounted) return;
      setState(() {
        _wall = wall;
        _sending = false;
      });
    } on WallException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.message;
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = '没发出去，再试一次';
      });
    }
  }

  Future<void> _like(Note note) async {
    try {
      final wall = await widget.api.like(pin: widget.pin, noteId: note.id);
      if (!mounted) return;
      setState(() => _wall = wall);
    } on Exception {
      // 点赞失败不打扰用户，下一轮轮询会纠正。
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = WallPalette.of(context);
    final wall = _wall;
    final notes = wall?.newestFirst ?? const <Note>[];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('留言墙', style: WallText.title.copyWith(color: p.ink)),
            Text(
              '墙号 ${widget.pin} · ${notes.length} 条',
              style: WallText.caption.copyWith(color: p.inkSoft),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '大屏',
            icon: const Icon(Icons.tv_outlined),
            onPressed: () => showBoardSheet(context, widget.api, widget.pin),
          ),
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.settings_outlined),
            onPressed: widget.onOpenProfile,
          ),
          IconButton(
            tooltip: '退出这面墙',
            icon: const Icon(Icons.logout_outlined),
            onPressed: widget.onLeave,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: ErrorNote(_error),
              ),
            Expanded(
              child: _loading
                  ? Center(child: CircularProgressIndicator(color: p.accent))
                  : notes.isEmpty
                      ? _empty()
                      : RefreshIndicator(
                          onRefresh: _refresh,
                          color: p.accent,
                          child: ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                            itemCount: notes.length,
                            separatorBuilder: (_, _) => gap12,
                            itemBuilder: (_, i) => NoteCard(note: notes[i], onLike: _like),
                          ),
                        ),
            ),
            _composer(),
          ],
        ),
      ),
    );
  }

  /// 空状态：墙上还空着，提醒用户发第一条。
  Widget _empty() {
    final p = WallPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: '空墙',
              child: Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(color: p.accentWash, shape: BoxShape.circle),
                child: Icon(Icons.push_pin_outlined, size: 40, color: p.accent),
              ),
            ),
            gap16,
            Text('还没人留言', style: WallText.headline.copyWith(color: p.ink)),
            gap8,
            Text('发第一条吧', style: WallText.callout.copyWith(color: p.inkSoft)),
          ],
        ),
      ),
    );
  }

  Widget _composer() {
    final p = WallPalette.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 12, 10 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: p.card,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _text,
              minLines: 1,
              maxLines: 3,
              maxLength: 300,
              textInputAction: TextInputAction.newline,
              style: WallText.body.copyWith(color: p.ink),
              decoration: InputDecoration(
                hintText: widget.prefs.nick.isEmpty ? '说点什么' : '以 ${widget.prefs.nick} 的身份留言',
                counterText: '',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _sending
              ? Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2, color: p.accent),
                  ),
                )
              : IconButton.filled(
                  onPressed: _send,
                  icon: const Icon(Icons.send_rounded),
                  tooltip: '发送',
                ),
        ],
      ),
    );
  }
}

/// 弹出"在电脑上打开大屏"的说明：网址 + 二维码。
void showBoardSheet(BuildContext context, WallApi api, String pin) {
  final url = api.boardUrl(pin);
  final p = WallPalette.of(context);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: p.card,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('投到大屏上', style: WallText.title.copyWith(color: p.ink)),
          gap8,
          const Lede('在电脑浏览器里打开下面这个网址，再投影出来，留言就会实时滚上去。'),
          gap16,
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.paper,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(
              url.toString(),
              style: WallText.callout.copyWith(color: p.ink),
            ),
          ),
          gap12,
          FilledButton.icon(
            onPressed: () async {
              // 复制网址：用系统剪贴板，不引入额外依赖。
              Clipboard.setData(ClipboardData(text: url.toString()));
              if (!ctx.mounted) return;
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(content: Text('网址已复制')),
              );
            },
            icon: const Icon(Icons.copy_outlined),
            label: const Text('复制网址'),
          ),
        ],
      ),
    ),
  );
}

/// 便签卡：左侧色条是留言者的颜色，右上角点赞。
class NoteCard extends StatelessWidget {
  const NoteCard({super.key, required this.note, required this.onLike});

  final Note note;
  final ValueChanged<Note> onLike;

  @override
  Widget build(BuildContext context) {
    final p = WallPalette.of(context);
    final liked = note.likes > 0;
    final tint = Color(note.color);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.line),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 6,
              margin: const EdgeInsets.only(right: 12, top: 2, bottom: 2),
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: tint,
                          shape: BoxShape.circle,
                        ),
                      ),
                      Text(
                        note.nick,
                        style: WallText.caption.copyWith(fontWeight: FontWeight.w600, color: p.inkSoft),
                      ),
                      const Spacer(),
                      Text(
                        _ago(note.at),
                        style: WallText.caption.copyWith(fontSize: 12, color: p.inkSoft),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(note.text, style: WallText.body.copyWith(color: p.ink, height: 1.5)),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => onLike(note),
                      icon: Icon(
                        liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        size: 18,
                        color: liked ? p.accent : p.inkSoft,
                      ),
                      label: Text(
                        liked ? '${note.likes}' : '赞',
                        style: WallText.caption.copyWith(color: liked ? p.accent : p.inkSoft),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _ago(int at) {
    final diff = DateTime.now().millisecondsSinceEpoch - at;
    final seconds = (diff / 1000).round();
    if (seconds < 60) return '$seconds 秒前';
    final minutes = (seconds / 60).round();
    if (minutes < 60) return '$minutes 分钟前';
    final hours = (minutes / 60).round();
    return '$hours 小时前';
  }
}
