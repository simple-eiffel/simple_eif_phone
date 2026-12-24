package io.github.simple_eiffel.eifphone;

import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageInfo;
import android.content.pm.PackageInstaller;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.view.View;

import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.util.Locale;

/**
 * Replaces this app with a newer package of itself, through Android's own installer. Never
 * shown. Apps use PHONE_UPDATER and never edit this. eifphone.toml needs updates = true.
 */
public class EifPhoneUpdater extends View {
	/** "allowed", "blocked", "installing", "asking" or "failed", and for the last why. */
	public interface OnUpdateListener {
		void onUpdate(String word, String detail);
	}

	static final String PREFERENCES = "eifphone_update";
	static final String ASKED = "asked";	// an update was handed over: EifPhoneUpdated tells of it

	private final Handler main = new Handler(Looper.getMainLooper());
	private final Context app;
	private final String action;
	private OnUpdateListener listener;
	private boolean listening;
	private boolean busy;	// drawing thread only

	private final BroadcastReceiver status = new BroadcastReceiver() {
		@Override
		public void onReceive(Context context, Intent intent) {
			int code = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE);
			if (code == PackageInstaller.STATUS_PENDING_USER_ACTION) {
				Intent ask = intent.getParcelableExtra(Intent.EXTRA_INTENT);
				try {
					getContext().startActivity(ask);
					told("asking", "");
				} catch (RuntimeException x) {
					failed("the phone cannot ask");
				}
			} else if (code == PackageInstaller.STATUS_FAILURE_ABORTED) {
				failed("canceled");
			} else if (code != PackageInstaller.STATUS_SUCCESS) {
				String why = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE);
				failed(why == null ? "error " + code : why);
			}
		}
	};

	public EifPhoneUpdater(Context context) {
		super(context);
		app = context.getApplicationContext();
		action = app.getPackageName() + ".EIFPHONE_UPDATE";
	}

	public void setOnUpdateListener(OnUpdateListener l) {
		listener = l;
	}

	/** Tells "allowed" or "blocked": may this app install packages? */
	public void askAllowed() {
		told(app.getPackageManager().canRequestPackageInstalls() ? "allowed" : "blocked", "");
	}

	/** The phone's page with this app's "install unknown apps" switch. */
	public void openPermission() {
		try {
			getContext().startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
				Uri.parse("package:" + app.getPackageName())));
		} catch (RuntimeException x) {
			told("failed", "the phone has no such page");
		}
	}

	/** `wire' is lines: the package's SHA-256 in hexadecimal digits, its path. */
	public void install(String wire) {
		final String[] f = wire.split("\n", 2);
		if (busy) return;
		busy = true;
		if (!listening) {
			listening = true;
			IntentFilter filter = new IntentFilter(action);
			if (Build.VERSION.SDK_INT >= 33) app.registerReceiver(status, filter, Context.RECEIVER_NOT_EXPORTED);
			else app.registerReceiver(status, filter);
		}
		Thread work = new Thread(() -> {
			try {
				handOver(f[0], f.length > 1 ? f[1] : "");
			} catch (Refusal x) {
				failed(x.getMessage());
			} catch (IOException | GeneralSecurityException | RuntimeException x) {
				failed("error " + x.getClass().getSimpleName());
			}
		}, "eifphone-update");
		work.setDaemon(true);
		work.start();
	}

	private void handOver(String digest, String path) throws IOException, GeneralSecurityException {
		File file = new File(path);
		if (!file.isFile()) throw new Refusal("no file");
		PackageManager packages = app.getPackageManager();
		PackageInfo theirs = packages.getPackageArchiveInfo(path, 0);
		if (theirs == null) throw new Refusal("not a package");
		if (!app.getPackageName().equals(theirs.packageName)) throw new Refusal("another app");
		PackageInfo ours;
		try {
			ours = packages.getPackageInfo(app.getPackageName(), 0);
		} catch (PackageManager.NameNotFoundException x) {
			throw new Refusal("error");
		}
		if (code(theirs) <= code(ours)) throw new Refusal("not newer");

		PackageInstaller installer = packages.getPackageInstaller();
		PackageInstaller.SessionParams how = new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL);
		how.setAppPackageName(app.getPackageName());
		how.setSize(file.length());
		if (Build.VERSION.SDK_INT >= 31) {
			how.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED);
		}
		int id = installer.createSession(how);
		boolean handed = false;
		try (PackageInstaller.Session session = installer.openSession(id)) {
			// The bytes digested are the bytes handed over: the file cannot change in between.
			MessageDigest seen = MessageDigest.getInstance("SHA-256");
			try (InputStream in = new FileInputStream(file); OutputStream out = session.openWrite("app", 0, file.length())) {
				byte[] b = new byte[65536];
				for (int n = in.read(b); n >= 0; n = in.read(b)) {
					seen.update(b, 0, n);
					out.write(b, 0, n);
				}
				session.fsync(out);
			}
			if (!hexadecimal(seen.digest()).equals(digest.toLowerCase(Locale.ROOT))) throw new Refusal("checksum");
			app.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).edit().putBoolean(ASKED, true).commit();
			told("installing", "");
			int flags = PendingIntent.FLAG_UPDATE_CURRENT | (Build.VERSION.SDK_INT >= 31 ? PendingIntent.FLAG_MUTABLE : 0);
			Intent back = new Intent(action).setPackage(app.getPackageName());
			session.commit(PendingIntent.getBroadcast(app, id, back, flags).getIntentSender());
			handed = true;
		} finally {
			if (!handed) installer.abandonSession(id);
		}
	}

	@SuppressWarnings("deprecation")
	private static long code(PackageInfo info) {
		return Build.VERSION.SDK_INT >= 28 ? info.getLongVersionCode() : info.versionCode;
	}

	private static String hexadecimal(byte[] bytes) {
		StringBuilder s = new StringBuilder(bytes.length * 2);
		for (byte b : bytes) s.append(String.format(Locale.ROOT, "%02x", b));
		return s.toString();
	}

	private void failed(String why) {
		app.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).edit().remove(ASKED).apply();
		main.post(() -> {
			busy = false;
			if (listener != null) listener.onUpdate("failed", why);
		});
	}

	private void told(final String word, final String detail) {
		main.post(() -> {
			if (listener != null) listener.onUpdate(word, detail);
		});
	}

	/** Why a package was not handed over. */
	private static final class Refusal extends IOException {
		Refusal(String why) {
			super(why);
		}
	}
}
