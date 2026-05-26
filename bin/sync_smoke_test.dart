// Step 3 동기화 스모크 테스트.
//
// dart run server/bin/server.dart 가 8080 에 떠 있는 상태에서 실행한다.
// 두 개의 가상 클라이언트가 같은 documentId 에 붙어 텍스트를 주고받고
// 양쪽이 수렴하면 성공.

// ignore_for_file: avoid_print

import 'dart:async';
import 'dart:io';

import 'package:crdt_lf/crdt_lf.dart';
import 'package:crdt_socket_sync/web_socket_client.dart';

const _documentId = '30669830-9256-4320-9ed5-f1860cd47d9f';
const _wsUrl = 'ws://localhost:8080';

const _peerA = '11111111-1111-4111-8111-111111111111';
const _peerB = '22222222-2222-4222-8222-222222222222';

Future<void> main() async {
  final clientA = await _spinUp('A', _peerA);
  final clientB = await _spinUp('B', _peerB);

  // A 입력 → B 반영 대기
  clientA.text.insert(0, 'Hello from A. ');
  await _waitUntilContains(clientB.text, 'Hello from A.');

  // B 입력 → A 반영 대기
  clientB.text.insert(clientB.text.value.length, '<and reply from B>');
  await _waitUntilContains(clientA.text, '<and reply from B>');

  print('A final: "${clientA.text.value}"');
  print('B final: "${clientB.text.value}"');

  if (clientA.text.value != clientB.text.value) {
    print('✗ NOT CONVERGED');
    await _shutdown(clientA, clientB);
    exit(1);
  }
  print('✓ converged');
  await _shutdown(clientA, clientB);
  exit(0);
}

Future<_Client> _spinUp(String label, String uuid) async {
  final peerId = PeerId.parse(uuid);
  final doc = CRDTDocument(documentId: _documentId, peerId: peerId);
  final text = CRDTFugueTextHandler(doc, 'shared');
  final client = WebSocketClient(url: _wsUrl, document: doc, author: peerId);

  final connected = Completer<void>();
  late StreamSubscription sub;
  sub = client.connectionStatus.listen((s) {
    print('[$label] $s');
    if (s == ConnectionStatus.connected && !connected.isCompleted) {
      connected.complete();
    }
  });

  final ok = await client.connect();
  if (!ok) {
    print('[$label] connect() returned false');
    exit(1);
  }
  await connected.future.timeout(const Duration(seconds: 5));
  await sub.cancel();
  return _Client(label, doc, text, client);
}

Future<void> _waitUntilContains(
  CRDTFugueTextHandler text,
  String needle, {
  Duration timeout = const Duration(seconds: 3),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!text.value.contains(needle)) {
    if (DateTime.now().isAfter(deadline)) {
      print('TIMEOUT waiting for "$needle" — got "${text.value}"');
      exit(1);
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

Future<void> _shutdown(_Client a, _Client b) async {
  await a.client.disconnect();
  await b.client.disconnect();
  a.client.dispose();
  b.client.dispose();
}

class _Client {
  _Client(this.label, this.doc, this.text, this.client);
  final String label;
  final CRDTDocument doc;
  final CRDTFugueTextHandler text;
  final WebSocketClient client;
}
