import 'package:crdt_lf/crdt_lf.dart';

/// 단일 공유 텍스트 필드를 위한 CRDTDocument + Fugue 텍스트 핸들러 래퍼.
/// 에디터와 (Step 3 이후) 동기화 레이어가 필요한 최소한의 표면만 노출한다.
class EditableDoc {
  EditableDoc({required PeerId peerId, required String documentId})
      : _doc = CRDTDocument(documentId: documentId, peerId: peerId) {
    _text = CRDTFugueTextHandler(_doc, 'shared');
  }

  final CRDTDocument _doc;
  late final CRDTFugueTextHandler _text;

  /// 현재 문서의 평문 값.
  String get value => _text.value;

  /// 로컬/원격 변경 모두에 대해 발화하는 업데이트 스트림 (비동기).
  Stream<void> get updates => _doc.updates;

  /// 원본 CRDTDocument. Step 3에서 crdt_socket_sync 가 사용한다.
  CRDTDocument get raw => _doc;

  void insert(int index, String text) => _text.insert(index, text);
  void delete(int index, int count) => _text.delete(index, count);

  void dispose() => _doc.dispose();
}
