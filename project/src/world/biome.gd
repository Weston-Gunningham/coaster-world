class_name Biome
extends RefCounted
## How each kind of place looks. Colours are the paint for the ground, its layers and its water.
## hills, rough, lift, river, mesa, snow, rock and beach made the old, hilly land. Flat land has soils: which noise (0 fields, 1 patches, 3 woods), from, to, how ragged, soil.

# wild plant species, in the order of Nature.WILD
enum { OAK, BIRCH, PINE, SPRUCE, PALM, CACTUS, MAPLE, SHRUB, BOULDER, DEAD, JACARANDA, SNOWPINE, FERN, REED }

const ALL := {
	meadow = { name = "Clover Hollow", ground = 0, soils = [[3, 168, 999, 0.1, 5], [0, 176, 999, 0.2, 5]], hills = 6.0, rough = 1.5, lift = 3.2, river = 0.085, mesa = 0.0, woods = 0.42, scatter = 0.015, snow = 0, rock = 0, beach = 1,
		trees = [0, 0, 1, 1, 0, 7, 7, 2, 8], grass = "#80bf57", lush = "#5ea653", sand = "#e2c184", dirt = "#a96f4c", rock_c = "#8d8a9c", snow_c = "#f2f3f7",
		layers = ["#b8643f", "#d08a55", "#9a4f3c", "#c67748"], water = "#2f9fb0", deep = "#1f6f96", sky = "#9fdcee", haze = "#d9f0e4", sun = "#fff0d0", amb = "#8fa8d8", amb2 = "#6d5a78" },
	maple = { name = "Maplewick", ground = 0, soils = [[3, 168, 999, 0.1, 5], [1, 198, 999, 0.25, 2]], hills = 9.0, rough = 2.0, lift = 4.5, river = 0.06, mesa = 0.0, woods = 0.6, scatter = 0.03, snow = 0, rock = 26, beach = 1,
		trees = [6, 6, 6, 10, 1, 2, 7, 8], grass = "#a9a84a", lush = "#8f9444", sand = "#d9b27c", dirt = "#94603f", rock_c = "#8a8394", snow_c = "#f2f3f7",
		layers = ["#8f4b3a", "#b26a45", "#7c4038", "#a55b40"], water = "#3c8fa8", deep = "#2a6288", sky = "#f4cf9f", haze = "#f8e3c0", sun = "#ffe2b0", amb = "#a59ac8", amb2 = "#7a5668" },
	mesa = { name = "Coyote Mesa", ground = 1, soils = [[3, 206, 999, 0.25, 3], [1, 164, 999, 0.25, 2]], hills = 11.0, rough = 1.6, lift = 5.0, river = 0.05, mesa = 5.0, woods = 0.08, scatter = 0.018, snow = 0, rock = 0, beach = 1,
		trees = [5, 5, 7, 8, 8, 9], grass = "#b3a557", lush = "#8f9a50", sand = "#e6b878", dirt = "#c47a4c", rock_c = "#b8644a", snow_c = "#f6ead0",
		layers = ["#c9593c", "#e08a4e", "#a8423a", "#efac6b"], water = "#2fa79c", deep = "#1d7389", sky = "#8fd4ea", haze = "#fbe2b8", sun = "#fff0c8", amb = "#98a4d0", amb2 = "#8a5a58" },
	coast = { name = "Pelican Keys", ground = 0, soils = [[0, 0, 108, 0.12, 1], [3, 168, 999, 0.1, 5]], hills = 7.5, rough = 2.2, lift = -0.4, river = 0.0, mesa = 0.0, woods = 0.35, scatter = 0.03, snow = 0, rock = 0, beach = 2,
		trees = [4, 4, 4, 12, 7, 8], grass = "#7cbc58", lush = "#4fa35c", sand = "#f4dda0", dirt = "#bb8658", rock_c = "#9c93a0", snow_c = "#ffffff",
		layers = ["#d9a56a", "#ecc98c", "#c48a5a", "#e4b678"], water = "#35bdb8", deep = "#1f86ae", sky = "#86dcf2", haze = "#d8f6ee", sun = "#fff4d6", amb = "#8fb4e0", amb2 = "#7f7088" },
	alpine = { name = "Frostfell Pass", ground = 0, soils = [[3, 214, 999, 0.25, 3], [0, 122, 999, 0.2, 4], [3, 168, 999, 0.1, 5]], hills = 17.0, rough = 2.6, lift = 7.0, river = 0.055, mesa = 0.0, woods = 0.55, scatter = 0.03, snow = 15, rock = 30, beach = 0,
		trees = [3, 3, 2, 11, 8], grass = "#83b56f", lush = "#639a68", sand = "#c9bca0", dirt = "#86695a", rock_c = "#7d809a", snow_c = "#eef3fb",
		layers = ["#6b6484", "#8a83a0", "#575272", "#7a7592"], water = "#3f9ac0", deep = "#2a6496", sky = "#b8dcf4", haze = "#e8f2fa", sun = "#fff6e6", amb = "#9ab0e6", amb2 = "#6a6890" },
	ember = { name = "Cinder Isle", ground = 2, soils = [[1, 190, 999, 0.25, 3], [3, 176, 999, 0.15, 5]], hills = 13.0, rough = 2.4, lift = 3.0, river = 0.07, mesa = 0.0, woods = 0.22, scatter = 0.02, snow = 0, rock = 18, beach = 1,
		trees = [9, 12, 4, 8, 8, 7], grass = "#8a9a4e", lush = "#6a8f56", sand = "#8f86a0", dirt = "#94859e", rock_c = "#6f6786", snow_c = "#d8d0da",
		layers = ["#5a4664", "#c4553c", "#463a5a", "#e07a44"], water = "#2f9a9f", deep = "#1c5f86", sky = "#e7a58c", haze = "#f3cfb0", sun = "#ffdcb8", amb = "#9a90c8", amb2 = "#7a4a5a" },
}

static func ground_colors(b: String) -> Array[Color]:
	var B: Dictionary = ALL[b]
	return [Color(B.grass), Color(B.sand), Color(B.dirt), Color(B.rock_c), Color(B.snow_c), Color(B.lush), Color("#d8c3a8"), Color("#c9a79a")]
