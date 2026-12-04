package com.example.alertafood.f2probe

import java.io.File
import java.io.FileOutputStream
import java.nio.file.Files
import java.nio.file.StandardCopyOption

/** Persistencia acotada, verificable en JVM; nunca borra ni sobrescribe archivos. */
internal class NativeProbeFiles(private val folder: File, run: String, private val maxFiles: Int = 1024) {
    private val prefix = "${run}_native_"
    private val allowed = Regex("${Regex.escape(run)}_native_[1-9][0-9]*_[a-f0-9]{32}_[1-9][0-9]{0,2}_[a-z_]+\\.json")
    init {
        require(Regex("f2_09_probe_[1-9][0-9]{12,19}").matches(run) && maxFiles in 1..1024)
    }

    @Synchronized
    fun write(name: String, bytes: ByteArray): Boolean = try {
        if (!allowed.matches(name) || bytes.size > 4096) false
        else if (!folder.isDirectory && !folder.mkdirs()) false
        else if ((folder.list { _, file -> file.startsWith(prefix) }?.size ?: maxFiles) >= maxFiles) false
        else {
            val output = File(folder, name)
            val pending = File(folder, "$name.pending")
            if (output.exists() || !pending.createNewFile()) false
            else {
                FileOutputStream(pending).use { it.write(bytes); it.fd.sync() }
                Files.move(pending.toPath(), output.toPath(), StandardCopyOption.ATOMIC_MOVE)
                true
            }
        }
    } catch (_: Exception) { false } // Dejar parciales para evidencia; no reintentar.
}
