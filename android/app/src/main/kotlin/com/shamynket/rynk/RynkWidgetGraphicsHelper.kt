package com.shamynket.rynk

import android.graphics.*
import java.io.File
import kotlin.math.min

/**
 * Gráficos vectoriales 100% en código (`Canvas`) para los nuevos widgets de Rynk:
 * - Corazón morado metálico (o en el color de calendario elegido, nunca rojo).
 * - Foto recortada en forma de corazón para el Carrusel de Recuerdos.
 * - Tanque de Oxígeno metálico en morado y azul eléctrico.
 * - Barra horizontal de Semana en Corazones (L M M J V S D) con destello en fechas festivas.
 */
object RynkWidgetGraphicsHelper {

    data class WeekDayCell(
        val label: String,
        val completed: Boolean,
        val isSpecial: Boolean,
        val isToday: Boolean
    )

    private fun buildHeartPath(rect: RectF): Path {
        val w = rect.width()
        val h = rect.height()
        val x = rect.left
        val y = rect.top
        return Path().apply {
            moveTo(x + w * 0.50f, y + h * 0.88f)
            cubicTo(
                x + w * 0.14f, y + h * 0.64f,
                x + w * 0.02f, y + h * 0.36f,
                x + w * 0.16f, y + h * 0.17f
            )
            cubicTo(
                x + w * 0.28f, y + h * 0.02f,
                x + w * 0.46f, y + h * 0.09f,
                x + w * 0.50f, y + h * 0.24f
            )
            cubicTo(
                x + w * 0.54f, y + h * 0.09f,
                x + w * 0.72f, y + h * 0.02f,
                x + w * 0.84f, y + h * 0.17f
            )
            cubicTo(
                x + w * 0.98f, y + h * 0.36f,
                x + w * 0.86f, y + h * 0.64f,
                x + w * 0.50f, y + h * 0.88f
            )
            close()
        }
    }

    /** Dibuja un corazón metálico nítido en morado/azul (cero rojo). */
    fun drawMetallicHeartBitmap(
        sizePx: Int = 140,
        baseColor: Int = Color.parseColor("#8B5CF6"),
        filled: Boolean = true,
        sparkle: Boolean = false
    ): Bitmap {
        val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val pad = sizePx * 0.08f
        val rect = RectF(pad, pad, sizePx - pad, sizePx - pad)
        drawHeartOnCanvas(canvas, rect, baseColor, filled, sparkle)
        return bmp
    }

    private fun drawHeartOnCanvas(
        canvas: Canvas,
        rect: RectF,
        baseColor: Int,
        filled: Boolean,
        sparkle: Boolean
    ) {
        val path = buildHeartPath(rect)
        if (filled) {
            val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(
                    rect.left, rect.top, rect.right, rect.bottom,
                    intArrayOf(
                        Color.parseColor("#DDD6FE"),
                        baseColor,
                        Color.parseColor("#4C1D95")
                    ),
                    floatArrayOf(0.0f, 0.52f, 1.0f),
                    Shader.TileMode.CLAMP
                )
            }
            canvas.drawPath(path, fillPaint)

            // Reflejo metálico superior izquierdo
            val glossPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(110, 255, 255, 255)
            }
            canvas.drawOval(
                RectF(
                    rect.left + rect.width() * 0.22f,
                    rect.top + rect.height() * 0.16f,
                    rect.left + rect.width() * 0.40f,
                    rect.top + rect.height() * 0.30f
                ),
                glossPaint
            )

            val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = (rect.width() * 0.055f).coerceAtLeast(2f)
                color = Color.parseColor("#C4B5FD")
            }
            canvas.drawPath(path, strokePaint)
        } else {
            val emptyFill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#18122E")
            }
            canvas.drawPath(path, emptyFill)

            val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = (rect.width() * 0.06f).coerceAtLeast(2f)
                color = Color.parseColor("#4C3A7A")
            }
            canvas.drawPath(path, strokePaint)
        }

        if (sparkle) {
            val starPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#38BDF8")
                textSize = rect.width() * 0.38f
                textAlign = Paint.Align.CENTER
                typeface = Typeface.DEFAULT_BOLD
            }
            canvas.drawText(
                "✦",
                rect.right - rect.width() * 0.10f,
                rect.top + rect.height() * 0.28f,
                starPaint
            )
        }
    }

    /** Recorta una foto del usuario en forma de corazón con borde morado metálico. */
    fun drawHeartCroppedPhoto(
        photoPath: String?,
        sizePx: Int = 340
    ): Bitmap {
        val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val pad = sizePx * 0.05f
        val rect = RectF(pad, pad, sizePx - pad, sizePx - pad)
        val heartPath = buildHeartPath(rect)

        // Fondo espacial interior
        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                rect.left, rect.top, rect.right, rect.bottom,
                intArrayOf(Color.parseColor("#24124D"), Color.parseColor("#0E0A1F")),
                null,
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawPath(heartPath, bgPaint)

        var drewPhoto = false
        if (!photoPath.isNullOrBlank() && File(photoPath).exists()) {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(photoPath, bounds)
            var sample = 1
            while (bounds.outWidth / sample > sizePx * 2 || bounds.outHeight / sample > sizePx * 2) {
                sample *= 2
            }
            val opts = BitmapFactory.Options().apply { inSampleSize = sample }
            val photoBmp = BitmapFactory.decodeFile(photoPath, opts)
            if (photoBmp != null) {
                canvas.save()
                canvas.clipPath(heartPath)
                val bw = photoBmp.width.toFloat()
                val bh = photoBmp.height.toFloat()
                val scale = maxOf(rect.width() / bw, rect.height() / bh)
                val drawW = bw * scale
                val drawH = bh * scale
                val dx = rect.centerX() - drawW / 2f
                val dy = rect.centerY() - drawH / 2f
                canvas.drawBitmap(
                    photoBmp,
                    null,
                    RectF(dx, dy, dx + drawW, dy + drawH),
                    Paint(Paint.FILTER_BITMAP_FLAG)
                )
                photoBmp.recycle()
                canvas.restore()
                drewPhoto = true
            }
        }

        if (!drewPhoto) {
            val glyphPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#C4B5FD")
                textSize = sizePx * 0.24f
                textAlign = Paint.Align.CENTER
            }
            val fm = glyphPaint.fontMetrics
            canvas.drawText(
                "✦",
                rect.centerX(),
                rect.centerY() - (fm.ascent + fm.descent) / 2f,
                glyphPaint
            )
        }

        // Borde metálico morado/azul
        val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = (sizePx * 0.028f).coerceAtLeast(4f)
            shader = LinearGradient(
                rect.left, rect.top, rect.right, rect.bottom,
                intArrayOf(
                    Color.parseColor("#C4B5FD"),
                    Color.parseColor("#7C3AED"),
                    Color.parseColor("#38BDF8")
                ),
                null,
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawPath(heartPath, borderPaint)

        return bmp
    }

    /** Dibuja el Tanque de Oxígeno en morado metálico + azul eléctrico (cero rojo). */
    fun drawOxygenTankBitmap(
        fillLevel: Float,
        hasActiveTank: Boolean,
        locked: Boolean,
        widthPx: Int = 110,
        heightPx: Int = 154
    ): Bitmap {
        val bmp = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val w = widthPx.toFloat()
        val h = heightPx.toFloat()

        // Válvula superior metálica
        val valveRect = RectF(w * 0.34f, h * 0.02f, w * 0.66f, h * 0.15f)
        canvas.drawRoundRect(
            valveRect,
            6f,
            6f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(
                    valveRect.left, 0f, valveRect.right, 0f,
                    intArrayOf(
                        Color.parseColor("#475569"),
                        Color.parseColor("#E2E8F0"),
                        Color.parseColor("#64748B")
                    ),
                    null,
                    Shader.TileMode.CLAMP
                )
            }
        )

        // Cuello morado
        val neckRect = RectF(w * 0.26f, h * 0.13f, w * 0.74f, h * 0.21f)
        canvas.drawRoundRect(
            neckRect,
            5f,
            5f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#7C3AED") }
        )

        // Cuerpo principal
        val bodyRect = RectF(w * 0.10f, h * 0.19f, w * 0.90f, h * 0.96f)
        val radius = w * 0.32f
        canvas.drawRoundRect(
            bodyRect,
            radius,
            radius,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#0A0716") }
        )

        val effectiveFill = if (locked) 0f else if (hasActiveTank) maxOf(fillLevel, 0.32f) else fillLevel
        if (effectiveFill > 0.01f && !locked) {
            val clipPath = Path().apply {
                addRoundRect(bodyRect, radius, radius, Path.Direction.CW)
            }
            canvas.save()
            canvas.clipPath(clipPath)
            val liquidTop = bodyRect.bottom - (bodyRect.height() * effectiveFill.coerceIn(0f, 1f))
            val liquidRect = RectF(bodyRect.left, liquidTop, bodyRect.right, bodyRect.bottom)
            canvas.drawRect(
                liquidRect,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    shader = LinearGradient(
                        0f, bodyRect.top, 0f, bodyRect.bottom,
                        intArrayOf(
                            Color.parseColor("#38BDF8"),
                            Color.parseColor("#2563EB"),
                            Color.parseColor("#7C3AED")
                        ),
                        null,
                        Shader.TileMode.CLAMP
                    )
                }
            )
            // Burbujas sutiles
            val bubblePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(120, 255, 255, 255)
            }
            if (bodyRect.bottom - liquidTop > h * 0.12f) {
                canvas.drawCircle(bodyRect.left + bodyRect.width() * 0.32f, liquidTop + h * 0.08f, 4.5f, bubblePaint)
                canvas.drawCircle(bodyRect.left + bodyRect.width() * 0.62f, liquidTop + h * 0.16f, 3.2f, bubblePaint)
            }
            canvas.restore()
        }

        // Borde metálico
        canvas.drawRoundRect(
            bodyRect,
            radius,
            radius,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 4.2f
                shader = LinearGradient(
                    bodyRect.left, bodyRect.top, bodyRect.right, bodyRect.bottom,
                    if (locked) {
                        intArrayOf(Color.parseColor("#475569"), Color.parseColor("#334155"))
                    } else {
                        intArrayOf(
                            Color.parseColor("#C4B5FD"),
                            Color.parseColor("#7C3AED"),
                            Color.parseColor("#38BDF8")
                        )
                    },
                    null,
                    Shader.TileMode.CLAMP
                )
            }
        )

        // Reflejo lateral
        canvas.drawLine(
            bodyRect.left + w * 0.14f,
            bodyRect.top + h * 0.10f,
            bodyRect.left + w * 0.14f,
            bodyRect.bottom - h * 0.12f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(95, 255, 255, 255)
                strokeWidth = 3.5f
                strokeCap = Paint.Cap.ROUND
            }
        )

        return bmp
    }

    /** Dibuja la barra horizontal completa de los 7 días de la semana (L M M J V S D). */
    fun drawWeekHeartsStrip(
        days: List<WeekDayCell>,
        activeColor: Int,
        widthPx: Int = 700,
        heightPx: Int = 148
    ): Bitmap {
        val bmp = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val count = days.size.coerceAtLeast(1)
        val cellW = widthPx.toFloat() / count
        val heartSize = min(cellW * 0.72f, heightPx * 0.56f)

        val labelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textAlign = Paint.Align.CENTER
            textSize = heightPx * 0.21f
            typeface = Typeface.DEFAULT_BOLD
        }

        days.forEachIndexed { idx, cell ->
            val cx = cellW * idx + cellW / 2f

            // Etiqueta del día (L, M, M, J, V, S, D)
            labelPaint.color = if (cell.isToday) {
                Color.parseColor("#38BDF8")
            } else if (cell.completed) {
                Color.parseColor("#DDD6FE")
            } else {
                Color.parseColor("#8B84A8")
            }
            canvas.drawText(cell.label, cx, heightPx * 0.25f, labelPaint)

            // Corazón del día
            val heartTop = heightPx * 0.34f
            val heartRect = RectF(
                cx - heartSize / 2f,
                heartTop,
                cx + heartSize / 2f,
                heartTop + heartSize
            )
            // Las fechas festivas conservan morado brillante con destello ✦
            val heartColor = if (cell.isSpecial) {
                Color.parseColor("#A855F7")
            } else {
                activeColor
            }
            drawHeartOnCanvas(
                canvas = canvas,
                rect = heartRect,
                baseColor = heartColor,
                filled = cell.completed,
                sparkle = cell.isSpecial
            )

            // Punto indicador de hoy debajo del corazón
            if (cell.isToday) {
                canvas.drawCircle(
                    cx,
                    heightPx * 0.94f,
                    4.5f,
                    Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#38BDF8") }
                )
            }
        }
        return bmp
    }

    /**
     * Dibuja la tarjeta estética pura "Mini Universo" (#0B0914, cero texto, cero botones):
     * planetas-corazón flotando en órbitas espaciales según la racha actual del usuario.
     */
    fun drawMiniUniverseBitmap(
        streak: Int,
        activeColor: Int = Color.parseColor("#8B5CF6"),
        widthPx: Int = 460,
        heightPx: Int = 460
    ): Bitmap {
        val bmp = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val w = widthPx.toFloat()
        val h = heightPx.toFloat()
        val cx = w / 2f
        val cy = h / 2f

        canvas.drawColor(Color.parseColor("#0B0914"))
        val nebula = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                cx, cy, min(w, h) * 0.56f,
                intArrayOf(
                    Color.argb(65, 124, 58, 237),
                    Color.argb(38, 37, 99, 235),
                    Color.argb(0, 11, 9, 20)
                ),
                floatArrayOf(0.0f, 0.52f, 1.0f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRect(0f, 0f, w, h, nebula)

        val starPaint = Paint(Paint.ANTI_ALIAS_FLAG)
        val starCoords = listOf(
            0.12f to 0.16f, 0.86f to 0.14f, 0.24f to 0.84f, 0.78f to 0.82f,
            0.10f to 0.54f, 0.90f to 0.48f, 0.46f to 0.10f, 0.56f to 0.90f,
            0.34f to 0.26f, 0.70f to 0.30f, 0.20f to 0.68f, 0.82f to 0.66f
        )
        starCoords.forEachIndexed { i, (sx, sy) ->
            starPaint.color = if (i % 3 == 0) {
                Color.argb(185, 56, 189, 248)
            } else {
                Color.argb(165, 221, 214, 254)
            }
            canvas.drawCircle(w * sx, h * sy, if (i % 2 == 0) 2.4f else 1.6f, starPaint)
        }

        val orbitPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 1.6f
            color = Color.argb(58, 139, 92, 246)
        }
        val minDim = min(w, h)
        canvas.drawCircle(cx, cy, minDim * 0.22f, orbitPaint)
        canvas.drawCircle(cx, cy, minDim * 0.36f, orbitPaint)

        val mainSize = minDim * 0.28f
        val mainRect = RectF(
            cx - mainSize / 2f,
            cy - mainSize / 2f,
            cx + mainSize / 2f,
            cy + mainSize / 2f
        )
        drawHeartOnCanvas(
            canvas = canvas,
            rect = mainRect,
            baseColor = activeColor,
            filled = streak > 0,
            sparkle = streak >= 7
        )

        val satelliteCount = when {
            streak >= 100 -> 6
            streak >= 30 -> 5
            streak >= 14 -> 4
            streak >= 7 -> 3
            streak >= 3 -> 2
            streak >= 1 -> 1
            else -> 0
        }
        val satColors = intArrayOf(
            Color.parseColor("#38BDF8"),
            Color.parseColor("#A855F7"),
            Color.parseColor("#6366F1"),
            Color.parseColor("#2563EB"),
            Color.parseColor("#C084FC"),
            Color.parseColor("#7C3AED")
        )
        for (i in 0 until satelliteCount) {
            val angleRad = Math.toRadians((i * (360.0 / satelliteCount)) - 42.0)
            val orbitR = if (i % 2 == 0) minDim * 0.36f else minDim * 0.24f
            val px = cx + (Math.cos(angleRad) * orbitR).toFloat()
            val py = cy + (Math.sin(angleRad) * orbitR).toFloat()
            val satSize = if (i % 2 == 0) minDim * 0.13f else minDim * 0.105f
            val satRect = RectF(
                px - satSize / 2f,
                py - satSize / 2f,
                px + satSize / 2f,
                py + satSize / 2f
            )
            drawHeartOnCanvas(
                canvas = canvas,
                rect = satRect,
                baseColor = satColors[i % satColors.size],
                filled = true,
                sparkle = false
            )
        }

        return bmp
    }

    /** Emblema de corazón sellado bajo niebla espacial para el widget Revelado Espacial. */
    fun drawSealedEmblemBitmap(
        hasReady: Boolean,
        sizePx: Int = 150
    ): Bitmap {
        val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val pad = sizePx * 0.08f
        val rect = RectF(pad, pad, sizePx - pad, sizePx - pad)
        val base = if (hasReady) Color.parseColor("#38BDF8") else Color.parseColor("#7C3AED")
        drawHeartOnCanvas(
            canvas = canvas,
            rect = rect,
            baseColor = base,
            filled = true,
            sparkle = hasReady
        )

        val cx = rect.centerX()
        val cy = rect.centerY()
        val r = sizePx * 0.18f
        canvas.drawCircle(
            cx, cy, r,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#CC0B0914") }
        )
        canvas.drawCircle(
            cx, cy, r,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 3f
                color = if (hasReady) Color.parseColor("#38BDF8") else Color.parseColor("#C4B5FD")
            }
        )
        val glyphPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textSize = sizePx * 0.17f
            textAlign = Paint.Align.CENTER
            typeface = Typeface.DEFAULT_BOLD
        }
        val fm = glyphPaint.fontMetrics
        canvas.drawText(
            if (hasReady) "✦" else "●",
            cx,
            cy - (fm.ascent + fm.descent) / 2f,
            glyphPaint
        )
        return bmp
    }
}
