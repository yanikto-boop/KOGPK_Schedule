package com.kogpk.schedule_app

import android.app.Activity
import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import io.flutter.plugin.common.EventChannel

/**
 * Куда «вниз» на экране: [вправо, вниз] в долях g. Телефон стоит ровно —
 * [0, 1], лежит на столе — [0, 0]. Датчик включён, только пока Dart слушает.
 */
class TiltStream(private val activity: Activity) :
    EventChannel.StreamHandler, SensorEventListener {

    private val manager =
        activity.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var sink: EventChannel.EventSink? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        val sensor = manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) ?: return
        sink = events
        manager.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)
    }

    override fun onCancel(arguments: Any?) {
        manager.unregisterListener(this)
        sink = null
    }

    @Suppress("DEPRECATION") // defaultDisplay: замена есть только с Android 11
    override fun onSensorChanged(event: SensorEvent) {
        val x = event.values[0] / SensorManager.GRAVITY_EARTH
        val y = event.values[1] / SensorManager.GRAVITY_EARTH
        // оси датчика привязаны к корпусу, а экран может быть повёрнут
        val (right, up) = when (activity.windowManager.defaultDisplay.rotation) {
            Surface.ROTATION_90 -> -y to x
            Surface.ROTATION_180 -> -x to -y
            Surface.ROTATION_270 -> y to -x
            else -> x to y
        }
        // в покое акселерометр показывает «вверх», поэтому вбок знак обратный
        sink?.success(listOf((-right).toDouble(), up.toDouble()))
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
