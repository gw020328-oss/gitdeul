extends TestCase
## 소리 만들기(G6): 파일 없이 합성한 소리가 만들어지고, 길이와 가장 큰 값이 범위 안이고(깨지지 않음, 무음이 아님), 늘 같은 소리가 남.

## 이름: [길이(초) 아래, 위]. 웹 판 audio.js 의 길이(burst 의 dur, 울음 1.5초, 소쩍새 0.7초)에서 나옴
const LENGTH := {
	"wind": [3.7, 3.9], "tick": [0.079, 0.081], "shutter": [0.134, 0.136], "crane": [1.49, 1.51], "hoot": [0.69, 0.71],
	"foot_dry_0": [0.099, 0.101], "foot_snow_0": [0.149, 0.151], "foot_wet_0": [0.339, 0.341],
}


func test_소리가_다_만들어짐() -> bool:
	var bank := SoundBank.new()
	var want := ["wind", "tick", "shutter", "crane", "hoot"]
	for k in SoundBank.FOOT_KINDS:
		for v in SoundBank.FOOT_VARIANTS:
			want.append("foot_%s_%d" % [k, v])
	eq(bank.names().size(), want.size(), "소리 수")
	for n in want:
		ok(bank.stream(n) != null, n + " 가 있음")
		ok(bank.stream(n).data.size() > 0, n + " 에 표본이 있음")
	return true


func test_길이가_웹_판과_같음() -> bool:
	var bank := SoundBank.new()
	for n in LENGTH:
		var s := bank.seconds(n)
		ok(s >= LENGTH[n][0] and s <= LENGTH[n][1], "%s 의 길이 %.3f초" % [n, s])
	var wav: AudioStreamWAV = bank.stream("wind")
	eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "바람은 돌려 틂")
	eq(wav.mix_rate, Synth.WIND_RATE, "바람의 표본 속도")
	ok(bank.stream("crane").loop_mode == AudioStreamWAV.LOOP_DISABLED, "울음은 한 번")
	return true


func test_가장_큰_값이_범위_안() -> bool:
	var bank := SoundBank.new()
	for n in bank.names():
		var p := bank.peak(n)
		ok(p <= 1.0, "%s 가 깨지지 않음 (가장 큰 값 %.3f)" % [n, p])
		ok(p >= 0.02, "%s 가 무음이 아님 (가장 큰 값 %.3f)" % [n, p])
		var smp: PackedFloat32Array = bank.samples[n].data
		var bad := 0
		for v in smp:
			if is_nan(v) or is_inf(v):
				bad += 1
		eq(bad, 0, n + " 에 NaN 이나 무한이 없음")
	return true


func test_늘_같은_소리가_남() -> bool:
	var a := SoundBank.new()
	var b := SoundBank.new()
	for n in a.names():
		eq(a.samples[n].data.size(), b.samples[n].data.size(), n + " 길이가 같음")
		ok(a.samples[n].data == b.samples[n].data, n + " 표본이 같음")
	return true


func test_바람_이음매에서_튀지_않음() -> bool:
	var bank := SoundBank.new()
	var w: PackedFloat32Array = bank.samples["wind"].data
	# 끝에서 처음으로 돌아가는 한 걸음이 보통 한 걸음(표본 사이 차이의 큰 값)보다 크게 튀지 않음
	var big := 0.0
	for i in range(1, w.size()):
		big = maxf(big, absf(w[i] - w[i - 1]))
	var seam := absf(w[0] - w[w.size() - 1])
	ok(seam <= big * 1.5, "이음매 차이 %.4f, 보통의 가장 큰 차이 %.4f" % [seam, big])
	return true


func test_만드는_데_걸리는_시간() -> bool:
	var bank := SoundBank.new()
	print("  SoundBank 만들기 %.0f ms (소리 %d개)" % [bank.build_ms, bank.names().size()])
	ok(bank.build_ms < 3000.0, "시작할 때 한 번 만드는 시간이 3초 안 (%.0f ms)" % bank.build_ms)
	return true


func test_발소리_이름() -> bool:
	eq(SoundBank.foot_name(false, 0.0, 0), "foot_dry_0", "마른땅")
	eq(SoundBank.foot_name(false, 0.6, 1), "foot_snow_1", "눈")
	eq(SoundBank.foot_name(true, 0.9, 2), "foot_wet_2", "물은 눈보다 앞")
	eq(SoundBank.foot_name(false, 0.5, 4), "foot_dry_1", "눈 0.5 는 아직 마른땅(웹 판은 0.5 넘어야 눈), 변형은 돌려 씀")
	return true
