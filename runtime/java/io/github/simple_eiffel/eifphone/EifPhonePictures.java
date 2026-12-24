package io.github.simple_eiffel.eifphone;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.os.Handler;
import android.os.Looper;
import android.view.View;

import java.nio.ByteBuffer;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * Reads picture files into memory the app owns, on a thread of its own. Never shown.
 * Apps use PHONE_PICTURES and never edit this.
 */
public class EifPhonePictures extends View {
	/** Told once for each request: 1 when the pixels are there, 0 when the file is no such picture. */
	public interface OnPictureListener {
		void onPicture(int request, int good);
	}

	private final Handler main = new Handler(Looper.getMainLooper());
	private final ExecutorService thread = Executors.newSingleThreadExecutor(work -> {
		Thread t = new Thread(work, "eifphone-pictures");
		t.setDaemon(true);
		t.setPriority(Thread.MIN_PRIORITY);
		return t;
	});
	private OnPictureListener listener;

	public EifPhonePictures(Context context) {
		super(context);
	}

	public void setOnPictureListener(OnPictureListener l) {
		listener = l;
	}

	/** `wire' is lines: request, the memory's address, width, height, path. */
	public void read(String wire) {
		final String[] f = wire.split("\n", 5);
		final int request = Integer.parseInt(f[0]);
		thread.execute(() -> {
			int good = 0;
			try {
				good = pixels(Long.parseLong(f[1]), Integer.parseInt(f[2]), Integer.parseInt(f[3]), f[4]) ? 1 : 0;
			} catch (RuntimeException | OutOfMemoryError x) {
				good = 0;
			}
			final int told = good;
			main.post(() -> {
				if (listener != null) listener.onPicture(request, told);
			});
		});
	}

	private static boolean pixels(long address, int width, int height, String path) {
		BitmapFactory.Options size = new BitmapFactory.Options();
		size.inJustDecodeBounds = true;
		BitmapFactory.decodeFile(path, size);
		// The size is looked at first: a file from outside never decides how much is written.
		if (size.outWidth != width || size.outHeight != height) return false;
		BitmapFactory.Options how = new BitmapFactory.Options();
		how.inScaled = false;
		how.inPreferredConfig = Bitmap.Config.ARGB_8888;
		Bitmap picture = BitmapFactory.decodeFile(path, how);
		if (picture == null) return false;
		try {
			if (picture.getConfig() != Bitmap.Config.ARGB_8888 || picture.getWidth() != width
				|| picture.getHeight() != height || picture.getRowBytes() != width * 4) return false;
			ByteBuffer memory = EifPhoneControlsActivity.memory(address, width * height * 4);
			if (memory == null) return false;
			picture.copyPixelsToBuffer(memory);
			return true;
		} finally {
			picture.recycle();
		}
	}
}
