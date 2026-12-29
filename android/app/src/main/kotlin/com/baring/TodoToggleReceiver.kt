package com.baring

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import java.time.LocalDate

/**
 * 할 일 위젯에서 항목을 누르면 완료 처리한다.
 *
 * home_widget 0.9.0의 백그라운드 콜백은 한 번 실패하면 이후 탭이 모두 무시될 수 있어서
 * (0.11.0에서 수정됨) Flutter를 띄우지 않고 여기서 바로 처리한다.
 */
class TodoToggleReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val uri = intent.data ?: return
        val type = uri.getQueryParameter("type") ?: return
        val id = uri.getQueryParameter("id") ?: return
        // 화면에 보이던 목록의 날짜로 기록한다. 자정 직후에 눌러도 날짜가 어긋나지 않는다.
        val day = try {
            LocalDate.parse(uri.getQueryParameter("date"))
        } catch (e: Exception) {
            return
        }
        val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        WidgetData.complete(prefs, type, id, day)
        MidnightWidgetUpdateReceiver.updateWidgets(context, TodoWidgetProvider::class.java)
    }

    companion object {
        internal fun pendingIntent(
            context: Context,
            item: TodoItem,
            day: LocalDate
        ): PendingIntent {
            val uri = Uri.Builder().scheme("baringwidget").authority("toggle")
                .appendQueryParameter("type", item.type)
                .appendQueryParameter("id", item.id)
                .appendQueryParameter("date", day.toString())
                .build()
            return PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, TodoToggleReceiver::class.java).setData(uri),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
    }
}
