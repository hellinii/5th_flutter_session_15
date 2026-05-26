// 동기화 서버 URL을 플랫폼별로 분기.
//
// dart 의 conditional import 패턴: 컴파일 타임에 dart.library.html (= web)
// 가 보이면 web 파일을, 아니면 io 파일을 선택한다. 빌드 결과물에는 선택된
// 파일만 들어가므로, web 번들에 dart:io 가 끌려들어가는 사고가 없다.

import 'platform_url_io.dart'
    if (dart.library.html) 'platform_url_web.dart' as platform;

String get wsUrl => platform.resolveWsUrl();
