import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// 测试注入点：集成测试把 [overrideClient] 设成一个 MockClient，
/// 页面里所有接口请求就都走它，不打真实网络。正常使用时为空，走真实网络。
@visibleForTesting
http.Client? overrideClient;

/// 页面构造接口客户端时统一从这里拿 [http.Client]。
/// 没有注入就新建一个真实的；注入了就把同一个实例交给调用方（调用方照常 dispose）。
http.Client makeClient() => overrideClient ?? http.Client();
