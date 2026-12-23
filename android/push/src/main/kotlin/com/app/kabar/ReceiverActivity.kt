package com.app.kabar

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.widget.*

class ReceiverActivity : Activity() {
    private var pairing: Pairing? = null
    private lateinit var action: Button
    private lateinit var hint: TextView

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        if (callingPackage == primary && packageManager.checkSignatures(packageName, primary) == PackageManager.SIGNATURE_MATCH) {
            pairing = Pairing.from(this, intent)
        }
        val paired = prefs.contains("pair")
        val color = Color.rgb(23, 107, 85)
        val pad = (24 * resources.displayMetrics.density).toInt()
        val panel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(pad, pad, pad, pad)
            setBackgroundColor(Color.WHITE)
        }
        panel.addView(TextView(this).apply {
            text = "Kabar Perumahan"
            textSize = 28f
            setTextColor(color)
        })
        hint = TextView(this).apply {
            textSize = 17f
            setTextColor(Color.DKGRAY)
            setPadding(0, pad, 0, pad)
            text = if (pairing != null || paired)
                "Terima notifikasi meski Perumahan ditutup. Koneksi ke server tetap berjalan dengan pemberitahuan tetap dan dapat memakai baterai serta data. Anda bisa menghentikannya kapan saja."
            else "Buka Perumahan, pilih Notifikasi, lalu aktifkan Push saat aplikasi ditutup."
        }
        panel.addView(hint)
        if (pairing != null || paired) {
            action = Button(this).apply {
                text = if (pairing != null) "Aktifkan penerima" else "Sambungkan kembali"
                setBackgroundColor(color)
                setTextColor(Color.WHITE)
                setOnClickListener { request() }
            }
            panel.addView(action)
        }
        panel.addView(Button(this).apply {
            text = if (paired && pairing == null) "Hentikan penerima" else "Tutup"
            setOnClickListener {
                if (paired && pairing == null) disconnect(this@ReceiverActivity)
                finish()
            }
        })
        setContentView(ScrollView(this).apply { isFillViewport = true; addView(panel) })
    }

    private fun request() {
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 78)
        } else activate()
    }

    override fun onRequestPermissionsResult(code: Int, names: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, names, results)
        if (code == 78) activate()
    }

    private fun activate() {
        if (!getSystemService(NotificationManager::class.java).areNotificationsEnabled()) {
            hint.text = "Izinkan notifikasi Kabar Perumahan di pengaturan Android."
            return
        }
        action.isEnabled = false
        try {
            if (pairing != null) {
                stopService(Intent(this, NoticeService::class.java))
                getSystemService(NotificationManager::class.java).cancelAll()
                pairing!!.save(this)
            }
            startForegroundService(Intent(this, NoticeService::class.java))
            setResult(RESULT_OK)
            finish()
        } catch (_: Exception) {
            hint.text = "Penerima belum dapat diaktifkan. Buka kunci perangkat dan coba lagi."
            action.isEnabled = true
        }
    }
}

internal fun disconnect(ctx: Context) {
    ctx.stopService(Intent(ctx, NoticeService::class.java))
    ctx.prefs.edit().clear().apply()
    ctx.getSystemService(NotificationManager::class.java).cancelAll()
}

class Disconnect : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = disconnect(context)
}
