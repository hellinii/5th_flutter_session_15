// Step 3: 동기화용 WebSocket 서버.
//
// crdt_socket_sync 가 들고 있는 WebSocketServer + InMemoryCRDTServerRegistry 만
// 그대로 쓴다. 메모리에만 들고 있는 단일 문서를 모든 클라이언트가 공유.
//
// 실행: dart run server/bin/server.dart
// 중단: Ctrl+C

// ignore_for_file: avoid_print

import 'dart:async';
import 'dart:io';

import 'package:crdt_lf/crdt_lf.dart';
import 'package:crdt_socket_sync/web_socket_server.dart';
// InMemoryCRDTServerRegistry 는 패키지의 public entry 에서 re-export 되지 않아
// src/ 경로를 직접 임포트한다. crdt_socket_sync 의 example 도 같은 방식.
// ignore: implementation_imports
import 'package:crdt_socket_sync/src/server/in_memory_server_registry.dart';

// lib/main.dart 의 kSharedDocumentId 와 같아야 한다.
const _documentId = '30669830-9256-4320-9ed5-f1860cd47d9f';

// 서버 자신의 peer ID. 클라이언트들과 다른 UUID 면 된다.
final _serverPeerId = PeerId.parse('00000000-0000-4000-8000-000000000000');

const _host = '0.0.0.0'; // 모든 인터페이스 (Android emulator 도 10.0.2.2 로 도달)
const _port = 8080;

Future<void> main(List<String> args) async {
  final registry = InMemoryCRDTServerRegistry(
    documents: {
      _documentId: CRDTDocument(
        documentId: _documentId,
        peerId: _serverPeerId,
      ),
    },
  );

  final server = WebSocketServer(
    serverFactory: () => HttpServer.bind(_host, _port),
    serverRegistry: registry,
    // ServerAwarenessPlugin 은 stretch 목표(커서 presence)용. 일단 빼고
    // 핵심 sync 만 시도해서 브라우저 핸드셰이크 막힘 여부 격리.
    plugins: const [],
  );

  ProcessSignal.sigint.watch().listen((_) async {
    print('\n  Shutting down…');
    await server.stop();
    exit(0);
  });

  server.serverEvents.listen((event) {
    print('• $event');
  });

  await server.start();
  print('✓ CRDT sync server on ws://$_host:$_port');
  print('  shared documentId = $_documentId');
  print('  Ctrl+C to stop\n');

  // 메인 isolate 가 죽지 않게 잡아둔다.
  await Completer<void>().future;
}
