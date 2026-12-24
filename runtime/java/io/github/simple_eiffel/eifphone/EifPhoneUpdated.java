package io.github.simple_eiffel.eifphone;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;

/**
 * Android runs this in the new version, once it has replaced the old one. Android does not let
 * an app open itself then, so a notice offers it. Only after an update EifPhoneUpdater asked for.
 */
public class EifPhoneUpdated extends BroadcastReceiver {
	private static final int NOTE_ID = 7307;
	private static final String CHANNEL = "eifphone_updated";

	@Override
	public void onReceive(Context context, Intent intent) {
		if (!Intent.ACTION_MY_PACKAGE_REPLACED.equals(intent.getAction())) return;
		SharedPreferences kept = context.getSharedPreferences(EifPhoneUpdater.PREFERENCES, Context.MODE_PRIVATE);
		if (!kept.getBoolean(EifPhoneUpdater.ASKED, false)) return;
		kept.edit().remove(EifPhoneUpdater.ASKED).apply();
		Intent open = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
		if (open == null) return;
		String version = "";
		try {
			version = " " + context.getPackageManager().getPackageInfo(context.getPackageName(), 0).versionName;
		} catch (PackageManager.NameNotFoundException x) {
			// The notice does without it.
		}
		NotificationManager manager = context.getSystemService(NotificationManager.class);
		manager.createNotificationChannel(new NotificationChannel(CHANNEL, "Updates", NotificationManager.IMPORTANCE_HIGH));
		manager.notify(NOTE_ID, new Notification.Builder(context, CHANNEL)
			.setContentTitle(context.getApplicationInfo().loadLabel(context.getPackageManager()) + version + " is installed")
			.setContentText("Tap to open.")
			.setSmallIcon(android.R.drawable.stat_sys_download_done)
			.setContentIntent(PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT))
			.setAutoCancel(true)
			.build());
	}
}
