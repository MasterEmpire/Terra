package com.terra.world.model

import org.json.JSONObject

data class AvatarStyle(
    val id: String,
    val label: String,
    val shirtHex: String,
    val pantsHex: String,
    val skinHex: String
)

data class WorldEntry(
    val id: String,
    val name: String,
    val subtitle: String,
    val sizeLabel: String,
    val localPath: String? = null,
    val downloadUrl: String? = null,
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
        subtitle = "Built-in district • Walk-in café, chairs, trees & streetlamps",
        sizeLabel = "Built-in",
        localPath = null,
        isBuiltIn = true,
        onlineCount = 1
    )
}

object TerraSessionStore {
    @Volatile var worldId: String = TerraDefaults.starterWorld.id
    @Volatile var worldName: String = TerraDefaults.starterWorld.name
    @Volatile var worldPath: String = ""
    @Volatile var playerName: String = "Explorer"
    @Volatile var shirtHex: String = "#10B981"
    @Volatile var pantsHex: String = "#1E293B"
    @Volatile var skinHex: String = "#C68642"

    fun toJsonString(): String {
        return JSONObject().apply {
            put("world_id", worldId)
            put("world_name", worldName)
            put("world_path", worldPath)
            put("player_name", playerName)
            put("shirt_hex", shirtHex)
            put("pants_hex", pantsHex)
            put("skin_hex", skinHex)
        }.toString()
    }
}