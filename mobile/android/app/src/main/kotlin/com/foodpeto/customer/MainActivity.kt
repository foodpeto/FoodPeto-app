// Must match the Gradle `namespace` (com.foodpeto.customer): the manifest's ".MainActivity" resolves against it.
// The installed app ID stays com.foodpeto.mobileapp (applicationId) — that is separate from this Kotlin package.
package com.foodpeto.customer

import android.app.DownloadManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * FoodPeto Flutter host. The "foodpeto/native" channel keeps the behaviour of the old WebView
 * shell (android/MainActivity.java): APK self-update through DownloadManager, and vibration
 * for new delivery requests.
 */
class MainActivity : FlutterActivity() {
    private var downloadId = -1L

    private val downloadDone = object : BroadcastReceiver() {
        override fun onReceive(ctx: Context, intent: Intent) {
            val id = intent.getLongExtra(DownloadManager.EXTRA_DOWNLOAD_ID, -1)
            if (id == downloadId) installDownloaded(id)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val filter = IntentFilter(DownloadManager.ACTION_DOWNLOAD_COMPLETE)
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(downloadDone, filter, Context.RECEIVER_EXPORTED)
        else @Suppress("UnspecifiedRegisterReceiverFlag") registerReceiver(downloadDone, filter)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "foodpeto/native").setMethodCallHandler { call, result ->
            when (call.method) {
                "installUpdate" -> { startUpdate(call.argument<String>("url") ?: ""); result.success(null) }
                "vibrate" -> { vibrate(call.argument<List<Int>>("pattern") ?: listOf(200)); result.success(null) }
                "appInfo" -> {
                    val info = packageManager.getPackageInfo(packageName, 0)
                    val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else @Suppress("DEPRECATION") info.versionCode.toLong()
                    result.success(mapOf("versionCode" to code, "versionName" to (info.versionName ?: ""), "package" to packageName))
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        try { unregisterReceiver(downloadDone) } catch (_: Exception) {}
        super.onDestroy()
    }

    private fun openExternal(u: Uri) {
        try { startActivity(Intent(Intent.ACTION_VIEW, u).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
        catch (e: Exception) { Toast.makeText(this, "No app found to open this link", Toast.LENGTH_SHORT).show() }
    }

    private fun vibrate(pattern: List<Int>) {
        val v = getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator ?: return
        val timings = LongArray(pattern.size + 1) { i -> if (i == 0) 0L else pattern[i - 1].toLong() }
        try {
            if (Build.VERSION.SDK_INT >= 26) v.vibrate(VibrationEffect.createWaveform(timings, -1))
            else @Suppress("DEPRECATION") v.vibrate(timings, -1)
        } catch (_: Exception) {}
    }

    // ----- APK self-update (same flow as the old shell) -----
    private fun startUpdate(url: String) {
        if (Build.VERSION.SDK_INT >= 26 && !packageManager.canRequestPackageInstalls()) {
            Toast.makeText(this, "Allow FoodPeto to install updates, then tap Update again", Toast.LENGTH_LONG).show()
            try { startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))) }
            catch (e: Exception) { openExternal(Uri.parse(url)) }
            return
        }
        try {
            val old = File(getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS), "foodpeto-update.apk")
            if (old.exists()) old.delete()
            val dm = getSystemService(DOWNLOAD_SERVICE) as DownloadManager
            val r = DownloadManager.Request(Uri.parse(url))
                .setTitle("FoodPeto update")
                .setDescription("Downloading the latest version")
                .setMimeType("application/vnd.android.package-archive")
                .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                .setDestinationInExternalFilesDir(this, Environment.DIRECTORY_DOWNLOADS, "foodpeto-update.apk")
            downloadId = dm.enqueue(r)
            Toast.makeText(this, "Downloading update…", Toast.LENGTH_SHORT).show()
        } catch (e: Exception) {
            openExternal(Uri.parse(url)) // fall back to the browser's downloader
        }
    }

    private fun installDownloaded(id: Long) {
        val dm = getSystemService(DOWNLOAD_SERVICE) as DownloadManager
        val apk = dm.getUriForDownloadedFile(id)
        if (apk == null) { Toast.makeText(this, "Update download failed — try again", Toast.LENGTH_LONG).show(); return }
        val i = Intent(Intent.ACTION_VIEW)
            .setDataAndType(apk, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        try { startActivity(i) }
        catch (e: Exception) { Toast.makeText(this, "Open the downloaded update from your notifications to install", Toast.LENGTH_LONG).show() }
    }
}
