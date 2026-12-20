package io.github.ccch1mneyyy.dsh_app.runtime

import android.content.Context
import java.io.File

/**
 * The private first-install seed of the dedicated her app: the dsh-perch
 * profile and her own room data. The archive is a build input and is only
 * installed into a fresh runtime; an existing room is never overwritten.
 */
object HerSeed {
    private const val ASSET = "her-seed.tar.gz"
    private const val SEED_PROFILE = "root/.dsh/profiles/web/node_modules/dsh-perch"
    private const val SEED_DATA = "root/.dsh-perch"

    fun install(context: Context, rootfs: File) {
        if (File(rootfs, SEED_PROFILE).exists() || File(rootfs, SEED_DATA).exists()) return
        val stream = try {
            context.assets.open(ASSET)
        } catch (_: Exception) {
            return
        }
        stream.use {
            try {
                TarExtractor(rootfs, cleanTarget = false) {}.extract(it, ASSET)
            } catch (_: Exception) {
                // Keep the runtime usable even if the private seed is absent or
                // damaged; the person can still reach the normal app.
            }
        }
    }
}
