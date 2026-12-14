package com.terra.world.data

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import com.terra.world.model.TerraDefaults
import com.terra.world.model.WorldEntry
import com.terra.world.model.WorldFormat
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
                    val fmtStr = obj.optString("format", inferFormatFromPath(path).name)
                    val fmt = runCatching { WorldFormat.valueOf(fmtStr) }.getOrDefault(inferFormatFromPath(path))
                    result.add(
                        WorldEntry(
                            id = obj.getString("id"),
                            name = obj.getString("name"),
                            subtitle = obj.optString("subtitle", if (fmt == WorldFormat.JSON) "Dynamic JSON Blueprint" else "3D Scene (.glb)"),
                            sizeLabel = formatSize(f.length()),
                            localPath = f.absolutePath,
                            format = fmt,
                            isBuiltIn = false,
                            onlineCount = 1
                        )
                    )
                }
            }
        } catch (_: Exception) {}
        return result
    }

    suspend fun importLocalFile(context: Context, uri: Uri): WorldEntry = withContext(Dispatchers.IO) {
        val displayName = resolveDisplayName(context, uri)
        val cleanName = displayName.substringBeforeLast('.').ifBlank { "Custom World" }
        val ext = displayName.substringAfterLast('.', "").lowercase(Locale.US)

        val bytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
            ?: throw IllegalStateException("Could not read selected file.")

        if (bytes.isEmpty()) throw IllegalStateException("Selected file is empty.")

        val looksLikeJson = ext == "json" || ext == "terra" ||
            bytes.decodeToString(0, minOf(bytes.size, 64)).trimStart().startsWith("{")

        if (looksLikeJson) {
            val jsonStr = bytes.decodeToString()
            val obj = JSONObject(jsonStr)
            val resolvedName = obj.optString("name", "").trim().ifEmpty { cleanName }
            saveJsonWorldInternal(context, resolvedName, obj.toString(2), existingId = null)
        } else {
            val safeExt = if (ext == "gltf") "gltf" else "glb"
            val id = "world_${System.currentTimeMillis()}"
            val destFile = File(getWorldsDir(context), "$id.$safeExt")
            destFile.writeBytes(bytes)

            val entry = WorldEntry(
                id = id,
                name = cleanName,
                subtitle = "Local 3D Scene ($safeExt)",
                sizeLabel = formatSize(destFile.length()),
                localPath = destFile.absolutePath,
                format = WorldFormat.GLB,
                isBuiltIn = false,
                onlineCount = 1
            )
            persistWorldEntry(context, entry)
            entry
        }
    }

    suspend fun saveJsonWorld(
        context: Context,
        customName: String?,
        jsonRaw: String,
        existingWorldId: String? = null
    ): WorldEntry = withContext(Dispatchers.IO) {
        val obj = JSONObject(jsonRaw.trim())
        val title = customName?.trim()?.takeIf { it.isNotEmpty() }
            ?: obj.optString("name", "").trim().ifEmpty { "JSON District" }
        obj.put("name", title)
        saveJsonWorldInternal(context, title, obj.toString(2), existingWorldId)
    }

    private fun saveJsonWorldInternal(
        context: Context,
        title: String,
        prettyJson: String,
        existingId: String?
    ): WorldEntry {
        val id = existingId ?: "json_${System.currentTimeMillis()}"
        val destFile = File(getWorldsDir(context), "$id.json")
        destFile.writeText(prettyJson, Charsets.UTF_8)

        val obj = JSONObject(prettyJson)
        val nodeCount = obj.optJSONArray("nodes")?.length() ?: 0

        val entry = WorldEntry(
            id = id,
            name = title,
            subtitle = "Dynamic JSON Blueprint • $nodeCount root objects",
            sizeLabel = formatSize(destFile.length()),
            localPath = destFile.absolutePath,
            format = WorldFormat.JSON,
            isBuiltIn = false,
            onlineCount = 1
        )
        persistWorldEntry(context, entry)
        return entry
    }

    fun readWorldText(world: WorldEntry): String {
        val path = world.localPath ?: return ""
        return runCatching { File(path).readText(Charsets.UTF_8) }.getOrDefault("")
    }

    suspend fun downloadWorldFromUrl(context: Context, url: String, customName: String? = null): WorldEntry =
        withContext(Dispatchers.IO) {
            val request = Request.Builder().url(url).build()
            val response = httpClient.newCall(request).execute()
            if (!response.isSuccessful) {
                throw IllegalStateException("Download failed (HTTP ${response.code})")
            }

            val body = response.body ?: throw IllegalStateException("Empty response body")
            val contentType = response.header("Content-Type")?.lowercase(Locale.US) ?: ""
            val urlName = url.substringAfterLast('/').substringBefore('?').ifBlank { "downloaded_world.glb" }
            val ext = urlName.substringAfterLast('.', "").lowercase(Locale.US)
            val bytes = body.bytes()

            if (bytes.isEmpty()) throw IllegalStateException("Downloaded file was empty.")

            val isJson = ext == "json" || ext == "terra" ||
                contentType.contains("json") ||
                bytes.decodeToString(0, minOf(bytes.size, 64)).trimStart().startsWith("{")

            if (isJson) {
                val jsonStr = bytes.decodeToString()
                val obj = JSONObject(jsonStr)
                val title = customName?.trim()?.takeIf { it.isNotEmpty() }
                    ?: obj.optString("name", "").trim().ifEmpty {
                        urlName.substringBeforeLast('.').ifBlank { "Cloud JSON World" }
                    }
                obj.put("name", title)
                saveJsonWorldInternal(context, title, obj.toString(2), existingId = null)
            } else {
                val safeExt = if (ext == "gltf") "gltf" else "glb"
                val id = "world_${System.currentTimeMillis()}"
                val destFile = File(getWorldsDir(context), "$id.$safeExt")
                FileOutputStream(destFile).use { it.write(bytes) }

                val title = customName?.trim()?.takeIf { it.isNotEmpty() }
                    ?: urlName.substringBeforeLast('.').ifBlank { "Cloud World" }

                val entry = WorldEntry(
                    id = id,
                    name = title,
                    subtitle = "Downloaded 3D Scene ($safeExt)",
                    sizeLabel = formatSize(destFile.length()),
                    localPath = destFile.absolutePath,
                    downloadUrl = url,
                    format = WorldFormat.GLB,
                    isBuiltIn = false,
                    onlineCount = 1
                )
                persistWorldEntry(context, entry)
                entry
            }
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
                    put("format", w.format.name)
                }
            )
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SAVED_WORLDS, arr.toString())
            .apply()
    }

    private fun inferFormatFromPath(path: String): WorldFormat {
        val lower = path.lowercase(Locale.US)
        return if (lower.endsWith(".json") || lower.endsWith(".terra")) WorldFormat.JSON else WorldFormat.GLB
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