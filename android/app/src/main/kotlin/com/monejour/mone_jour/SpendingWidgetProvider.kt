package com.monejour.mone_jour

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Widget "Đã chi hôm nay" + nút "+" mở màn thêm giao dịch.
 *
 * Số liệu do Flutter tính và lưu (HomeWidgetService.sync). Widget chỉ tự xử
 * lý 1 việc: nếu đã sang ngày / tháng mới mà app chưa mở lại để tính, thì
 * hiện 0 thay vì số của hôm qua.
 */
class SpendingWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val now = Date()
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(now)
        val thisMonth = SimpleDateFormat("yyyy-MM", Locale.US).format(now)
        val monthNumber = SimpleDateFormat("M", Locale.US).format(now)

        val showAmounts = widgetData.getString("show_amounts", "1") == "1"
        val sameDay = widgetData.getString("data_date", null) == today
        val sameMonth = widgetData.getString("data_month", null) == thisMonth
        val hidden = "••••••"

        val todayAmount = when {
            !showAmounts -> hidden
            sameDay -> widgetData.getString("today_amount", "0 ₫")
            else -> "0 ₫"
        }
        val caption = when {
            sameDay -> widgetData.getString("today_caption", "Đã chi hôm nay")
            showAmounts -> "Chưa chi gì hôm nay"
            else -> "Đã chi hôm nay"
        }
        val monthLine = when {
            sameMonth -> widgetData.getString("month_line", "")
            !showAmounts -> "Tháng $monthNumber: $hidden"
            else -> "Tháng $monthNumber: 0 ₫"
        }

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.spending_widget).apply {
                setTextViewText(R.id.today_amount, todayAmount)
                setTextViewText(R.id.today_caption, caption)
                setTextViewText(R.id.month_line, monthLine)

                // Bấm cả widget: mở app. Bấm "+": mở thẳng màn thêm giao dịch.
                setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
                setOnClickPendingIntent(
                    R.id.add_button,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("monejour://add"),
                    ),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
