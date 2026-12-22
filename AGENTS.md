# 프로젝트 검사

변경한 기능과 직접 영향을 받는 기능에 해당하는 카테고리만 선택한다. PowerShell에서 `.\tests\run.ps1 -List`로 분류를 확인하고 `.\tests\run.ps1 -Category ui,settings`처럼 한 번에 실행한다. 세부 범위와 개별 실행 방법은 [README](README.md#카테고리별-검사)에 있다.

- UI와 문구는 `ui`, 설정 저장과 복원은 `settings`를 선택한다.
- 장면 렌더링은 `piano` 또는 `bars`를 선택한다. 양쪽에서 쓰는 셰이더를 수정하면 두 장면을 확인한다.
- 파일 처리와 분석은 관련된 `audio`, `midi`, `sync`를 선택한다.
- 성능을 확인할 때는 `performance`를 추가한다.
