# flutter_local_notifications는 예약 목록을 Gson으로 저장한다. 아래 규칙이 없으면 배포용 빌드에서
# 알림 예약과 취소가 "Missing type parameter." 오류로 실패한다.
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.dexterous.** { *; }
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer
