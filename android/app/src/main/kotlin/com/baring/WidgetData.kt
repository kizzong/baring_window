package com.baring

import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import kotlin.math.roundToInt

internal data class GoalView(
    val title: String,
    val dday: String,
    val percent: Int,
    val startDate: String,
    val targetDate: String,
    val preset: Int
)

internal data class TodoItem(
    val type: String, // "todo" 또는 "routine"
    val id: String,   // 할 일은 그날의 순서, 루틴은 루틴 id
    val title: String,
    val time: String?
)

internal data class TodayItems(val left: List<TodoItem>, val total: Int)

/**
 * 앱이 저장한 원본 데이터(all_goals_json, all_todos_json, all_routines_json)에서
 * 위젯에 보일 내용을 계산한다. 위젯을 그리는 순간의 날짜로 계산하므로
 * 앱을 열지 않아도 자정과 재부팅 뒤에 내용이 맞는다.
 */
internal object WidgetData {
    const val EMPTY_GOAL_TITLE = "목표를 추가해 주세요"
    private val slashDate = DateTimeFormatter.ofPattern("yyyy/MM/dd")

    fun goals(prefs: SharedPreferences, today: LocalDate = LocalDate.now()): List<GoalView> =
        objects(prefs, "all_goals_json").mapNotNull { goal ->
            try {
                val startText = goal.getString("start_date")
                val targetText = goal.getString("target_date")
                val start = LocalDate.parse(startText, slashDate)
                val target = LocalDate.parse(targetText, slashDate)
                val left = ChronoUnit.DAYS.between(today, target)
                val total = ChronoUnit.DAYS.between(start, target)
                val passed = ChronoUnit.DAYS.between(start, today)
                GoalView(
                    title = goal.optString("title", "목표"),
                    dday = when {
                        left > 0 -> "D-$left"
                        left == 0L -> "D-DAY"
                        else -> "완료"
                    },
                    percent = if (total <= 0) 100
                    else (passed * 100.0 / total).roundToInt().coerceIn(0, 100),
                    startDate = startText,
                    targetDate = targetText,
                    preset = goal.optInt("preset", 0)
                )
            } catch (e: Exception) {
                null
            }
        }

    /** 예: "5월 9일 (토)" */
    fun dateText(today: LocalDate = LocalDate.now()): String =
        "${today.monthValue}월 ${today.dayOfMonth}일 (${"월화수목금토일"[today.dayOfWeek.value - 1]})"

    /** 3일 넘게 앱을 열지 않으면 실망한 표정 */
    fun isDisappointed(prefs: SharedPreferences, today: LocalDate = LocalDate.now()): Boolean =
        try {
            val lastOpen = LocalDate.parse(prefs.getString("last_app_open", null)!!.take(10))
            ChronoUnit.DAYS.between(lastOpen, today) >= 3
        } catch (e: Exception) {
            false
        }

    /** 그날의 끝내지 않은 루틴과 할 일. 위젯에서 이미 누른 항목은 뺀다. */
    fun itemsFor(prefs: SharedPreferences, day: LocalDate = LocalDate.now()): TodayItems {
        val key = day.toString() // yyyy-MM-dd
        val pressed = objects(prefs, "pending_widget_toggles")
            .filter { it.optString("date") == key }
            .map { it.optString("type") to it.optString(idKey(it.optString("type"))) }
            .toSet()
        val left = mutableListOf<TodoItem>()
        var total = 0

        fun add(item: TodoItem, done: Boolean) {
            total++
            if (!done && (item.type to item.id) !in pressed) left.add(item)
        }

        for (routine in objects(prefs, "all_routines_json")) {
            val days = routine.optJSONArray("days")
            val isToday = when (routine.optString("type")) {
                "daily" -> true
                "weekly" -> days != null &&
                    (0 until days.length()).any { days.optInt(it) == day.dayOfWeek.value }
                else -> false
            }
            if (!isToday) continue
            add(
                TodoItem("routine", routine.optString("id"), routine.optString("title"), null),
                routine.optJSONObject("completions")?.optBoolean(key) == true
            )
        }

        val todos = try {
            JSONObject(prefs.getString("all_todos_json", null) ?: "{}").optJSONArray(key)
        } catch (e: Exception) {
            null
        }
        toObjects(todos).forEachIndexed { index, todo ->
            val time = if (todo.isNull("time")) null else todo.optString("time")
            add(
                TodoItem("todo", "$index", todo.optString("title"), time),
                todo.optBoolean("done")
            )
        }
        return TodayItems(left, total)
    }

    /**
     * 위젯에서 누른 항목을 완료로 기록한다. 이미 끝난 항목이면 false.
     * 앱을 열 때 WidgetService.processPendingToggles()가 앱 데이터에 저장한다.
     */
    fun complete(prefs: SharedPreferences, type: String, id: String, day: LocalDate): Boolean {
        if (itemsFor(prefs, day).left.none { it.type == type && it.id == id }) return false
        val pending = JSONArray()
        objects(prefs, "pending_widget_toggles").forEach { pending.put(it) }
        pending.put(
            JSONObject().put("type", type).put(idKey(type), id).put("date", day.toString())
        )
        return prefs.edit().putString("pending_widget_toggles", pending.toString()).commit()
    }

    fun idKey(type: String) = if (type == "routine") "routineId" else "todoIndex"

    private fun objects(prefs: SharedPreferences, key: String): List<JSONObject> =
        try {
            toObjects(JSONArray(prefs.getString(key, null) ?: "[]"))
        } catch (e: Exception) {
            emptyList()
        }

    private fun toObjects(array: JSONArray?): List<JSONObject> =
        if (array == null) emptyList()
        else (0 until array.length()).map { array.optJSONObject(it) ?: JSONObject() }
}
