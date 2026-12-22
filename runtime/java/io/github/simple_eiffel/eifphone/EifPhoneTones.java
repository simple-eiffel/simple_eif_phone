package io.github.simple_eiffel.eifphone;

import android.content.Context;
import android.media.AudioAttributes;
import android.media.AudioFocusRequest;
import android.media.AudioFormat;
import android.media.AudioManager;
import android.media.AudioTrack;
import android.view.View;

import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * Short tones made on the phone, never a voice. A pattern is notes "hertz:milliseconds"
 * split by commas (hertz 0 is a rest); each note is a soft bell. They play on the
 * navigation-guidance stream, panned, ducking other audio, one pattern after another.
 * Apps use PHONE_TONES and never edit this.
 */
public class EifPhoneTones extends View {
	private static final int RATE = 44100;
	private final AudioManager audio;
	private final AudioAttributes attributes;
	private final AudioFocusRequest focus;
	private final ExecutorService player = Executors.newSingleThreadExecutor();

	public EifPhoneTones(Context context) {
		super(context);
		audio = (AudioManager) context.getSystemService(Context.AUDIO_SERVICE);
		attributes = new AudioAttributes.Builder()
			.setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
			.setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
			.build();
		focus = new AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
			.setAudioAttributes(attributes)
			.build();
	}

	/** `wire' is "pan|pattern", pan -100 (left) to 100 (right). */
	public void play(String wire) {
		int bar = wire.indexOf('|');
		if (bar < 0) return;
		final int pan;
		try {
			pan = Integer.parseInt(wire.substring(0, bar));
		} catch (NumberFormatException x) {
			return;
		}
		final short[] samples = render(wire.substring(bar + 1), pan);
		if (samples.length > 0) player.execute(() -> sound(samples));
	}

	/** Stereo samples, interleaved: each note a sine with a little second harmonic, 6 ms attack, falling away, at its loudness (1 to 100, full if not given). */
	private static short[] render(String pattern, int pan) {
		String[] notes = pattern.split(",");
		int total = 0;
		int[] hertz = new int[notes.length];
		int[] count = new int[notes.length];
		int[] loud = new int[notes.length];
		for (int i = 0; i < notes.length; i++) {
			String[] parts = notes[i].split(":");
			if (parts.length != 2 && parts.length != 3) return new short[0];
			try {
				hertz[i] = Integer.parseInt(parts[0].trim());
				count[i] = RATE * Integer.parseInt(parts[1].trim()) / 1000;
				loud[i] = parts.length == 3 ? Math.max(1, Math.min(100, Integer.parseInt(parts[2].trim()))) : 100;
			} catch (NumberFormatException x) {
				return new short[0];
			}
			total += count[i];
		}
		total += RATE / 20;	// a short silent tail, so the last note is not clipped
		double p = Math.max(-100, Math.min(100, pan)) / 100.0;
		double left = Math.cos((p + 1) * Math.PI / 4);
		double right = Math.sin((p + 1) * Math.PI / 4);
		short[] out = new short[total * 2];
		int at = 0;
		int attack = RATE * 6 / 1000;
		for (int i = 0; i < notes.length; i++) {
			for (int k = 0; k < count[i]; k++) {
				double v = 0;
				if (hertz[i] > 0) {
					double t = (double) k / RATE;
					double rise = k < attack ? (double) k / attack : 1.0;
					double fall = Math.exp(-3.0 * k / count[i]);
					double w = 2 * Math.PI * hertz[i] * t;
					v = 0.45 * loud[i] / 100.0 * rise * fall * (Math.sin(w) + 0.25 * Math.sin(2 * w));
				}
				out[2 * at] = (short) Math.round(v * left * Short.MAX_VALUE);
				out[2 * at + 1] = (short) Math.round(v * right * Short.MAX_VALUE);
				at++;
			}
		}
		return out;
	}

	private void sound(short[] samples) {
		AudioTrack track = null;
		try {
			audio.requestAudioFocus(focus);
			track = new AudioTrack.Builder()
				.setAudioAttributes(attributes)
				.setAudioFormat(new AudioFormat.Builder()
					.setEncoding(AudioFormat.ENCODING_PCM_16BIT)
					.setSampleRate(RATE)
					.setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
					.build())
				.setBufferSizeInBytes(samples.length * 2)
				.setTransferMode(AudioTrack.MODE_STATIC)
				.build();
			track.write(samples, 0, samples.length);
			track.play();
			Thread.sleep(samples.length / 2 * 1000L / RATE + 60);
		} catch (InterruptedException x) {
			Thread.currentThread().interrupt();
		} catch (RuntimeException x) {
			// No audio device now (a call has it, say): this cue is skipped.
		} finally {
			if (track != null) track.release();
			audio.abandonAudioFocusRequest(focus);
		}
	}
}
