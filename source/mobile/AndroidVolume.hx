package mobile;

#if android
import flixel.FlxG;
import lime.system.JNI;

class AndroidVolume
{
	static var pollMethod:Dynamic;
	static var volumeMethod:Dynamic;

	public static function init():Void
	{
		if (pollMethod != null)
			return;

		pollMethod = JNI.createStaticMethod('funkin/verade/VolumeManager', 'poll', '()I');
		volumeMethod = JNI.createStaticMethod('funkin/verade/VolumeManager', 'getVolume', '()F');

		FlxG.sound.volume = 1;
		FlxG.sound.muted = false;
		ClientPrefs.toggleVolumeKeys(false);

		FlxG.signals.postUpdate.add(update);
	}

	static function update():Void
	{
		var direction:Int = pollMethod();
		if (direction == 0)
			return;

		var tray = FlxG.game.soundTray;
		if (tray == null)
			return;

		var volume:Float = volumeMethod();
		tray.showAnim(volume, tray.silent ? null : (direction > 0 ? tray.volumeUpSound : tray.volumeDownSound));
	}
}
#end
