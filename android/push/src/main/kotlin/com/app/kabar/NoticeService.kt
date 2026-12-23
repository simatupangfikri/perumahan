package com.app.kabar

import android.app.*
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors
import kotlin.random.Random

class NoticeService : Service() {
    companion object {
        private const val LIVE = "live"
        private const val ALERTS = "alerts"
        private const val STATUS = 1
    }
    private val manager get() = getSystemService(NotificationManager::class.java)
    private val handler = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    @Volatile private var running = true
    @Volatile private var connection: HttpURLConnection? = null
    private var started = false

    override fun onBind(intent: Intent?) = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (started) return START_STICKY
        manager.createNotificationChannel(NotificationChannel(LIVE, "Koneksi penerima", NotificationManager.IMPORTANCE_LOW))
        manager.createNotificationChannel(NotificationChannel(ALERTS, "Kabar warga", NotificationManager.IMPORTANCE_HIGH))
        startForeground(STATUS, status("Menghubungkan ke server…"))
        started = true
        worker.execute { receive() }
        return START_STICKY
    }

    private fun status(message: String): Notification {
        val settings = PendingIntent.getActivity(this, 0, Intent(this, ReceiverActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        val stop = PendingIntent.getBroadcast(this, 1, Intent(this, Disconnect::class.java), PendingIntent.FLAG_IMMUTABLE)
        return Notification.Builder(this, LIVE).setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("Kabar Perumahan").setContentText(message).setContentIntent(settings)
            .addAction(Notification.Action.Builder(null as android.graphics.drawable.Icon?, "Hentikan", stop).build())
            .setOngoing(true).setOnlyAlertOnce(true).build()
    }

    private fun receive() {
        val pair = runCatching { Pairing.load(this) }.getOrNull()
        if (pair == null) { stopSelf(); return }
        var delay = 1L
        while (running) {
            val before = SystemClock.elapsedRealtime()
            try {
                val conn = URL(pair.base + "/push/events").openConnection() as HttpURLConnection
                connection = conn
                conn.instanceFollowRedirects = false
                conn.connectTimeout = 15000
                conn.readTimeout = 35000
                conn.useCaches = false
                conn.setRequestProperty("Accept", "text/event-stream")
                conn.setRequestProperty("Authorization", "Bearer " + pair.secret)
                conn.setRequestProperty("Last-Event-ID", pair.cursor.toString())
                when (conn.responseCode) {
                    401, 403 -> {
                        handler.post { if (running) disconnect(this) }
                        return
                    }
                    200 -> {
                        if (!running) return
                        manager.notify(STATUS, status("Terhubung ke server"))
                        conn.inputStream.bufferedReader(Charsets.UTF_8).use { reader ->
                            while (running) {
                                val line = reader.readLine() ?: break
                                if (!line.startsWith("data:")) continue
                                val batch = JSONObject(line.substring(5))
                                val events = batch.getJSONArray("events")
                                if (batch.optBoolean("reset")) pair.cursor = 0
                                for (index in 0 until events.length()) {
                                    val event = events.getJSONObject(index)
                                    val id = event.getLong("id")
                                    val message = event.getString("message")
                                    if (id > pair.cursor && message.isNotBlank() && running) {
                                        show(id, message)
                                    }
                                }
                                if (!running) return
                                pair.cursor = batch.getLong("cursor")
                                prefs.edit().putLong("cursor", pair.cursor).commit()
                            }
                        }
                    }
                }
            } catch (_: Exception) {
                // No device credential or notification payload is logged.
            } finally {
                connection?.disconnect()
                connection = null
            }
            if (!running) return
            manager.notify(STATUS, status("Koneksi terputus. Mencoba lagi…"))
            if (SystemClock.elapsedRealtime() - before > 30000) delay = 1
            try { Thread.sleep(delay * 1000 + Random.nextLong(500)) }
            catch (_: InterruptedException) { return }
            delay = minOf(delay * 2, 60)
        }
    }

    private fun show(id: Long, message: String) {
        val open = Intent().setClassName(primary, "com.app.perumahan.MainActivity")
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK)
        val alert = Notification.Builder(this, ALERTS)
            .setSmallIcon(R.drawable.ic_notification).setContentTitle("Perumahan")
            .setContentText(message).setAutoCancel(true).setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(PendingIntent.getActivity(this, 2, open, PendingIntent.FLAG_IMMUTABLE)).build()
        manager.notify("event-$id", 2, alert)
    }

    override fun onDestroy() {
        running = false
        worker.shutdownNow()
        val closing = connection
        if (closing != null) Thread { closing.disconnect() }.start()
        super.onDestroy()
    }
}
