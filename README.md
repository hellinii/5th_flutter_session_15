# 충돌 없는 동시 편집은 어떻게 가능한가?
### CRDT를 Flutter로 20분 만에 만져보기 (웹 + 모바일)

> 이 README를 **같이 읽으면서** 진행합니다.
> 회색 박스(```)는 같이 따라하는 명령어, 💭는 잠깐 멈춰서 함께 생각해볼 질문이에요.

이 데모는 같은 dart 코드 한 벌을 **Chrome 두 창 + iOS 시뮬레이터**에 동시에 띄워, 세 인스턴스가 같은 문서를 실시간으로 편집하는 모습을 보여줍니다. 발표가 끝날 때쯤이면 여러분 노트북에서도 똑같이 동작하고 있을 거예요.

---

## §0. 시작하기 전 — 미리 세팅

지금 한 번 같이 해두면 발표 중에 막힘없이 따라올 수 있어요.

```bash
git clone <레포 주소>
cd crdt_demo
flutter pub get
flutter doctor
```

필요한 건 **Flutter SDK + Chrome + Xcode(iOS 시뮬레이터용)** 세 가지. 안드로이드 빌드 체인은 안 써도 됩니다. iOS 시뮬레이터를 한 번 미리 부팅해서 ID 도 확인해두세요:

```bash
open -a Simulator
# 부팅 끝나면
flutter devices
# 예시 출력:
#   iPhone 16e (mobile) • 45EE4F64-D49D-4760-A43E-C22304BDA880 • ios ...
```

저 `45EE...` 자리의 ID 가 여러분 시뮬레이터의 식별자입니다. §3.0 에서 씁니다.

> **여기까지 안 되는 분 손 들어주세요.** 발표 시작 전에 다 잡고 들어가요.

---

## §1. 질문 하나로 (3분)

> 💭 구글 닥스에서 여러분과 친구가 정확히 같은 줄, 같은 자리에 동시에 글자를 치면 — 다음 순간 무슨 일이 벌어질까요?

답을 같이 생각해봅시다.

### 두 가지 접근

**OT (Operational Transformation)** — 중앙 서버가 모든 편집을 받아서 "이 편집을 저 편집 기준으로 변환" 하는 방식. Google Docs 가 오랫동안 쓴 방법인데, **서버 의존이 강해서** P2P 나 오프라인 우선 환경엔 안 맞아요.

**CRDT (Conflict-free Replicated Data Type)** — 자료구조 자체에 머지 규칙이 박혀 있어서, **중앙 서버 없이도** 수학적으로 같은 결과로 수렴하는 게 보장돼요. Linear, Figma, Obsidian Sync, Apple Notes 가 다 이쪽 흐름이고, 2026 년 기준 가장 많이 배포된 CRDT 라이브러리는 Yjs 입니다.

오늘 우리가 만질 건 Dart 로 만들어진 **`crdt_lf`** 패키지.

---

## §2. Hello CRDT — 자동 머지 보기 (2분)

코드 한 화면으로 멘탈 모델부터 잡고 갑니다.

```dart
import 'package:crdt_lf/crdt_lf.dart';

void main() {
  // 두 명의 피어를 시뮬레이션
  final docA = CRDTDocument(
    peerId: PeerId.parse('11111111-1111-4111-8111-111111111111'),
  );
  final docB = CRDTDocument(
    peerId: PeerId.parse('22222222-2222-4222-8222-222222222222'),
  );

  final textA = CRDTFugueTextHandler(docA, 'shared');
  final textB = CRDTFugueTextHandler(docB, 'shared');

  // A 는 위치 0 에 'Hello', B 는 위치 0 에 'World'
  textA.insert(0, 'Hello');
  textB.insert(0, 'World');

  // 변경사항 교환 (실제 앱에선 네트워크 — 지금은 인메모리)
  docB.importChanges(docA.exportChanges());
  docA.importChanges(docB.exportChanges());

  print(textA.value);
  print(textB.value);
}
```

> 💭 결과가 뭘까요? A 와 B 는 같은 자리에 다른 글자를 동시에 넣었어요.

핵심 한 줄:

> **어떤 순서로 변경사항을 교환하든, 두 문서는 반드시 같은 결과로 수렴합니다.**
> 이걸 **Strong Eventual Consistency** 라고 부르고, CRDT 의 모든 마법이 여기서 출발해요.

> 사이드 노트 — `PeerId` 가 UUID v4 형식인 이유는, 같은 위치 충돌 시 **ID 비교** 로 결정론적 순서를 잡기 위해서입니다. 위 예시는 가독성을 위해 고정 UUID 를 썼지만, 실제 데모 앱은 `PeerId.generate()` 로 매번 새로 발급합니다 (자세한 건 §5 함정 박스에서).

---

## §3. 라이브 데모 — 같은 문서, 세 인스턴스 🔴 (10분)

이제 본 게임입니다. 청중 여러분도 같이 띄워요. 세 곳에서 동시에 같은 문서를 편집할 거예요.

### §3.0 세팅 — 터미널 4개 (3분)

다음 명령어들을 **새 터미널 하나씩** 열어서 차례로 실행합니다.

**터미널 1 — 동기화 서버**
```bash
dart run server/bin/server.dart
```
`✓ CRDT sync server on ws://0.0.0.0:8080` 라인이 보이면 OK. 이게 세 인스턴스를 이어주는 허브입니다.

**터미널 2 — Chrome A (peer A)**
```bash
flutter run -d chrome --web-port 5001 --dart-define=PEER_ID=A
```

**터미널 3 — Chrome B (peer B)**
```bash
flutter run -d chrome --web-port 5002 --dart-define=PEER_ID=B
```

**터미널 4 — iOS Simulator (peer Mobile)**
```bash
# <ios-sim-id> 자리에 §0 에서 확인한 시뮬레이터 ID 를 넣으세요
flutter run -d <ios-sim-id> --dart-define=PEER_ID=Mobile
```

세 화면이 다 뜨면 각 화면 우상단을 보세요:
- 둥근 파란 배지 — **"peer A"**, **"peer B"**, **"peer Mobile"**
- 그 옆 점 + **"Connected"** — 동기화 서버에 붙었다는 뜻
- 오른쪽 끝 — **"Pause sync"** 버튼

> **핵심 멘트** — 다른 코드 아닙니다. `lib/main.dart` 한 벌. `--dart-define=PEER_ID` 로 라벨만 다르게 줘서 Chrome, Chrome, iOS 에 동시에 동작 중. Flutter 한 코드, 멀티 플랫폼 — 오늘의 그림 중 하나가 이거예요.

---

### §3.1 시나리오 ① — 단방향 전파 (1분)

**peer A 창**에 `Hello, ` 를 천천히 타이핑하세요.

**peer B 와 iOS 시뮬레이터**가 거의 즉시 따라옵니다. 노트북 같은 네트워크라 수십 ms 안에 도착해요.

> 이게 끝이 아니라, **시작**입니다.

---

### §3.2 시나리오 ② — 다른 위치 동시 편집 (2분)

이제 둘이 동시에 칩니다.
- peer A 의 텍스트 **맨 끝**에 커서를 두고 `from A` 입력
- peer B 의 텍스트 **맨 앞**에 커서를 두고 `>>> ` 입력

> 💭 OT 였다면 어떻게 됐을까요? 한쪽 변경이 다른 쪽 기준으로 "변환" 되거나, 충돌 알림이 떴겠죠.

CRDT 에선 **둘 다 그대로 살아남고**, 세 인스턴스가 같은 결과로 수렴합니다 (예: `">>> Hello, from A"`). **Conflict-free** 의 free 가 이 뜻이에요.

---

### §3.3 시나리오 ③ — 같은 위치 동시 입력 (1.5분, Fugue 의 진가)

> 청중 한 분 호명 — 잠시 peer B 키보드 잡아주세요.

이번엔 **정확히 같은 자리** 에 동시에 칩니다. 텍스트 끝에 발표자는 한국어로, 청중은 다른 단어로. "셋, 둘, 하나" 카운트 후 동시에.

양쪽 화면을 비교하세요. **순서까지 정확히 동일**합니다.

> 같은 자리에 두 글자가 동시에 들어가도 트리 구조에서 **형제 노드**가 되고, **peerId 로 순서가 결정론적으로** 정해져요. 어떻게 가능한지는 §4 에서.

---

### §3.4 시나리오 ④ — Pause sync ★ (2.5분, 클라이맥스)

이게 오늘 발표의 클라이맥스입니다.

비행기 모드를 흉내 내볼 거예요.

1. **peer A 의 "Pause sync" 버튼 클릭** → 점이 회색 **"Paused / disconnected"** 로 바뀝니다
2. peer A 에 `[비행기에서 쓴 메모]` 입력 → **peer B, iOS 에는 안 보입니다** (지금 두 사람이 같은 문서를 다르게 보고 있어요)
3. peer B 에 `[온라인 편집]` 입력 → **peer A 에는 안 보입니다**
4. **peer A 의 "Resume sync" 클릭** → 점이 다시 초록 **"Connected"**
5. 한 순간에 양쪽 화면이 머지됩니다 — 둘의 편집이 모두 살아있는 같은 결과

> Linear 에서 비행기에서 이슈 적고 wifi 잡히면 자동 머지, Obsidian Sync 에서 디바이스 두 개로 따로 메모 쓰고 만나면 합쳐지는 거 — **정확히 이렇게 동작합니다.**

---

### §3.5 시나리오 ⑤ — 빠른 대결 (1분, 옵션)

시간 남으면 한 번 더.

> 청중분, peer B 다시 잡아주세요.

10초간 격렬한 동시 타이핑. 발표자와 청중이 같은 텍스트에 막무가내로 글자 집어넣기.

결과 텍스트가 어떤 모양이든 — **세 인스턴스 전부 정확히 동일** 합니다. 이걸 다시 한 번 **Strong Eventual Consistency** 라고 부릅니다.

---

## §4. 왜 동작하는가? — Fugue 직관 (3분)

CRDT 텍스트의 가장 어려운 점은 **"위치"** 개념이에요.

> 💭 "3 번째 글자 자리" 라는 개념이, 두 사람이 동시에 글자를 넣고 있을 때도 의미 있을까요?

A 가 앞에 글자 하나 넣는 순간, "3 번째 자리" 는 이미 다른 곳으로 가버립니다. 인덱스로는 안 돼요.

### 해결: 위치를 **트리**로 표현

```
H
└ e
  └ l
    └ l
      └ o
```

각 글자는 "어떤 글자 **다음에**" 라는 관계로 기록됩니다. 다른 사람이 앞에 글자를 넣어도 **내가 쓴 글자의 부모는 그대로** 라서, 내 자리가 흔들리지 않아요.

### 같은 자리 충돌 = 형제 노드

```
H
└ e
  └ l
    └ l
      └ o
        ├ ' '─ A ─ ...      ← peer A 가 추가
        └ ' '─ B ─ ...      ← peer B 가 추가
```

A 와 B 가 `Hello` 끝에 동시에 다른 단어를 붙이면, 형제 노드 두 개가 됩니다. 트리에서 형제 노드 순서는 **peerId 비교** 로 결정론적으로 정해져요. 그래서 어디서 봐도 결과가 같습니다.

**Fugue** 는 이 트리 구조에서 자주 일어나는 "두 사람의 글자가 이상하게 섞이는(interleaving) 문제" 를 줄인 알고리즘 변형이에요. `crdt_lf` 의 `CRDTFugueTextHandler` 가 이걸 구현해줍니다.

---

## §5. 한 가지 시시한 함정 — 플랫폼 URL (1분)

오늘 시연에선 iOS 시뮬레이터만 띄웠지만, 같은 코드로 Android 에뮬레이터도 됩니다. 단, 한 가지 함정이 있어요.

Android 에뮬레이터 **안** 의 `localhost` 는 에뮬레이터 자신을 가리킵니다. 호스트(여러분의 노트북) 에 도달하려면 `10.0.2.2` 를 써야 해요. iOS 시뮬레이터와 Chrome 은 호스트 네트워크를 공유해서 그냥 `localhost` 로 됩니다.

이 데모는 `lib/config.dart` 의 **conditional import** 로 빌드 타임에 자동 분기합니다:

```dart
import 'platform_url_io.dart'
    if (dart.library.html) 'platform_url_web.dart' as platform;

String get wsUrl => platform.resolveWsUrl();
```

- 웹 빌드 → `platform_url_web.dart` 선택 → `ws://localhost:8080`
- iOS / macOS → `platform_url_io.dart` 선택 → `ws://localhost:8080`
- Android → 같은 `platform_url_io.dart` 가 런타임에 `Platform.isAndroid` 체크 → `ws://10.0.2.2:8080`

> ⚠️ **데모 빌드 메모** (코드 fork 하실 분들 참고)
>
> - `ServerAwarenessPlugin` (커서 presence) 은 `crdt_socket_sync` 0.3.0 에서 **브라우저 핸드셰이크를 timeout 까지 막아서** 빼놨습니다. Dart VM 클라이언트끼리는 멀쩡한데 web transport 에서 문제. 패키지 업데이트 후 재시도하세요.
> - 로컬 `PeerId` 는 `PeerId.generate()` 로 인스턴스마다 새로 발급합니다. **고정 UUID 라벨 매핑**은 hot restart 시 `Node already exists` 충돌을 냅니다 — 라벨은 UI 표시용으로만 쓰고, 실제 정체성은 매번 새로.

---

## §6. 어디까지 쓰이나? (1분)

- **Linear** — 오프라인 우선 이슈 트래커. 핵심 동기화 엔진이 CRDT
- **Figma** — 멀티커서 디자인 협업
- **Obsidian Sync** — 노트 디바이스 간 동기화
- **Apple Notes** — 아이폰/맥/아이패드 자동 머지

요즘 흥미로운 흐름:

> **AI 에이전트를 CRDT 피어 중 하나로 끼우기.** 사람과 AI 가 같은 문서를 동시에 편집하면서, AI 의 편집이 사용자 편집과 충돌 없이 머지되는 실험들이 진행 중이에요.

---

## 마무리

20 분 안에 만진 것:
- 웹과 모바일이 **같은 코드 한 벌**로 같은 문서를 동시에 편집
- **충돌 없이** 머지되는 동시 입력
- **네트워크가 끊겨도** 이어지는 오프라인 머지

이게 Linear / Figma / Obsidian / Apple Notes 같은 협업 도구가 동작하는 방식의 핵심이고, 2020 년대 후반 소프트웨어의 한 결입니다.

질문 받습니다 💬

### 더 파볼 거리

- [crdt.tech](https://crdt.tech) — CRDT 구현체와 논문 모음
- Martin Kleppmann, ["Local-First Software"](https://www.inkandswitch.com/local-first/) 에세이 (2019)
- [Yjs](https://github.com/yjs/yjs) (JavaScript), [Automerge](https://github.com/automerge/automerge) (Rust/JS) — 프로덕션 레퍼런스
- [`crdt_lf` 패키지](https://pub.dev/packages/crdt_lf) / [`crdt_socket_sync`](https://pub.dev/packages/crdt_socket_sync) — 오늘 쓴 라이브러리
