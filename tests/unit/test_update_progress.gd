extends TestBase


func test_flow() -> void:
	var p := UpdateProgress.new()
	assert_eq(p.state, UpdateProgress.S.CHECKING, "start")
	p.set_available("0.4.0", "0.4.1", "rolling", 1000, "n")
	assert_eq(p.state, UpdateProgress.S.AVAILABLE, "avail")
	p.begin_download()
	assert_eq(p.state, UpdateProgress.S.DOWNLOADING, "dl")
	p.begin_verify()
	assert_eq(p.state, UpdateProgress.S.VERIFYING, "ver")
	p.begin_install()
	assert_eq(p.state, UpdateProgress.S.INSTALLING, "inst")
	p.begin_check()
	assert_eq(p.state, UpdateProgress.S.CHECKING, "recheck")


func test_percent_and_indeterminate() -> void:
	var p := UpdateProgress.new()
	p.begin_download()
	assert_eq(p.on_progress(500, 0, 0), -1.0, "unknown total")
	assert_eq(p.eta_seconds(), -1.0, "no eta")
	assert_eq(p.on_progress(500, 1000, 100), 50.0, "half")
	assert_eq(p.on_progress(2000, 1000, 200), 100.0, "clamped")


func test_speed_eta() -> void:
	var p := UpdateProgress.new()
	p.begin_download()
	var total: int = 100_000_000
	for i: int in 11:
		p.on_progress(i * 1_000_000, total, i * 500) # 2 MB/s constant
	assert_true(absf(p.speed_bps - 2_000_000.0) < 1000.0, "steady speed %f" % p.speed_bps)
	assert_true(absf(p.eta_seconds() - 45.0) < 1.0, "eta %f" % p.eta_seconds())
	# speed drops to 0.5 MB/s: EMA moves toward it within ~3 s, not instantly
	var t: int = 5000
	var b: int = 10_000_000
	t += 500
	b += 250_000
	p.on_progress(b, total, t)
	assert_true(p.speed_bps < 2_000_000.0 and p.speed_bps > 1_500_000.0, "ema lag %f" % p.speed_bps)
	for i: int in 12:
		t += 500
		b += 250_000
		p.on_progress(b, total, t)
	assert_true(p.speed_bps < 800_000.0, "converged %f" % p.speed_bps)


func test_error_retry_cancel() -> void:
	var p := UpdateProgress.new()
	p.set_available("a", "b", "rolling", 10, "")
	p.begin_download()
	p.on_progress(5, 10, 0)
	p.fail("boom")
	assert_eq(p.state, UpdateProgress.S.ERROR, "err")
	assert_eq(p.error, "boom", "msg")
	p.retry()
	assert_eq(p.state, UpdateProgress.S.AVAILABLE, "retry")
	assert_eq(p.downloaded, 0, "reset")
	p.begin_download()
	p.cancel()
	assert_eq(p.state, UpdateProgress.S.CANCELLED, "cancel")
	p.retry()
	assert_eq(p.state, UpdateProgress.S.AVAILABLE, "retry2")
	var q := UpdateProgress.new()
	q.fail("x")
	q.retry()
	assert_eq(q.state, UpdateProgress.S.CHECKING, "retry no release")
	q.set_disabled_local()
	assert_eq(q.state, UpdateProgress.S.DISABLED_LOCAL, "local")


func test_formatters() -> void:
	assert_eq(UpdateProgress.format_bytes(512), "512 B", "b")
	assert_eq(UpdateProgress.format_bytes(12.3 * 1048576.0), "12.3 MB", "mb")
	assert_eq(UpdateProgress.format_speed(2097152.0), "2.0 MB/s", "speed")
	assert_eq(UpdateProgress.format_speed(0.0), "--", "speed0")
	assert_eq(UpdateProgress.format_eta(42.0), "0:42", "eta")
	assert_eq(UpdateProgress.format_eta(3910.0), "1:05:10", "eta h")
	assert_eq(UpdateProgress.format_eta(-1.0), "--:--", "eta unk")
