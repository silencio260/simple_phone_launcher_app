package com.simplephonelauncherapp.simple.phone.launcher.simple_phone_launcher_app

import android.app.WallpaperManager
import android.graphics.Bitmap
import android.graphics.drawable.BitmapDrawable
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {

    private val wallpaperChannel = "launcher/wallpaper"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, wallpaperChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "getWallpaper") {
                    try {
                        val wm = WallpaperManager.getInstance(applicationContext)
                        val drawable = wm.drawable
                        if (drawable is BitmapDrawable) {
                            val bmp = drawable.bitmap
                            val stream = ByteArrayOutputStream()
                            bmp.compress(Bitmap.CompressFormat.JPEG, 85, stream)
                            result.success(stream.toByteArray())
                        } else if (drawable != null) {
                            val bmp = Bitmap.createBitmap(
                                drawable.intrinsicWidth.coerceAtLeast(1),
                                drawable.intrinsicHeight.coerceAtLeast(1),
                                Bitmap.Config.ARGB_8888,
                            )
                            val canvas = android.graphics.Canvas(bmp)
                            drawable.setBounds(0, 0, canvas.width, canvas.height)
                            drawable.draw(canvas)
                            val stream = ByteArrayOutputStream()
                            bmp.compress(Bitmap.CompressFormat.JPEG, 85, stream)
                            result.success(stream.toByteArray())
                        } else {
                            result.success(null)
                        }
                    } catch (e: Exception) {
                        result.error("WALLPAPER_ERROR", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
}
