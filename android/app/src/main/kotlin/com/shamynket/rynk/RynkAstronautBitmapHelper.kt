package com.shamynket.rynk

import android.content.Context
import android.content.SharedPreferences
import android.graphics.*
import java.io.File
import kotlin.math.min

/**
 * Renderiza el Astronauta personalizado del usuario (foto o emoji en el visor +
 * traje PNG transparente + reflejo de vidrio) en un Bitmap nítido para los widgets
 * de Android, y opcionalmente dibuja una cámara espacial en sus manos para el widget
 * "Capturar instante". Cero colores rojos.
 */
object RynkAstronautBitmapHelper {

    fun renderPersonalizedAstronaut(
        context: Context,
        prefs: SharedPreferences,
        mood: String = "normal",
        withCamera: Boolean = false,
        sizePx: Int = 360
    ): Bitmap {
        val bitmap = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val s = sizePx.toFloat()

        val visorLeft = s * 0.315f
        val visorTop = s * 0.172f
        val visorW = s * 0.37f
        val visorH = s * 0.275f
        val visorRect = RectF(visorLeft, visorTop, visorLeft + visorW, visorTop + visorH)

        // 1. Fondo espacial del visor
        val visorBgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                visorRect.centerX() - visorW * 0.1f,
                visorRect.centerY() - visorH * 0.15f,
                visorW * 0.7f,
                intArrayOf(Color.parseColor("#221445"), Color.parseColor("#0C0818")),
                null,
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawOval(visorRect, visorBgPaint)

        // 2. Contenido personalizado del visor (foto o emoji) recortado al óvalo
        val visorType = prefs.getString("rynk_visor_type", "none") ?: "none"
        val photoPath = prefs.getString("rynk_visor_photo", "") ?: ""
        val emoji = prefs.getString("rynk_visor_emoji", "") ?: ""
        val scale = (prefs.getString("rynk_visor_scale", "1.0")?.toFloatOrNull() ?: 1.0f)
            .coerceIn(0.8f, 4.0f)
        val offsetX = prefs.getString("rynk_visor_offset_x", "0.0")?.toFloatOrNull() ?: 0.0f
        val offsetY = prefs.getString("rynk_visor_offset_y", "0.0")?.toFloatOrNull() ?: 0.0f

        val clipPath = Path().apply { addOval(visorRect, Path.Direction.CW) }
        canvas.save()
        canvas.clipPath(clipPath)

        var drewCustom = false
        if (visorType == "photo" && photoPath.isNotEmpty() && File(photoPath).exists()) {
            val opts = BitmapFactory.Options().apply { inSampleSize = 2 }
            val userBmp = BitmapFactory.decodeFile(photoPath, opts)
            if (userBmp != null) {
                val bw = userBmp.width.toFloat()
                val bh = userBmp.height.toFloat()
                val baseScale = maxOf(visorW / bw, visorH / bh) * scale
                val drawW = bw * baseScale
                val drawH = bh * baseScale
                val dx = visorRect.centerX() - drawW / 2f + offsetX * visorW
                val dy = visorRect.centerY() - drawH / 2f + offsetY * visorH
                val dst = RectF(dx, dy, dx + drawW, dy + drawH)
                canvas.drawBitmap(userBmp, null, dst, Paint(Paint.FILTER_BITMAP_FLAG))
                userBmp.recycle()
                drewCustom = true
            }
        } else if (visorType == "emoji" && emoji.isNotEmpty()) {
            val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                textSize = visorH * 0.56f
                textAlign = Paint.Align.CENTER
                color = Color.WHITE
            }
            val fm = textPaint.fontMetrics
            val textY = visorRect.centerY() - (fm.ascent + fm.descent) / 2f
            canvas.drawText(emoji, visorRect.centerX(), textY, textPaint)
            drewCustom = true
        }

        if (!drewCustom) {
            val glyphPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                textSize = visorH * 0.42f
                textAlign = Paint.Align.CENTER
                color = Color.parseColor("#C4A6FF")
            }
            val fm = glyphPaint.fontMetrics
            val textY = visorRect.centerY() - (fm.ascent + fm.descent) / 2f
            canvas.drawText("✦", visorRect.centerX(), textY, glyphPaint)
        }
        canvas.restore()

        // 3. Traje PNG transparente del astronauta según estado
        val drawableRes = when (mood) {
            "juzgando" -> R.drawable.astronaut_juzgando
            "panico" -> R.drawable.astronaut_panico
            "dormido" -> R.drawable.astronaut_dormido
            "celebrando" -> R.drawable.astronaut_celebrando
            "navidad" -> R.drawable.astronaut_navidad
            else -> R.drawable.astronaut_normal
        }
        val suitBmp = BitmapFactory.decodeResource(context.resources, drawableRes)
        if (suitBmp != null) {
            val dst = RectF(0f, 0f, s, s)
            canvas.drawBitmap(suitBmp, null, dst, Paint(Paint.FILTER_BITMAP_FLAG))
            suitBmp.recycle()
        }

        // 4. Reflejo curvo sutil de vidrio sobre el casco
        val arcPath = Path().apply {
            moveTo(visorLeft + visorW * 0.16f, visorTop + visorH * 0.42f)
            quadTo(
                visorLeft + visorW * 0.22f,
                visorTop + visorH * 0.12f,
                visorLeft + visorW * 0.54f,
                visorTop + visorH * 0.11f
            )
        }
        val arcPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = (s * 0.018f).coerceAtLeast(3f)
            strokeCap = Paint.Cap.ROUND
            color = Color.argb(95, 255, 255, 255)
        }
        canvas.drawPath(arcPath, arcPaint)

        // 5. Cámara espacial morado/azul eléctrico sostenida en las manos del astronauta
        if (withCamera) {
            drawSpaceCameraInHands(canvas, s)
        }

        return bitmap
    }

    private fun drawSpaceCameraInHands(canvas: Canvas, s: Float) {
        val camW = s * 0.34f
        val camH = s * 0.23f
        val cx = s * 0.50f
        val cy = s * 0.65f
        val left = cx - camW / 2f
        val top = cy - camH / 2f
        val bodyRect = RectF(left, top, left + camW, top + camH)

        // Sombra suave bajo la cámara
        val shadowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(120, 5, 4, 14)
        }
        canvas.drawRoundRect(
            RectF(left + 3f, top + 6f, left + camW + 3f, top + camH + 6f),
            camH * 0.26f,
            camH * 0.26f,
            shadowPaint
        )

        // Visor superior de la cámara
        val bumpW = camW * 0.36f
        val bumpH = camH * 0.24f
        val bumpRect = RectF(cx - bumpW / 2f, top - bumpH * 0.65f, cx + bumpW / 2f, top + bumpH * 0.5f)
        val bodyPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                left, top, left + camW, top + camH,
                intArrayOf(Color.parseColor("#3B1C7A"), Color.parseColor("#181034")),
                null,
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRoundRect(bumpRect, bumpH * 0.45f, bumpH * 0.45f, bodyPaint)
        canvas.drawRoundRect(bodyRect, camH * 0.26f, camH * 0.26f, bodyPaint)

        // Borde lavanda brillante de la cámara
        val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = (s * 0.011f).coerceAtLeast(2.5f)
            color = Color.parseColor("#C4A6FF")
        }
        canvas.drawRoundRect(bodyRect, camH * 0.26f, camH * 0.26f, borderPaint)

        // Botón disparador azul eléctrico (cero rojo)
        val shutterPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#4F8BFF")
        }
        canvas.drawRoundRect(
            RectF(left + camW * 0.14f, top - camH * 0.16f, left + camW * 0.28f, top + camH * 0.04f),
            4f,
            4f,
            shutterPaint
        )

        // Lente circular central con brillo cian/morado
        val lensR = min(camW, camH) * 0.34f
        val lensOuter = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#9B6BFF")
        }
        val lensInner = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                cx - lensR * 0.25f,
                cy - lensR * 0.25f,
                lensR,
                intArrayOf(
                    Color.parseColor("#38BDF8"),
                    Color.parseColor("#4F8BFF"),
                    Color.parseColor("#12092B")
                ),
                null,
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawCircle(cx, cy, lensR * 1.15f, lensOuter)
        canvas.drawCircle(cx, cy, lensR * 0.85f, lensInner)

        // Destello en el lente y flash
        val glintPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(215, 255, 255, 255)
        }
        canvas.drawCircle(cx - lensR * 0.32f, cy - lensR * 0.32f, lensR * 0.22f, glintPaint)
        canvas.drawCircle(left + camW * 0.82f, top + camH * 0.26f, camH * 0.08f, glintPaint)
    }
}
