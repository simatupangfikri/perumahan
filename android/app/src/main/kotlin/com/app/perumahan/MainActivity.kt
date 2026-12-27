package com.app.perumahan

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var fileReply: MethodChannel.Result? = null
    private var receiptBytes: ByteArray? = null

    private fun documentResult(code: Int, result: Int, data: Intent?) {
        val callback = fileReply ?: return
        val receipt = receiptBytes
        fileReply = null
        receiptBytes = null
        val uri = data?.data
        if (result != RESULT_OK || uri == null || uri.scheme != "content") {
            callback.success(null)
            return
        }
        Thread {
            try {
                if (code == 8131 && receipt != null) {
                    checkNotNull(contentResolver.openOutputStream(uri, "wt")).use { it.write(receipt) }
                    runOnUiThread { callback.success(true) }
                } else {
                    val bytes = java.io.ByteArrayOutputStream()
                    checkNotNull(contentResolver.openInputStream(uri)).use { input ->
                        val chunk = ByteArray(16384)
                        while (true) {
                            val count = input.read(chunk)
                            if (count <= 0) break
                            require(bytes.size() + count <= 2 * 1024 * 1024)
                            bytes.write(chunk, 0, count)
                        }
                    }
                    runOnUiThread { callback.success(bytes.toByteArray()) }
                }
            } catch (_: Exception) {
                runOnUiThread { callback.error("document", "Periksa file atau lokasi penyimpanan.", null) }
            }
        }.start()
    }

    private var footage: android.app.Dialog? = null
    private val clipDirectory get() = java.io.File(cacheDir, "incident-playback")

    private fun openFootage(bytes: ByteArray?, reply: MethodChannel.Result) {
        if (bytes == null || bytes.size !in 1..12582912 || footage != null || isFinishing) {
            reply.error("video", "Klip tidak tersedia.", null)
            return
        }
        val dialog = android.app.Dialog(this, android.R.style.Theme_Material_NoActionBar)
        val video = android.widget.VideoView(this)
        val controls = android.widget.MediaController(this)
        val layout = android.widget.LinearLayout(this).apply {
            orientation = android.widget.LinearLayout.VERTICAL
            addView(android.widget.Button(context).apply {
                text = "Tutup rekaman"
                setOnClickListener { dialog.dismiss() }
            })
            addView(video, android.widget.LinearLayout.LayoutParams(-1, 0, 1f))
        }
        val file = java.io.File(clipDirectory, java.util.UUID.randomUUID().toString() + ".mp4")
        dialog.setContentView(layout)
        dialog.window?.addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
        dialog.setOnDismissListener {
            controls.hide()
            video.stopPlayback()
            file.delete()
            footage = null
        }
        footage = dialog
        Thread {
            try {
                clipDirectory.mkdirs()
                file.writeBytes(bytes)
                runOnUiThread {
                    if (isFinishing || isDestroyed || footage != dialog) {
                        file.delete()
                        reply.error("video", "Pemutar sudah ditutup.", null)
                    } else {
                        video.setMediaController(controls)
                        video.setOnErrorListener { _, _, _ ->
                            android.widget.Toast.makeText(this, "Format video tidak didukung.", android.widget.Toast.LENGTH_LONG).show()
                            dialog.dismiss()
                            true
                        }
                        video.setOnPreparedListener { video.start() }
                        dialog.show()
                        video.setVideoPath(file.absolutePath)
                        reply.success(null)
                    }
                }
            } catch (_: Exception) {
                file.delete()
                runOnUiThread {
                    footage = null
                    reply.error("video", "Klip tidak dapat dibuka.", null)
                }
            }
        }.start()
    }

    override fun onStop() {
        footage?.dismiss()
        footage = null
        super.onStop()
    }

    private val companionPackage get() = "$packageName.push"
    private var pairing: MethodChannel.Result? = null
    private fun trustedReceiver() = packageManager.checkSignatures(packageName, companionPackage) == PackageManager.SIGNATURE_MATCH

    @Deprecated("FlutterActivity still forwards activity results via this API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 8130 || requestCode == 8131) {
            documentResult(requestCode, resultCode, data)
        }
        if (requestCode == 8124) {
            pairing?.success(resultCode == RESULT_OK)
            pairing = null
        }
    }

    private val channelId = "resident_updates"
    private var permissionResult: MethodChannel.Result? = null
    private val notifications get() = getSystemService(NotificationManager::class.java)

    private var links: MethodChannel? = null
    private var listening = false

    private fun consumeLink(source: Intent?): String? {
        if (source?.action != Intent.ACTION_VIEW || source.data?.scheme != "https") return null
        return source.dataString.also { source.data = null }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (listening) {
            consumeLink(intent)?.let { links?.invokeMethod("open", it) }
        } else {
            setIntent(intent)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        listening = false
        links = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "perumahan/links")
        links?.setMethodCallHandler { call, reply ->
            if (call.method == "take") {
                listening = true
                reply.success(consumeLink(intent))
            } else reply.notImplemented()
        }
        clipDirectory.listFiles()?.forEach { if (it.extension == "mp4") it.delete() }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "perumahan/documents")
            .setMethodCallHandler { call, result ->
                if (fileReply != null) {
                    result.error("busy", "Pemilih file masih terbuka.", null)
                    return@setMethodCallHandler
                }
                if (call.method == "playClip") {
                    openFootage(call.arguments as? ByteArray, result)
                    return@setMethodCallHandler
                }
                val history = call.method == "saveHistory"
                val export = history || call.method == "saveReceipt"
                if (!export && call.method != "pickProof") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val intent = if (export) {
                    val prefix = if (call.argument<Boolean>("letter") == true) "surat" else if (call.argument<Boolean>("part") == true) "kuitansi-BAG" else "kuitansi"
                    receiptBytes = call.argument<ByteArray>("bytes")
                    val number = call.argument<Number>("number")
                    Intent(Intent.ACTION_CREATE_DOCUMENT).setType(if (history) "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" else "application/pdf")
                        .putExtra(Intent.EXTRA_TITLE, if (history) "riwayat-$number.xlsx" else "$prefix-$number.pdf")
                } else {
                    Intent(Intent.ACTION_OPEN_DOCUMENT).setType("image/*")
                        .putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/jpeg", "image/png"))
                }
                fileReply = result
                try {
                    startActivityForResult(intent.addCategory(Intent.CATEGORY_OPENABLE), if (export) 8131 else 8130)
                } catch (_: RuntimeException) {
                    fileReply = null
                    receiptBytes = null
                    result.error("document", "Pemilih file tidak tersedia.", null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "perumahan/notifications")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "available" -> result.success(trustedReceiver())
                    "pair" -> {
                        if (!trustedReceiver() || pairing != null) {
                            result.success(false)
                        } else {
                            pairing = result
                            val launch = Intent().setClassName(companionPackage, "com.app.kabar.ReceiverActivity")
                                .putExtra("base", call.argument<String>("base"))
                                .putExtra("secret", call.argument<String>("secret"))
                                .putExtra("cursor", call.argument<Number>("cursor")!!.toLong())
                            try {
                                startActivityForResult(launch, 8124)
                            } catch (_: RuntimeException) {
                                pairing = null
                                result.success(false)
                            }
                        }
                    }
                    "unpair" -> {
                        if (trustedReceiver()) {
                            sendBroadcast(Intent().setClassName(companionPackage, "com.app.kabar.Disconnect"))
                        }
                        result.success(true)
                    }
                    "enable" -> {
                        if (permissionResult != null) {
                            result.success(false)
                        } else if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            permissionResult = result
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 8123)
                        } else {
                            result.success(notifications.areNotificationsEnabled())
                        }
                    }
                    "show" -> {
                        if (!notifications.areNotificationsEnabled()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        notifications.createNotificationChannel(NotificationChannel(
                            channelId, "Kabar perumahan", NotificationManager.IMPORTANCE_DEFAULT))
                        val intent = PendingIntent.getActivity(this, 0,
                            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
                            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
                        val alert = Notification.Builder(this, channelId)
                            .setSmallIcon(R.drawable.ic_notification)
                            .setContentTitle("Perumahan")
                            .setContentText(call.argument<String>("message"))
                            .setVisibility(Notification.VISIBILITY_PRIVATE)
                            .setAutoCancel(true)
                            .setContentIntent(intent)
                            .build()
                        notifications.notify(call.argument<Number>("id")!!.toInt(), alert)
                        result.success(true)
                    }
                    "clear" -> {
                        notifications.cancelAll()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 8123) {
            permissionResult?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            permissionResult = null
        }
    }
}
