# Git Check

GitHub · GitLab 레포 주소를 넣으면 모든 브랜치 · 태그의 커밋 그래프를 보여주는 macOS 앱.

## 설치

macOS 14 이상 (Apple Silicon·Intel 공용). `git`이 필요함 (`xcode-select --install`).

```bash
curl -fsSL https://raw.githubusercontent.com/llouis0622/git-check/main/install.sh | bash
```

- `/Applications/GitCheck.app`으로 설치되고 바로 실행됨
- 제거: `pkill -x GitCheck; rm -rf /Applications/GitCheck.app ~/Library/Application\ Support/GitCheck; defaults delete io.github.llouis0622.gitcheck`

## 사용

- 왼쪽 칸에 레포 주소를 붙여 넣고 Return
  - `https://github.com/owner/repo`, 브라우저 주소(`.../tree/main`), `git@github.com:owner/repo.git`
  - GitLab: `https://gitlab.example.com/group/sub/repo` (사내 GitLab 포함)
- 표: 브랜치 / 태그 · 그래프 · 메시지 · 작성자 · 날짜 (최근 500개 커밋)
  - 창 크기 제한 없음. 폭이 좁아지면 날짜 → 작성자 → 브랜치 열 순으로 접히고, 라벨은 메시지 앞에 붙음
  - 브랜치마다 다른 색 레인, 머지 커밋은 빈 원, 기본 브랜치(HEAD)는 큰 원
- 커밋을 누르면 오른쪽에 전체 메시지 · 변경 파일 · GitHub/GitLab 커밋 링크
- 선택한 레포는 1분마다 자동으로 다시 맞추고, 툴바 새로고침(⌘R)으로 바로 갱신
- 목록의 레포를 우클릭하면 브라우저에서 열기 · 목록에서 삭제

## 동작 방식

- 원격 레포를 바꾸지 않음. 앱 전용 폴더(`~/Library/Application Support/GitCheck/repos`)에 파일 내용 없이 커밋 이력만 bare clone 하고, 이후엔 fetch만 실행
- 비공개 레포는 이 맥의 git 인증(키체인 · SSH 키)을 그대로 사용. 암호를 묻지 않고, 인증이 없으면 오류로 표시
- 외부 의존성 없음 (SwiftUI + `/usr/bin/git`)

## 빌드

```bash
./build-app.sh            # GitCheck.app 생성
./build-app.sh --install  # /Applications에 설치 후 실행
UNIVERSAL=1 ./build-app.sh
```
