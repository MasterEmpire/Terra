package com.terra.world.model

import org.json.JSONObject

data class AvatarStyle(
    val id: String,
    val label: String,
    val shirtHex: String,
    val pantsHex: String,
    val skinHex: String
)

enum class WorldFormat {
    BUILTIN,
    JSON,
    GLB
}

data class WorldEntry(
    val id: String,
    val name: String,
    val subtitle: String,
    val sizeLabel: String,
    val localPath: String? = null,
    val downloadUrl: String? = null,
    val format: WorldFormat = WorldFormat.BUILTIN,
    val isBuiltIn: Boolean = false,
    val onlineCount: Int = 1
)

object TerraDefaults {
    val avatarStyles = listOf(
        AvatarStyle("emerald", "Bole Street", "#10B981", "#1E293B", "#C68642"),
        AvatarStyle("amber", "Espresso Warm", "#F59E0B", "#292524", "#8D5524"),
        AvatarStyle("sky", "Skyline", "#38BDF8", "#0F172A", "#F1C27D"),
        AvatarStyle("crimson", "Nightlife", "#F43F5E", "#18181B", "#A5694F")
    )

    val starterWorld = WorldEntry(
        id = "starter_bole_plaza",
        name = "Bole Starter Plaza & Café",
        subtitle = "Built-in district • Walk-in café, interactive chairs, retro taxi & lamps",
        sizeLabel = "Built-in",
        localPath = null,
        format = WorldFormat.BUILTIN,
        isBuiltIn = true,
        onlineCount = 1
    )

    val sampleCityJson: String = """
{
  "name": "Neon Sunset Avenue",
  "spawn": [0, 1.5, 11],
  "atmosphere": {
    "night": true,
    "sky_top": "#0A1026",
    "sky_horizon": "#3B1D4A",
    "ground": "#0B0E17",
    "sun_energy": 0.55,
    "ambient_energy": 0.55,
    "fog_enabled": true,
    "fog_color": "#1E1B3A",
    "fog_density": 0.008
  },
  "nodes": [
    { "type": "box", "pos": [0, -0.5, 0], "size": [70, 1, 70], "color": "#1F2430" },
    { "type": "box", "pos": [0, 0.02, 8], "size": [70, 0.05, 8], "color": "#141720" },
    { "type": "box", "pos": [-12, 0.05, 8], "size": [2.8, 0.02, 0.5], "color": "#FBBF24" },
    { "type": "box", "pos": [0, 0.05, 8], "size": [2.8, 0.02, 0.5], "color": "#FBBF24" },
    { "type": "box", "pos": [12, 0.05, 8], "size": [2.8, 0.02, 0.5], "color": "#FBBF24" },

    {
      "type": "group",
      "pos": [0, 0, -8],
      "children": [
        { "type": "box", "pos": [0, 0.1, 0], "size": [15, 0.2, 11], "color": "#4A3525" },
        { "type": "box", "pos": [0, 2.3, -5.3], "size": [15, 4.4, 0.4], "color": "#1E293B" },
        { "type": "box", "pos": [-7.3, 2.3, 0], "size": [0.4, 4.4, 11], "color": "#1E293B" },
        { "type": "box", "pos": [7.3, 2.3, 0], "size": [0.4, 4.4, 11], "color": "#1E293B" },
        { "type": "box", "pos": [-4.8, 2.3, 5.3], "size": [5.0, 4.4, 0.2], "color": "#38BDF8", "alpha": 0.35, "roughness": 0.1 },
        { "type": "box", "pos": [4.8, 2.3, 5.3], "size": [5.0, 4.4, 0.2], "color": "#38BDF8", "alpha": 0.35, "roughness": 0.1 },
        { "type": "box", "pos": [0, 4.65, 0], "size": [16.2, 0.35, 12.2], "color": "#0F172A" },
        { "type": "box", "pos": [0, 4.88, 5.9], "size": [15.8, 0.12, 0.15], "color": "#10B981", "emission": "#10B981", "emission_energy": 2.4 },
        { "type": "label", "pos": [0, 5.55, 5.8], "text": "TERRA LOUNGE", "font_size": 76, "color": "#34D399" },
        { "type": "light", "light_type": "omni", "pos": [0, 3.8, 0], "color": "#FDE68A", "energy": 2.2, "range": 15 },
        { "type": "seat", "pos": [-3.0, 0.3, -1.0], "size": [0.7, 0.48, 0.7], "color": "#F43F5E" },
        { "type": "seat", "pos": [3.0, 0.3, -1.0], "size": [0.7, 0.48, 0.7], "color": "#F43F5E" }
      ]
    },

    {
      "type": "group",
      "pos": [6, 0, 8],
      "rot": [0, -12, 0],
      "children": [
        { "type": "box", "pos": [0, 0.55, 0], "size": [3.8, 0.7, 1.8], "color": "#F59E0B", "metallic": 0.5, "roughness": 0.3 },
        { "type": "box", "pos": [-0.2, 1.15, 0], "size": [2.0, 0.65, 1.6], "color": "#38BDF8", "alpha": 0.55 },
        { "type": "cylinder", "pos": [-1.15, 0.32, 0.92], "rot": [90, 0, 0], "radius": 0.32, "height": 0.22, "color": "#111827" },
        { "type": "cylinder", "pos": [1.15, 0.32, 0.92], "rot": [90, 0, 0], "radius": 0.32, "height": 0.22, "color": "#111827" },
        { "type": "cylinder", "pos": [-1.15, 0.32, -0.92], "rot": [90, 0, 0], "radius": 0.32, "height": 0.22, "color": "#111827" },
        { "type": "cylinder", "pos": [1.15, 0.32, -0.92], "rot": [90, 0, 0], "radius": 0.32, "height": 0.22, "color": "#111827" },
        { "type": "box", "pos": [-1.92, 0.6, -0.55], "size": [0.1, 0.22, 0.35], "color": "#FEF08A", "emission": "#FEF08A", "emission_energy": 2.5 },
        { "type": "box", "pos": [-1.92, 0.6, 0.55], "size": [0.1, 0.22, 0.35], "color": "#FEF08A", "emission": "#FEF08A", "emission_energy": 2.5 }
      ]
    },

    { "type": "box", "pos": [-18, 6, -8], "size": [10, 12, 11], "color": "#26334D" },
    { "type": "prism", "pos": [-18, 13.5, -8], "size": [11, 3, 12], "color": "#F43F5E" },
    { "type": "box", "pos": [18, 7.5, -8], "size": [10, 15, 11], "color": "#312E81" },
    { "type": "box", "pos": [18, 15.1, -8], "size": [10.4, 0.2, 11.4], "color": "#38BDF8", "emission": "#38BDF8", "emission_energy": 2.0 }
  ]
}
""".trimIndent()
}

object TerraSessionStore {
    @Volatile var worldId: String = TerraDefaults.starterWorld.id
    @Volatile var worldName: String = TerraDefaults.starterWorld.name
    @Volatile var worldPath: String = ""
    @Volatile var worldFormat: String = "BUILTIN"
    @Volatile var worldsDir: String = ""
    @Volatile var playerName: String = "Explorer"
    @Volatile var shirtHex: String = "#10B981"
    @Volatile var pantsHex: String = "#1E293B"
    @Volatile var skinHex: String = "#C68642"

    fun toJsonString(): String {
        return JSONObject().apply {
            put("world_id", worldId)
            put("world_name", worldName)
            put("world_path", worldPath)
            put("world_format", worldFormat)
            put("worlds_dir", worldsDir)
            put("player_name", playerName)
            put("shirt_hex", shirtHex)
            put("pants_hex", pantsHex)
            put("skin_hex", skinHex)
        }.toString()
    }
}