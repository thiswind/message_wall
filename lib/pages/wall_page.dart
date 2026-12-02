import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/moderation.dart';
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
    // 发布前过滤：客户端先查一遍，服务端入库前还会再查一遍。
    if (flagged(text)) {
      setState(() => _error = '这条留言发不出去，换一种说法试试');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _sending = true);
    try {
      final wall = await widget.api.postNote(
        pin: widget.pin,
        uid: widget.prefs.uid,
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

  /// 举报一条留言：服务端累计 3 次举报会自动隐藏它。
  Future<void> _report(Note note) async {
    try {
      final wall = await widget.api.report(pin: widget.pin, noteId: note.id, uid: widget.prefs.uid);
      if (!mounted) return;
      setState(() => _wall = wall);
      _toast('已举报。同一面墙累计 3 次举报，这条留言会自动隐藏');
    } on Exception {
      _toast('没举报成功，稍后再试');
    }
  }

  /// 屏蔽这个人：这台手机上不再显示他的任何留言（只影响自己，别人看不见）。
  Future<void> _block(Note note) async {
    if (note.uid.isEmpty) return;
    await widget.prefs.block(note.uid);
    if (!mounted) return;
    setState(() {});
    _toast('已屏蔽此人');
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _noteMenu(Note note) {
    final p = WallPalette.of(context);
    final mine = note.uid.isNotEmpty && note.uid == widget.prefs.uid;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: p.card,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(
                note.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: WallText.callout.copyWith(color: p.inkSoft),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: Text('举报这条留言', style: WallText.body.copyWith(color: p.ink)),
              onTap: () {
                Navigator.of(ctx).pop();
                _report(note);
              },
            ),
            if (!mine)
              ListTile(
                leading: const Icon(Icons.visibility_off_outlined),
                title: Text('屏蔽此人', style: WallText.body.copyWith(color: p.ink)),
                subtitle: Text('这台手机上不再显示他的留言', style: WallText.caption.copyWith(color: p.inkSoft)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _block(note);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = WallPalette.of(context);
    final wall = _wall;
    final blocked = widget.prefs.blocked.toSet();
    // 被我屏蔽的人的留言，这台手机上不显示。
    final notes = (wall?.newestFirst ?? const <Note>[]).where((n) => !blocked.contains(n.uid)).toList();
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
            onPressed: () => showBoardSheet(context, widget.api, widget.pin, widget.prefs.adminKeyFor(widget.pin)),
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
                            itemBuilder: (_, i) => NoteCard(
                              note: notes[i],
                              onLike: _like,
                              onLongPress: () => _noteMenu(notes[i]),
                              mine: notes[i].uid.isNotEmpty && notes[i].uid == widget.prefs.uid,
                            ),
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
/// 这台手机要是建过这面墙（有管理口令），就多给一条管理链接。
void showBoardSheet(BuildContext context, WallApi api, String pin, [String adminKey = '']) {
  final url = api.boardUrl(pin);
  final admin = adminKey.isEmpty ? null : api.adminUrl(pin, adminKey);
  final p = WallPalette.of(context);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: p.card,
    builder: (ctx) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('投到大屏上', style: WallText.title.copyWith(color: p.ink)),
          gap8,
          const Lede('在电脑浏览器里打开下面这个网址，再投影出来，留言就会实时滚上去。'),
          gap16,
          _linkBox(p, url.toString()),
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
          if (admin != null) ...[
            gap24,
            Text('管理面板', style: WallText.headline.copyWith(color: p.ink)),
            gap8,
            const Lede('这面墙是这台手机建的。管理链接能看见被举报的留言并删除它们——口令就在链接里，别外传。'),
            gap12,
            _linkBox(p, admin.toString()),
            gap12,
            OutlinedButton.icon(
              onPressed: () async {
                Clipboard.setData(ClipboardData(text: admin.toString()));
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('管理链接已复制')),
                );
              },
              icon: const Icon(Icons.admin_panel_settings_outlined),
              label: const Text('复制管理链接'),
            ),
          ],
        ],
      ),
    ),
  );
}

Widget _linkBox(WallPalette p, String text) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.paper,
        borderRadius: BorderRadius.circular(12),
      ),
      child: SelectableText(text, style: WallText.callout.copyWith(color: p.ink)),
    );

/// 便签卡：左侧色条是留言者的颜色，右上角点赞；长按出"举报 / 屏蔽"菜单。
class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.note,
    required this.onLike,
    required this.onLongPress,
    this.mine = false,
  });

  final Note note;
  final ValueChanged<Note> onLike;
  final VoidCallback onLongPress;

  /// 这条是不是我自己发的（自己发的没有"屏蔽此人"）。
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final p = WallPalette.of(context);
    final liked = note.likes > 0;
    final tint = Color(note.color);
    return GestureDetector(
      onLongPress: onLongPress,
      child: Container(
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
                        if (mine) ...[
                          const SizedBox(width: 6),
                          Text('（我）', style: WallText.caption.copyWith(color: p.inkSoft)),
                        ],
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
