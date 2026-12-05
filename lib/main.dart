import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Suivi moto',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF0F6E56), useMaterial3: true),
        darkTheme: ThemeData(
            colorSchemeSeed: const Color(0xFF0F6E56),
            useMaterial3: true,
            brightness: Brightness.dark),
        home: const Page(),
      );
}

class Page extends StatefulWidget {
  const Page({super.key});
  @override
  State<Page> createState() => _PageState();
}

class _PageState extends State<Page> {
  late final WebViewController c;

  @override
  void initState() {
    super.initState();
    c = WebViewController()..setJavaScriptMode(JavaScriptMode.unrestricted);
    final p = c.platform;
    if (p is AndroidWebViewController) {
      p.setOnJavaScriptAlertDialog((r) async {
        await _confirm(r.message, cancel: false);
      });
      p.setOnJavaScriptConfirmDialog((r) => _confirm(r.message));
      p.setOnJavaScriptTextInputDialog((r) => _prompt(r.message, r.defaultText ?? ''));
    }
    c.loadFlutterAsset('index.html');
  }

  Future<bool> _confirm(String msg, {bool cancel = true}) async =>
      (await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          content: Text(msg),
          actions: [
            if (cancel) TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('OK')),
          ],
        ),
      )) ??
      false;

  Future<String> _prompt(String msg, String def) async {
    final t = TextEditingController(text: def);
    final r = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(msg),
        content: TextField(controller: t, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, ''), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(d, t.text), child: const Text('OK')),
        ],
      ),
    );
    return r ?? '';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(child: WebViewWidget(controller: c)),
      );
}
