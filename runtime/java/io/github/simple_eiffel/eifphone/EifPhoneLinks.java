package io.github.simple_eiffel.eifphone;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.view.View;

/**
 * Links other apps send: geo: places, the assistant's "navigate to", any scheme the
 * app lists. Never shown. Apps use PHONE_LINKS and never edit this. eifphone.toml
 * names the links with `navigation' and `links'.
 */
public class EifPhoneLinks extends View {
	/** Told of a link that arrived while the app ran. */
	public interface OnLinkListener {
		void onLink(String action, String link);
	}

	/** Between the action and the link in `launchLink'. Must match PHONE_LINKS. */
	static final String MARK = "\u001D";
	private static EifPhoneLinks current;

	private OnLinkListener listener;

	public EifPhoneLinks(Context context) {
		super(context);
		current = this;
	}

	public void setOnLinkListener(OnLinkListener l) {
		listener = l;
	}

	/** The link the app was started with: its action, MARK, the link. Empty if none. */
	public String launchLink() {
		Intent intent = ((Activity) getContext()).getIntent();
		if (intent == null || intent.getData() == null) return "";
		String action = intent.getAction();
		return (action == null ? "" : action) + MARK + intent.getData().toString();
	}

	/** Called by the activity when a link arrives while the app runs. */
	static void arrived(Intent intent) {
		final EifPhoneLinks target = current;
		if (target == null || intent == null) return;
		final Uri data = intent.getData();
		if (data == null) return;
		final String action = intent.getAction() == null ? "" : intent.getAction();
		final String link = data.toString();
		// This view is never attached, and an unattached view's post waits for ever.
		new Handler(Looper.getMainLooper()).post(() -> {
			if (target.listener != null) target.listener.onLink(action, link);
		});
	}
}
