// Step 1: CRDT 단독 동작 검증 (콘솔)
//
// crdt_lf 만으로 두 개의 문서를 만들고, 양쪽에서 텍스트를 삽입한 뒤
// exportChanges / importChanges 로 교환했을 때 두 문서가 같은 결과로
// 수렴하는지 확인한다.
//
// 실행: dart run bin/console_check.dart

// ignore_for_file: avoid_print

import 'package:crdt_lf/crdt_lf.dart';

void main() {
  print('=== Step 1: CRDT 수렴 검증 ===\n');

  _scenarioSimplePropagation();
  _scenarioConcurrentDifferentPositions();
  _scenarioConcurrentSamePosition();
  _scenarioOfflineThenSync();

  print('\n=== 끝 ===');
}

/// 시나리오 1: 한쪽에서 입력 → 다른 쪽에 그대로 전파
void _scenarioSimplePropagation() {
  print('--- 시나리오 1: 단방향 전파 ---');
  final (docA, textA) = _makeDoc('A');
  final (docB, textB) = _makeDoc('B');

  textA.insert(0, 'Hello, ');
  print('A 입력 후      A="${textA.value}"  B="${textB.value}"');

  // A의 변경을 B에 적용
  docB.importChanges(docA.exportChanges());
  print('B 동기화 후    A="${textA.value}"  B="${textB.value}"');

  _assertConverged(textA, textB);
  print('');
}

/// 시나리오 2: 양쪽에서 다른 위치에 동시 삽입 → 둘 다 살아남고 수렴
void _scenarioConcurrentDifferentPositions() {
  print('--- 시나리오 2: 서로 다른 위치 동시 삽입 ---');
  final (docA, textA) = _makeDoc('A');
  final (docB, textB) = _makeDoc('B');

  // 공통 베이스: "Hello"
  textA.insert(0, 'Hello');
  docB.importChanges(docA.exportChanges());
  print('베이스 동기화  A="${textA.value}"  B="${textB.value}"');

  // 동시(concurrent) 편집: A는 끝에, B는 앞에
  textA.insert(5, ' World');
  textB.insert(0, '>>> ');
  print('동시 편집 직후 A="${textA.value}"  B="${textB.value}"');

  // 서로 교환
  final changesA = docA.exportChanges();
  final changesB = docB.exportChanges();
  docB.importChanges(changesA);
  docA.importChanges(changesB);
  print('상호 동기화 후 A="${textA.value}"  B="${textB.value}"');

  _assertConverged(textA, textB);
  print('');
}

/// 시나리오 3: 양쪽에서 같은 위치에 동시 삽입해도 충돌 없이 수렴
void _scenarioConcurrentSamePosition() {
  print('--- 시나리오 3: 같은 위치 동시 삽입 (충돌 없음) ---');
  final (docA, textA) = _makeDoc('A');
  final (docB, textB) = _makeDoc('B');

  textA.insert(0, 'Hello');
  docB.importChanges(docA.exportChanges());

  // 둘 다 위치 5(맨 끝)에 동시에 다른 단어 삽입
  textA.insert(5, ' World');
  textB.insert(5, ' Dart');
  print('동시 편집 직후 A="${textA.value}"  B="${textB.value}"');

  docB.importChanges(docA.exportChanges());
  docA.importChanges(docB.exportChanges());
  print('상호 동기화 후 A="${textA.value}"  B="${textB.value}"');

  _assertConverged(textA, textB);
  print('');
}

/// 시나리오 4: 오프라인 편집 후 재동기화 (offline-then-sync)
void _scenarioOfflineThenSync() {
  print('--- 시나리오 4: 오프라인 편집 후 재동기화 ---');
  final (docA, textA) = _makeDoc('A');
  final (docB, textB) = _makeDoc('B');

  // 공통 베이스
  textA.insert(0, 'base');
  docB.importChanges(docA.exportChanges());
  print('베이스         A="${textA.value}"  B="${textB.value}"');

  // 동기화 끊긴 상태에서 양쪽 따로 입력
  textA.insert(4, '-A1');
  textA.insert(7, '-A2');
  textB.insert(0, 'B0-');
  print('오프라인 편집  A="${textA.value}"  B="${textB.value}"');

  // 재연결: 양쪽 변경을 한 번에 교환
  final changesA = docA.exportChanges();
  final changesB = docB.exportChanges();
  docB.importChanges(changesA);
  docA.importChanges(changesB);
  print('재동기화 후    A="${textA.value}"  B="${textB.value}"');

  _assertConverged(textA, textB);
  print('');
}

// PeerId.parse 는 UUID v4 형식만 받는다 (셋째 그룹이 '4'로 시작, 넷째는 [89ab]).
// 테스트 결과를 결정적으로 보기 위해 고정 UUID 두 개를 사용한다.
const _peerIdA = '45ee6b65-b393-40b7-9755-8b66dc7d0518';
const _peerIdB = 'a90dfced-cbf0-4a49-9c64-f5b7b62fdc18';

(CRDTDocument, CRDTFugueTextHandler) _makeDoc(String label) {
  final peerId = PeerId.parse(label == 'A' ? _peerIdA : _peerIdB);
  final doc = CRDTDocument(peerId: peerId);
  final text = CRDTFugueTextHandler(doc, 'text');
  return (doc, text);
}

void _assertConverged(
  CRDTFugueTextHandler a,
  CRDTFugueTextHandler b,
) {
  if (a.value == b.value) {
    print('✓ 수렴 OK: "${a.value}"');
  } else {
    print('✗ 수렴 실패: A="${a.value}", B="${b.value}"');
    throw StateError('Documents did not converge');
  }
}
