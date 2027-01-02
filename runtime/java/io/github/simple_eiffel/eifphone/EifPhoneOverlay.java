package io.github.simple_eiffel.eifphone;

import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.res.Configuration;
import android.graphics.Color;
import android.graphics.PixelFormat;
import android.graphics.Point;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.content.res.ColorStateList;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewConfiguration;
import android.view.WindowManager;
import android.widget.LinearLayout;
import android.widget.TextView;

import java.util.Locale;

/**
 * A small panel of the app's own that floats over whatever app is in front: a line of text with
 * a running clock, and buttons. It is dragged by its text and stays where it was put. Nothing of
 * the app below is read, and touches outside the panel go to that app. Apps use PHONE_OVERLAY
 * and never edit this. eifphone.toml needs the permission android.permission.SYSTEM_ALERT_WINDOW.
 */
public class EifPhoneOverlay extends View {
	/** Told: "allowed" or "blocked"; "shown", "hidden" or "failed" and why; "tap" and the button's code; "text": the line was tapped. */
	public interface OnOverlayListener {
		void onOverlay(String kind, String detail);
	}

	private static final String PREFERENCES = "eifphone_overlay";
	private static final int ROW_DP = 296;	// Android gives such a window 320 at most before it squeezes what is inside

	private static LinearLayout panel;	// one for the app, whatever becomes of the screen it was made from
	private static EifPhoneOverlay current;

	private final Handler main = new Handler(Looper.getMainLooper());
	private final Context app;
	private final WindowManager windows;
	private final WindowManager.LayoutParams place;
	private int wantedX, wantedY;	// where the user put it; `place' keeps all of it on the screen
	private OnOverlayListener listener;
	private TextView line;
	private String words = "";
	private long clockFrom;
	private String buttons = "";

	private final Runnable tick = new Runnable() {
		@Override
		public void run() {
			main.removeCallbacks(this);
			if (panel == null || line == null) return;
			showLine();
			if (clockFrom > 0) main.postDelayed(this, 1000 - Math.floorMod(System.currentTimeMillis() - clockFrom, 1000L));
		}
	};

	public EifPhoneOverlay(Context context) {
		super(context);
		app = context.getApplicationContext();
		windows = (WindowManager) app.getSystemService(Context.WINDOW_SERVICE);
		place = new WindowManager.LayoutParams(
			WindowManager.LayoutParams.WRAP_CONTENT, WindowManager.LayoutParams.WRAP_CONTENT,
			WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
			WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
			PixelFormat.TRANSLUCENT);
		place.gravity = Gravity.TOP | Gravity.START;
		SharedPreferences kept = app.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE);
		wantedX = place.x = kept.getInt("x", px(12));
		wantedY = place.y = kept.getInt("y", app.getResources().getDisplayMetrics().heightPixels * 2 / 5);
		if (panel != null) remove();	// of a screen that is gone
		current = this;
	}

	public void setOnOverlayListener(OnOverlayListener l) {
		listener = l;
	}

	/** Tell "allowed" or "blocked": may this app show a panel over others? */
	public void askAllowed() {
		told(Settings.canDrawOverlays(app) ? "allowed" : "blocked", "");
	}

	/** Show the phone's page with this app's switch for it. */
	public void openPermission() {
		try {
			getContext().startActivity(new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + app.getPackageName())));
		} catch (RuntimeException x) {
			told("failed", "the phone has no such page");
		}
	}

	/** Show this app's own page of settings, where Android 13 and later lift what they restrict for apps not from a store. */
	public void openAppPage() {
		try {
			getContext().startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + app.getPackageName())));
		} catch (RuntimeException x) {
			told("failed", "the phone has no such page");
		}
	}

	/** The line's words. */
	public void setWords(String text) {
		words = text == null ? "" : text;
		if (panel != null) showLine();
	}

	/** The clock after them counts up from this moment, milliseconds since 1970; empty or 0: no clock. */
	public void setClock(String from) {
		try {
			clockFrom = from == null || from.isEmpty() ? 0 : Long.parseLong(from);
		} catch (NumberFormatException x) {
			clockFrom = 0;
		}
		tick.run();
	}

	/** The buttons, a line each: code|color (#AARRGGBB)|label. */
	public void setButtons(String list) {
		String now = list == null ? "" : list;
		if (now.equals(buttons)) return;	// a finger may be on one
		buttons = now;
		if (panel != null) fill();
	}

	/** Show the panel; told "shown", or "failed" and why. */
	public void showPanel() {
		if (panel != null) {
			told("shown", "");
			return;
		}
		if (!Settings.canDrawOverlays(app)) {
			told("failed", "not allowed");
			return;
		}
		LinearLayout made = new LinearLayout(app) {
			@Override
			protected void onConfigurationChanged(Configuration now) {
				super.onConfigurationChanged(now);	// the screen was turned
				post(EifPhoneOverlay.this::keepInside);
			}
		};
		made.setOrientation(LinearLayout.VERTICAL);
		GradientDrawable back = new GradientDrawable();
		back.setColor(0xF0202124);
		back.setCornerRadius(px(14));
		back.setStroke(px(1), 0xFF5F6368);
		made.setBackground(back);
		made.setPadding(px(8), px(6), px(8), px(8));
		panel = made;
		fill();
		try {
			windows.addView(made, place);
			told("shown", "");
		} catch (RuntimeException x) {
			panel = null;
			line = null;
			told("failed", String.valueOf(x.getMessage()));
			return;
		}
		// Once it has a size: inside the screen, whatever was kept from before.
		made.post(this::keepInside);
	}

	/** Take the panel away; told "hidden". */
	public void hidePanel() {
		remove();
		told("hidden", "");
	}

	private void remove() {
		main.removeCallbacks(tick);
		if (panel != null) {
			try {
				windows.removeView(panel);
			} catch (RuntimeException x) {
				// It was gone already.
			}
		}
		panel = null;
		line = null;
	}

	/** The line and the buttons, anew. */
	private void fill() {
		panel.removeAllViews();
		line = new TextView(app);
		line.setTextColor(Color.WHITE);
		line.setTextSize(TypedValue.COMPLEX_UNIT_SP, 16);
		line.setPadding(px(8), px(8), px(8), px(8));
		line.setOnTouchListener(new Drag());
		panel.addView(line);
		LinearLayout row = null;
		int used = 0;
		for (String one : buttons.split("\n")) {
			String[] f = one.split("\\|", 3);
			if (f.length < 3) continue;
			View made = button(f[0], f[1], f[2]);
			made.measure(MeasureSpec.UNSPECIFIED, MeasureSpec.UNSPECIFIED);
			int wide = made.getMeasuredWidth() + px(6);
			if (row == null || used + wide > px(ROW_DP)) {
				row = new LinearLayout(app);
				row.setOrientation(LinearLayout.HORIZONTAL);
				panel.addView(row);
				used = 0;
			}
			row.addView(made);
			used += wide;
		}
		tick.run();
		panel.post(this::keepInside);
	}

	private View button(final String code, String color, String label) {
		TextView b = new TextView(app);
		b.setText(label);
		b.setTextColor(Color.WHITE);
		b.setTextSize(TypedValue.COMPLEX_UNIT_SP, 17);
		b.setGravity(Gravity.CENTER);
		b.setSingleLine(true);
		b.setMinHeight(px(48));
		b.setMinWidth(px(64));
		b.setPadding(px(14), px(8), px(14), px(8));
		GradientDrawable shape = new GradientDrawable();
		int fill;
		try {
			fill = Color.parseColor(color);
		} catch (IllegalArgumentException x) {
			fill = 0xFF5F6368;
		}
		shape.setColor(fill);
		shape.setCornerRadius(px(10));
		b.setBackground(new RippleDrawable(ColorStateList.valueOf(0x66FFFFFF), shape, null));
		LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
		p.setMargins(px(3), px(3), px(3), px(3));
		b.setLayoutParams(p);
		b.setContentDescription(label);
		b.setOnClickListener(v -> told("tap", code));
		return b;
	}

	private void showLine() {
		if (line == null) return;
		if (clockFrom <= 0) {
			line.setText(words);
			return;
		}
		long s = Math.max(0, System.currentTimeMillis() - clockFrom) / 1000;
		String clock = s >= 3600 ? String.format(Locale.US, "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
			: String.format(Locale.US, "%d:%02d", s / 60, s % 60);
		line.setText(words + "  " + clock);
	}

	/** Move the panel by its line; a touch that does not move it is a tap. */
	private class Drag implements OnTouchListener {
		private float downX, downY;
		private int fromX, fromY;
		private boolean moved;

		@Override
		public boolean onTouch(View v, MotionEvent e) {
			switch (e.getActionMasked()) {
			case MotionEvent.ACTION_DOWN:
				downX = e.getRawX();
				downY = e.getRawY();
				fromX = place.x;
				fromY = place.y;
				moved = false;
				return true;
			case MotionEvent.ACTION_MOVE:
				float dx = e.getRawX() - downX, dy = e.getRawY() - downY;
				if (!moved && Math.hypot(dx, dy) > ViewConfiguration.get(app).getScaledTouchSlop()) moved = true;
				if (moved) {
					wantedX = fromX + Math.round(dx);
					wantedY = fromY + Math.round(dy);
					keepInside();
				}
				return true;
			case MotionEvent.ACTION_UP:
				if (moved) {
					wantedX = place.x;
					wantedY = place.y;
					app.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).edit().putInt("x", place.x).putInt("y", place.y).apply();
				} else {
					v.performClick();
					told("text", "");
				}
				return true;
			default:
				return true;
			}
		}
	}

	/** Never out of reach beyond the screen's edge. */
	private void keepInside() {
		if (panel == null || !panel.isAttachedToWindow()) return;
		Point size = new Point();
		windows.getDefaultDisplay().getRealSize(size);
		place.x = Math.max(0, Math.min(wantedX, size.x - panel.getWidth()));
		place.y = Math.max(0, Math.min(wantedY, size.y - panel.getHeight()));
		try {
			windows.updateViewLayout(panel, place);
		} catch (RuntimeException x) {
			// Taken away meanwhile.
		}
	}

	/** The app's screen is gone for good: nothing answers the buttons any more. */
	static void screenGone() {
		if (current != null) current.remove();
		current = null;
	}

	/** Bring this app to the front. */
	public void openApp() {
		Intent open = app.getPackageManager().getLaunchIntentForPackage(app.getPackageName());
		if (open == null) return;
		try {
			app.startActivity(open.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
		} catch (RuntimeException x) {
			told("failed", "the app did not open");
		}
	}

	private int px(int dp) {
		return Math.round(dp * app.getResources().getDisplayMetrics().density);
	}

	private void told(String kind, String detail) {
		if (listener != null) listener.onOverlay(kind, detail);
	}
}
