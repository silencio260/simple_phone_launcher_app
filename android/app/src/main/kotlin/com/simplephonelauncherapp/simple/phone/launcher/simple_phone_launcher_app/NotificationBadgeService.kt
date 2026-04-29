package com.simplephonelauncherapp.simple.phone.launcher.simple_phone_launcher_app

import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class NotificationBadgeService : NotificationListenerService() {

    companion object {
        const val ENGINE_ID = "main_engine"
        const val METHOD_CHANNEL = "launcher/notifications"
        const val EVENT_CHANNEL = "launcher/notifications/events"

        private val badgeCounts = mutableMapOf<String, Int>()
        var eventSink: EventChannel.EventSink? = null

        fun countsJson(): String {
            val obj = JSONObject()
            badgeCounts.forEach { (pkg, count) -> obj.put(pkg, count) }
            return obj.toString()
        }
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        rebuildCounts(activeNotifications ?: emptyArray())
        pushUpdate()
        registerChannels()
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val pkg = sbn.packageName ?: return
        badgeCounts[pkg] = (badgeCounts[pkg] ?: 0) + 1
        pushUpdate()
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification) {
        rebuildCounts(activeNotifications ?: emptyArray())
        pushUpdate()
    }

    private fun rebuildCounts(notifications: Array<StatusBarNotification>) {
        badgeCounts.clear()
        for (sbn in notifications) {
            val pkg = sbn.packageName ?: continue
            badgeCounts[pkg] = (badgeCounts[pkg] ?: 0) + 1
        }
    }

    private fun pushUpdate() {
        eventSink?.success(countsJson())
    }

    private fun registerChannels() {
        val engine = FlutterEngineCache.getInstance().get(ENGINE_ID) ?: return
        val messenger = engine.dartExecutor.binaryMessenger

        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "getBadgeCounts") {
                result.success(countsJson())
            } else {
                result.notImplemented()
            }
        }

        EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, sink: EventChannel.EventSink) {
                    eventSink = sink
                    sink.success(countsJson())
                }

                override fun onCancel(args: Any?) {
                    eventSink = null
                }
            },
        )
    }
}
