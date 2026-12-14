// Must match the Gradle `namespace` (com.foodpeto.customer): the manifest's ".MainActivity" resolves against it.
// The installed app ID stays com.foodpeto.mobileapp (applicationId) — that is separate from this Kotlin package.
package com.foodpeto.customer

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * FoodPeto Flutter host. The "foodpeto/native" channel keeps the behaviour of the old WebView
 * shell (android/MainActivity.java): updates (now through the Google Play listing, so the app
 * needs no REQUEST_INSTALL_PACKAGES permission) and vibration for new delivery requests.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "foodpeto/native").setMethodCallHandler { call, result ->
            when (call.method) {
                "installUpdate" -> { openPlayStore(); result.success(null) }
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

    // ----- Updates: open FoodPeto's Google Play listing (Play app first, then the browser) -----
    private fun openPlayStore() {
        try {
            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$packageName"))
                .setPackage("com.android.vending")
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (e: Exception) {
            openExternal(Uri.parse("https://play.google.com/store/apps/details?id=$packageName"))
        }
    }
}
