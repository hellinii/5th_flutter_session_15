# 충돌 없는 동시 편집은 어떻게 가능한가?
### CRDT를 Flutter로 만져보기 (웹 + 모바일)

> 이 README를 같이 읽으면서 진행합니다.
> 💭는 잠깐 멈춰 같이 생각해볼 질문입니다.

같은 dart 코드 한 벌을 Chrome 두 창 + iOS 시뮬레이터에 동시에 띄우는 데모.
세 인스턴스가 같은 문서를 실시간으로 편집합니다.

---

## §0. 시작 전 — 미리 세팅

```bash
git clone <레포 주소>
cd crdt_demo
flutter pub get
flutter doctor
```

필요 도구
- Flutter SDK
- Chrome
- Xcode (iOS 시뮬레이터용)

iOS 시뮬레이터 미리 부팅 + 디바이스 ID 확인

```bash
open -a Simulator
flutter devices
# 출력 예:
#   iPhone 16e • 45EE4F64-D49D-4760-A43E-C22304BDA880 • ios
```

위 `45EE...` ID 를 §2.0 에서 사용.

> 안 되면 손 들어주세요. 발표 시작 전에 다 잡고 들어갑니다.

---

## §1. 질문 하나로

> 💭 구글 닥스에서 두 사람이 같은 줄, 같은 자리에 동시에 글자를 치면 무슨 일이 벌어질까?

### 두 가지 접근

**OT (Operational Transformation)**
- 중앙 서버가 모든 편집을 받아 변환
- Google Docs 의 전통적 방식
- 서버 의존 강함 → P2P / 오프라인 환경에 약함

**CRDT (Conflict-free Replicated Data Type)**
- 자료구조 + 머지 규칙 자체에 결합 법칙이 박힘
- 중앙 서버 없이도 결과 수렴 보장 (수학적)
- Linear, Figma, Obsidian Sync, Apple Notes — 모두 이 흐름

오늘 사용할 라이브러리: Dart 기반 **`crdt_lf`** 패키지.

---

## §2. 라이브 데모

### §2.0 세팅

터미널 4개를 열고 각각 실행.

**T1 — 동기화 서버**
```bash
dart run server/bin/server.dart
```
- `✓ CRDT sync server on ws://0.0.0.0:8080` 확인
- 세 인스턴스를 잇는 허브

**T2 — Chrome A**
```bash
flutter run -d chrome --web-port 5001 --dart-define=PEER_ID=A
```

**T3 — Chrome B**
```bash
flutter run -d chrome --web-port 5002 --dart-define=PEER_ID=B
```

**T4 — iOS Simulator**
```bash
flutter run -d <ios-sim-id> --dart-define=PEER_ID=Mobile
```
- `<ios-sim-id>` 자리에 §0 에서 확인한 ID

세 화면이 다 뜨면 우상단에서:
- 파란 배지 — `peer A` / `peer B` / `peer Mobile`
- 색 점 — 초록 = `Connected`
- 오른쪽 — `Pause sync` 버튼

> 한 코드, 멀티 플랫폼. `lib/main.dart` 한 벌. `--dart-define=PEER_ID` 로 라벨만 다르게 줘서 Chrome × 2 + iOS 에 동시 동작.

---

### §2.1 시나리오 ① — 단방향 전파

- peer A 에 `Hello, ` 타이핑
- peer B, iOS 가 즉시 따라옴 (수십 ms)

기본 동작 확인.

---

### §2.2 시나리오 ② — 다른 위치 동시 편집

- peer A: 텍스트 끝에 `from A` 입력
- peer B: 텍스트 앞에 `>>> ` 입력 (동시)

> 💭 OT 라면 어떻게 됐을까?

결과
- 세 화면 모두 동일 (예: `">>> Hello, from A"`)
- 두 변경 모두 살아남음
- **Conflict-free** 의 *free* = 충돌 자체가 없는 것

---

### §2.3 시나리오 ③ — 같은 위치 동시 입력 (Fugue 의 진가)

- 한 명이 peer B 키보드를 잡고 함께 진행
- 둘 다 텍스트 끝에 커서
- "셋, 둘, 하나" 카운트 후 동시 타이핑

결과
- 모든 화면 정확히 동일
- 순서까지 결정적
- 원리는 §3 에서 자세히

---

### §2.4 시나리오 ④ — Pause sync ★ 클라이맥스

비행기 모드를 흉내 냅니다.

1. peer A 의 `Pause sync` 클릭 → 회색 점 `Paused / disconnected`
2. peer A 에 `[비행기에서 쓴 메모]` 입력 → B, iOS 에는 안 보임
3. peer B 에 `[온라인 편집]` 입력 → A 에는 안 보임
4. peer A 의 `Resume sync` 클릭 → 다시 초록 점 `Connected`
5. 한 순간에 양쪽 화면이 머지 — 둘의 편집 모두 보존

> Linear, Obsidian Sync, Apple Notes 가 정확히 이렇게 동작.

---

### §2.5 시나리오 ⑤ — 빠른 대결 (옵션)

- 두 사람이 10초간 격렬한 동시 타이핑
- 어떤 결과가 나오든 세 인스턴스 정확히 동일
- **Strong Eventual Consistency** 시각 확인

---

## §3. 왜 동작하는가? — Fugue 직관

CRDT 텍스트의 핵심 난제는 **"위치(position)" 의 정의** 입니다.
이 절은 그 정의를 어떻게 다시 잡아서 충돌이 사라지게 만드는지 단계별로 풉니다.

---

### §3.1 위치 = 인덱스가 안 되는 이유

일반적으로 "글자 위치" 는 인덱스로 표현합니다. *"3번째 자리에 X 를 넣어줘."*

문제: **두 사람이 동시에 편집하면 인덱스가 흔들립니다.**

상황을 따라가 봅시다:

- 공통 베이스: `Hello`
- 동시에 (서로 모름)
  - A: "위치 5 (=끝) 에 `!` 추가" → 본인 화면에서 `Hello!`
  - B: "위치 0 (=앞) 에 `★` 추가" → 본인 화면에서 `★Hello`

이제 A 의 변경이 B 에 도착합니다.
B 의 텍스트는 이미 `★Hello` 상태.
A 의 변경은 "위치 5 에 `!`" 인데, B 에서 위치 5 는 이미 다른 곳입니다.
그대로 적용하면 → `★Hell!o`. **의도와 완전히 다른 자리.**

> 💭 OT 가 풀려는 게 정확히 이 문제. "이 변경 이전에 일어난 변경이 있다면 인덱스를 보정" 하는 변환 함수를 만들어 푸는데, 중앙 서버가 모든 변경을 직렬화해야 동작합니다. 분산 / 오프라인에 약한 이유.

CRDT 는 다른 해법을 씁니다.

---

### §3.2 위치 = "어떤 글자 다음" 으로 표현하기

CRDT 의 아이디어:
- 인덱스 대신, **각 글자에 영구 ID** 를 부여
- 위치 = **"이 글자는 [어떤 글자의 ID] 다음에 들어간다"** 라는 관계

`Hello` 의 각 글자에 ID 를 줍니다 (편의상 `H1`, `e2`, `l3`, `l4`, `o5`):

```
(시작) → H1 → e2 → l3 → l4 → o5
```

- A 가 끝에 `!` 추가 → 의미: "`!` (id=`A:0`) 는 `o5` 다음에"
- B 가 앞에 `★` 추가 → 의미: "`★` (id=`B:0`) 는 (시작) 다음에"

두 변경을 서로에 전파했을 때:

```
(시작) → B:0(★) → H1 → e2 → l3 → l4 → o5 → A:0(!)
```

결과: `★Hello!`

핵심
- `★` 가 앞에 끼어들어도 `!` 가 가리키는 부모(`o5`) 는 그대로
- **내 위치가 다른 사람의 행동에 흔들리지 않음**

이게 CRDT 텍스트의 **첫번째 안정성**.
인덱스가 아니라 *영구 ID 의 관계* 로 위치를 정의하기 때문에 가능합니다.

---

### §3.3 같은 위치 충돌 — 형제 노드 + peerId 사전순

이제 진짜 어려운 경우.
**두 사람이 정확히 같은 위치** 에 동시에 글자를 넣으면?

상황:
- 공통 베이스: `Hello`
- 동시에 (서로 모름)
  - A: "끝에 `!` 추가" → `!` (id=`A:0`) 는 `o5` 다음
  - B: "끝에 `?` 추가" → `?` (id=`B:0`) 는 `o5` 다음

`o5` 의 "다음" 자리에 두 노드가 들어옵니다.
**형제 노드 (siblings).**
누가 먼저?

**규칙: peerId 의 사전순 비교.**

- A 의 UUID = `"11111111-..."`
- B 의 UUID = `"22222222-..."`
- `"111..." < "222..."` → `A:0` 이 형제 중 첫째

결과 트리:

```
(시작) → H1 → e2 → l3 → l4 → o5
                              ├── A:0 (!)
                              └── B:0 (?)
```

읽기 순서 (depth-first, 형제는 peerId 순):
```
H e l l o ! ?  =  "Hello!?"
```

핵심
- 모든 인스턴스가 **같은 정렬 규칙** 사용
- peerId 만 알면 누구나 같은 결과 도출
- **중앙 서버 결정 불필요**

이 결정론적 정렬이 *"어떤 순서로 변경이 도착해도 같은 결과"* 의 수학적 근거입니다.

> 왜 UUID v4 인가?
> 형제 정렬을 위해 **전역적으로 고유하면서 사전순 비교 가능한 ID** 가 필요.
> UUID v4 는 그 조건을 충족하고, 충돌 확률이 무시 가능 (2^122 분의 1).

---

### §3.4 Fugue 가 추가로 풀어준 문제 — Interleaving

§3.3 의 트리 알고리즘 (RGA: Replicated Growable Array) 에는 한 가지 함정이 있습니다.

**Interleaving (글자 섞임).**

상황:
- 공통 베이스: `Hello`
- 동시에
  - A 가 끝에 `ABC` (세 글자) 입력
  - B 가 끝에 `XYZ` (세 글자) 입력

각자 트리 구조로 표현:

```
A 의 입력 체인: A:0(A) → A:1(B) → A:2(C)
B 의 입력 체인: B:0(X) → B:1(Y) → B:2(Z)
```

이상적 결과는 `ABCXYZ` 또는 `XYZABC` — **한 사람의 입력 블록이 통째로 유지**.

그런데 RGA 의 기본 트리 순회 규칙에 따라서는 결과가 `AXBYCZ` 같은 식으로 나올 수 있습니다.
**한 사람이 친 단어가 다른 사람 글자에 의해 조각조각 쪼개짐.**
가독성 망함.

```
나쁜 결과 예:
부모
├── A:0(A) ──┬── A:1(B) ──┬── A:2(C)
│            │            │
└── B:0(X) ──┴── B:1(Y) ──┴── B:2(Z)

순회: A X B Y C Z   ← interleaved
```

**Fugue** 는 이 문제를 푼 알고리즘 변종입니다.
- 각 노드의 *왼쪽 origin* + *오른쪽 origin* 을 정교하게 추적
- 같은 사람이 연속으로 친 글자들의 **결합력을 보존**
- 결과는 항상 블록 단위 (`ABCXYZ` 또는 `XYZABC`)

`crdt_lf` 패키지의 `CRDTFugueTextHandler` 가 이걸 구현.
데모 코드에서는 그냥 가져다 쓰면 됩니다.

---

### §3.5 정리

CRDT 텍스트의 작동 원리, 한 장 요약:

1. **글자에 영구 ID 부여** — 위치를 "다른 사람의 행동" 으로부터 격리
2. **위치 = "어떤 글자 다음" 의 관계 트리** — 인덱스 대신 부모-자식 관계
3. **같은 자리 충돌 = 형제 노드, peerId 사전순 정렬** — 결정론적, 서버 불필요
4. **Fugue 알고리즘** — 한 사람의 연속 입력이 다른 사람 글자에 쪼개지지 않게 추가 보정

이 네 가지가 합쳐져,
- 어떤 순서로 변경이 도착해도
- 누가 어떤 자리에 동시에 글자를 넣어도
- 어떤 인스턴스가 오프라인에 있다 돌아와도

**모든 인스턴스가 정확히 같은 결과로 수렴.**
이게 *Strong Eventual Consistency* 의 의미이고, CRDT 의 모든 마법이 여기서 나옵니다.

---

## §4. 어디까지 쓰이나

- **Linear** — 오프라인 우선 이슈 트래커. 핵심 동기화 엔진이 CRDT
- **Figma** — 멀티커서 디자인 협업
- **Obsidian Sync** — 노트 디바이스 간 동기화
- **Apple Notes** — 아이폰 / 맥 / 아이패드 자동 머지

요즘 흥미로운 흐름:

> **AI 에이전트를 CRDT 피어 중 하나로 끼우기.**
> 사람과 AI 가 같은 문서를 동시에 편집.
> AI 의 변경이 사용자 변경과 충돌 없이 머지.

---

## 정리

데모가 보여준 것
- 같은 코드 한 벌 → 웹 + 모바일 동시 편집
- 동시 입력 → 충돌 없이 머지
- 네트워크 끊김 → 재연결 시 자동 머지

협업 도구 (Linear, Figma, Obsidian, Apple Notes) 가 동작하는 방식의 핵심 원리.

### 더 파볼 거리

- [crdt.tech](https://crdt.tech) — CRDT 구현체와 논문 모음
- Martin Kleppmann, ["Local-First Software"](https://www.inkandswitch.com/local-first/) 에세이 (2019)
- [Yjs](https://github.com/yjs/yjs) (JavaScript), [Automerge](https://github.com/automerge/automerge) (Rust/JS) — 프로덕션 레퍼런스
- [`crdt_lf`](https://pub.dev/packages/crdt_lf), [`crdt_socket_sync`](https://pub.dev/packages/crdt_socket_sync) — 오늘 쓴 라이브러리
