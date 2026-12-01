package funkin.verade;

import android.content.Context;
import android.media.AudioManager;
import android.view.KeyEvent;

public class VolumeManager {
	private static AudioManager audioManager;
	private static int pendingDirection = 0;

	private static AudioManager getManager(Context context) {
		if (audioManager == null) {
			Context source = context != null ? context : org.haxe.extension.Extension.mainContext;
			if (source != null) {
				audioManager = (AudioManager) source.getApplicationContext().getSystemService(Context.AUDIO_SERVICE);
			}
		}
		return audioManager;
	}

	public static boolean handleKeyEvent(Context context, KeyEvent event) {
		int keyCode = event.getKeyCode();
		int adjust;
		int direction;
		switch (keyCode) {
			case KeyEvent.KEYCODE_VOLUME_UP:
				adjust = AudioManager.ADJUST_RAISE;
				direction = 1;
				break;
			case KeyEvent.KEYCODE_VOLUME_DOWN:
				adjust = AudioManager.ADJUST_LOWER;
				direction = -1;
				break;
			case KeyEvent.KEYCODE_VOLUME_MUTE:
				adjust = AudioManager.ADJUST_TOGGLE_MUTE;
				direction = -1;
				break;
			default:
				return false;
		}

		if (event.getAction() == KeyEvent.ACTION_DOWN) {
			AudioManager manager = getManager(context);
			if (manager == null) {
				return false;
			}
			manager.adjustStreamVolume(AudioManager.STREAM_MUSIC, adjust, 0);
			synchronized (VolumeManager.class) {
				pendingDirection = direction;
			}
		}
		return true;
	}

	public static synchronized int poll() {
		int direction = pendingDirection;
		pendingDirection = 0;
		return direction;
	}

	public static float getVolume() {
		AudioManager manager = getManager(null);
		if (manager == null) {
			return 1.0f;
		}
		int max = manager.getStreamMaxVolume(AudioManager.STREAM_MUSIC);
		if (max <= 0) {
			return 0.0f;
		}
		return (float) manager.getStreamVolume(AudioManager.STREAM_MUSIC) / (float) max;
	}
}
