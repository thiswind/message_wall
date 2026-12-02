/// 发布前过滤（用户生成内容防护的第一道门）。
///
/// 服务端在入库前会再查一遍（`server/api/_lib.js` 的 `flagged()`），这里是客户端的前置检查，
/// 为的是让用户当场就知道"这条发不出去"，而不是等服务器拒绝。
///
/// 做法：去掉所有分隔符和空白后再比对，这样"傻 逼""傻-比""傻.比"这类插字符的变体也躲不过。
/// 词表按课堂场景挑的，不求全；重点是让这道门真实存在、能被验证。
library;

const List<String> _banned = [
  '傻逼', '傻比', '沙比', '煞笔', '傻屌', 'cnm', '操你', '草你', '艹你', '日你', '妈的', '他妈', 'tmd', 'nmsl',
  '去死', '死全家', '滚蛋', '废物', '垃圾人', '狗东西', '贱人', '婊子', '婊', '骚货', '骚b', '绿茶',
  'fuck', 'shit', 'bitch', 'asshole', 'cunt', 'dick', 'whore', 'slut', 'retard',
  '色情', '约炮', '裸聊', '黄片', 'av', '强奸', '轮奸',
  '毒品', '冰毒', '大麻', 'k粉', '摇头丸',
];

final RegExp _separators = RegExp(
  r"[\s\-\_.·,，。!！?？~`'" r'"*#@$%^&()+=\[\]{}<>|\\/:：;；]',
);

String _normalize(String s) => s.toLowerCase().replaceAll(_separators, '');

/// 命中敏感词返回 true。空字符串永远不命中。
bool flagged(String text) {
  final t = _normalize(text);
  if (t.isEmpty) return false;
  return _banned.any(t.contains);
}
