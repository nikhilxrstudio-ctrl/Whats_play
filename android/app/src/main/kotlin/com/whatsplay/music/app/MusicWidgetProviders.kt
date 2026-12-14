package com.whatsplay.music.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import java.io.File

object MusicWidgetHelper {
    const val PREFS_NAME = "whatsplay_widget_prefs"
    const val ACTION_PLAY_PAUSE = "com.whatsplay.music.app.WIDGET_PLAY_PAUSE"
    const val ACTION_NEXT = "com.whatsplay.music.app.WIDGET_NEXT"
    const val ACTION_PREV = "com.whatsplay.music.app.WIDGET_PREV"

    fun updateAllWidgets(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val providers = listOf(
            MusicWidgetCompactProvider::class.java to R.layout.widget_music_compact,
            MusicWidgetSquareProvider::class.java to R.layout.widget_music_square,
            MusicWidgetEditorialProvider::class.java to R.layout.widget_music_editorial,
            MusicWidgetAiPlaylistProvider::class.java to R.layout.widget_music_ai_playlist,
        )
        for ((cls, layoutId) in providers) {
            val ids = mgr.getAppWidgetIds(ComponentName(context, cls))
            if (ids.isNotEmpty()) {
                for (id in ids) {
                    val views = if (layoutId == R.layout.widget_music_ai_playlist) {
                        buildAiPlaylistRemoteViews(context)
                    } else {
                        buildRemoteViews(context, layoutId)
                    }
                    mgr.updateAppWidget(id, views)
                }
            }
        }
    }

    fun buildRemoteViews(context: Context, layoutId: Int): RemoteViews {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val title = prefs.getString("title", "WhatsPlay Music") ?: "WhatsPlay Music"
        val artist = prefs.getString("artist", "Tap to play music") ?: "Tap to play music"
        val isPlaying = prefs.getBoolean("isPlaying", false)
        val isLight = prefs.getBoolean("isLight", false)
        val bgStart = prefs.getInt("bgStart", Color.parseColor("#1E2028"))
        val bgEnd = prefs.getInt("bgEnd", Color.parseColor("#111216"))
        val textColor = prefs.getInt("textColor", Color.WHITE)
        val subColor = prefs.getInt("subColor", Color.parseColor("#B8BCC6"))
        val artPath = prefs.getString("artPath", null)
        val titleImgPath = prefs.getString("titleImgPath", null)
        val artistImgPath = prefs.getString("artistImgPath", null)

        val views = RemoteViews(context.packageName, layoutId)

        // Lightweight 64x32 gradient bitmap (<10KB) so RemoteViews never hits Binder 1MB limit;
        // widget_bg_mask + clipToOutline handles crisp 22dp corners.
        val bgBmp = createRoundedGradientBitmap(64, 32, 4f, bgStart, bgEnd, isLight)
        views.setImageViewBitmap(R.id.widget_bg_image, bgBmp)

        // Artwork bitmap: Vinyl Disc for 2x2 Square widget, rounded square for others
        val artBmp = if (layoutId == R.layout.widget_music_square) {
            loadVinylDiscBitmap(artPath, 120)
        } else {
            loadRoundedBitmap(artPath, 120, 18f)
        }
        if (artBmp != null) {
            views.setImageViewBitmap(R.id.widget_artwork, artBmp)
        } else {
            views.setImageViewResource(R.id.widget_artwork, R.mipmap.ic_launcher)
        }

        // Render user's custom Font Family image if available, else TextView fallback
        val titleBmp = loadRawBitmap(titleImgPath)
        if (titleBmp != null) {
            views.setImageViewBitmap(R.id.widget_title_img, titleBmp)
            views.setViewVisibility(R.id.widget_title_img, View.VISIBLE)
            views.setViewVisibility(R.id.widget_title, View.GONE)
        } else {
            views.setViewVisibility(R.id.widget_title_img, View.GONE)
            views.setViewVisibility(R.id.widget_title, View.VISIBLE)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextColor(R.id.widget_title, textColor)
        }

        val artistBmp = loadRawBitmap(artistImgPath)
        if (artistBmp != null) {
            views.setImageViewBitmap(R.id.widget_artist_img, artistBmp)
            views.setViewVisibility(R.id.widget_artist_img, View.VISIBLE)
            views.setViewVisibility(R.id.widget_artist, View.GONE)
        } else {
            views.setViewVisibility(R.id.widget_artist_img, View.GONE)
            views.setViewVisibility(R.id.widget_artist, View.VISIBLE)
            views.setTextViewText(R.id.widget_artist, artist)
            views.setTextColor(R.id.widget_artist, subColor)
        }

        if (layoutId == R.layout.widget_music_editorial) {
            views.setTextColor(R.id.widget_badge, subColor)
        }

        // Play/Pause icon & soft control tint
        views.setImageViewResource(
            R.id.widget_btn_play,
            if (isPlaying) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
        )
        views.setInt(R.id.widget_btn_prev, "setColorFilter", textColor)
        views.setInt(R.id.widget_btn_play, "setColorFilter", textColor)
        views.setInt(R.id.widget_btn_next, "setColorFilter", textColor)

        // Tap card -> launch app
        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val openPending = PendingIntent.getActivity(context, 100, openIntent, flags)
        views.setOnClickPendingIntent(R.id.widget_root, openPending)

        // Control button broadcasts
        views.setOnClickPendingIntent(
            R.id.widget_btn_prev,
            controlPendingIntent(context, ACTION_PREV, 101, flags),
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_play,
            controlPendingIntent(context, ACTION_PLAY_PAUSE, 102, flags),
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_next,
            controlPendingIntent(context, ACTION_NEXT, 103, flags),
        )

        return views
    }

    private fun controlPendingIntent(
        context: Context,
        action: String,
        requestCode: Int,
        flags: Int,
    ): PendingIntent {
        val intent = Intent(context, MusicWidgetCompactProvider::class.java).apply {
            this.action = action
        }
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }

    private fun createRoundedGradientBitmap(
        width: Int,
        height: Int,
        radius: Float,
        startColor: Int,
        endColor: Int,
        isLight: Boolean,
    ): Bitmap {
        val bmp = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f,
                0f,
                width.toFloat(),
                height.toFloat(),
                startColor,
                endColor,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), paint)
        return bmp
    }

    fun buildAiPlaylistRemoteViews(context: Context): RemoteViews {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val isLight = prefs.getBoolean("isLight", false)
        val bgStart = prefs.getInt("bgStart", Color.parseColor("#1E2028"))
        val bgEnd = prefs.getInt("bgEnd", Color.parseColor("#111216"))
        val textColor = prefs.getInt("textColor", Color.WHITE)
        val subColor = prefs.getInt("subColor", Color.parseColor("#B8BCC6"))
        val headerImgPath = prefs.getString("aiHeaderImgPath", null)

        val entries = (1..4).mapNotNull { idx ->
            val label = prefs.getString("playlist$idx", null)
            val imgPath = prefs.getString("playlist${idx}ImgPath", null)
            if (label.isNullOrBlank()) null else (label to imgPath)
        }

        val views = RemoteViews(context.packageName, R.layout.widget_music_ai_playlist)
        val bgBmp = createRoundedGradientBitmap(64, 32, 4f, bgStart, bgEnd, isLight)
        views.setImageViewBitmap(R.id.widget_bg_image, bgBmp)

        val headerBmp = loadRawBitmap(headerImgPath)
        if (headerBmp != null) {
            views.setImageViewBitmap(R.id.widget_ai_header_img, headerBmp)
            views.setViewVisibility(R.id.widget_ai_header_img, View.VISIBLE)
            views.setViewVisibility(R.id.widget_ai_header, View.GONE)
        } else {
            views.setViewVisibility(R.id.widget_ai_header_img, View.GONE)
            views.setViewVisibility(R.id.widget_ai_header, View.VISIBLE)
            views.setTextColor(R.id.widget_ai_header, textColor)
        }
        views.setTextColor(R.id.widget_ai_create_pill, textColor)
        views.setTextColor(R.id.widget_ai_empty_title, subColor)
        views.setTextColor(R.id.widget_ai_empty_cta, textColor)

        if (entries.isEmpty()) {
            views.setViewVisibility(R.id.widget_ai_empty, View.VISIBLE)
            views.setViewVisibility(R.id.widget_ai_list, View.GONE)
        } else {
            views.setViewVisibility(R.id.widget_ai_empty, View.GONE)
            views.setViewVisibility(R.id.widget_ai_list, View.VISIBLE)
            val rowIds = listOf(
                R.id.widget_ai_row_1,
                R.id.widget_ai_row_2,
                R.id.widget_ai_row_3,
                R.id.widget_ai_row_4,
            )
            val textIds = listOf(
                R.id.widget_ai_item_1,
                R.id.widget_ai_item_2,
                R.id.widget_ai_item_3,
                R.id.widget_ai_item_4,
            )
            val imgIds = listOf(
                R.id.widget_ai_item_1_img,
                R.id.widget_ai_item_2_img,
                R.id.widget_ai_item_3_img,
                R.id.widget_ai_item_4_img,
            )
            for (i in rowIds.indices) {
                if (i < entries.size) {
                    val (label, imgPath) = entries[i]
                    views.setViewVisibility(rowIds[i], View.VISIBLE)
                    val bmp = loadRawBitmap(imgPath)
                    if (bmp != null) {
                        views.setImageViewBitmap(imgIds[i], bmp)
                        views.setViewVisibility(imgIds[i], View.VISIBLE)
                        views.setViewVisibility(textIds[i], View.GONE)
                    } else {
                        views.setViewVisibility(imgIds[i], View.GONE)
                        views.setViewVisibility(textIds[i], View.VISIBLE)
                        views.setTextViewText(textIds[i], label)
                        views.setTextColor(textIds[i], textColor)
                    }
                } else {
                    views.setViewVisibility(rowIds[i], View.GONE)
                }
            }
        }

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val openPending = PendingIntent.getActivity(context, 104, openIntent, flags)
        views.setOnClickPendingIntent(R.id.widget_root, openPending)
        return views
    }

    private fun loadVinylDiscBitmap(path: String?, sizePx: Int): Bitmap? {
        val raw = loadRawBitmap(path) ?: return null
        return try {
            val output = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(output)
            val cx = sizePx / 2f
            val cy = sizePx / 2f
            val outerR = sizePx / 2f

            // Dark vinyl outer ring
            val vinylPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#141518")
            }
            canvas.drawCircle(cx, cy, outerR, vinylPaint)

            // Subtle vinyl groove ring
            val groovePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 2f
                color = Color.argb(45, 255, 255, 255)
            }
            canvas.drawCircle(cx, cy, outerR * 0.86f, groovePaint)

            // Circular album art center (72% of disc)
            val artSize = (sizePx * 0.72f).toInt()
            val scaled = Bitmap.createScaledBitmap(raw, artSize, artSize, true)
            val artLayer = Bitmap.createBitmap(artSize, artSize, Bitmap.Config.ARGB_8888)
            val artCanvas = Canvas(artLayer)
            val artPaint = Paint(Paint.ANTI_ALIAS_FLAG)
            artCanvas.drawCircle(artSize / 2f, artSize / 2f, artSize / 2f, artPaint)
            artPaint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
            artCanvas.drawBitmap(scaled, 0f, 0f, artPaint)

            val offset = (sizePx - artSize) / 2f
            canvas.drawBitmap(artLayer, offset, offset, null)

            // Center spindle hole
            val holePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#141518")
            }
            canvas.drawCircle(cx, cy, sizePx * 0.08f, holePaint)
            val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(180, 255, 255, 255)
            }
            canvas.drawCircle(cx, cy, sizePx * 0.03f, dotPaint)
            output
        } catch (_: Exception) {
            null
        }
    }

    private fun loadRawBitmap(path: String?): Bitmap? {
        if (path.isNullOrEmpty()) return null
        val file = File(path)
        if (!file.exists()) return null
        return try {
            BitmapFactory.decodeFile(file.absolutePath)
        } catch (_: Exception) {
            null
        }
    }

    private fun loadRoundedBitmap(path: String?, sizePx: Int, radius: Float): Bitmap? {
        val raw = loadRawBitmap(path) ?: return null
        return try {
            val scaled = Bitmap.createScaledBitmap(raw, sizePx, sizePx, true)
            val output = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(output)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            val rect = Rect(0, 0, sizePx, sizePx)
            val rectF = RectF(rect)
            canvas.drawARGB(0, 0, 0, 0)
            canvas.drawRoundRect(rectF, radius, radius, paint)
            paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
            canvas.drawBitmap(scaled, rect, rect, paint)
            output
        } catch (_: Exception) {
            null
        }
    }
}

open class BaseMusicWidgetProvider(private val layoutId: Int) : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(
                appWidgetId,
                MusicWidgetHelper.buildRemoteViews(context, layoutId),
            )
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action ?: return
        if (action == MusicWidgetHelper.ACTION_PLAY_PAUSE ||
            action == MusicWidgetHelper.ACTION_NEXT ||
            action == MusicWidgetHelper.ACTION_PREV
        ) {
            val mapped = when (action) {
                MusicWidgetHelper.ACTION_PLAY_PAUSE -> "play_pause"
                MusicWidgetHelper.ACTION_NEXT -> "next"
                MusicWidgetHelper.ACTION_PREV -> "prev"
                else -> return
            }
            if (MainActivity.isEngineActive) {
                // App/engine is alive -> handle silently in background
                val forward = Intent(action).setPackage(context.packageName)
                context.sendBroadcast(forward)
            } else {
                // App was killed -> queue action and wake MainActivity to start playback
                context.getSharedPreferences(
                    MusicWidgetHelper.PREFS_NAME,
                    Context.MODE_PRIVATE,
                ).edit()
                    .putString("pending_widget_action", mapped)
                    .putLong("pending_widget_action_ts", System.currentTimeMillis())
                    .apply()
                val launch = Intent(context, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                }
                context.startActivity(launch)
            }
        }
    }
}

class MusicWidgetCompactProvider : BaseMusicWidgetProvider(R.layout.widget_music_compact)
class MusicWidgetSquareProvider : BaseMusicWidgetProvider(R.layout.widget_music_square)
class MusicWidgetEditorialProvider : BaseMusicWidgetProvider(R.layout.widget_music_editorial)

class MusicWidgetAiPlaylistProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(
                appWidgetId,
                MusicWidgetHelper.buildAiPlaylistRemoteViews(context),
            )
        }
    }
}
