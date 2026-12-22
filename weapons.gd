extends RefCounted

# Game balance. Keys match the baked asset, not the inventory slot.
const CALIBERS=["5,56 mm","12 gauge","9 mm","","","7,62 mm","Pháo sáng"]
const AIRDROP=["gun0_21","gun0_17","gun0_15","gun0_20","gun0_14"]
const PROFILE={
#   Model      name             pool  RPM   head/body/limb   yaw/pitch (mrad)   mag  m/s
	"gun0":    ["M4A1",            0,  650, [96,41,24],    6,17,30,125],
	"gun0_01": ["AK-12",           5,  600, [110,47,28],   9,24,30,120],
	"gun0_02": ["SCAR-L",          0,  710, [94,40,23],    5,16,30,131],
	"gun0_03": ["AKS-74U",         5,  520, [119,51,30],  10,28,20,136],
	"gun0_04": ["AKM",     5,  620, [96,41,24],    7,18,30,128],
	"gun0_06": ["M16A4",           0,  740, [91,39,23],    7,16,30,130],
	"gun0_07": ["AUG A3",          0,  770, [94,40,24],    6,19,30,135],
	"gun0_08": ["UMP9",            2,  850, [58,32,22],    5,11,30,98],
	"gun0_09": ["MP5",             2,  810, [61,34,23],    6,13,35,100],
	"gun0_10": ["Uzi",             2, 1000, [49,27,19],    8,10,25,91],
	"gun0_11": ["MAC-10",          2,  950, [52,29,20],    7,11,25,94],
	"gun0_13": ["MP7",             2,  790, [63,35,24],    6,14,32,102],
	"gun0_14": ["SVD",             5,  245, [148,66,38],   8,42,10,165],
	"gun0_15": ["Mk 14",           5,  275, [144,65,38],   8,44,10,170],
	"gun0_17": ["Barrett M82",     5,   40, [220,97,53],  11,82,5,185],
	"gun0_20": ["M24",             5,   55, [192,82,46],   8,58,5,171],
	"gun0_21": ["AWM",             5,   48, [208,89,49],  10,73,5,175],
	"gun1":    ["AA-12",           1,  165, [24,15,10],   12,63,6,78],
	"gun1_01": ["Remington 870",   1,   82, [30,20,13],   14,76,5,80],
	"gun1_02": ["Mossberg 590",    1,  110, [27,18,12],   17,82,4,72],
	"gun2":    ["Colt Python",     2,  210, [108,54,30],   8,42,6,93],
	"gun2_01": ["SIG P226",        2,  400, [72,36,22],    5,22,15,98],
	"gun2_02": ["Makarov PM",      2,  450, [66,33,20],    6,19,12,94],
	"gun2_04": ["Desert Eagle",    2,  420, [70,35,21],    5,20,15,97],
	"gun2_05": ["P2A1",            6,   38, [40,25,15],    9,35,1,54]
}

# Asset families determine handling and attachment masks, independently of hotkeys.
const RIFLE=0
const SHOTGUN=1
const PISTOL=2

static func family(key):
	return {"gun0":RIFLE,"gun1":SHOTGUN,"gun2":PISTOL}[key.get_slice("_",0)]

static func get_stats(key):
	var v=PROFILE[key]
	return {"name":v[0],"pool":v[1],"caliber":CALIBERS[v[1]],"rpm":v[2],"damage":v[3],
		"horizontal":v[4],"vertical":v[5],"capacity":v[6],"speed":v[7],
		"automatic":(key.begins_with("gun0") and v[2]>=500) or key=="gun1"}
