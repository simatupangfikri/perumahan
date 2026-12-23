package com.app.kabar

import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import org.json.JSONObject
import java.net.URI
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal val Context.primary get() = packageName.removeSuffix(".push")
internal val Context.prefs get() = getSharedPreferences("delivery", Context.MODE_PRIVATE)
internal data class Pairing(val base: String, val secret: String, var cursor: Long) {
    companion object {
        private const val ALIAS = "perumahan-notifications"
        private fun key(): SecretKey {
            val existing = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }.getKey(ALIAS, null)
            if (existing is SecretKey) return existing
            return KeyGenerator.getInstance("AES", "AndroidKeyStore").apply {
                init(KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
            }.generateKey()
        }

        fun from(ctx: Context, intent: Intent): Pairing? {
            val raw = intent.getStringExtra("base") ?: return null
            val secret = intent.getStringExtra("secret") ?: return null
            val url = runCatching { URI(raw) }.getOrNull() ?: return null
            val debug = ctx.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
            if ((url.scheme != "https" && !(debug && url.scheme == "http")) ||
                url.host.isNullOrBlank() || url.userInfo != null || url.fragment != null || url.query != null ||
                !secret.matches(Regex("push_[0-9a-f]{64}"))) return null
            return Pairing(raw, secret, intent.getLongExtra("cursor", 0))
        }

        fun load(ctx: Context): Pairing? {
            val encoded = ctx.prefs.getString("pair", null) ?: return null
            val bytes = Base64.decode(encoded, Base64.NO_WRAP)
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes, 0, 12))
            val data = JSONObject(String(cipher.doFinal(bytes, 12, bytes.size - 12), Charsets.UTF_8))
            return Pairing(data.getString("base"), data.getString("secret"), ctx.prefs.getLong("cursor", 0))
        }
    }

    fun save(ctx: Context) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        val data = JSONObject().put("base", base).put("secret", secret).toString()
        val value = Base64.encodeToString(cipher.iv + cipher.doFinal(data.toByteArray()), Base64.NO_WRAP)
        check(ctx.prefs.edit().putString("pair", value).putLong("cursor", cursor).commit())
    }
}
