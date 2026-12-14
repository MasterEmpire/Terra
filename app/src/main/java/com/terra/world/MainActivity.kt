package com.terra.world

import android.content.Intent
import android.os.Bundle
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.terra.world.data.WorldRepository
import com.terra.world.model.TerraDefaults
import com.terra.world.model.WorldEntry
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme(
                colorScheme = darkColorScheme(
                    background = Color(0xFF0A0F18),
                    surface = Color(0xFF131B29),
                    primary = Color(0xFF10B981)
                )
            ) {
                TerraLobbyScreen()
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TerraLobbyScreen() {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var playerName by remember { mutableStateOf(WorldRepository.getPlayerName(context)) }
    var selectedAvatarId by remember { mutableStateOf(WorldRepository.getSelectedAvatarId(context)) }
    var worlds by remember { mutableStateOf(WorldRepository.listWorlds(context)) }
    var isImporting by remember { mutableStateOf(false) }
    var showUrlDialog by remember { mutableStateOf(false) }
    var showLogsDialog by remember { mutableStateOf(false) }
    var logsText by remember { mutableStateOf("") }

    val selectedAvatar = remember(selectedAvatarId) {
        TerraDefaults.avatarStyles.find { it.id == selectedAvatarId } ?: TerraDefaults.avatarStyles.first()
    }

    fun launchWorld(world: WorldEntry) {
        WorldRepository.savePlayerName(context, playerName)
        WorldRepository.saveSelectedAvatarId(context, selectedAvatar.id)

        val intent = Intent(context, WorldActivity::class.java).apply {
            putExtra(WorldActivity.EXTRA_WORLD_ID, world.id)
            putExtra(WorldActivity.EXTRA_WORLD_NAME, world.name)
            putExtra(WorldActivity.EXTRA_WORLD_PATH, world.localPath ?: "")
            putExtra(WorldActivity.EXTRA_PLAYER_NAME, playerName.trim().ifEmpty { "Explorer" })
            putExtra(WorldActivity.EXTRA_SHIRT_HEX, selectedAvatar.shirtHex)
            putExtra(WorldActivity.EXTRA_PANTS_HEX, selectedAvatar.pantsHex)
            putExtra(WorldActivity.EXTRA_SKIN_HEX, selectedAvatar.skinHex)
        }
        context.startActivity(intent)
    }

    val glbPicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.GetContent()
    ) { uri ->
        if (uri != null) {
            isImporting = true
            scope.launch {
                try {
                    val added = WorldRepository.importLocalGlb(context, uri)
                    worlds = WorldRepository.listWorlds(context)
                    Toast.makeText(context, "Imported '${added.name}'!", Toast.LENGTH_SHORT).show()
                } catch (e: Exception) {
                    Toast.makeText(context, "Import failed: ${e.message}", Toast.LENGTH_LONG).show()
                } finally {
                    isImporting = false
                }
            }
        }
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("🌍", fontSize = 22.sp)
                        Spacer(Modifier.width(10.dp))
                        Column {
                            Text("Terra", fontWeight = FontWeight.ExtraBold, fontSize = 20.sp, color = Color.White)
                            Text("Living 3D World • PoC", fontSize = 11.sp, color = Color(0xFF94A3B8))
                        }
                    }
                },
                actions = {
                    TextButton(onClick = {
                        logsText = readTerraLogs()
                        showLogsDialog = true
                    }) {
                        Text("Logs", color = Color(0xFFFBBF24), fontWeight = FontWeight.Bold, fontSize = 12.sp)
                    }
                    TextButton(onClick = { showUrlDialog = true }) {
                        Text("🌐 URL", color = Color(0xFF38BDF8), fontWeight = FontWeight.Bold, fontSize = 12.sp)
                    }
                    IconButton(onClick = { glbPicker.launch("*/*") }) {
                        Icon(Icons.Default.Add, contentDescription = "Import .glb", tint = Color(0xFF10B981))
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = Color(0xFF111827))
            )
        }
    ) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .background(Color(0xFF0A0F18))
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Card(
                shape = RoundedCornerShape(16.dp),
                colors = CardDefaults.cardColors(containerColor = Color(0xFF131B29)),
                border = BorderStroke(1.dp, Color.White.copy(alpha = 0.08f)),
                modifier = Modifier.fillMaxWidth()
            ) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("Your Avatar", color = Color(0xFF10B981), fontWeight = FontWeight.Bold, fontSize = 13.sp)

                    OutlinedTextField(
                        value = playerName,
                        onValueChange = {
                            playerName = it
                            WorldRepository.savePlayerName(context, it)
                        },
                        label = { Text("Display Name", fontSize = 12.sp) },
                        singleLine = true,
                        colors = OutlinedTextFieldDefaults.colors(
                            focusedTextColor = Color.White,
                            unfocusedTextColor = Color.White,
                            focusedBorderColor = Color(0xFF10B981),
                            unfocusedBorderColor = Color(0xFF334155)
                        ),
                        modifier = Modifier.fillMaxWidth()
                    )

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        TerraDefaults.avatarStyles.forEach { style ->
                            val isSelected = style.id == selectedAvatar.id
                            val swatchColor = Color(android.graphics.Color.parseColor(style.shirtHex))
                            Column(
                                horizontalAlignment = Alignment.CenterHorizontally,
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(if (isSelected) Color(0xFF1E293B) else Color.Transparent)
                                    .border(
                                        width = if (isSelected) 1.5.dp else 1.dp,
                                        color = if (isSelected) swatchColor else Color.White.copy(alpha = 0.08f),
                                        shape = RoundedCornerShape(10.dp)
                                    )
                                    .clickable {
                                        selectedAvatarId = style.id
                                        WorldRepository.saveSelectedAvatarId(context, style.id)
                                    }
                                    .padding(vertical = 8.dp, horizontal = 4.dp)
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(22.dp)
                                        .clip(CircleShape)
                                        .background(swatchColor)
                                )
                                Spacer(Modifier.height(4.dp))
                                Text(
                                    text = style.label.substringBefore(' '),
                                    color = if (isSelected) Color.White else Color(0xFF94A3B8),
                                    fontSize = 10.sp,
                                    maxLines = 1
                                )
                            }
                        }
                    }
                }
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    "Districts & 3D Worlds",
                    color = Color(0xFFE2E8F0),
                    fontWeight = FontWeight.Bold,
                    fontSize = 15.sp
                )
                if (isImporting) {
                    CircularProgressIndicator(
                        color = Color(0xFF10B981),
                        modifier = Modifier.size(18.dp),
                        strokeWidth = 2.dp
                    )
                }
            }

            LazyColumn(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                items(worlds, key = { it.id }) { world ->
                    WorldCard(
                        world = world,
                        onEnter = { launchWorld(world) },
                        onDelete = {
                            WorldRepository.deleteWorld(context, world)
                            worlds = WorldRepository.listWorlds(context)
                        }
                    )
                }
            }

            Text(
                "Tip: Tap + to pick any .glb file from Prisma3D, Poly Pizza, or Sketchfab.",
                color = Color(0xFF64748B),
                fontSize = 11.sp
            )
        }
    }

    if (showUrlDialog) {
        DownloadWorldDialog(
            onDismiss = { showUrlDialog = false },
            onDownload = { url, name ->
                showUrlDialog = false
                isImporting = true
                scope.launch {
                    try {
                        val added = WorldRepository.downloadWorldFromUrl(context, url, name)
                        worlds = WorldRepository.listWorlds(context)
                        Toast.makeText(context, "Downloaded '${added.name}'!", Toast.LENGTH_SHORT).show()
                    } catch (e: Exception) {
                        Toast.makeText(context, "Download failed: ${e.message}", Toast.LENGTH_LONG).show()
                    } finally {
                        isImporting = false
                    }
                }
            }
        )
    }

    if (showLogsDialog) {
        TerraLogsDialog(
            logs = logsText,
            onRefresh = { logsText = readTerraLogs() },
            onDismiss = { showLogsDialog = false }
        )
    }
}

@Composable
fun WorldCard(
    world: WorldEntry,
    onEnter: () -> Unit,
    onDelete: () -> Unit
) {
    Card(
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(containerColor = Color(0xFF131B29)),
        border = BorderStroke(
            1.dp,
            if (world.isBuiltIn) Color(0xFF10B981).copy(alpha = 0.45f) else Color.White.copy(alpha = 0.08f)
        ),
        modifier = Modifier.fillMaxWidth()
    ) {
        Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Box(
                    modifier = Modifier
                        .size(44.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(
                            Brush.linearGradient(
                                if (world.isBuiltIn) listOf(Color(0xFF059669), Color(0xFF10B981))
                                else listOf(Color(0xFF0284C7), Color(0xFF38BDF8))
                            )
                        ),
                    contentAlignment = Alignment.Center
                ) {
                    Text(if (world.isBuiltIn) "☕" else "🏙️", fontSize = 22.sp)
                }

                Spacer(Modifier.width(12.dp))

                Column(modifier = Modifier.weight(1f)) {
                    Text(world.name, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 15.sp)
                    Text(world.subtitle, color = Color(0xFF94A3B8), fontSize = 11.sp, maxLines = 2)
                }

                Surface(shape = RoundedCornerShape(8.dp), color = Color(0xFF1E293B)) {
                    Text(
                        world.sizeLabel,
                        color = Color(0xFF38BDF8),
                        fontSize = 10.sp,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp)
                    )
                }
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Button(
                    onClick = onEnter,
                    colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF10B981)),
                    shape = RoundedCornerShape(10.dp),
                    modifier = Modifier.weight(1f).height(40.dp)
                ) {
                    Icon(Icons.Default.PlayArrow, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(6.dp))
                    Text("Enter World", fontWeight = FontWeight.Bold, fontSize = 13.sp)
                }

                if (!world.isBuiltIn) {
                    IconButton(onClick = onDelete) {
                        Icon(Icons.Default.Delete, contentDescription = "Delete World", tint = Color(0xFFF87171))
                    }
                }
            }
        }
    }
}

@Composable
fun DownloadWorldDialog(
    onDismiss: () -> Unit,
    onDownload: (url: String, name: String) -> Unit
) {
    var url by remember { mutableStateOf("https://") }
    var name by remember { mutableStateOf("") }

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = Color(0xFF131B29),
        title = { Text("Download 3D World (.glb)", color = Color.White, fontWeight = FontWeight.Bold) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text("World Name (optional)") },
                    singleLine = true,
                    colors = OutlinedTextFieldDefaults.colors(focusedTextColor = Color.White, unfocusedTextColor = Color.White)
                )
                OutlinedTextField(
                    value = url,
                    onValueChange = { url = it },
                    label = { Text("Direct .glb / .gltf HTTPS URL") },
                    singleLine = true,
                    colors = OutlinedTextFieldDefaults.colors(focusedTextColor = Color.White, unfocusedTextColor = Color.White)
                )
            }
        },
        confirmButton = {
            Button(
                onClick = { onDownload(url.trim(), name.trim()) },
                enabled = url.startsWith("http://") || url.startsWith("https://"),
                colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF10B981))
            ) {
                Text("Download")
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("Cancel", color = Color(0xFF94A3B8))
            }
        }
    )
}

fun readTerraLogs(): String {
    return try {
        val process = Runtime.getRuntime().exec(arrayOf("logcat", "-d", "-v", "time", "-t", "250"))
        val raw = process.inputStream.bufferedReader().use { it.readText() }
        val filtered = raw.lines().filter { line ->
            line.contains("godot", ignoreCase = true) ||
                line.contains("terra", ignoreCase = true) ||
                line.contains("SCRIPT ERROR", ignoreCase = true) ||
                line.contains("AndroidRuntime", ignoreCase = true)
        }
        if (filtered.isEmpty()) raw.lines().takeLast(80).joinToString("\n")
        else filtered.takeLast(120).joinToString("\n")
    } catch (e: Exception) {
        "Unable to read logs: ${e.message}"
    }
}

@Composable
fun TerraLogsDialog(
    logs: String,
    onRefresh: () -> Unit,
    onDismiss: () -> Unit
) {
    val clipboard = LocalClipboardManager.current
    val context = LocalContext.current

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = Color(0xFF131B29),
        title = { Text("Terra & Godot Logs", color = Color.White, fontWeight = FontWeight.Bold) },
        text = {
            Column(
                modifier = Modifier
                    .heightIn(min = 180.dp, max = 380.dp)
                    .verticalScroll(rememberScrollState())
            ) {
                Text(
                    text = logs.ifBlank { "No engine logs captured yet. Enter a world first, then exit and check here." },
                    color = Color(0xFFE2E8F0),
                    fontSize = 10.sp,
                    fontFamily = FontFamily.Monospace
                )
            }
        },
        confirmButton = {
            Button(
                onClick = {
                    clipboard.setText(AnnotatedString(logs))
                    Toast.makeText(context, "Logs copied!", Toast.LENGTH_SHORT).show()
                },
                colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF10B981))
            ) {
                Text("Copy")
            }
        },
        dismissButton = {
            Row {
                TextButton(onClick = onRefresh) {
                    Text("Refresh", color = Color(0xFF38BDF8))
                }
                TextButton(onClick = onDismiss) {
                    Text("Close", color = Color(0xFF94A3B8))
                }
            }
        }
    )
}