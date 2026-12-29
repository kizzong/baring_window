package com.baring

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class HomeWidgetProvider : HomeWidgetProvider() {

    private class Row(
        val container: Int, val title: Int, val dday: Int, val percent: Int, val progress: Int
    )

    private val rows = listOf(
        Row(
            R.id.goal_1_container, R.id.title_text_1, R.id.dday_text_1,
            R.id.percent_text_1, R.id.progress_bar_1
        ),
        Row(
            R.id.goal_2_container, R.id.title_text_2, R.id.dday_text_2,
            R.id.percent_text_2, R.id.progress_bar_2
        ),
        Row(
            R.id.goal_3_container, R.id.title_text_3, R.id.dday_text_3,
            R.id.percent_text_3, R.id.progress_bar_3
        )
    )

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            try {
                val views = RemoteViews(context.packageName, R.layout.widget_layout)

                val goals = WidgetData.goals(widgetData).take(3)

                // 배경 설정
                val selectedPreset = goals.firstOrNull()?.preset ?: 0
                val backgroundResId = when (selectedPreset) {
                    0 -> R.drawable.widget_background_0
                    1 -> R.drawable.widget_background_1
                    2 -> R.drawable.widget_background_2
                    3 -> R.drawable.widget_background_3
                    4 -> R.drawable.widget_background_4
                    5 -> R.drawable.widget_background_5
                    6 -> R.drawable.widget_background_6
                    7 -> R.drawable.widget_background_7
                    8 -> R.drawable.widget_background_8
                    9 -> R.drawable.widget_background_9
                    else -> R.drawable.widget_background_0
                }
                views.setInt(R.id.widget_container, "setBackgroundResource", backgroundResId)

                // 헤더 (날짜). Android는 아직 날씨를 가져오지 않으므로 비워 둔다.
                views.setViewVisibility(R.id.header_container, View.VISIBLE)
                views.setTextViewText(R.id.date_text, WidgetData.dateText())
                views.setTextViewText(R.id.weather_text, widgetData.getString("weather_text", "") ?: "")

                // 목표가 1개 이하면 큰 스타일, 2~3개면 간결한 목록
                val single = goals.size <= 1
                views.setViewVisibility(R.id.single_goal_container, if (single) View.VISIBLE else View.GONE)
                if (single) {
                    val goal = goals.firstOrNull()
                    val percent = goal?.percent ?: 0
                    views.setTextViewText(R.id.title_text, goal?.title ?: WidgetData.EMPTY_GOAL_TITLE)
                    views.setTextViewText(R.id.dday_text, goal?.dday ?: "")
                    views.setTextViewText(R.id.percent_text, "$percent%")
                    views.setProgressBar(R.id.progress_bar, 100, percent, false)
                    views.setTextViewText(R.id.start_date_text, goal?.startDate ?: "")
                    views.setTextViewText(R.id.target_date_text, goal?.targetDate ?: "")
                }
                rows.forEachIndexed { i, row ->
                    val goal = if (single) null else goals.getOrNull(i)
                    views.setViewVisibility(row.container, if (goal == null) View.GONE else View.VISIBLE)
                    if (goal == null) return@forEachIndexed
                    views.setTextViewText(row.title, goal.title)
                    views.setTextViewText(row.dday, goal.dday)
                    views.setTextViewText(row.percent, "${goal.percent}%")
                    views.setProgressBar(row.progress, 100, goal.percent, false)
                }

                // 클릭 시 앱 열기
                val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
                val pendingIntent = PendingIntent.getActivity(
                    context,
                    0,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_container, pendingIntent)

                appWidgetManager.updateAppWidget(widgetId, views)

            } catch (e: Exception) {
                android.util.Log.e("HomeWidgetProvider", "Widget error: ${e.message}", e)
            }
        }
    }
}
