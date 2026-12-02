import 'package:flutter_test/flutter_test.dart';
import 'package:message_wall/api/moderation.dart';
void main() {
  test('filter', () {
    for (final c in ['你好', '今天天气真好', 'SB']) { expect(flagged(c), false, reason: c); }
    for (final c in ['傻逼', '傻 逼', '傻-比', '傻　比', 'fuck you', 'f.u.c.k', 'TMD', '垃圾人']) { expect(flagged(c), true, reason: c); }
  });
}
