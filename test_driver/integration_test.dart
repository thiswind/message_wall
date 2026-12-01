// flutter drive 的驱动文件。
// 用法：flutter drive --driver=test_driver/integration_test.dart \
//         --target=integration_test/walkthrough_test.dart -d <设备> --screenshot=<目录>
// 加上 --screenshot 后，测试里 takeScreenshot 的结果会以 <名字>.png 落到该目录。
import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver();
