class_name Story
extends RefCounted
## Data driven story. Step types: talk, goto, enter_car, deliver, collect, race.

const NPCS := {
	"nasrin": {"name": "NAME_NASRIN", "avatar": "f2", "pos": Vector3(-38, 0, 89), "yaw": PI},
	"bahram": {"name": "NAME_BAHRAM", "avatar": "m2", "pos": Vector3(176, 0, 158), "yaw": PI},
	"sara": {"name": "NAME_SARA", "avatar": "f3", "pos": City.SARA_POS, "yaw": 0.0},
	"kaveh": {"name": "NAME_KAVEH", "avatar": "m3", "pos": City.KAVEH_POS, "yaw": PI},
}
const PHOTOS := [Vector3(-48, 0, 244), Vector3(30, 0, 232), Vector3(52, 0, 300), Vector3(-30, 0, 318), Vector3(6, 0, 350)]
const DELIVERIES := [Vector3(-144, 0, -72), Vector3(144, 0, 0), Vector3(0, 0, 216)]
const RACE := [Vector3(216, 0, 432), Vector3(216, 0, 288), Vector3(0, 0, 288), Vector3(-216, 0, 288), Vector3(-216, 0, 432), Vector3(36, 0, 432)]

const MISSIONS := [
	{"id": "M1", "reward": 200000, "steps": [
		{"type": "talk", "obj": "M1_O1", "npc": "nasrin", "lines": [["NAME_NASRIN", "DL_M1_1"], ["NAME_ARASH", "DL_M1_2"], ["NAME_NASRIN", "DL_M1_3"], ["NAME_ARASH", "DL_M1_4"], ["NAME_NASRIN", "DL_M1_5"]]},
	]},
	{"id": "M2", "reward": 250000, "steps": [
		{"type": "talk", "obj": "M2_O1", "npc": "bahram", "lines": [["NAME_BAHRAM", "DL_M2_1"], ["NAME_ARASH", "DL_M2_2"], ["NAME_BAHRAM", "DL_M2_3"]]},
		{"type": "enter_car", "obj": "M2_O2"},
		{"type": "goto", "obj": "M2_O3", "pos": Vector3(-252, 0, 147), "radius": 9.0, "car": true},
	]},
	{"id": "M3", "reward": 450000, "steps": [
		{"type": "talk", "obj": "M3_O1", "npc": "sara", "lines": [["NAME_SARA", "DL_M3_1"], ["NAME_SARA", "DL_M3_2"], ["NAME_ARASH", "DL_M3_3"]]},
		{"type": "deliver", "obj": "M3_O2", "points": DELIVERIES, "time": 180.0},
	]},
	{"id": "M4", "reward": 350000, "steps": [
		{"type": "collect", "obj": "M4_O1", "points": PHOTOS},
		{"type": "talk", "obj": "M4_O2", "npc": "sara", "lines": [["NAME_SARA", "DL_M4_1"], ["NAME_ARASH", "DL_M4_2"], ["NAME_SARA", "DL_M4_3"]]},
	]},
	{"id": "M5", "reward": 600000, "steps": [
		{"type": "talk", "obj": "M5_O1", "npc": "kaveh", "lines": [["NAME_KAVEH", "DL_M5_1"], ["NAME_KAVEH", "DL_M5_2"], ["NAME_ARASH", "DL_M5_3"]]},
		{"type": "race", "obj": "M5_O2", "points": RACE, "time": 170.0},
	]},
	{"id": "M6", "reward": 1000000, "steps": [
		{"type": "goto", "obj": "M6_O1", "pos": Vector3(396, 0, 485), "radius": 8.0, "lines": [["NAME_ARASH", "DL_M6_1"], ["NAME_ARASH", "DL_M6_2"]]},
		{"type": "talk", "obj": "M6_O2", "npc": "nasrin", "lines": [["NAME_NASRIN", "DL_M6_3"], ["NAME_ARASH", "DL_M6_4"]]},
	]},
	{"id": "M7", "reward": 420000, "steps": [
		{"type": "talk", "obj": "M7_O1", "npc": "kaveh", "lines": [["NAME_KAVEH", "DL_M7_1"], ["NAME_ARASH", "DL_M7_2"]]},
		{"type": "deliver", "obj": "M7_O2", "points": DELIVERIES, "time": 210.0},
		{"type": "talk", "obj": "M7_O3", "npc": "sara", "lines": [["NAME_SARA", "DL_M7_3"]]}
	]},
	{"id": "M8", "reward": 520000, "steps": [
		{"type": "talk", "obj": "M8_O1", "npc": "bahram", "lines": [["NAME_BAHRAM", "DL_M8_1"], ["NAME_ARASH", "DL_M8_2"]]},
		{"type": "race", "obj": "M8_O2", "points": RACE, "time": 185.0}
	]},
	{"id": "M9", "reward": 700000, "steps": [
		{"type": "collect", "obj": "M9_O1", "points": PHOTOS},
		{"type": "talk", "obj": "M9_O2", "npc": "nasrin", "lines": [["NAME_NASRIN", "DL_M9_1"], ["NAME_ARASH", "DL_M9_2"]]}
	]}

	,{"id": "M10", "reward": 380000, "steps": [
		{"type": "talk", "obj": "M10_O1", "npc": "sara", "lines": [["NAME_SARA", "DL_M10_1"], ["NAME_ARASH", "DL_M10_2"]]},
		{"type": "goto", "obj": "M10_O2", "pos": Vector3(396, 0, 485), "radius": 10.0, "lines": [["NAME_ARASH", "DL_M10_3"]]},
		{"type": "talk", "obj": "M10_O3", "npc": "kaveh", "lines": [["NAME_KAVEH", "DL_M10_4"]]}
	]},
	{"id": "M11", "reward": 460000, "steps": [
		{"type": "talk", "obj": "M11_O1", "npc": "bahram", "lines": [["NAME_BAHRAM", "DL_M11_1"]]},
		{"type": "collect", "obj": "M11_O2", "points": DELIVERIES},
		{"type": "talk", "obj": "M11_O3", "npc": "bahram", "lines": [["NAME_BAHRAM", "DL_M11_2"]]}
	]},
	{"id": "M12", "reward": 540000, "steps": [
		{"type": "talk", "obj": "M12_O1", "npc": "nasrin", "lines": [["NAME_NASRIN", "DL_M12_1"]]},
		{"type": "deliver", "obj": "M12_O2", "points": [Vector3(216, 0, 432), Vector3(216, 0, 288), Vector3(0, 0, 288)], "time": 240.0},
		{"type": "talk", "obj": "M12_O3", "npc": "nasrin", "lines": [["NAME_NASRIN", "DL_M12_2"]]}
	]}

]
