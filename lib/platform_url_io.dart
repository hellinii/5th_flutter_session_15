// dart:io 가 있는 모든 플랫폼 (iOS / Android / macOS / Linux / Windows).
//
// Android emulator 안에서의 localhost 는 에뮬레이터 자기 자신을 가리키고,
// 호스트(노트북) 는 10.0.2.2 로 매핑된다. 그 외 플랫폼은 호스트 네트워크를
// 그대로 공유하므로 localhost 로 호스트에 도달한다.

import 'dart:io';

String resolveWsUrl() {
  if (Platform.isAndroid) return 'ws://10.0.2.2:8080';
  return 'ws://localhost:8080';
}
