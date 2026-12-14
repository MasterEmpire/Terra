package com.terra.world

import android.os.Bundle
import android.util.Log
import com.terra.world.model.TerraDefaults
import com.terra.world.model.TerraSessionStore
import org.godotengine.godot.GodotActivity

class WorldActivity : GodotActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        TerraSessionStore.worldId = intent.getStringExtra(EXTRA_WORLD_ID) ?: TerraDefaults.starterWorld.id
        TerraSessionStore.worldName = intent.getStringExtra(EXTRA_WORLD_NAME) ?: TerraDefaults.starterWorld.name
        TerraSessionStore.worldPath = intent.getStringExtra(EXTRA_WORLD_PATH) ?: ""
        TerraSessionStore.worldFormat = intent.getStringExtra(EXTRA_WORLD_FORMAT) ?: "BUILTIN"
        TerraSessionStore.worldsDir = intent.getStringExtra(EXTRA_WORLDS_DIR) ?: ""
        TerraSessionStore.playerName = intent.getStringExtra(EXTRA_PLAYER_NAME) ?: "Explorer"
        TerraSessionStore.shirtHex = intent.getStringExtra(EXTRA_SHIRT_HEX) ?: "#10B981"
        TerraSessionStore.pantsHex = intent.getStringExtra(EXTRA_PANTS_HEX) ?: "#1E293B"
        TerraSessionStore.skinHex = intent.getStringExtra(EXTRA_SKIN_HEX) ?: "#C68642"

        Log.i("TerraWorldActivity", "Launching world=${TerraSessionStore.worldName} path=${TerraSessionStore.worldPath}")
        super.onCreate(savedInstanceState)
    }

    companion object {
        const val EXTRA_WORLD_ID = "extra_world_id"
        const val EXTRA_WORLD_NAME = "extra_world_name"
        const val EXTRA_WORLD_PATH = "extra_world_path"
        const val EXTRA_WORLD_FORMAT = "extra_world_format"
        const val EXTRA_WORLDS_DIR = "extra_worlds_dir"
        const val EXTRA_PLAYER_NAME = "extra_player_name"
        const val EXTRA_SHIRT_HEX = "extra_shirt_hex"
        const val EXTRA_PANTS_HEX = "extra_pants_hex"
        const val EXTRA_SKIN_HEX = "extra_skin_hex"
    }
}