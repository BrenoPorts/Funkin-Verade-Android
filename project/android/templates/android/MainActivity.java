package ::APP_PACKAGE::;

import android.view.KeyEvent;
import funkin.verade.VolumeManager;

public class MainActivity extends org.haxe.lime.GameActivity {
	@Override
	public boolean dispatchKeyEvent(KeyEvent event) {
		if (VolumeManager.handleKeyEvent(this, event)) {
			return true;
		}
		return super.dispatchKeyEvent(event);
	}
}
