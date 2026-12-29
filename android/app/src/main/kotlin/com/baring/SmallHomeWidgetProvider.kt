package com.baring

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class SmallHomeWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.small_widget_layout).apply {
                val goal = WidgetData.goals(widgetData).firstOrNull()

                // 색상 프리셋 배경
                val selectedPreset = goal?.preset ?: 0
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

                setInt(R.id.small_widget_container, "setBackgroundResource", backgroundResId)

                setTextViewText(R.id.small_title_text, goal?.title ?: WidgetData.EMPTY_GOAL_TITLE)
                setTextViewText(R.id.small_dday_text, goal?.dday ?: "")
                val percent = goal?.percent ?: 0
                setTextViewText(R.id.small_percent_text, "$percent%")
                setProgressBar(R.id.small_progress_bar, 100, percent, false)
                setTextViewText(R.id.small_target_date_text, goal?.targetDate ?: "")

                // 캐릭터 표정 (3일 미접속 시 실망 표정)
                val faceResId = if (WidgetData.isDisappointed(widgetData)) {
                    R.drawable.disappointed_face
                } else {
                    R.drawable.cheering2_face
                }
                setImageViewResource(R.id.small_cheering_image, faceResId)

                // 클릭 시 앱 열기
                val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
                val pendingIntent = PendingIntent.getActivity(
                    context,
                    0,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                setOnClickPendingIntent(R.id.small_widget_container, pendingIntent)
            }

            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
