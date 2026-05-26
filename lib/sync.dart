import 'package:crdt_lf/crdt_lf.dart';
import 'package:crdt_socket_sync/web_socket_client.dart';

import 'doc.dart';

// crdt_socket_sync 의 ConnectionStatus enum 을 다시 export 해서
// UI 가 sync.dart 만 import 하면 되도록 한다.
export 'package:crdt_socket_sync/web_socket_client.dart' show ConnectionStatus;

/// crdt_socket_sync 의 WebSocketClient 얇은 래퍼.
///
/// 외부 코드(UI 레이어)는 EditableDoc 과 ConnectionStatus 만 보면 된다.
/// "Pause sync" 토글은 disconnect/connect 로 구현한다.
class SyncClient {
  SyncClient({
    required EditableDoc doc,
    required String url,
    required PeerId author,
  }) : _client = WebSocketClient(url: url, document: doc.raw, author: author);

  final WebSocketClient _client;

  Stream<ConnectionStatus> get connectionStatus => _client.connectionStatus;

  /// 현재 동기 상태값. broadcast 스트림이 첫 transition 을 놓치는 경우를 위해
  /// listen 직후에 한 번 읽어 초기값을 맞추는 용도.
  ConnectionStatus get currentStatus => _client.connectionStatusValue;

  Future<bool> connect() => _client.connect();
  Future<void> disconnect() => _client.disconnect();

  void dispose() {
    _client.dispose();
  }
}
