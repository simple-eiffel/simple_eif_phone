package io.github.simple_eiffel.eifphone;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.os.Build;
import android.os.IBinder;
import android.os.PowerManager;

/**
 * Keeps the app running, its GPS and sensors with it, while the screen is off or another
 * app is in front: Android freezes an app with no foreground service. Shows a notice while
 * it runs and holds the processor awake, at most `LONGEST_MS' from the last hold; `rest'
 * lets the processor sleep, the service still there, so that Android does not freeze the app.
 * Started and stopped by EifPhoneSensors (keepRunning, letGo); it ends with the app. eifphone.toml needs sensors = true, or reading = true.
 */
public class EifPhoneKeepService extends Service {
	static final String NOTE = "note";

	private static final int NOTE_ID = 7306;
	private static final String CHANNEL = "eifphone_keep";
	private static final long LONGEST_MS = 4L * 60 * 60 * 1000;

	/** Told on the main thread how a start went: null, or why Android refused. */
	interface Answer {
		void started(String refusal);
	}

	static Answer answer;

	/** The one that runs, or null. Used on the main thread only. */
	static EifPhoneKeepService current;

	private PowerManager.WakeLock lock;

	@Override
	public IBinder onBind(Intent intent) {
		return null;
	}

	@Override
	public int onStartCommand(Intent intent, int flags, int startId) {
		String text = intent == null ? null : intent.getStringExtra(NOTE);
		if (text == null) text = "Running";
		NotificationManager manager = getSystemService(NotificationManager.class);
		manager.createNotificationChannel(new NotificationChannel(CHANNEL, "Running in the background", NotificationManager.IMPORTANCE_LOW));
		Intent open = getPackageManager().getLaunchIntentForPackage(getPackageName());
		PendingIntent tap = open == null ? null
			: PendingIntent.getActivity(this, 0, open, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
		Notification note = new Notification.Builder(this, CHANNEL)
			.setContentTitle(text)
			.setSmallIcon(android.R.drawable.ic_menu_mylocation)
			.setContentIntent(tap)
			.setOngoing(true)
			.build();
		try {
			if (Build.VERSION.SDK_INT >= 29) {
				// The kind the manifest gives this service: location (sensors = true) or mediaPlayback (reading = true).
				startForeground(NOTE_ID, note, ServiceInfo.FOREGROUND_SERVICE_TYPE_MANIFEST);
			} else {
				startForeground(NOTE_ID, note);
			}
		} catch (RuntimeException e) {
			// From Android 14 on location is refused to an app out of sight, here and not at
			// startForegroundService; uncaught it ends the app (MapX, 2027-01-01).
			tell(String.valueOf(e.getMessage()));
			stopSelf();
			return START_NOT_STICKY;
		}
		current = this;
		hold();
		tell(null);
		return START_NOT_STICKY;
	}

	private static void tell(String refusal) {
		if (answer != null) answer.started(refusal);
	}

	/** Keep the processor awake from now on; asked again: the time starts anew. */
	void hold() {
		if (lock == null) {
			lock = ((PowerManager) getSystemService(POWER_SERVICE)).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "eifphone:keep");
			lock.setReferenceCounted(false);
		}
		lock.acquire(LONGEST_MS);
	}

	/** Let the processor sleep; the app still is not frozen. */
	void rest() {
		if (lock != null && lock.isHeld()) lock.release();
	}

	/** The user swiped the app away: nothing is left to keep running. */
	@Override
	public void onTaskRemoved(Intent intent) {
		stopSelf();
	}

	@Override
	public void onDestroy() {
		if (current == this) current = null;
		if (lock != null && lock.isHeld()) lock.release();
		lock = null;
		stopForeground(STOP_FOREGROUND_REMOVE);
		super.onDestroy();
	}
}
