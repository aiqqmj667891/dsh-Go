import 'dart:async';
import 'dart:convert';

import 'package:dsh_client/dsh_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../share_code/guest_fs.dart';
import '../state/connection_state.dart';
import '../ui/settings/settings_screen.dart';

/// The dedicated "her" chat. It opens the session that dsh-perch owns and
/// talks to it through the ordinary DSH prompt path, so the companion room's
/// own memory and session creation do not get involved.
class HerChatPage extends ConsumerStatefulWidget {
  const HerChatPage({super.key});

  @override
  ConsumerState<HerChatPage> createState() => _HerChatPageState();
}

class _HerChatPageState extends ConsumerState<HerChatPage> {
  final _transcript = ChatTranscript();
  final _input = TextEditingController();
  final _scroll = ScrollController();

  DshClient? _client;
  StreamSubscription? _watch;
  String? _sessionId;
  String? _error;
  bool _starting = false;
  bool _attempted = false;
  int _attempts = 0;
  Timer? _retry;
  bool _ready = false;
  int _lastCount = -1;

  @override
  void dispose() {
    _retry?.cancel();
    _watch?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _start(DshClient client) async {
    if (_starting || _client != null) return;
    _starting = true;
    try {
      final guest = await GuestFs.local();
      final file = guest?.file('/root/.dsh-perch/home.json');
      if (file == null || !file.existsSync()) {
        _retryStart();
        return;
      }
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map) throw StateError('她的会话文件损坏了');
      final sessionId = decoded['sessionId'];
      if (sessionId is! String || sessionId.isEmpty) throw StateError('她的会话不存在');
      if (decoded['status'] == 'archived') throw StateError('她的会话被收起来了');

      _client = client;
      _sessionId = sessionId;
      _watch = client.watch(sessionId).listen((event) {
        if (!mounted) return;
        if (_transcript.apply(event)) {
          final count = _transcript.items.length;
          if (count != _lastCount) {
            _lastCount = count;
            WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
          }
          setState(() {});
        }
      }, onError: (Object error) {
        if (mounted) setState(() => _error = '$error');
      });
      if (mounted) setState(() => _ready = true);
    } on Object catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      _starting = false;
      if (mounted) setState(() {});
    }
  }

  void _retryStart() {
    if (_retry != null) return;
    _attempts++;
    if (_attempts >= 20) {
      if (mounted) setState(() => _error = '还没找到她：dsh-perch 还没有初始化');
      return;
    }
    _retry = Timer(const Duration(seconds: 2), () {
      _retry = null;
      if (!mounted) return;
      setState(() {
        _attempted = false;
        _error = null;
      });
    });
  }

  String _clientTimeZone() {
    // The Host accepts UTC or an IANA Area/Location name; Android's
    // timeZoneName ("CST") is not one. The owner's phone is in China.
    final offset = DateTime.now().timeZoneOffset;
    if (offset == const Duration(hours: 8)) return 'Asia/Shanghai';
    return 'UTC';
  }

  void _scrollToBottom() {
    if (!_scroll.hasClients) return;
    _scroll.jumpTo(_scroll.position.maxScrollExtent);
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    final client = _client;
    final sessionId = _sessionId;
    if (text.isEmpty || client == null || sessionId == null) return;
    _input.clear();
    if (_error != null) setState(() => _error = null);
    try {
      await client.prompt(sessionId, text, timeZone: _clientTimeZone());
    } on Object catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final connection = ref.watch(activeConnectionProvider).value;
    if (connection != null && _client == null && !_attempted) {
      _attempted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _start(connection.client);
      });
    }
    final items = _transcript.items;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF0B1220),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                child: Row(
                  children: [
                    GestureDetector(
                      onLongPress: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen(),
                          ),
                        );
                      },
                      child: ClipOval(
                        child: Image.asset(
                          'assets/her/her.png',
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('她', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w600)),
                          Text(
                            _ready ? '和她说点什么' : '正在找她…',
                            style: const TextStyle(color: Colors.white60, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Colors.white12),
              Expanded(
                child: !_ready && _error == null
                    ? const Center(child: CircularProgressIndicator())
                    : items.isEmpty
                        ? Center(
                            child: Text(
                              _error ?? '她还没说话。先跟她说一句吧。',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white60, height: 1.6),
                            ),
                          )
                        : ListView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                            itemCount: items.length,
                            itemBuilder: (context, index) => _bubble(items[index]),
                          ),
              ),
              if (_error != null && _ready)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                  child: Text(
                    _error!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFFFFB4A8), fontSize: 12),
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(12, 6, 12, 12 + MediaQuery.viewInsetsOf(context).bottom * 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        enabled: _ready,
                        minLines: 1,
                        maxLines: 5,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        style: const TextStyle(color: Colors.white, fontSize: 16),
                        decoration: InputDecoration(
                          hintText: '和她说点什么',
                          hintStyle: const TextStyle(color: Colors.white38),
                          filled: true,
                          fillColor: const Color(0xFF182234),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _ready ? _send : null,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: EdgeInsets.zero,
                        shape: const CircleBorder(),
                      ),
                      child: const Icon(Icons.arrow_upward),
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

  Widget _bubble(ChatItem item) {
    switch (item) {
      case UserChatItem(:final text):
        return Align(
          alignment: Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.only(bottom: 10, left: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF3A7BFF),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.45)),
          ),
        );
      case AssistantChatItem(:final text, :final streaming):
        if (text.trim().isEmpty && !streaming) return const SizedBox.shrink();
        return Align(
          alignment: Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(bottom: 10, right: 36),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF1B263A),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              text.trim().isEmpty ? '……' : text,
              style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.55),
            ),
          ),
        );
      case NoticeChatItem(:final text):
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Center(child: Text(text, style: const TextStyle(color: Colors.white38, fontSize: 12))),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
