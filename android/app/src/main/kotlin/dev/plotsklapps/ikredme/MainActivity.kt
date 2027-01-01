package dev.plotsklapps.ikredme

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.view.Surface
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import kotlin.math.abs

class MainActivity : FlutterActivity() {
    private var compassHandler: CompassStreamHandler? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val handler = CompassStreamHandler(this)
        compassHandler = handler
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "dev.plotsklapps.ikredme/compass",
        ).setStreamHandler(handler)
    }

    override fun onDestroy() {
        compassHandler?.stop()
        super.onDestroy()
    }
}

private class CompassStreamHandler(
    private val context: Context,
) : EventChannel.StreamHandler, SensorEventListener {
    private val sensorManager =
        context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var eventSink: EventChannel.EventSink? = null

    private val rotationMatrix = FloatArray(9)
    private val remappedMatrix = FloatArray(9)
    private val orientation = FloatArray(3)
    private var lastAccel: FloatArray? = null
    private var lastMagnet: FloatArray? = null
    private var smoothedAzimuth: Double? = null
    private var lastEmittedAzimuth: Double? = null
    private var lastEmitMs: Long = 0L

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        val rotationSensor = sensorManager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        if (rotationSensor != null) {
            sensorManager.registerListener(this, rotationSensor, SensorManager.SENSOR_DELAY_UI)
            return
        }
        val accel = sensorManager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        val magnet = sensorManager.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
        if (accel != null && magnet != null) {
            sensorManager.registerListener(this, accel, SensorManager.SENSOR_DELAY_UI)
            sensorManager.registerListener(this, magnet, SensorManager.SENSOR_DELAY_UI)
        }
    }

    override fun onCancel(arguments: Any?) {
        stop()
    }

    fun stop() {
        sensorManager.unregisterListener(this)
        eventSink = null
        smoothedAzimuth = null
        lastEmittedAzimuth = null
    }

    override fun onSensorChanged(event: SensorEvent) {
        val validMatrix = when (event.sensor.type) {
            Sensor.TYPE_ROTATION_VECTOR -> {
                SensorManager.getRotationMatrixFromVector(rotationMatrix, event.values)
                true
            }
            Sensor.TYPE_ACCELEROMETER -> {
                lastAccel = event.values.clone()
                val mag = lastMagnet
                mag != null && SensorManager.getRotationMatrix(rotationMatrix, null, lastAccel, mag)
            }
            Sensor.TYPE_MAGNETIC_FIELD -> {
                lastMagnet = event.values.clone()
                val acc = lastAccel
                acc != null && SensorManager.getRotationMatrix(rotationMatrix, null, acc, lastMagnet)
            }
            else -> false
        }
        if (!validMatrix) return

        val (axisX, axisY) = when (currentDisplayRotation()) {
            Surface.ROTATION_90 -> Pair(SensorManager.AXIS_Y, SensorManager.AXIS_MINUS_X)
            Surface.ROTATION_180 -> Pair(SensorManager.AXIS_MINUS_X, SensorManager.AXIS_MINUS_Y)
            Surface.ROTATION_270 -> Pair(SensorManager.AXIS_MINUS_Y, SensorManager.AXIS_X)
            else -> Pair(SensorManager.AXIS_X, SensorManager.AXIS_Y)
        }
        SensorManager.remapCoordinateSystem(rotationMatrix, axisX, axisY, remappedMatrix)
        SensorManager.getOrientation(remappedMatrix, orientation)

        val rawDeg = ((Math.toDegrees(orientation[0].toDouble()) % 360.0) + 360.0) % 360.0
        val prev = smoothedAzimuth
        val next = if (prev == null) {
            rawDeg
        } else {
            val delta = ((rawDeg - prev + 540.0) % 360.0) - 180.0
            ((prev + delta * 0.25) % 360.0 + 360.0) % 360.0
        }
        smoothedAzimuth = next

        val now = System.currentTimeMillis()
        val last = lastEmittedAzimuth
        val diff = if (last == null) 360.0 else abs(((next - last + 540.0) % 360.0) - 180.0)
        if (diff >= 1.5 && now - lastEmitMs >= 60L) {
            lastEmittedAzimuth = next
            lastEmitMs = now
            eventSink?.success(next)
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    @Suppress("DEPRECATION")
    private fun currentDisplayRotation(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            context.display.rotation
        } else {
            val wm = context.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
            wm?.defaultDisplay?.rotation ?: Surface.ROTATION_0
        }
    }
}
