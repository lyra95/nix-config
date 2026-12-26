# jonuc의 Calibre

Calibre Desktop과 Calibre-Web Automated(CWA)는 `/home/jo/data/calibre/config/Calibre Library`를 공유한다. CWA에서는 이 경로가 `/calibre-library`다. 같은 책을 두 앱에서 동시에 편집하지 않는다.

## Calibre-Web에서 전환

기존 Calibre-Web을 사용하던 노드나 전환 전 백업을 복원한 노드에서 한 번만 수행한다. [공식 전환 안내](https://github.com/crocodilestick/Calibre-Web-Automated/tree/v4.0.8#users-migrating-from-stock-calibre-web)에 따라 Deployment를 중지하고 Pod 종료를 확인한다.

1. jonuc에서 `/home/jo/data/calibre/config/cwa`를 새로 만든다. 기존 `config/`에서 `app.db`, `gdrive.db`, `.key`, `client_secrets.json`을 복사한다. SQLite 보조 파일이 있으면 함께 복사한다. 기존 `cwa/`에 덮어쓰지 않는다.
2. 빈 `/home/jo/data/calibre/ingest`를 만든다. CWA 설정과 가져오기 폴더는 UID와 GID 1000이 쓸 수 있어야 한다.
3. [KubeRestic](../kuberestic/README.md)의 CRD와 웹훅을 준비하고 `kubectl apply -k calibre`로 앱과 백업 계획을 적용한다. CWA가 `cwa/app.db`의 서재 경로를 자동으로 갱신한다. 사용자, 책장, 도서 수를 확인한다.

기존 `config/app.db`는 전환 시점의 Calibre-Web 설정이다. 즉시 롤백할 때는 이전 Calibre-Web 배포와 백업 검증 경로를 함께 복구한다. 전환 후 CWA에서 변경한 계정과 책장은 이전 DB에 반영되지 않는다.

## 자동 가져오기

CWA는 `ingest/`의 파일을 처리한 후 삭제한다. 다운로드를 다른 곳에서 완료한 뒤 가져올 복사본만 넣는다. 기존 서재나 백업 디렉터리를 이 경로에 연결하지 않는다.
