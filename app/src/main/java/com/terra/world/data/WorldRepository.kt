package com.terra.world.data

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import com.terra.world.model.TerraDefaults
import com.terra.world.model.WorldEntry
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.util.Locale
import java.util.concurrent.TimeUnit

object WorldRepository {
    private const val PREFS_NAME = "terra_prefs"
    private const val KEY_PLAYER_NAME = "player_name"
    private const val KEY_AVATAR_ID = "avatar_id"
    private const val KEY_SAVED_WORLDS = "saved_worlds"

    private val httpClient = OkHttpClient.Builder()
        .connectTimeout(20, TimeUnit.SECONDS)
        .readTimeout(60, TimeUnit.SECONDS)
        .build()

    fun getPlayerName(context: Context): String {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_PLAYER_NAME, "Explorer") ?: "Explorer"
    }

    fun savePlayerName(context: Context, name: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_PLAYER_NAME, name.trim().ifEmpty { "Explorer" })
            .apply()
    }

    fun getSelectedAvatarId(context: Context): String {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_AVATAR_ID, TerraDefaults.avatarStyles.first().id)
            ?: TerraDefaults.avatarStyles.first().id
    }

    fun saveSelectedAvatarId(context: Context, avatarId: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_AVATAR_ID, avatarId)
            .apply()
    }

    fun getWorldsDir(context: Context): File {
        return File(context.filesDir, "worlds").apply {
            if (!exists()) mkdirs()
        }
    }

    fun listWorlds(context: Context): List<WorldEntry> {
        val result = mutableListOf(TerraDefaults.starterWorld)
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_SAVED_WORLDS, "[]") ?: "[]"
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                val path = obj.optString("localPath", "")
                val f = File(path)
                if (path.isNotBlank() && f.exists() && f.length() > 0L) {
                    result.add(
                        WorldEntry(
                            id = obj.getString("id"),
                            name = obj.getString("name"),
                            subtitle = obj.optString("subtitle", "Imported 3D World (.glb)"),
                            sizeLabel = formatSize(f.length()),
                            localPath = f.absolutePath,
                            isBuiltIn = false,
                            onlineCount = 1
                        )
                    )
                }
            }
        } catch (_: Exception) {}
        return result
    }

    suspend fun importLocalGlb(context: Context, uri: Uri): WorldEntry = withContext(Dispatchers.IO) {
        val displayName = resolveDisplayName(context, uri)
        val cleanName = displayName.substringBeforeLast('.').ifBlank { "Custom World" }
        val ext = displayName.substringAfterLast('.', "glb").lowercase(Locale.US)
        val safeExt = if (ext == "gltf") "gltf" else "glb"

        val id = "world_${System.currentTimeMillis()}"
        val destFile = File(getWorldsDir(context), "$id.$safeExt")

        context.contentResolver.openInputStream(uri)?.use { input ->
            FileOutputStream(destFile).use { output ->
                input.copyTo(output)
            }
        } ?: throw IllegalStateException("Could not read selected file.")

        if (destFile.length() == 0L) {
            destFile.delete()
            throw IllegalStateException("Selected 3D file is empty.")
        }

        val entry = WorldEntry(
            id = id,
            name = cleanName,
            subtitle = "Local 3D Scene ($safeExt)",
            sizeLabel = formatSize(destFile.length()),
            localPath = destFile.absolutePath,
            isBuiltIn = false,
            onlineCount = 1
        )
        persistWorldEntry(context, entry)
        entry
    }

    suspend fun downloadWorldFromUrl(context: Context, url: String, customName: String? = null): WorldEntry =
        withContext(Dispatchers.IO) {
            val request = Request.Builder().url(url).build()
            val response = httpClient.newCall(request).execute()
            if (!response.isSuccessful) {
                throw IllegalStateException("Download failed (HTTP ${response.code})")
            }

            val body = response.body ?: throw IllegalStateException("Empty response body")
            val urlName = url.substringAfterLast('/').substringBefore('?').ifBlank { "downloaded_world.glb" }
            val ext = urlName.substringAfterLast('.', "glb").lowercase(Locale.US)
            val safeExt = if (ext == "gltf") "gltf" else "glb"

            val id = "world_${System.currentTimeMillis()}"
            val destFile = File(getWorldsDir(context), "$id.$safeExt")

            body.byteStream().use { input ->
                FileOutputStream(destFile).use { output ->
                    input.copyTo(output)
                }
            }

            if (destFile.length() == 0L) {
                destFile.delete()
                throw IllegalStateException("Downloaded file was empty.")
            }

            val title = customName?.trim()?.takeIf { it.isNotEmpty() }
                ?: urlName.substringBeforeLast('.').ifBlank { "Cloud World" }

            val entry = WorldEntry(
                id = id,
                name = title,
                subtitle = "Downloaded 3D Scene ($safeExt)",
                sizeLabel = formatSize(destFile.length()),
                localPath = destFile.absolutePath,
                downloadUrl = url,
                isBuiltIn = false,
                onlineCount = 1
            )
            persistWorldEntry(context, entry)
            entry
        }

    fun deleteWorld(context: Context, world: WorldEntry) {
        if (world.isBuiltIn) return
        world.localPath?.let { path ->
            try { File(path).delete() } catch (_: Exception) {}
        }
        val existing = listWorlds(context).filter { !it.isBuiltIn && it.id != world.id }
        saveWorldsArray(context, existing)
    }

    private fun persistWorldEntry(context: Context, entry: WorldEntry) {
        val current = listWorlds(context).filter { !it.isBuiltIn && it.id != entry.id } + entry
        saveWorldsArray(context, current)
    }

    private fun saveWorldsArray(context: Context, worlds: List<WorldEntry>) {
        val arr = JSONArray()
        worlds.forEach { w ->
            arr.put(
                JSONObject().apply {
                    put("id", w.id)
                    put("name", w.name)
                    put("subtitle", w.subtitle)
                    put("localPath", w.localPath ?: "")
                }
            )
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SAVED_WORLDS, arr.toString())
            .apply()
    }

    private fun resolveDisplayName(context: Context, uri: Uri): String {
        try {
            context.contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0 && cursor.moveToFirst()) {
                    return cursor.getString(idx) ?: "world.glb"
                }
            }
        } catch (_: Exception) {}
        return uri.lastPathSegment?.substringAfterLast('/') ?: "world.glb"
    }

    private fun formatSize(bytes: Long): String {
        val kb = bytes / 1024.0
        val mb = kb / 1024.0
        return if (mb >= 1.0) String.format(Locale.US, "%.1f MB", mb)
        else String.format(Locale.US, "%.0f KB", kb.coerceAtLeast(1.0))
    }
}