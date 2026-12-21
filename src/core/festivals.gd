extends Node
## The festival manager (autoload "Festivals"): reads the date on this PC, checks it against the
## calendar (tuning/festivals.tres) and says which festival is on, how long it lasts and when
## the next one comes. While one is on, its kites are unlocked (KiteType.open_festival) and
## matches wear its sky (dress()). The date is checked at the start, whenever the main menu
## opens and every minute, so a festival can begin or end while the game runs. A match keeps
## the look it started with.
##
## --date=YYYY-MM-DD pretends the date (the clock runs on from there; nothing is saved). The
## tests have no festival unless they ask for a date (pretend()).

## A festival began or ended.
signal changed

const CALENDAR: FestivalCalendar = preload("res://tuning/festivals.tres")
const DAY := 86400
const CHECK_SECONDS := 60.0
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August",
	"September", "October", "November", "December"]

## The festival going on now (null: none).
var current: FestivalEvent

## Seconds added to this PC's clock to pretend another date.
var _shift := 0
## No festival at all, whatever the date (the tests).
var _off := false
var _check_left := CHECK_SECONDS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Game.flags.has("date"):
		if not pretend(String(Game.flags["date"])):
			push_warning("[Festivals] --date wants YYYY-MM-DD, got '%s'" % Game.flags["date"])
	else:
		_off = Game.flags.has("test")
		check()


func _process(delta: float) -> void:
	_check_left -= delta
	if _check_left <= 0.0:
		check()


## The date and time on this PC's own clock, as unix time (with any pretend date).
func now() -> float:
	var zone: int = Time.get_time_zone_from_system()["bias"]
	return Time.get_unix_time_from_system() + zone * 60.0 + _shift


## Pretend it's this date (YYYY-MM-DD) at the current time of day; "" for no festival at all.
## False if it isn't a date.
func pretend(date: String) -> bool:
	if date != "" and not _is_date(date):
		return false
	_off = date == ""
	_shift = 0
	if not _off:
		_shift = floori(Time.get_unix_time_from_datetime_string(date) / float(DAY)) * DAY - floori(now() / DAY) * DAY
	check()
	return true


static func _is_date(text: String) -> bool:
	var p := text.split("-")
	if p.size() != 3 or p[0].length() != 4 or not (p[0].is_valid_int() and p[1].is_valid_int() and p[2].is_valid_int()):
		return false
	var y := p[0].to_int()
	var month := p[1].to_int()
	if month < 1 or month > 12:
		return false
	var leap := y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)
	var month_days: int = [31, 29 if leap else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]
	return p[2].to_int() >= 1 and p[2].to_int() <= month_days


## Read the date again; emits `changed` when a festival began or ended.
func check() -> void:
	_check_left = CHECK_SECONDS
	var was := current
	current = null
	if not _off:
		for e in CALENDAR.events:
			if e.current_start(now()) >= 0:
				current = e
				break
	KiteType.open_festival = current.id if current else ""
	if current != was:
		changed.emit()


## Seconds until the festival going on now ends (0: none is on).
func seconds_left() -> float:
	if current == null:
		return 0.0
	return maxf(current.current_start(now()) + current.days * DAY - now(), 0.0)


## The next festival to start, soon enough to announce it (null: none within announce_days).
func coming() -> FestivalEvent:
	var best: FestivalEvent = null
	if _off:
		return null
	for e in CALENDAR.events:
		if e == current:
			continue
		if days_until(e) <= CALENDAR.announce_days and (best == null or days_until(e) < days_until(best)):
			best = e
	return best


## Whole days from today to the festival's next first day (1 = tomorrow).
func days_until(e: FestivalEvent) -> int:
	return floori(e.next_start(now()) / float(DAY)) - floori(now() / DAY)


## "April 14": the day a festival comes back.
func return_date(festival_id: String) -> String:
	var e := CALENDAR.find(festival_id)
	return "%s %d" % [MONTHS[e.start_month - 1], e.start_day] if e else ""


## "23 DAYS 06:12:33", or "06:12:33" on the last day.
static func countdown(seconds: float) -> String:
	var s := maxi(int(seconds), 0)
	var clock := "%02d:%02d:%02d" % [s % DAY / 3600, s % 3600 / 60, s % 60]
	var d := s / DAY
	return clock if d == 0 else "%d DAY%s %s" % [d, "" if d == 1 else "S", clock]


## Give a location the look of the festival going on now: its sky, light and fog, and its
## kites in the distance. Nothing changes when none is on.
func dress(location: Location, location_id: String) -> void:
	if current == null:
		return
	var look := current.look_for(location_id)
	for c in location.get_children():
		if c is Atmosphere and look:
			(c as Atmosphere).settings = look
	var count := current.sky_kites_for(location_id)
	if count > 0 and not current.sky_colors.is_empty():
		var sky := FestivalSky.new()
		sky.name = "FestivalSky"
		location.add_child(sky)
		sky.build(location, current.sky_colors, count, CALENDAR, look)
