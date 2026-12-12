import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const MissAVViewerApp());
}

class MissAVViewerApp extends StatelessWidget {
  const MissAVViewerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MissAV Viewer',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: const Color(0xFFE91E63),
        scaffoldBackgroundColor: const Color(0xFF121212),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFE91E63),
          secondary: Color(0xFFFF4081),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E1E1E),
          elevation: 0,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _subtitleEnabled = true;
  String _currentUrl = 'https://missav123.com/ko/';
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _initWebView();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _subtitleEnabled = prefs.getBool('subtitle_enabled') ?? true;
    });
  }

  Future<void> _saveSubtitleSetting(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('subtitle_enabled', value);
  }

  void _initWebView() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF121212))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            setState(() => _progress = progress / 100);
          },
          onPageStarted: (url) {
            setState(() {
              _isLoading = true;
              _currentUrl = url;
            });
          },
          onPageFinished: (url) {
            setState(() => _isLoading = false);
            if (_subtitleEnabled) {
              _injectSubtitleHelper();
            }
          },
          onWebResourceError: (error) {
            debugPrint('WebView error: ${error.description}');
          },
        ),
      )
      ..loadRequest(Uri.parse(_currentUrl));
  }

  Future<void> _injectSubtitleHelper() async {
    const js = '''
      (function() {
        const tracks = document.querySelectorAll('track');
        let hasKorean = false;
        let hasEnglish = false;
        let hasChinese = false;

        tracks.forEach(track => {
          const srclang = (track.getAttribute('srclang') || '').toLowerCase();
          const label = (track.label || '').toLowerCase();
          if (srclang.includes('ko') || label.includes('korean') || label.includes('한국어')) hasKorean = true;
          if (srclang.includes('en') || label.includes('english')) hasEnglish = true;
          if (srclang.includes('zh') || label.includes('chinese') || label.includes('中文')) hasChinese = true;
        });

        const video = document.querySelector('video');
        if (video) {
          const status = document.createElement('div');
          status.id = 'subtitle-status';
          status.style.cssText = 'position:fixed;bottom:80px;left:50%;transform:translateX(-50%);background:rgba(0,0,0,0.8);color:#fff;padding:8px 16px;border-radius:20px;font-size:14px;z-index:9999;pointer-events:none;';
          if (hasKorean) {
            status.textContent = '🇰🇷 한국어 자막 감지됨';
          } else if (hasEnglish) {
            status.textContent = '🇺🇸 영어 자막 → 한국어 번역 가능';
          } else if (hasChinese) {
            status.textContent = '🇨🇳 중국어 자막 → 한국어 번역 가능';
          } else {
            status.textContent = '자막 검색 중...';
          }
          document.body.appendChild(status);
          setTimeout(() => status.remove(), 4000);
        }

        window.MissAVSubtitle = {
          searchExternal: function(videoId) {
            console.log('External subtitle search for:', videoId);
            return null;
          }
        };
      })();
    ''';
    try {
      await _controller.runJavaScript(js);
    } catch (e) {
      debugPrint('JS inject error: $e');
    }
  }

  void _goHome() {
    _controller.loadRequest(Uri.parse('https://missav123.com/ko/'));
  }

  void _reload() {
    _controller.reload();
  }

  void _goBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MissAV Viewer', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: Icon(_subtitleEnabled ? Icons.subtitles : Icons.subtitles_off),
            tooltip: '자막 자동 찾기',
            onPressed: () {
              setState(() => _subtitleEnabled = !_subtitleEnabled);
              _saveSubtitleSetting(_subtitleEnabled);
              if (_subtitleEnabled) _injectSubtitleHelper();
            },
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _reload),
          IconButton(icon: const Icon(Icons.home), onPressed: _goHome),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            LinearProgressIndicator(
              value: _progress > 0 ? _progress : null,
              backgroundColor: Colors.transparent,
              color: const Color(0xFFE91E63),
            ),
        ],
      ),
      bottomNavigationBar: BottomAppBar(
        color: const Color(0xFF1E1E1E),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(icon: const Icon(Icons.arrow_back), onPressed: _goBack),
            IconButton(icon: const Icon(Icons.arrow_forward), onPressed: () async {
              if (await _controller.canGoForward()) await _controller.goForward();
            }),
            Text(
              _subtitleEnabled ? '자막 ON' : '자막 OFF',
              style: TextStyle(
                color: _subtitleEnabled ? Colors.pinkAccent : Colors.grey,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
