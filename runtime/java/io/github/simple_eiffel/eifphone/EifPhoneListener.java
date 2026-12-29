package io.github.simple_eiffel.eifphone;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.speech.RecognitionListener;
import android.speech.RecognizerIntent;
import android.speech.SpeechRecognizer;
import android.view.View;

import java.util.ArrayList;

/**
 * Turns speech into text with the phone's own recognizer; the sound never leaves the phone.
 * Never shown. Apps use PHONE_LISTENER and never edit this. eifphone.toml needs listening = true.
 */
public class EifPhoneListener extends View {
	/** Told what happened: granted, denied, listening, partial, heard, stopped or failed, and in a long
	 * listening segment, level and ended too, with detail. */
	public interface OnListenListener {
		void onListen(String state, String detail);
	}

	private static final int PERMISSION_REQUEST = 7306;
	private static final int MOST = 5;	// readings of what was said, the likeliest first
	private static final int LONG_SILENCE_MS = 60000;	// a long listening ends by itself after this
	private static final int LEVEL_MS = 50;
	private static EifPhoneListener current;

	private final Handler main = new Handler(Looper.getMainLooper());
	private OnListenListener listener;
	private SpeechRecognizer recognizer;

	public EifPhoneListener(Context context) {
		super(context);
		current = this;
	}

	public void setOnListenListener(OnListenListener l) {
		listener = l;
	}

	/** Ask for the microphone. */
	public void askPermission() {
		Activity activity = (Activity) getContext();
		if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
			told("granted", "");
		} else {
			activity.requestPermissions(new String[] {Manifest.permission.RECORD_AUDIO}, PERMISSION_REQUEST);
		}
	}

	/** Listen until the person stops speaking, in `language' such as "en-US". */
	public void start(final String language) {
		begin(language, false);
	}

	/** Listen through pauses until `finish' or a long silence, telling the loudness too. */
	public void startLong(final String language) {
		begin(language, true);
	}

	/** Listen no more, and tell what was heard. */
	public void finish() {
		main.post(() -> {
			if (recognizer != null) recognizer.stopListening();
		});
	}

	private void begin(final String language, final boolean isLong) {
		main.post(() -> {
			close();
			Context context = getContext();
			if (Build.VERSION.SDK_INT < 31 || !SpeechRecognizer.isOnDeviceRecognitionAvailable(context)) {
				told("failed", "none");
				return;
			}
			Intent intent = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
			intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
			intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, language);
			intent.putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true);
			intent.putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, MOST);
			if (isLong && Build.VERSION.SDK_INT >= 33) {
				intent.putExtra(RecognizerIntent.EXTRA_SEGMENTED_SESSION, RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS);
				intent.putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, LONG_SILENCE_MS);
				intent.putExtra(RecognizerIntent.EXTRA_ENABLE_FORMATTING, RecognizerIntent.FORMATTING_OPTIMIZE_QUALITY);
			}
			try {
				recognizer = SpeechRecognizer.createOnDeviceSpeechRecognizer(context);
				recognizer.setRecognitionListener(new Ear(intent, isLong));
				recognizer.startListening(intent);
			} catch (RuntimeException e) {
				close();
				told("failed", "none");
			}
		});
	}

	/** Stop at once; nothing more is heard. Always answered, or an app that believes it still
	 * listens would wait for ever. */
	public void stop() {
		main.post(() -> {
			close();
			told("stopped", "");
		});
	}

	private void close() {
		if (recognizer != null) {
			recognizer.destroy();
			recognizer = null;
		}
	}

	/** Called by the activity with Android's answer. */
	static void permissionResult(int code, String[] permissions, int[] results) {
		if (code != PERMISSION_REQUEST || current == null) return;
		boolean granted = results.length > 0 && results[0] == PackageManager.PERMISSION_GRANTED;
		current.told(granted ? "granted" : "denied", "");
	}

	private void told(final String state, final String detail) {
		main.post(() -> {
			if (listener != null) listener.onListen(state, detail);
		});
	}

	private static String joined(Bundle results) {
		StringBuilder out = new StringBuilder();
		ArrayList<String> all = results.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION);
		if (all != null) {
			for (String one : all) {
				String text = one.replace('|', ' ').replace('\n', ' ').trim();
				if (text.isEmpty()) continue;
				if (out.length() > 0) out.append('|');
				out.append(text);
			}
		}
		return out.toString();
	}

	private class Ear implements RecognitionListener {
		private final Intent intent;
		private final boolean isLong;
		private long lastLevel;

		Ear(Intent i, boolean l) {
			intent = i;
			isLong = l;
		}

		@Override public void onReadyForSpeech(Bundle b) { if (recognizer != null) told("listening", ""); }
		@Override public void onBeginningOfSpeech() { }
		@Override public void onRmsChanged(float f) {
			long now = android.os.SystemClock.uptimeMillis();
			if (isLong && recognizer != null && now - lastLevel >= LEVEL_MS) {
				lastLevel = now;
				told("level", Integer.toString(Math.round(f * 10)));
			}
		}
		@Override public void onBufferReceived(byte[] b) { }
		@Override public void onEndOfSpeech() { }
		@Override public void onEvent(int kind, Bundle b) { }

		@Override public void onPartialResults(Bundle b) {
			String text = joined(b);
			if (recognizer != null && !text.isEmpty()) told("partial", text);
		}

		@Override public void onSegmentResults(Bundle b) {
			if (recognizer != null) told("segment", joined(b));
		}

		@Override public void onEndOfSegmentedSession() {
			if (recognizer == null) return;
			close();
			told("ended", "");
		}

		@Override public void onResults(Bundle b) {
			if (recognizer == null) return;
			String text = joined(b);
			close();
			if (text.isEmpty()) told("failed", "silence"); else told("heard", text);
		}

		@Override public void onError(int code) {
			if (recognizer == null) return;
			String why;
			switch (code) {
				case SpeechRecognizer.ERROR_NO_MATCH:
				case SpeechRecognizer.ERROR_SPEECH_TIMEOUT:
					why = "silence";
					break;
				case SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS:
					why = "permission";
					break;
				case SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED:
				case SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE:
					why = "language";
					// Android fetches the language itself, asking the person if it must.
					if (Build.VERSION.SDK_INT >= 33) recognizer.triggerModelDownload(intent);
					break;
				default:
					why = "error " + code;
			}
			close();
			told("failed", why);
		}
	}
}
