package com.simplephonelauncherapp.simple.phone.launcher.simple_phone_launcher_app

import android.app.WallpaperManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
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
                } else if (call.method == "setGeneratedWallpaper") {
                    try {
                        val style = call.argument<String>("style") ?: "aurora"
                        val colors = colorsForStyle(style)
                        val width = resources.displayMetrics.widthPixels.coerceAtLeast(720)
                        val height = resources.displayMetrics.heightPixels.coerceAtLeast(1280)
                        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                        val canvas = Canvas(bitmap)
                        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
                        paint.shader = LinearGradient(
                            0f,
                            0f,
                            width.toFloat(),
                            height.toFloat(),
                            colors,
                            null,
                            Shader.TileMode.CLAMP,
                        )
                        canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), paint)
                        WallpaperManager.getInstance(applicationContext).setBitmap(bitmap)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("WALLPAPER_SET_ERROR", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun colorsForStyle(style: String): IntArray {
        return when (style) {
            "cityLight" -> intArrayOf(
                Color.rgb(16, 24, 40),
                Color.rgb(51, 65, 85),
                Color.rgb(245, 158, 11),
            )
            "freshBlue" -> intArrayOf(
                Color.rgb(248, 251, 255),
                Color.rgb(154, 215, 255),
                Color.rgb(45, 140, 255),
            )
            "ember" -> intArrayOf(
                Color.rgb(26, 16, 8),
                Color.rgb(180, 83, 9),
                Color.rgb(255, 224, 138),
            )
            else -> intArrayOf(
                Color.rgb(17, 49, 44),
                Color.rgb(45, 140, 255),
                Color.rgb(134, 239, 172),
            )
        }
    }
}
