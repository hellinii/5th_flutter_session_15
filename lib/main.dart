// Step 3: Flutter 클라이언트 + WebSocket 동기화
//
// 두 개 이상의 인스턴스가 같은 서버(ws://localhost:8080)에 붙어서
// 같은 documentId 의 CRDTDocument 를 실시간으로 공유한다.
//
// 실행:
//   dart run server/bin/server.dart
//   flutter run -d chrome --web-port 5001 --dart-define=PEER_ID=A
//   flutter run -d chrome --web-port 5002 --dart-define=PEER_ID=B

import 'dart:async';

import 'package:crdt_lf/crdt_lf.dart';
import 'package:flutter/material.dart';

import 'config.dart';
import 'doc.dart';
import 'sync.dart';
import 'ui/editor.dart';
import 'ui/status_bar.dart';

// 서버와 클라이언트가 공유하는 단일 문서 ID. 모든 피어가 같은 값을 써야 한다.
const kSharedDocumentId = '30669830-9256-4320-9ed5-f1860cd47d9f';

// --dart-define=PEER_ID 는 UI 표시용 라벨로만 쓴다 (예: "A", "B", "Mobile").
// 실제 CRDT PeerId 는 인스턴스마다 새로 generate 해서 hot restart / 재실행 시
// 서버에 누적된 카운터와의 충돌(`Node already exists`)을 피한다.
// 같은 라벨이라도 세션이 바뀌면 다른 CRDT 정체성을 가짐 — in-memory 데모라 OK.

void main() {
  const label = String.fromEnvironment('PEER_ID', defaultValue: 'A');
  runApp(CrdtDemoApp(peerLabel: label, peerId: PeerId.generate()));
}

class CrdtDemoApp extends StatelessWidget {
  const CrdtDemoApp({
    super.key,
    required this.peerLabel,
    required this.peerId,
  });

  final String peerLabel;
  final PeerId peerId;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CRDT Demo · $peerLabel',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: _HomePage(peerLabel: peerLabel, peerId: peerId),
    );
  }
}

class _HomePage extends StatefulWidget {
  const _HomePage({required this.peerLabel, required this.peerId});

  final String peerLabel;
  final PeerId peerId;

  @override
  State<_HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<_HomePage> {
  late final EditableDoc _doc;
  late final SyncClient _sync;
  ConnectionStatus _status = ConnectionStatus.disconnected;
  StreamSubscription<ConnectionStatus>? _statusSub;
  Timer? _statusPoll;

  @override
  void initState() {
    super.initState();
    _doc = EditableDoc(peerId: widget.peerId, documentId: kSharedDocumentId);
    _sync = SyncClient(doc: _doc, url: wsUrl, author: widget.peerId);
    _statusSub = _sync.connectionStatus.listen((s) {
      if (mounted) setState(() => _status = s);
    });
    _status = _sync.currentStatus;
    _sync.connect();
    // 안전망: broadcast 스트림이 transition 을 놓쳐서 칩이 잘못된 상태로
    // 굳어 보이지 않게 1초마다 동기 값으로 정합성 보정.
    _statusPoll = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final v = _sync.currentStatus;
      if (v != _status) setState(() => _status = v);
    });
  }

  @override
  void dispose() {
    _statusPoll?.cancel();
    _statusSub?.cancel();
    _sync.dispose();
    _doc.dispose();
    super.dispose();
  }

  /// "Pause sync" 토글. 일시정지 = 연결 끊기, 재개 = 다시 연결.
  /// 오프라인 동안 한 편집은 그대로 CRDT 에 쌓이고, 재연결되면 자동 머지된다.
  Future<void> _togglePause() async {
    final live = _status == ConnectionStatus.connected ||
        _status == ConnectionStatus.connecting ||
        _status == ConnectionStatus.reconnecting;
    if (live) {
      await _sync.disconnect();
    } else {
      await _sync.connect();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StatusBar(
                peerLabel: widget.peerLabel,
                status: _status,
                onTogglePause: _togglePause,
              ),
              const SizedBox(height: 12),
              const _SectionLabel('Editor (TextField ↔ CRDT ↔ WebSocket)'),
              Expanded(flex: 3, child: CrdtEditor(doc: _doc)),
              const SizedBox(height: 12),
              const _SectionLabel('CRDT 문서 상태 (read-only)'),
              Expanded(flex: 2, child: _DocMirror(doc: _doc)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }
}

class _DocMirror extends StatefulWidget {
  const _DocMirror({required this.doc});
  final EditableDoc doc;

  @override
  State<_DocMirror> createState() => _DocMirrorState();
}

class _DocMirrorState extends State<_DocMirror> {
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.doc.updates.listen((_) => setState(() {}));
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(4),
        color: Theme.of(context).colorScheme.surfaceContainerLow,
      ),
      child: SingleChildScrollView(
        child: SelectableText(
          widget.doc.value.isEmpty ? '(빈 문서)' : widget.doc.value,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 16,
            height: 1.4,
          ),
        ),
      ),
    );
  }
}
