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
 * it runs and holds the processor awake, at most `LONGEST_MS' from the last keepRunning.
 * Started and stopped by EifPhoneSensors (keepRunning, letGo); it ends with the app. eifphone.toml needs sensors = true.
 */
public class EifPhoneKeepService extends Service {
	static final String NOTE = "note";

	private static final int NOTE_ID = 7306;
	private static final String CHANNEL = "eifphone_keep";
	private static final long LONGEST_MS = 4L * 60 * 60 * 1000;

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
		if (Build.VERSION.SDK_INT >= 29) {
			startForeground(NOTE_ID, note, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION);
		} else {
			startForeground(NOTE_ID, note);
		}
		if (lock == null) {
			lock = ((PowerManager) getSystemService(POWER_SERVICE)).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "eifphone:keep");
			lock.setReferenceCounted(false);
		}
		lock.acquire(LONGEST_MS);	// asked again: the time starts anew
		return START_NOT_STICKY;
	}

	/** The user swiped the app away: nothing is left to keep running. */
	@Override
	public void onTaskRemoved(Intent intent) {
		stopSelf();
	}

	@Override
	public void onDestroy() {
		if (lock != null && lock.isHeld()) lock.release();
		lock = null;
		stopForeground(STOP_FOREGROUND_REMOVE);
		super.onDestroy();
	}
}
