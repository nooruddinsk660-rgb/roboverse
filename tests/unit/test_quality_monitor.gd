extends GutTest
## QualityMonitor: picks a quality tier from frame times, with hysteresis.


## Feeds `seconds` of frames of `ms` each. Returns the number of tier changes.
func _feed(monitor: QualityMonitor, seconds: float, ms: float) -> int:
	var changes: int = 0
	var t: float = 0.0
	while t < seconds:
		if monitor.record(ms):
			changes += 1
		t += ms / 1000.0
	return changes


func test_a_smooth_game_never_changes_tier() -> void:
	var monitor := QualityMonitor.new(QualityMonitor.Tier.MID, QualityMonitor.Tier.MID)
	assert_eq(_feed(monitor, 60.0, 16.7), 0)
	assert_eq(monitor.tier, QualityMonitor.Tier.MID)


func test_the_warm_up_is_ignored() -> void:
	var monitor := QualityMonitor.new()
	assert_eq(_feed(monitor, 1.8, 60.0), 0, "slow frames while loading change nothing")
	assert_eq(monitor.tier, QualityMonitor.Tier.MID)


func test_sustained_slowness_drops_the_tier_once() -> void:
	var monitor := QualityMonitor.new()
	var changes: int = _feed(monitor, 6.0, 40.0)
	assert_eq(changes, 1)
	assert_eq(monitor.tier, QualityMonitor.Tier.LOW)


func test_it_cannot_go_below_low() -> void:
	var monitor := QualityMonitor.new(QualityMonitor.Tier.LOW)
	_feed(monitor, 30.0, 80.0)
	assert_eq(monitor.tier, QualityMonitor.Tier.LOW)
	assert_eq(monitor.get_changes(), 0)


func test_a_few_slow_frames_do_not_drop_the_tier() -> void:
	var monitor := QualityMonitor.new()
	_feed(monitor, 3.0, 16.7)
	var changes: int = 0
	for i: int in 600:
		var ms: float = 250.0 if i % 150 == 0 else 16.7  # one big hitch now and then
		if monitor.record(ms):
			changes += 1
	assert_eq(changes, 0, "the 95th percentile ignores rare hitches")


func test_a_steady_borderline_frame_time_does_not_flap() -> void:
	var monitor := QualityMonitor.new(QualityMonitor.Tier.MID, QualityMonitor.Tier.HIGH)
	assert_eq(_feed(monitor, 60.0, 20.0), 0, "between the up and down thresholds nothing happens")


func test_recovery_climbs_back_up_to_the_highest_allowed_tier() -> void:
	var monitor := QualityMonitor.new(QualityMonitor.Tier.MID, QualityMonitor.Tier.MID)
	_feed(monitor, 6.0, 40.0)
	assert_eq(monitor.tier, QualityMonitor.Tier.LOW)
	_feed(monitor, 30.0, 12.0)
	assert_eq(monitor.tier, QualityMonitor.Tier.MID, "back up, but not above the allowed maximum")
	_feed(monitor, 60.0, 12.0)
	assert_eq(monitor.tier, QualityMonitor.Tier.MID)


func test_high_is_reachable_only_when_allowed() -> void:
	var allowed := QualityMonitor.new(QualityMonitor.Tier.MID, QualityMonitor.Tier.HIGH)
	_feed(allowed, 40.0, 12.0)
	assert_eq(allowed.tier, QualityMonitor.Tier.HIGH)
	var capped := QualityMonitor.new(QualityMonitor.Tier.MID, QualityMonitor.Tier.MID)
	_feed(capped, 40.0, 12.0)
	assert_eq(capped.tier, QualityMonitor.Tier.MID)


func test_changes_are_always_at_least_the_dwell_time_apart() -> void:
	var monitor := QualityMonitor.new(QualityMonitor.Tier.HIGH, QualityMonitor.Tier.HIGH)
	var times: Array[float] = []
	var clock: float = 0.0
	for block: int in 14:
		var ms: float = 40.0 if block % 2 == 0 else 12.0
		var t: float = 0.0
		while t < 5.0:
			if monitor.record(ms):
				times.append(clock + t)
			t += ms / 1000.0
		clock += 5.0
	assert_gt(times.size(), 1)
	for i: int in range(1, times.size()):
		assert_gte(times[i] - times[i - 1], monitor.dwell_seconds - 0.05)


func test_a_forced_tier_overrides_the_automatic_choice() -> void:
	var monitor := QualityMonitor.new()
	monitor.forced_tier = QualityMonitor.Tier.LOW
	monitor.record(16.0)
	assert_eq(monitor.tier, QualityMonitor.Tier.LOW)
	_feed(monitor, 30.0, 10.0)
	assert_eq(monitor.tier, QualityMonitor.Tier.LOW, "stays forced even when fast")
	monitor.forced_tier = -1
	_feed(monitor, 40.0, 10.0)
	assert_eq(monitor.tier, QualityMonitor.Tier.MID, "automatic again")


func test_percentiles_and_average_are_computed_correctly() -> void:
	var monitor := QualityMonitor.new()
	monitor.window = 100
	monitor._samples.resize(100)
	for i: int in range(1, 101):
		monitor.record(float(i))
	assert_almost_eq(monitor.percentile(95.0), 95.0, 0.001)
	assert_almost_eq(monitor.percentile(50.0), 50.0, 0.001)
	assert_almost_eq(monitor.percentile(100.0), 100.0, 0.001)
	assert_almost_eq(monitor.average(), 50.5, 0.001)


func test_percentile_of_nothing_is_zero() -> void:
	var monitor := QualityMonitor.new()
	assert_eq(monitor.percentile(95.0), 0.0)
	assert_eq(monitor.average(), 0.0)


func test_each_tier_has_its_effect_settings() -> void:
	var low := QualityMonitor.new(QualityMonitor.Tier.LOW)
	var mid := QualityMonitor.new(QualityMonitor.Tier.MID)
	var high := QualityMonitor.new(QualityMonitor.Tier.HIGH, QualityMonitor.Tier.HIGH)
	assert_lt(low.particle_scale(), mid.particle_scale())
	assert_false(low.shadows_enabled())
	assert_false(mid.shadows_enabled())
	assert_true(high.shadows_enabled())
	assert_eq(low.tier_name(), "low")
	assert_eq(mid.tier_name(), "mid")
	assert_eq(high.tier_name(), "high")
