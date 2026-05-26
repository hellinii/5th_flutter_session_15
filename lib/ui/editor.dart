import 'dart:async';

import 'package:flutter/material.dart';

import '../doc.dart';

/// TextField <-> CRDT 양방향 바인딩 위젯.
///
/// 핵심 규칙
/// 1. CRDT 문서가 진실의 원천(source of truth). 컨트롤러는 표시용.
/// 2. 사용자가 타이핑하면 onChanged 의 newText 와 doc.value 를 diff 해서
///    CRDT 에 insert/delete 만 적용한다 (전체 replace 금지).
/// 3. CRDT 가 외부 원인으로 바뀌면 updates 스트림 -> 컨트롤러에 반영하되
///    커서 위치는 공통 prefix/suffix 기준으로 remap.
/// 4. 무한 루프 가드: 우리가 방금 만든 로컬 변경의 메아리(updates 발화)는
///    doc.value == controller.text 비교로 걸러낸다.
class CrdtEditor extends StatefulWidget {
  const CrdtEditor({super.key, required this.doc});

  final EditableDoc doc;

  @override
  State<CrdtEditor> createState() => _CrdtEditorState();
}

class _CrdtEditorState extends State<CrdtEditor> {
  late final TextEditingController _controller;
  late final StreamSubscription<void> _docSub;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.doc.value);
    _docSub = widget.doc.updates.listen((_) => _syncFromDoc());
  }

  @override
  void dispose() {
    _docSub.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// CRDT 가 바뀌었다 → 컨트롤러를 새 값으로 맞추되 커서는 보존.
  void _syncFromDoc() {
    final newText = widget.doc.value;
    final oldText = _controller.text;
    if (newText == oldText) {
      // 우리가 방금 만든 로컬 변경의 메아리. 다시 쓰면 커서가 튄다.
      return;
    }
    final oldSel = _controller.selection;
    final newSel = _remapSelection(oldText, newText, oldSel);
    _controller.value = TextEditingValue(text: newText, selection: newSel);
  }

  /// 사용자가 TextField 를 편집했다 → diff 해서 CRDT 에 반영.
  void _applyToDoc(String newText) {
    final oldText = widget.doc.value;
    if (newText == oldText) return;

    final (prefix, suffix) = _diffBounds(oldText, newText);
    final removed = oldText.length - prefix - suffix;
    final inserted = newText.substring(prefix, newText.length - suffix);

    // 삭제를 먼저, 그 다음 같은 위치에 삽입. insert/delete 순서가 바뀌면
    // 두 번째 호출의 인덱스 의미가 달라진다.
    if (removed > 0) {
      widget.doc.delete(prefix, removed);
    }
    if (inserted.isNotEmpty) {
      widget.doc.insert(prefix, inserted);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: _applyToDoc,
      maxLines: null,
      expands: true,
      textAlignVertical: TextAlignVertical.top,
      style: const TextStyle(fontSize: 22, height: 1.4),
      decoration: const InputDecoration(
        border: OutlineInputBorder(),
        hintText: '여기에 입력해보세요…',
        contentPadding: EdgeInsets.all(12),
      ),
    );
  }
}

/// 두 문자열의 공통 prefix/suffix 길이를 반환한다.
/// 둘이 겹치지 않도록 [prefix + suffix <= min(old.length, new.length)] 를 보장.
(int prefix, int suffix) _diffBounds(String oldText, String newText) {
  final maxPrefix = oldText.length < newText.length
      ? oldText.length
      : newText.length;
  var prefix = 0;
  while (prefix < maxPrefix &&
      oldText.codeUnitAt(prefix) == newText.codeUnitAt(prefix)) {
    prefix++;
  }
  final maxSuffix = maxPrefix - prefix;
  var suffix = 0;
  while (suffix < maxSuffix &&
      oldText.codeUnitAt(oldText.length - 1 - suffix) ==
          newText.codeUnitAt(newText.length - 1 - suffix)) {
    suffix++;
  }
  return (prefix, suffix);
}

/// 외부에서 텍스트가 바뀌었을 때 기존 셀렉션을 새 텍스트 좌표로 remap.
TextSelection _remapSelection(
  String oldText,
  String newText,
  TextSelection oldSel,
) {
  if (!oldSel.isValid) {
    return TextSelection.collapsed(offset: newText.length);
  }
  final (prefix, suffix) = _diffBounds(oldText, newText);
  final base = _remapOffset(oldSel.baseOffset, oldText, newText, prefix, suffix);
  final extent =
      _remapOffset(oldSel.extentOffset, oldText, newText, prefix, suffix);
  return TextSelection(baseOffset: base, extentOffset: extent);
}

int _remapOffset(
  int oldOffset,
  String oldText,
  String newText,
  int prefix,
  int suffix,
) {
  if (oldOffset <= prefix) {
    // 변경 구간 앞 → 그대로.
    return oldOffset;
  }
  if (oldOffset >= oldText.length - suffix) {
    // 변경 구간 뒤 → 끝에서부터 같은 거리.
    return newText.length - (oldText.length - oldOffset);
  }
  // 변경 구간 안에 커서가 있었다면 삽입된 영역의 끝으로 보낸다.
  return newText.length - suffix;
}
