# 배경 음악 곡

구역마다 한 곡씩 두는 자리(GD-46). 곡을 틀어 주는 것은 `audio/music.gd`, 어느 곡을 어느 구역에 둘지는 `data/music.json`. 길잡이는 `audio/README.md`의 "배경 음악" 절.

- ogg(Ogg Vorbis)로 넣음. mp3나 wav는 ffmpeg로 바꿔서 넣음(`audio/README.md`에 한 줄 명령)
- 파일 이름: `<구역 id>_<곡을 줄인 영어 이름>.ogg`. 영어 소문자, 숫자, 밑줄만. 예: `field_long_winter.ogg`, `stream_flute_strings.ogg`, `forest_birds_wind.ogg`, `coast_beach.ogg`
- 넣은 뒤 가져오기를 한 번 돌림: `godot --headless --path godot --import`(30초쯤, 창 없음). 이때 곡 옆에 `.import` 파일이 생기고, 그것도 저장소에 넣음
- 곡 하나는 5MB 아래로(폰과 웹에 같이 나감). 넘으면 `-q:a`를 낮춰 다시 바꿈
- 이용 허락(라이선스)과 출처 주소는 `data/music.json`의 `license`, `source`에 꼭 적음. 출처를 모르는 곡은 넣지 않음
