package io.github.simple_eiffel.eifphone;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.view.View;

/**
 * A sound wave: a bar for each loudness added, the newest at the right, running to the left.
 * Apps use PHONE_WAVE and never edit this.
 */
public class EifPhoneWave extends View {
	private static final int MOST = 256;

	private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
	private final int[] levels = new int[MOST];
	private int next;
	private final float density;

	public EifPhoneWave(Context context) {
		super(context);
		density = context.getResources().getDisplayMetrics().density;
		paint.setStrokeCap(Paint.Cap.ROUND);
		paint.setStrokeWidth(4 * density);
		paint.setColor(0xFF8AB4F8);
	}

	/** One more bar, 0 (a dot) to 100 (the full height). */
	public void addLevel(int level) {
		levels[next] = Math.max(0, Math.min(100, level));
		next = (next + 1) % MOST;
		invalidate();
	}

	/** Every bar a dot again. */
	public void clearLevels() {
		java.util.Arrays.fill(levels, 0);
		invalidate();
	}

	public void setTint(int color) {
		paint.setColor(color);
		invalidate();
	}

	@Override protected void onMeasure(int widthSpec, int heightSpec) {
		setMeasuredDimension(resolveSize(Math.round(120 * density), widthSpec), resolveSize(Math.round(40 * density), heightSpec));
	}

	@Override protected void onDraw(Canvas canvas) {
		float step = 7 * density;
		float middle = getHeight() / 2f;
		float most = Math.max(0, middle - 3 * density);
		int i = 1;
		for (float x = getWidth() - step; x > step / 2 && i <= MOST; x -= step) {
			float half = Math.max(0.5f, most * levels[(next - i + MOST) % MOST] / 100f);
			canvas.drawLine(x, middle - half, x, middle + half, paint);
			i++;
		}
	}
}
