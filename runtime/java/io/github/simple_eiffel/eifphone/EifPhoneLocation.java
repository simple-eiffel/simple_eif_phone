package io.github.simple_eiffel.eifphone;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageManager;
import android.location.Location;
import android.location.LocationListener;
import android.location.LocationManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.View;

import java.util.Locale;

/**
 * The phone's GPS, through LocationManager (no Google Play services). Never shown.
 * Apps use PHONE_LOCATION and never edit this. eifphone.toml needs location = true.
 *
 * A fix goes to Eiffel as state "fix" with seven fields split by commas: latitude,
 * longitude, altitude, speed, bearing, accuracy, time. A field Android did not have
 * is empty. Numbers use Locale.ROOT, so the decimal mark is always a point.
 */
public class EifPhoneLocation extends View {
	/** Told what happened: granted, denied, started, fix, off, on or failed, with detail. */
	public interface OnLocationListener {
		void onLocation(String state, String detail);
	}

	private static final int PERMISSION_REQUEST = 7304;
	private static EifPhoneLocation current;

	private OnLocationListener listener;
	private LocationListener gps;

	public EifPhoneLocation(Context context) {
		super(context);
		current = this;
	}

	public void setOnLocationListener(OnLocationListener l) {
		listener = l;
	}

	/** Ask for precise location. */
	public void askPermission() {
		Activity activity = (Activity) getContext();
		if (activity.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED) {
			told("granted", "");
			return;
		}
		activity.requestPermissions(new String[] {
			Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION
		}, PERMISSION_REQUEST);
	}

	/** Start GPS fixes, at most one every `ms' milliseconds. */
	public void start(int ms) {
		LocationManager manager = manager();
		stop();
		if (manager == null) {
			told("failed", "no location service");
			return;
		}
		// Not a lambda: before Android 11 the other three methods have no default body.
		gps = new LocationListener() {
			@Override public void onLocationChanged(Location l) { told("fix", describe(l)); }
			@Override public void onProviderEnabled(String provider) { told("on", provider); }
			@Override public void onProviderDisabled(String provider) { told("off", provider); }
			@Override public void onStatusChanged(String provider, int status, Bundle extras) { }
		};
		try {
			manager.requestLocationUpdates(LocationManager.GPS_PROVIDER, Math.max(ms, 0), 0f, gps, Looper.getMainLooper());
			told("started", "");
			if (!manager.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
				told("off", LocationManager.GPS_PROVIDER);
			}
		} catch (SecurityException e) {
			gps = null;
			told("denied", "");
		} catch (RuntimeException e) {
			gps = null;
			told("failed", String.valueOf(e.getMessage()));
		}
	}

	/** Stop GPS fixes. */
	public void stop() {
		LocationManager manager = manager();
		if (gps != null && manager != null) {
			manager.removeUpdates(gps);
		}
		gps = null;
	}

	private LocationManager manager() {
		return (LocationManager) getContext().getSystemService(Context.LOCATION_SERVICE);
	}

	static String describe(Location l) {
		return String.format(Locale.ROOT, "%.7f,%.7f", l.getLatitude(), l.getLongitude())
			+ "," + (l.hasAltitude() ? String.format(Locale.ROOT, "%.1f", l.getAltitude()) : "")
			+ "," + (l.hasSpeed() ? String.format(Locale.ROOT, "%.2f", l.getSpeed()) : "")
			+ "," + (l.hasBearing() ? String.format(Locale.ROOT, "%.1f", l.getBearing()) : "")
			+ "," + (l.hasAccuracy() ? String.format(Locale.ROOT, "%.1f", l.getAccuracy()) : "")
			+ "," + l.getTime()
			+ "," + (l.getElapsedRealtimeNanos() / 1000000L);
	}

	/** Called by the activity with Android's answer. */
	static void permissionResult(int code, String[] permissions, int[] results) {
		if (code != PERMISSION_REQUEST || current == null) return;
		boolean granted = false;
		for (int i = 0; i < permissions.length && i < results.length; i++) {
			if (Manifest.permission.ACCESS_FINE_LOCATION.equals(permissions[i])) {
				granted = results[i] == PackageManager.PERMISSION_GRANTED;
			}
		}
		current.told(granted ? "granted" : "denied", "");
	}

	private void told(final String state, final String detail) {
		// This view is never attached, and an unattached view's post waits for ever.
		new Handler(Looper.getMainLooper()).post(() -> {
			if (listener != null) listener.onLocation(state, detail);
		});
	}
}
