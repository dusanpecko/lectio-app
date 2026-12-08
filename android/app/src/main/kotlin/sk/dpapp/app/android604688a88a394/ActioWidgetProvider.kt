package sk.dpapp.app.android604688a88a394

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Domovský widget „Actio" — zobrazuje dnešný duchovný impulz.
 * Ťuknutie kdekoľvek na widget otvorí appku s deep-linkom `lectiowidget://actio`,
 * ktorý (cez home_widget) vo Flutteri otvorí dnešné Lectio.
 *
 * 11.3.1 (Dušan 8. 12.): text sa menil až po otvorení appky. Systém teraz
 * widget obnovuje každých ~30 min (`updatePeriodMillis`); keď uložené actio
 * nie je z dnešného dňa, widget si ho stiahne sám v jazyku appky.
 */
class ActioWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        render(context, appWidgetManager, appWidgetIds, widgetData)

        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        if (widgetData.getString("actio_date", null) == today) return

        val pending = goAsync()
        Thread {
            try {
                if (fetchToday(widgetData, today)) {
                    render(context, appWidgetManager, appWidgetIds, widgetData)
                }
            } catch (_: Exception) {
                // bez internetu ostane posledné actio, ďalší pokus o ~30 min
            } finally {
                pending.finish()
            }
        }.start()
    }

    /** Stiahne dnešné actio; uloží len novší deň, než už má. */
    private fun fetchToday(widgetData: SharedPreferences, today: String): Boolean {
        val lang = widgetData.getString("actio_lang", null) ?: "sk"
        // d = deň zariadenia → nový kľúč CDN cache každý deň.
        val url = URL(
            "https://www.lectio.one/api/public/lectio/today?lang=" +
                URLEncoder.encode(lang, "UTF-8") + "&source=android-widget&d=" + today
        )
        val conn = url.openConnection() as HttpURLConnection
        try {
            conn.connectTimeout = 8000
            conn.readTimeout = 8000
            if (conn.responseCode != 200) return false
            val json = JSONObject(conn.inputStream.bufferedReader().use { it.readText() })
            val day = json.optString("date", "")
            val lectio = json.optJSONObject("lectio") ?: return false
            val actio = lectio.optString("actio", "").trim()
            if (actio.isEmpty() || actio == "null" || day.isEmpty()) return false
            val stored = widgetData.getString("actio_date", null) ?: ""
            if (day <= stored) return false
            val reference = lectio.optString("reference", "").let { if (it == "null") "" else it }
            widgetData.edit()
                .putString("actio_text", actio)
                .putString("actio_ref", reference)
                .putString("actio_date", day)
                .apply()
            return true
        } finally {
            conn.disconnect()
        }
    }

    private fun render(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.actio_widget).apply {
                val text = widgetData.getString("actio_text", null)
                    ?: "Otvor dnešné Lectio"
                val reference = widgetData.getString("actio_ref", null) ?: ""

                setTextViewText(R.id.actio_text, text)
                if (reference.isEmpty()) {
                    setViewVisibility(R.id.actio_ref, View.GONE)
                } else {
                    setViewVisibility(R.id.actio_ref, View.VISIBLE)
                    setTextViewText(R.id.actio_ref, reference)
                }

                val pendingIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("lectiowidget://actio")
                )
                setOnClickPendingIntent(R.id.actio_root, pendingIntent)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
