# 조물조물 — iPhone · iPad 앱

1. Mac에서 `Jomul.xcodeproj`를 Xcode 16 이상으로 엽니다.
2. 왼쪽에서 **Jomul** 프로젝트 → TARGETS **Jomul** → **Signing & Capabilities**에서 Team을 본인 Apple ID로 고릅니다.
   `Bundle Identifier`(`com.leeo.jomul`)는 본인 것으로 바꿔 주세요.
3. 위쪽에서 시뮬레이터나 연결한 아이폰·아이패드를 고르고 ▶︎(⌘R)를 누릅니다.

- 인터넷 없이 동작합니다. 화면·소리 모두 SwiftUI 네이티브입니다(소리는 `Jomul/Sound.swift`에서 합성). 예전 웹 버전은 `legacy-web/`에 보관.
- 마을 그림에서 시작해 안으로 들어갑니다: 음악회(실로폰·기타·북·종), 작업실(저울·톱니·비탈길·물통·구슬판·딸깍 판), 성(식구들의 하루를 들여다보는 인형의 집), 연못, 텃밭, 목장, 젤리. 아이폰은 다이나믹 아일랜드를 감싼 나무 손잡이를, 아이패드는 위쪽 가운데 손잡이를 누르면 한 단계 밖으로 나옵니다. 세로·가로 모두 지원합니다.
- 마을에서 옆으로 쓸면 이웃 마을 11곳이 나오고, 놀이 94가지가 갈래별로 모여 있습니다(장난감 방·아기 방·배움 마당·만들기 공방·물과 바람·돌봄 마을·놀이 마당·별밤 마을·소꿉 마을·장난감 가게·악기 마을). 놀이마다 `Jomul/Plays/`에 파일 하나, 등록은 `Jomul/Play.swift`입니다.
- 비눗방울과 생일 케이크는 마이크에 입김을 불어도 됩니다. 두 놀이를 처음 열 때만 권한을 묻고, 소리는 저장하거나 보내지 않고 세기만 잽니다. 거절해도 손가락으로 똑같이 놉니다.
- 흔들 구슬판은 기기의 기울기 센서를 씁니다(시뮬레이터에서는 아래로만 굴러갑니다).
- 햅틱은 아이폰에서만 느껴집니다(아이패드에는 진동 모터가 없습니다).
- 동물 울음 녹음은 freesound.org의 CC0 음원입니다(`Jomul/Sounds/animal-sounds-CREDITS.txt`). 나머지 소리는 모두 합성입니다.
- 확인용 환경 변수: `JOMUL_TOY`, `JOMUL_PLACE`, `JOMUL_LANDSCAPE=1`, `JOMUL_CASTLE=0…3`(때), `JOMUL_FARM=0…4`(동물), `JOMUL_FARM_GIFT=1`, `JOMUL_GARDEN=1`, `JOMUL_STAGE=0…3`(세상 단계), `JOMUL_XP`(경험), `JOMUL_ZOOM`(마을 줌), `JOMUL_TRIP=0…92`(여행지, `JOMUL_TOY=trip`과 함께), `JOMUL_TRIPS=1`(여행 지도 전부 열기), `JOMUL_HOME=0…8`(우리 집의 일, `JOMUL_TOY=home`과 함께), `JOMUL_VILLAGE=0…10`(이웃 마을에서 시작), `JOMUL_DEMO=n`(놀이 중간·끝 모습), `JOMUL_BREATH=0…1`(입김 세기 흉내), `JOMUL_PLAY=<id>`(놀이 하나 바로 열기, id는 `Jomul/Plays/`의 각 파일에 있음), `JOMUL_BAND=1`(합주 켠 채로), `JOMUL_FARM_EAT=1…3`(베어 문 먹이).
- 이웃 마을은 하나씩 생깁니다: 처음 한 곳, 가장 새 마을에서 놀이 세 가지를 해 보면 다음 마을(`Trips.open`, `Diorama.swift`).
- 마을 화면의 부모 단추(곱셈 확인 뒤)가 부모님 화면을 엽니다(`Jomul/Parents.swift`): 아이가 좋아한 장난감(장난감마다 논 시간, 오래 논 차례. 기기에만 저장 — `Played`), 마을 전부 열어 두기 스위치, 어느 장난감이 몇 살부터 알맞은지 모은 "나이별 장난감". 나이 표와 근거는 `Jomul/Ages.swift` 한 곳에 있고, 아이가 노는 화면에는 나이가 보이지 않으며 나이로 장난감을 가리지 않습니다. 확인용 `JOMUL_PAPER=gate|panel`, `JOMUL_PLAYED=1`(놀이 기록 채우기).
- 결제는 온 마을 평생권 하나입니다(`Jomul/Store.swift`, 상품 `com.leeo.jomul.all`, 비소모성, 구독 없음). 무료: 우리 마을 전부 + 이웃 마을마다 장난감 하나(`Store.free`) + 날마다 수레를 타고 놀러 오는 장난감 하나. 요금제 전에 받은 사람은 전부 열려 있습니다(창단 가족, `Store.firstPaidBuild` — 배포할 때 실제 빌드 번호와 맞는지 볼 것). 잠긴 장난감은 매듭을 단 선물로 보이고, 저번에 놀러 왔던 장난감은 수레 곁 풍선 선물이 됩니다. 아이가 선물을 누르면 조르는 그림 → 어른 단추 → 부모 확인 → 결제 화면. 부모가 닫은 날에는 더 조르지 않습니다. 개발 빌드(DEBUG)는 온 마을이 그냥 열려 있습니다. 확인용 `JOMUL_OWNED=0|1`(잠긴·열린 모습), `JOMUL_OWNED=buy`(개발 빌드에서도 출시판처럼 스토어에 물어 샌드박스 구매를 해 볼 때), `JOMUL_PRICE`, `JOMUL_WISH=<id>`, `JOMUL_PAPER=shop`, `JOMUL_GUEST=<id>`, `JOMUL_WISHES=1`.
- 세상은 놀수록 넓어집니다(목장 → 집 세 곳 → 마을 → 성). `World`(RootView.swift)가 단계와 경험을 기기에 저장하고, 제목을 4초 꾹 누르면 처음으로 돌아갑니다.
- 글꼴 Jua는 SIL Open Font License입니다(`Jomul/Jua-OFL.txt`).
