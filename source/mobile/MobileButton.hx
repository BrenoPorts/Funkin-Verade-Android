package mobile;

#if mobile
import flixel.FlxSprite;
import flixel.FlxState;

class MobileButton extends FlxSprite
{
	public var owner:FlxState;
	public var key:String;

	public function new(asset:String, prefix:String, key:String, size:Float)
	{
		super();
		this.key = key;

		frames = Paths.getSparrowAtlas('mobile/$asset');
		animation.addByNames('idle', [prefix + '0000'], 24, false);
		animation.addByPrefix('press', prefix, 24, false);
		animation.play('idle');

		setGraphicSize(Std.int(frameWidth * size));
		updateHitbox();
		scrollFactor.set();
		antialiasing = ClientPrefs.data.antialiasing;

		MobileInput.addBlocker(this);
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (owner == MobileInput.topState() && visible && alive && TouchUtil.justTouched(this))
		{
			animation.play('press', true);
			MobileInput.inject(key);
		}

		if (animation.name == 'press' && animation.finished)
			animation.play('idle');
	}

	override function destroy():Void
	{
		MobileInput.removeBlocker(this);
		owner = null;
		super.destroy();
	}
}
#end
