package mobile;

#if android
import flixel.FlxG;
import lime.system.JNI;

class AndroidVolume
{
	static inline var CHECK_INTERVAL:Float = 0.1;

	static var pollMethod:Dynamic;
	static var volumeMethod:Dynamic;
	static var lastVolume:Float = -1;
	static var timer:Float = 0;

	public static function init():Void
	{
		if (pollMethod != null)
			return;

		pollMethod = JNI.createStaticMethod('funkin/verade/VolumeManager', 'poll', '()I');
		volumeMethod = JNI.createStaticMethod('funkin/verade/VolumeManager', 'getVolume', '()F');

		FlxG.sound.volume = 1;
		FlxG.sound.muted = false;
		ClientPrefs.toggleVolumeKeys(false);

		lastVolume = readVolume();
		FlxG.signals.postUpdate.add(update);
	}

	static function readVolume():Float
	{
		try
		{
			return volumeMethod();
		}
		catch (e:Dynamic)
		{
			return lastVolume;
		}
	}

	static function update():Void
	{
		var direction:Int = 0;
		try
		{
			direction = pollMethod();
		}
		catch (e:Dynamic) {}

		timer += FlxG.elapsed;
		if (direction == 0 && timer < CHECK_INTERVAL)
			return;
		timer = 0;

		var volume:Float = readVolume();
		if (direction == 0 && volume != lastVolume && lastVolume >= 0)
			direction = volume > lastVolume ? 1 : -1;
		lastVolume = volume;

		if (direction != 0)
			showTray(volume, direction > 0);
	}

	static function showTray(volume:Float, up:Bool):Void
	{
		var tray = FlxG.game.soundTray;
		if (tray == null)
			return;

		tray.visible = true;
		tray.active = true;
		tray.showAnim(volume, tray.silent ? null : (up ? tray.volumeUpSound : tray.volumeDownSound));
	}
}
#end
