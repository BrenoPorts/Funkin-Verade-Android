package mobile;

#if mobile
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxState;
import flixel.util.FlxColor;

class MobileControls
{
	static inline var MARGIN:Int = 20;

	static var mobileCameras:Array<FlxCamera> = [];

	public static function createCamera():FlxCamera
	{
		var camera:FlxCamera = new FlxCamera();
		camera.bgColor = FlxColor.TRANSPARENT;
		FlxG.cameras.add(camera, false);
		mobileCameras.push(camera);
		return camera;
	}

	public static function topGameCamera():FlxCamera
	{
		var i:Int = FlxG.cameras.list.length - 1;
		while (i > 0 && mobileCameras.contains(FlxG.cameras.list[i]))
			i--;
		return FlxG.cameras.list[i];
	}

	public static function destroyCamera(camera:FlxCamera):Void
	{
		mobileCameras.remove(camera);
		if (camera != null && FlxG.cameras.list.contains(camera))
			FlxG.cameras.remove(camera);
	}

	public static function createBackButton(owner:FlxState, camera:FlxCamera):MobileButton
	{
		var button:MobileButton = new MobileButton('backButton', 'back', 'back', 0.7);
		button.owner = owner;
		button.setPosition(FlxG.width - button.width - MARGIN, FlxG.height - button.height - MARGIN);
		button.cameras = [camera];
		return button;
	}

	public static function createPauseButton(owner:FlxState, camera:FlxCamera):MobileButton
	{
		var button:MobileButton = new MobileButton('pauseButton', 'pause', 'pause', 0.9);
		button.owner = owner;
		button.setPosition(FlxG.width - button.width - MARGIN, MARGIN);
		button.alpha = ClientPrefs.data.invisiblePauseButton ? 0 : 1;
		button.cameras = [camera];
		return button;
	}

	public static function createHitbox(owner:FlxState, camera:FlxCamera):Hitbox
	{
		var hitbox:Hitbox = new Hitbox(owner);
		hitbox.forEach(function(button:TouchButton) button.cameras = [camera]);
		return hitbox;
	}

	public static function handleList(owner:FlxState, items:Array<FlxBasic>, selected:Int, change:Int->Void):Void
	{
		if (owner != MobileInput.topState())
			return;

		var index:Int = TouchUtil.tappedIndex(items, TouchUtil.getStateCamera(owner));
		if (index == -1)
			return;

		if (index == selected)
			MobileInput.inject('accept');
		else
			change(index - selected);
	}

	public static function handleOptionList(owner:FlxState, labels:Array<FlxBasic>, extras:Array<FlxBasic>, selected:Int, change:Int->Void, isToggle:Bool):Void
	{
		if (owner != MobileInput.topState())
			return;

		var items:Array<FlxBasic> = [];
		var indices:Array<Int> = [];
		for (i in 0...labels.length)
		{
			items.push(labels[i]);
			indices.push(i);
		}
		for (extra in extras)
		{
			if (extra == null)
				continue;
			items.push(extra);
			indices.push(extra.ID);
		}

		var hit:Int = TouchUtil.tappedIndex(items, TouchUtil.getStateCamera(owner));
		if (hit == -1)
			return;

		var index:Int = indices[hit];
		if (index != selected)
			change(index - selected);
		else if (isToggle)
			MobileInput.inject('accept');
		else
			MobileInput.inject(TouchUtil.lastTapOffsetX < 0 ? 'ui_left' : 'ui_right');
	}

	public static function handleTap(owner:FlxState, ?object:FlxBasic, key:String):Bool
	{
		if (owner != MobileInput.topState() || !TouchUtil.tapped(object, TouchUtil.getStateCamera(owner)))
			return false;
		MobileInput.inject(key);
		return true;
	}
}
#end
