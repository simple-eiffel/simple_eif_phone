package io.github.simple_eiffel.eifphone;

import android.content.Context;
import android.content.res.AssetFileDescriptor;
import android.media.AudioAttributes;
import android.media.AudioFocusRequest;
import android.media.AudioManager;
import android.media.SoundPool;
import android.os.Handler;
import android.os.Looper;
import android.view.View;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.util.ArrayDeque;
import java.util.HashMap;

/**
 * Short recorded sounds from the app's assets that may ring over one another, on the
 * navigation-guidance stream, ducking other audio. Apps use PHONE_SAMPLES and never edit this.
 */
public class EifPhoneSamples extends View {
	private static final int MOST = 8;
	private static final long HOLD_MS = 3000;	// how long after a sound begins other audio stays down
	private final AudioManager audio;
	private final AudioFocusRequest focus;
	private final SoundPool pool;
	private final HashMap<String, Integer> ids = new HashMap<>();
	private final ArrayDeque<float[]> sounding = new ArrayDeque<>();	// stream, left, right
	private final Handler later = new Handler(Looper.getMainLooper());
	private final Object waiting = new Object();
	private final Runnable letGo;

	public EifPhoneSamples(Context context) {
		super(context);
		audio = (AudioManager) context.getSystemService(Context.AUDIO_SERVICE);
		AudioAttributes attributes = new AudioAttributes.Builder()
			.setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
			.setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
			.build();
		focus = new AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
			.setAudioAttributes(attributes)
			.build();
		pool = new SoundPool.Builder().setMaxStreams(MOST).setAudioAttributes(attributes).build();
		letGo = () -> audio.abandonAudioFocusRequest(focus);
	}

	/** `wire' is "name|path under assets". */
	public void load(String wire) {
		String[] f = wire.split("\\|");
		if (f.length != 2) return;
		try (AssetFileDescriptor d = getContext().getAssets().openFd(f[1])) {
			ids.put(f[0], pool.load(d, 1));
		} catch (IOException x) {
			loadCopy(f[0], f[1]);	// packed compressed: it has no place of its own in the package
		}
	}

	private void loadCopy(String name, String path) {
		File copy = new File(getContext().getCacheDir(), "sample_" + path.replace('/', '_'));
		try (InputStream in = getContext().getAssets().open(path); FileOutputStream out = new FileOutputStream(copy)) {
			byte[] b = new byte[8192];
			for (int n = in.read(b); n > 0; n = in.read(b)) out.write(b, 0, n);
		} catch (IOException x) {
			android.util.Log.w("eifphone", "sample not loaded: " + path);
			return;
		}
		ids.put(name, pool.load(copy.getPath(), 1));
	}

	/** `wire' is "name|pan|loudness|rate percent|delay in milliseconds". */
	public void play(String wire) {
		String[] f = wire.split("\\|");
		if (f.length != 5) return;
		final Integer id = ids.get(f[0]);
		if (id == null) return;
		try {
			double p = Math.max(-100, Math.min(100, Integer.parseInt(f[1]))) / 100.0;
			double loud = Math.max(1, Math.min(100, Integer.parseInt(f[2]))) / 100.0;
			final float rate = Math.max(50, Math.min(200, Integer.parseInt(f[3]))) / 100f;
			final float left = (float) (loud * Math.cos((p + 1) * Math.PI / 4));
			final float right = (float) (loud * Math.sin((p + 1) * Math.PI / 4));
			later.postAtTime(() -> start(id, left, right, rate), waiting,
				android.os.SystemClock.uptimeMillis() + Math.max(0, Integer.parseInt(f[4])));
		} catch (NumberFormatException x) {
			// A bad call: nothing sounds.
		}
	}

	private void start(int id, float left, float right, float rate) {
		later.removeCallbacks(letGo);
		audio.requestAudioFocus(focus);
		int stream = pool.play(id, left, right, 1, 0, rate);
		if (stream != 0) {
			sounding.addLast(new float[] {stream, left, right});
			while (sounding.size() > MOST) sounding.removeFirst();
		}
		later.postDelayed(letGo, HOLD_MS);
	}

	/** What still rings drops to a fifth, and what is waiting does not start: a voice is about to speak. */
	public void soften(String unused) {
		later.removeCallbacksAndMessages(waiting);
		for (float[] s : sounding) pool.setVolume((int) s[0], s[1] * 0.2f, s[2] * 0.2f);
		sounding.clear();
	}
}
