# tools/calls

이웃의 울음 녹음을 받고 다듬는 도구(GD-46). 무엇을 언제 트는가는 `audio/README.md`의 "이웃의 울음소리" 절.

| 파일 | 하는 일 |
|---|---|
| `sources.json` | 받은 녹음 31개의 주소, 조건, 녹음한 이, 쓸 대목, 눈으로 본 것. `use`가 참인 것이 앱에 들어감 |
| `fetch.py` | 위의 목록만 받음. 새 파일을 더해 받기 전에는 규원에게 물음 |
| `trim.py` | 자르고 걸러 `assets/audio/calls/`에 넣음 |
| `spectro.py` | 스펙트로그램 그림. 쓸 대목을 고를 때 봄(numpy, matplotlib) |
| `page.py` | 사람이 귀로 고르는 쪽을 만듦 |

```bash
python3 -I godot/tools/calls/trim.py --src=<받은 폴더>
godot --headless --path godot --import
```

받은 원본은 저장소에 넣지 않음. 받은 파일이 있는 폴더 안에서 스크립트를 돌리지 않음.
