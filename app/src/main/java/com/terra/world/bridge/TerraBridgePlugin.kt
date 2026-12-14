package com.terra.world.bridge

import android.util.Log
import com.terra.world.model.TerraSessionStore
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot

class TerraBridgePlugin(godot: Godot) : GodotPlugin(godot) {

    init {
        Log.i("TerraBridge", "TerraBridgePlugin initialized")
    }

    override fun getPluginName(): String = "TerraBridge"

    @UsedByGodot
    fun getSessionJson(): String {
        val json = TerraSessionStore.toJsonString()
        Log.i("TerraBridge", "getSessionJson -> $json")
        return json
    }

    @UsedByGodot
    fun exitWorld() {
        Log.i("TerraBridge", "exitWorld called")
        activity?.runOnUiThread {
            activity?.finish()
        }
    }
}