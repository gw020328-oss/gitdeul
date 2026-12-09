# 처리방침과 지원 페이지

App Store 심사에 내는 두 주소의 원본이다.

| 파일 | 올라가는 주소 |
|---|---|
| `privacy.html` | https://gw020328-oss.github.io/gitdeul/privacy.html |
| `support.html` | https://gw020328-oss.github.io/gitdeul/support.html |

## 글을 고치는 법

1. 파일을 열어 `<!-- 여기부터 글 ... -->`과 `<!-- 여기까지 글 -->` 사이만 고친다. "준비 중이에요" 한 줄은 지운다. 문단은 `<p>`, 작은 제목은 `<h2>`로 쓴다.
2. 브라우저로 파일을 열어 본다. 폰 너비(375)에서 옆으로 밀리지 않는지 본다.
3. 가지를 만들어 PR을 올리고 main에 합친다.
4. 합쳐진 뒤에 아래 차례로 gh-pages에 올린다.

## gh-pages에 올리는 법

main에 합쳐진 파일만 올린다. 두 파일만 더하거나 바꾸는 보통 커밋으로 올린다. 강제 push는 하지 않는다. 데모 파일(`index.html`, `gpu.html`)은 건드리지 않는다.

```
git switch main
git pull
git worktree add ../gitdeul-ghpages gh-pages
cp pages/privacy.html pages/support.html ../gitdeul-ghpages/
cd ../gitdeul-ghpages
git pull
git add privacy.html support.html
git commit -m "GD-49 chore: 처리방침과 지원 페이지 갱신 (main 해시)"
git push origin gh-pages
```

올린 뒤 1분쯤 지나 두 주소를 컴퓨터와 폰에서 열어 본다.
