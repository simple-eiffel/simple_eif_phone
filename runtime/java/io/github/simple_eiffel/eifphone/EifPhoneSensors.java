package io.github.simple_eiffel.eifphone;

import android.Manifest;
import android.app.Activity;
import android.app.ActivityManager;
import android.app.ApplicationExitInfo;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.hardware.Sensor;
import android.hardware.SensorEvent;
import android.hardware.SensorEventListener;
import android.hardware.SensorManager;
import android.hardware.TriggerEvent;
import android.hardware.TriggerEventListener;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.view.View;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * The phone's motion sensors for a walk: each step, which way the phone faces (with the
 * compass, and by the gyroscope alone), and the air pressure (for floors); and keeping the
 * app running with the screen off while they are needed. Never shown. Apps use
 * PHONE_SENSORS and never edit this. eifphone.toml needs sensors = true.
 */
public class EifPhoneSensors extends View implements SensorEventListener {
	/** Told: granted, denied, has, step, heading, game, pressure, kept, failed, resting, restless, moved, looked, ended. */
	public interface OnSensorsListener {
		void onSensors(String kind, String detail);
	}

	private static final int PERMISSION_REQUEST = 7305;
	private static final long HEADING_MS = 200;
	private static final long PRESSURE_MS = 1000;
	private static EifPhoneSensors current;

	private final SensorManager manager;
	private final float[] matrix = new float[9];
	private OnSensorsListener listener;
	private boolean running;
	private boolean stepping;
	private long lastHeading, lastGame, lastPressure;
	private final Handler main = new Handler(Looper.getMainLooper());
	private final Runnable looked = () -> told("looked", "");
	private TriggerEventListener motion;	// while resting
	private static boolean watching;
	private static final int LONGEST_WORDS = 600;

	public EifPhoneSensors(Context context) {
		super(context);
		current = this;
		manager = (SensorManager) context.getSystemService(Context.SENSOR_SERVICE);
		keepCrashWords();
	}

	/** Android records that an app crashed, not why: write the words down for `askLastEnd'. */
	private void keepCrashWords() {
		if (watching) return;
		watching = true;
		final File file = crashFile();
		final Thread.UncaughtExceptionHandler next = Thread.getDefaultUncaughtExceptionHandler();
		Thread.setDefaultUncaughtExceptionHandler((thread, e) -> {
			try (FileOutputStream out = new FileOutputStream(file)) {
				String words = String.valueOf(e);
				out.write(words.substring(0, Math.min(words.length(), LONGEST_WORDS)).getBytes(StandardCharsets.UTF_8));
			} catch (IOException | RuntimeException x) {
				// The crash itself matters more.
			}
			if (next != null) next.uncaughtException(thread, e);
		});
	}

	private File crashFile() {
		return new File(getContext().getFilesDir(), "eifphone_crash.txt");
	}

	/** The words of the last crash, once; empty if none were written. */
	private String crashWords() {
		File file = crashFile();
		if (!file.exists()) return "";
		String words = "";
		try (FileInputStream in = new FileInputStream(file)) {
			byte[] buffer = new byte[4 * LONGEST_WORDS];
			int n = in.read(buffer);
			if (n > 0) words = new String(buffer, 0, n, StandardCharsets.UTF_8);
		} catch (IOException e) {
			// Then without them.
		}
		file.delete();
		return words;
	}

	public void setOnSensorsListener(OnSensorsListener l) {
		listener = l;
	}

	/** Ask for the step detector and for the notice shown while the app is kept running. */
	public void askPermission() {
		Activity activity = (Activity) getContext();
		ArrayList<String> wanted = new ArrayList<>();
		if (Build.VERSION.SDK_INT >= 29 && activity.checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION) != PackageManager.PERMISSION_GRANTED) {
			wanted.add(Manifest.permission.ACTIVITY_RECOGNITION);
		}
		if (Build.VERSION.SDK_INT >= 33 && activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
			wanted.add(Manifest.permission.POST_NOTIFICATIONS);
		}
		if (wanted.isEmpty()) {
			told("granted", "");
			return;
		}
		activity.requestPermissions(wanted.toArray(new String[0]), PERMISSION_REQUEST);
	}

	/** Tell "has" with the sensors this phone has, of step, heading, game and pressure. */
	public void askWhat() {
		StringBuilder out = new StringBuilder();
		if (manager.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR) != null) out.append("step ");
		if (manager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR) != null) out.append("heading ");
		if (manager.getDefaultSensor(Sensor.TYPE_GAME_ROTATION_VECTOR) != null) out.append("game ");
		if (manager.getDefaultSensor(Sensor.TYPE_PRESSURE) != null) out.append("pressure");
		told("has", out.toString().trim());
	}

	/** Start telling the sensors' readings. */
	public void start() {
		if (running) return;
		running = true;
		lastHeading = 0;
		lastGame = 0;
		lastPressure = 0;
		listen(Sensor.TYPE_STEP_DETECTOR, SensorManager.SENSOR_DELAY_FASTEST);
		listen(Sensor.TYPE_ROTATION_VECTOR, SensorManager.SENSOR_DELAY_GAME);
		listen(Sensor.TYPE_GAME_ROTATION_VECTOR, SensorManager.SENSOR_DELAY_GAME);
		listen(Sensor.TYPE_PRESSURE, SensorManager.SENSOR_DELAY_NORMAL);
	}

	/** Stop telling them. */
	public void stop() {
		if (!running) return;
		running = false;
		manager.unregisterListener(this);
		if (stepping) listen(Sensor.TYPE_STEP_DETECTOR, SensorManager.SENSOR_DELAY_NORMAL);
	}

	/** Tell the steps only: next to no power, for an app that runs all day. */
	public void startSteps() {
		if (stepping) return;
		stepping = true;
		if (!running) listen(Sensor.TYPE_STEP_DETECTOR, SensorManager.SENSOR_DELAY_NORMAL);
	}

	/** Stop telling them, unless all readings are on. */
	public void stopSteps() {
		if (!stepping) return;
		stepping = false;
		if (!running) manager.unregisterListener(this);
	}

	/** Keep the app running with the screen off, `note' shown in the notice; told "kept" or "failed". */
	public void keepRunning(String note) {
		Context context = getContext();
		endRest();
		if (EifPhoneKeepService.current != null) {
			// Already there: Android might refuse to start one while the app is out of sight.
			EifPhoneKeepService.current.hold();
			told("kept", "");
			return;
		}
		Intent intent = new Intent(context, EifPhoneKeepService.class);
		intent.putExtra(EifPhoneKeepService.NOTE, note);
		// Told when the service has begun: Android may refuse there too.
		EifPhoneKeepService.answer = refusal -> told(refusal == null ? "kept" : "failed", refusal == null ? "" : refusal);
		try {
			context.startForegroundService(intent);
		} catch (RuntimeException e) {
			told("failed", String.valueOf(e.getMessage()));
		}
	}

	/**
	 * While kept running: let the processor sleep until the phone is carried or driven off, by
	 * the sensor made for that, which needs next to no power. Told "resting", or "restless" when
	 * the phone cannot. Then "moved", the processor held awake, and "looked" `ms' later, for the
	 * app to rest again if it was nothing.
	 */
	public void restUntilMoved(int ms) {
		final EifPhoneKeepService service = EifPhoneKeepService.current;
		Sensor s = manager.getDefaultSensor(Sensor.TYPE_SIGNIFICANT_MOTION);
		endRest();
		if (service == null || s == null) {
			told("restless", service == null ? "not kept" : "no sensor");
			return;
		}
		motion = new TriggerEventListener() {
			@Override
			public void onTrigger(TriggerEvent e) {
				if (motion != this) return;
				motion = null;
				if (EifPhoneKeepService.current != null) EifPhoneKeepService.current.hold();
				told("moved", "");
				main.postDelayed(looked, Math.max(ms, 1000));
			}
		};
		if (manager.requestTriggerSensor(motion, s)) {
			service.rest();
			told("resting", "");
		} else {
			motion = null;
			told("restless", "refused");
		}
	}

	private void endRest() {
		main.removeCallbacks(looked);
		if (motion != null) {
			manager.cancelTriggerSensor(motion, manager.getDefaultSensor(Sensor.TYPE_SIGNIFICANT_MOTION));
			motion = null;
		}
	}

	/** Tell "ended" with why and when the app last ended: reason|milliseconds since 1970|Android's words. */
	public void askLastEnd() {
		if (Build.VERSION.SDK_INT < 30) {
			told("ended", "");
			return;
		}
		ActivityManager activities = (ActivityManager) getContext().getSystemService(Context.ACTIVITY_SERVICE);
		List<ApplicationExitInfo> ends = activities.getHistoricalProcessExitReasons(null, 0, 1);
		if (ends.isEmpty()) {
			told("ended", "");
			return;
		}
		ApplicationExitInfo end = ends.get(0);
		String words = end.getDescription() == null ? "" : end.getDescription();
		String crash = crashWords();
		if (end.getReason() == ApplicationExitInfo.REASON_CRASH && !crash.isEmpty()) words = crash;
		if (end.getReason() == ApplicationExitInfo.REASON_CRASH_NATIVE) words = words + " (native)";
		words = words.replace('|', ' ').replace('\n', ' ');
		told("ended", reason(end.getReason()) + "|" + end.getTimestamp() + "|" + words);
	}

	private static String reason(int code) {
		switch (code) {
		case ApplicationExitInfo.REASON_EXIT_SELF: return "itself";
		case ApplicationExitInfo.REASON_USER_REQUESTED: return "user";
		case ApplicationExitInfo.REASON_CRASH:
		case ApplicationExitInfo.REASON_CRASH_NATIVE: return "crash";
		case ApplicationExitInfo.REASON_ANR: return "stuck";
		case ApplicationExitInfo.REASON_LOW_MEMORY: return "memory";
		case ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE: return "resources";
		case ApplicationExitInfo.REASON_SIGNALED: return "signal";
		case 16: return "updated";	// REASON_PACKAGE_UPDATED, Android 14
		default: return "other " + code;
		}
	}

	/** Let Android freeze the app again when it is out of sight. */
	public void letGo() {
		endRest();
		Context context = getContext();
		try {
			context.stopService(new Intent(context, EifPhoneKeepService.class));
		} catch (RuntimeException e) {
			// Not running.
		}
	}

	private void listen(int type, int delay) {
		Sensor s = manager.getDefaultSensor(type);
		if (s != null) manager.registerListener(this, s, delay, new Handler(Looper.getMainLooper()));
	}

	@Override
	public void onSensorChanged(SensorEvent e) {
		// Milliseconds on the boot clock, as a fix's elapsed time.
		long ms = e.timestamp / 1000000L;
		switch (e.sensor.getType()) {
		case Sensor.TYPE_STEP_DETECTOR:
			told("step", Long.toString(ms));
			break;
		case Sensor.TYPE_ROTATION_VECTOR:
			if (ms - lastHeading >= HEADING_MS) {
				lastHeading = ms;
				told("heading", ms + "|" + facing(e.values) + "|" + e.accuracy + "|" + quaternion(e.values));
			}
			break;
		case Sensor.TYPE_GAME_ROTATION_VECTOR:
			if (ms - lastGame >= HEADING_MS) {
				lastGame = ms;
				told("game", ms + "|" + facing(e.values) + "|" + quaternion(e.values));
			}
			break;
		case Sensor.TYPE_PRESSURE:
			if (ms - lastPressure >= PRESSURE_MS) {
				lastPressure = ms;
				told("pressure", ms + "|" + String.format(Locale.ROOT, "%.3f", e.values[0]));
			}
			break;
		default:
		}
	}

	@Override
	public void onAccuracyChanged(Sensor s, int accuracy) {
	}

	/**
	 * Degrees clockwise from north (by the compass) or from where the gyroscope started (game) of
	 * the way the phone faces: the top of the phone when it lies flat, its back when it stands up,
	 * between the two when it is tilted.
	 */
	private String facing(float[] v) {
		SensorManager.getRotationMatrixFromVector(matrix, v);
		// World = matrix x device; world x east, y north. Device y (the top) minus device z (the screen).
		double east = matrix[1] - matrix[2];
		double north = matrix[4] - matrix[5];
		double deg = Math.toDegrees(Math.atan2(east, north));
		if (deg < 0) deg += 360;
		return String.format(Locale.ROOT, "%.1f", deg);
	}

	private static String quaternion(float[] v) {
		float w = v.length > 3 ? v[3] : 0f;
		return String.format(Locale.ROOT, "%.4f|%.4f|%.4f|%.4f", v[0], v[1], v[2], w);
	}

	/** Called by the activity with Android's answer. */
	static void permissionResult(int code, String[] permissions, int[] results) {
		if (code != PERMISSION_REQUEST || current == null) return;
		// Granted unless the step detector was asked for and refused.
		boolean granted = true;
		for (int i = 0; i < permissions.length && i < results.length; i++) {
			if (Manifest.permission.ACTIVITY_RECOGNITION.equals(permissions[i])) {
				granted = results[i] == PackageManager.PERMISSION_GRANTED;
			}
		}
		current.told(granted ? "granted" : "denied", "");
	}

	private void told(final String kind, final String detail) {
		// This view is never attached, and an unattached view's post waits for ever.
		new Handler(Looper.getMainLooper()).post(() -> {
			if (listener != null) listener.onSensors(kind, detail);
		});
	}
}
