package com.terra.world.bridge

import com.terra.world.model.TerraSessionStore
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot

class TerraBridgePlugin(godot: Godot) : GodotPlugin(godot) {

    override fun getPluginName(): String = "TerraBridge"

    @UsedByGodot
    fun getSessionJson(): String {
        return TerraSessionStore.toJsonString()
    }

    @UsedByGodot
    fun exitWorld() {
        activity?.runOnUiThread {
            activity?.finish()
        }
    }
}