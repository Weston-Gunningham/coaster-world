class_name Designs
extends RefCounted
## Ready-made tracks. Written by tests/designs.gd, which has run every one of them. Change tests/designs.txt instead of this.

const LIST := [
	{ key = "junior", name = "Ladybug Loop", list = "stn stn stn u01+ u11+ u11+ u11+ u11+ u10+ l2 d01 d11 d11 d10 u01 u11 u10 l1 d01 d11 d10 l1 sr d01 d11 d10 r1 sr l1 l1" },
	{ key = "junior", name = "Garden Crawler", list = "stn stn stn stn u01+ u11+ u11+ u11+ u11+ u11+ u11+ u10+ l2 d01 d11 d11 d11 d10 l2 u01 u11 u11 u10 st d01 d11 d11 d10 r1 r1 u01 u10 d01 d10 l2 l1 sl sl l2 sr sr st d01 d11 d11 d10 l1 st" },
	{ key = "timber", name = "Old Howler", list = "stn stn stn stn st u01+ u12+ u22+ u22+ u22+ u21+ u10+ st l2~ l2~ d01 d12 d22 d22 d21 d11 d10 u01 u11 u11 u10 d01 d11 d11 d10 u01 u11 u11 u10 l3~ d01 d11 d10 u01 u11 u10 d01 d11 d11 d10 l2~ l3~ st d01 d11 d11 d10 r2~ st" },
	{ key = "timber", name = "Moonrunner", list = "stn stn stn stn stn st st u01+ u12+ u22+ u22+ u22+ u22+ u21+ u10+ l3~ l3~ st d01 d12 d22 d22 d22 d21 d11 d10 u01 u11 u11 u11 u11 u10 d01 d11 d11 d11 d11 d10 u01 u11 u11 u11 u10 st l3~ l3~ d01 d11 d11 d11 d10 u01 u11 u10 d01 d11 d10 r2~ r2~ d01 d11 d11 d10 r2~ r2~ st st st st st" },
	{ key = "mine", name = "Lost Lantern", list = "stn stn stn stn st l2 u01+ u12+ u22+ u22+ u21+ u10+ r2~ st d01 d11 d11 d11 d10 r1~ st r1~ u01 u11 u10 l2~ d01 d11 d11 d10 l2~ u01 u11 u10 d01 d11 d11 d10 d01 ld1~ ld1~ d10 st st st st st st st d01 d11 d10 l2~ r2~ st st st st r2~ r1~" },
	{ key = "mine", name = "Dead Mule Gulch", list = "stn stn stn stn st st u01+ u12+ u22+ u22+ u22+ u21+ u10+ l1~ l1~ d01 d12 d22 d21 d11 d10 u01 u11 u11 u10 r1~ r1~ d01 d11 d11 d10 l1~ st r1~ u01 u11 u10 d01 d11 d11 d10 l2~ d01 ld2~ d10 l3~ r3~ l3~ r2~ brk d01 d10 l1~ l1~" },
	{ key = "mouse", name = "Cheese Chase", list = "stn stn stn u01+ u12+ u22+ u22+ u21+ u10+ l1 st st l1 r1 st r1 l1 st l1 d01 d11 d10 r1 r1 st d01 d11 d10 st l1 l1 d01 d11 d10 r1 st r1 d01 rd2 d10 st st st st st st st st st st st st st r2 st st st st st st st st brk d01 d10 l2 l1 d01 d11 d10" },
	{ key = "looper", name = "Loop Hound One", list = "stn stn stn stn u01+ u12+ u22+ u22+ u22+ u21+ u10+ st r2~ r2~ d01 d12 d22 d22 d21 d10 st lpl st r3~ r3~ zgr st ckr st brl brk l2~ l1~ sl st st st st d01 d10 sl d01 d11 d10 sl sl r1~ r1~ d01 d10 st" },
	{ key = "looper", name = "Double Knot", list = "stn stn stn stn st u01+ u12+ u22+ u22+ u22+ u22+ u21+ u10+ l2~ l2~ d01 d12 d22 d22 d22 d21 d11 d10 st lpl lpl st u01 u11 u11 u11 u10 l3~ l3~ d01 d11 d11 d10 st ckr ckr st brk l2~ sl l3~ st st d01 d11 d10 r1~ r1~ d01 d10 d01 d10" },
	{ key = "hanger", name = "Bat's Breakfast", list = "stn stn stn stn st u01+ u12+ u22+ u22+ u22+ u22+ u21+ u10+ st r2~ r2~ d01 d12 d22 d22 d21 d11 d10 st lpl st r3~ r3~ zgr st brl st brk r2~ d01 rd2~ d10 r3~ l2~ st st st d01 d11 d10 r2~ l2~ l2~ l3~ st" },
	{ key = "comet", name = "First Light", list = "stn stn stn stn bst bst bst bst bst u03 u33 u33 u33 u32 u21 u10 d01 d12 d23 d33 d33 d33 d30 brk l3~ l3~ u01 u11 u11 u10 d01 d11 d10 zgl st brk brk l3~ r2~ st st st d01 d10 l3~ l2~ l2~ r2~" },
	{ key = "comet", name = "Night Mail", list = "stn stn stn stn bst bst bst bst bst u03 u33 u33 u32 u21 u10 d01 d12 d23 d33 d33 d30 brk r3~ r3~ st zgr u01 u11 u10 d01 d11 d10 brl st brk st st st r3~ st r2~" },
	{ key = "flume", name = "Beaver Run", list = "stn stn stn l2 u01+ u12+ u22+ u21+ u10+ l1 st r1 r1 st l1 st fall l1 st l1 d01 d12 d22 d21 d10 st st churn l1 r1 r2 st sr l1 l1 st st" },
	{ key = "flume", name = "Sawmill Drop", list = "stn stn stn stn u01+ u12+ u22+ u22+ u22+ u21+ u10+ l2 st churn r1 l1 d01 d11 d11 d10 l2 fall st r1 l1 st d01 d12 d22 d22 d21 d10 st st st l2 sl sr sl st d01 d10 l2" },
	{ key = "tubes", name = "Lazy Ribbon", list = "stn stn stn st u01+ u12+ u22+ u22+ u21+ u10+ st r1 st st rd1 st st l1 st r1 st d01 d10 r2 sl st st d01 d12 d21 ld1 d10 l1 l1 d01 d11 d10" },
	{ key = "tubes", name = "Corkscrew Creek", list = "stn stn stn u01+ u12+ u22+ u22+ u22+ u21+ u10+ st l1 ld1 ld1 ld1 st r1 st d01 d10 st l1 r1 d01 d10 d01 d12 d21 rd1 d10 r2 sl sl st st l2 st st st sl st r1 r1" },
	{ key = "rapids", name = "Muddy Boots", list = "stn stn stn u01+ u11+ u11+ u11+ u11+ u11+ u10+ l2 churn st fall r2 churn churn l3 churn d01 d11 d10 churn l2 st churn r2 l2 churn l3 sr sr sr sr r3 d01 d11 d10 l2 l2 d01 d10 d01 d10" },
	{ key = "plunge", name = "The Big Wet One", list = "stn stn stn st u01+ u12+ u22+ u22+ u22+ u22+ u21+ u10+ l2 st st l2 st d01 d12 d22 d22 d22 d21 d11 d10 st st st st d01 d10 l2 st st l2 d01 d11 d10" },
	{ key = "rail", name = "Round the Rosebushes", list = "stn stn stn stn stn st st st l3 st st st st l3 st st st st st l3 st r2 l2 st st l3 r2 r2 st st r2 u01 u11 u11 u10 r2 d01 d11 d11 d10" },
	{ key = "karts", name = "Hairpin Hill", list = "stn stn stn st st st l1 st st r1 u01 u10 r1 st l1 st st l1 st st d01 d10 l1 st r1 st l1 st l3 sr r3 sr l1 l1" },
]
static func of(key: String) -> Array: return LIST.filter(func(d: Dictionary) -> bool: return d.key == key)
