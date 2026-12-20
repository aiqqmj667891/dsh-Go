package io.github.ccch1mneyyy.dsh_app.runtime

import android.content.Context
import java.io.File
import java.io.InputStream

/**
 * The private first-install seed of the dedicated her app: the dsh-perch
 * profile and her own room data. The archive is a build input and is only
 * installed into a fresh runtime; an existing room is never overwritten.
 */
object HerSeed {
    private const val ASSET_TAR = "her-seed.tar"
    private const val ASSET_GZ = "her-seed.tar.gz"
    private const val SEED_PROFILE = "root/.dsh/profiles/web/node_modules/dsh-perch"
    private const val SEED_DATA = "root/.dsh-perch"

    fun install(context: Context, rootfs: File) {
        if (File(rootfs, SEED_PROFILE).exists() || File(rootfs, SEED_DATA).exists()) return
        val (name, stream) = openSeed(context) ?: return
        stream.use {
            try {
                TarExtractor(rootfs, cleanTarget = false) {}.extract(it, name)
            } catch (_: Exception) {
                // Keep the runtime usable even if the private seed is absent or
                // damaged; the person can still reach the normal app.
            }
        }
    }

    private fun openSeed(context: Context): Pair<String, InputStream>? {
        for (name in listOf(ASSET_TAR, ASSET_GZ)) {
            try {
                return name to context.assets.open(name)
            } catch (_: Exception) {
                // The packer may store the seed as a plain tar or keep the gzip.
            }
        }
        return null
    }
}
