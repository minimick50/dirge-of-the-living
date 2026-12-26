extends Node
## Persistent state: progression, army roster, quests, saving.

signal changed
signal levelled(lv: int)
signal toast(text: String, kind: String)
signal quest_changed

const SAVE := "user://save.json"
var level := 1; var xp := 0; var souls := 0; var points := 1
var skills := {"lance": 1}
var practice := {}         # how often each spell has done what it was asked
var forms := {}            # and what you told it to be
var stars: Array = []      # the ones you have lit
var years := {}; var yp := 0  # past the last level
var bar: Array = ["lance", "", "", "", ""]
var bag: Array = ["st0", "sh0"]; var worn := {"staff": "st0", "shroud": "sh0", "relic": "", "charm": "", "mask": ""}
var flags := {}            # story and world facts
var roster: Array = []     # {kind, src, name, epi, lv, kills, id}
var lts: Array = []        # raised bosses, by unit id
var lt_on: Array = []      # which of them walk with you
var step := 0              # main quest step
var pos := Vector3.ZERO
var kills := 0; var raised := 0; var time := 0.0; var deaths := 0
var next_id := 1
var world: Node; var player: Node; var hud: Node; var main: Node; var director: Node
var difficulty := 1  # 0 story 1 normal 2 cruel

func reset() -> void:
	level = 1; xp = 0; souls = 0; points = 1; skills = {"lance": 1}; bar = ["lance", "", "", "", ""]; bag = ["st0", "sh0"]; worn = {"staff": "st0", "shroud": "sh0", "relic": "", "charm": "", "mask": ""}
	flags = {}; roster = []; lts = []; lt_on = []; step = 0; kills = 0; raised = 0; time = 0.0; deaths = 0; next_id = 1; pos = Vector3.ZERO; practice = {}; forms = {}; stars = []; years = {}; yp = 0

func nb(k: String) -> int: return int(flags.get("nb_" + k, 0))  # tier of a necropolis building
func ng() -> int: return int(flags.get("ng", 0))  # how many times the dawn has been let back in
func maxlv() -> int: return Data.MAXLV + 10 * mini(ng(), 3)
func path(k: String) -> int: return 0 if flags.get("path", "") != k else (2 if level >= 20 else 1)
func lt_max() -> int: return (3 if nb("hall") >= 2 else 2) + int(main != null and main.growth != null and main.growth.whole("crown"))
func prayed() -> float: return 1.0 + .006 * stars.size() + .011 * maxi(level - 5, 0)  # they look up too, and it does them good. And they have heard of you
func circle(s: String) -> int: return 1 if not Data.PR.has(s) else 1 + int(int(practice.get(s, 0)) >= Data.PR[s][0]) + int(int(practice.get(s, 0)) >= Data.PR[s][1])
func form(s: String) -> int: return int(forms.get(s, 0)) if circle(s) >= 2 else 0
func full(s: String) -> bool: return circle(s) >= 3
func kin(k: String) -> int: var n := int(flags.get("rz_" + k, 0)); return Data.KIN_AT.filter(func(q): return n >= q).size() if Data.TIERS.has(k) else 0
func spent(t: int) -> int: return skills.keys().reduce(func(a, s): return a + (int(skills[s]) if Data.SKILLS[s].t == t else 0), 0)
func face(k: String) -> bool: return worn.mask != "" and Data.ITEMS[worn.mask].face == k  # whose you have got on
func temper(id: String) -> int: return int(flags.get("tm_" + id, 0))
func rank(s: String) -> int: return int(skills.get(s, 0))
func has(f: String) -> bool: return bool(flags.get(f, false))
func put(f: String, v: Variant = true) -> void: flags[f] = v; quest_changed.emit()

func stat(k: String) -> float:
	var t := 0.0
	for s in worn:
		if worn[s] != "" and Data.ITEMS[worn[s]].has(k): t += float(Data.ITEMS[worn[s]][k]) * (1.0 + .2 * temper(worn[s]))
	for s in Data.SETS: for n in [2, 3]: if pieces(s) >= n: t += float(Data.SETS[s][n - 1].get(k, 0.0))
	return t + boon(k) + (main.realm.boon(k) if main and main.realm else 0.0) + (main.growth.boon(k) if main and main.growth else 0.0) + (main.lake.boon(k) if main and main.lake else 0.0) + (main.town.boon(k) if main and main.town else 0.0)
func pieces(s: String) -> int:
	var n := 0
	for w in worn: n += int(worn[w] != "" and Data.ITEMS[worn[w]].get("set", "") == s)
	return n
func boon(k: String) -> float: return main.deep.boon(k) if main and main.deep and main.deep.on else 0.0  # gifts of the Long Stair
func max_hp() -> float: return (130.0 + 20.0 * level + stat("hp")) * [1.35, 1.0, .85][difficulty] * (1.0 + boon("life") + main_("life%") + .04 * rank("immune"))
func main_(k: String) -> float: return main.growth.boon(k) if main and main.growth else 0.0
func max_ess() -> float: return (90.0 + 2.5 * level + 15.0 * rank("well") + stat("ess")) * (1.0 + main_("soul%"))
func ess_regen() -> float: return (3.2 + 0.12 * level) * (1.0 + 0.12 * rank("well")) * (1.0 + .12 * nb("well")) * (1.0 + boon("regen") + main_("soul%"))
func power() -> float: return (1.0 + 0.19 * (level - 1) + 0.003 * (level - 1) * (level - 1)) * (1.0 + stat("dmg") + .03 * int(flags.get("drunk", 0))) * (1.0 + (.3 * main.brew.mine("fury") if main and main.brew else 0.0))
func minion_dmg() -> float: return 1.0 + 0.12 * rank("might") + stat("minion") + .06 * int(flags.get("rite_edge", 0)) + (.12 if path("grave") > 0 else 0.0) + boon("mdmg") + (main.lake.singing() if main and main.lake else 0.0) + .03 * int(flags.get("drunk", 0))
func minion_hp() -> float: return 1.0 + 0.14 * rank("flesh") + stat("minion") * .5 + .08 * int(flags.get("rite_sinew", 0)) + boon("mhp")
func command() -> int: return 4 + int(level * 0.5) + 2 * rank("legion") + int(stat("cmd")) + int(flags.get("cmd_bonus", 0)) + (4 if path("grave") > 0 else 0)
func used() -> int:
	var n := 0
	for r in roster: n += 0 if r.has("bound") else int(Data.UNITS[r.kind].cost)
	return n
func cdr() -> float: return maxf(1.0 - stat("cdr"), .4)

func gain(n: int) -> void:
	var more := int(n * (1.0 + .08 * nb("library")) * (1.1 if time < float(flags.get("tw_rest", -1.0)) else 1.0)); xp += more; if hud: hud.fed(more)
	while level < maxlv() and xp >= Data.need(level):
		xp -= Data.need(level); level += 1; points += 1; levelled.emit(level)
	while level >= maxlv() and xp >= Data.need(level):
		xp -= Data.need(level); yp += 1; toast.emit("Another year in the ground. It is starting to count   (Tab, Sky)", "soul"); if not has("yr_met"): put("yr_met"); director.voice("yr1")
	changed.emit()

func can_learn(s: String) -> bool:
	var d: Dictionary = Data.SKILLS[s]
	return points > 0 and d.t < 4 and rank(s) < d.max and level >= d.lv and (not d.has("req") or rank(d.req) > 0) and spent(d.t) >= int(d.get("tree", 0))
func learn(s: String) -> bool:
	if not can_learn(s): return false
	points -= 1; skills[s] = rank(s) + 1
	if rank(s) == 1 and Data.SKILLS[s].get("act", false): slot(s)
	changed.emit(); return true
func slot(s: String) -> void:
	if s in bar: return
	for i in bar.size():
		if bar[i] == "": bar[i] = s; return
func respec() -> void:
	var n := 0
	for s in skills: if Data.SKILLS[s].t < 4: n += int(skills[s])
	var t := rank("titan"); skills = {"lance": 1}; points += n - 1; bar = ["lance", "", "", "", ""]
	if t: skills["titan"] = 1; slot("titan")
	changed.emit()

func give(id: String) -> void:
	if id in bag: souls += 150; toast.emit("+150 souls", "soul"); return
	bag.append(id); var it: Dictionary = Data.ITEMS[id]; toast.emit(it.n, "item%d" % it.q)
	if worn[it.s] == "" or Data.ITEMS[worn[it.s]].q < it.q: equip(id)
	changed.emit()
func equip(id: String) -> void:
	worn[Data.ITEMS[id].s] = id
	if player and player.has_method("dress"): player.dress()
	changed.emit()

func save_game() -> void:
	if player: pos = player.global_position if not main else (main.deep.door if main.deep.on else (main.village.gate(main.village.on) if main.village.on >= 0 else (main.wyrm.safe if main.wyrm.on else (main.borrow.home if main.borrow.on() else player.global_position))))
	var d := {}
	for k in ["level", "xp", "souls", "points", "skills", "bar", "bag", "worn", "flags", "roster", "lts", "lt_on", "step", "kills", "raised", "time", "deaths", "next_id", "difficulty", "practice", "forms", "stars", "years", "yp"]: d[k] = get(k)
	d["pos"] = [pos.x, pos.y, pos.z]
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(d)); f.close(); DirAccess.rename_absolute(SAVE + ".tmp", SAVE)
func has_save() -> bool: return FileAccess.file_exists(SAVE)
func load_game() -> bool:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not d is Dictionary: return false
	reset()
	for k in d:
		if k == "pos": pos = Vector3(d.pos[0], d.pos[1], d.pos[2])
		elif get(k) is int: set(k, int(d[k]))
		else: set(k, d[k])
	worn.merge({"charm": "", "mask": ""})
	return true
