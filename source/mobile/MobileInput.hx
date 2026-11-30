package mobile;

#if mobile
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.input.FlxInput.FlxInputState;
import flixel.input.touch.FlxTouch;
import mobile.TouchUtil.SwipeDirection;

class MobileInput
{
	static var buttons:Array<TouchButton> = [];
	static var blockers:Array<FlxSprite> = [];
	static var swipeStates:Array<FlxState> = [];
	static var injected:Map<String, Int> = new Map<String, Int>();
	static var frame:Int = 0;
	static var initialized:Bool = false;

	public static var currentFrame(get, never):Int;

	static inline function get_currentFrame():Int
		return frame;

	public static function init():Void
	{
		if (initialized)
			return;
		initialized = true;
		FlxG.signals.preUpdate.add(onPreUpdate);
	}

	static function onPreUpdate():Void
	{
		frame++;
		TouchUtil.updateDrags();
		var top:FlxState = topState();
		for (button in buttons)
			button.updateStatus(button.owner == top);
	}

	public static function register(button:TouchButton):Void
	{
		if (!buttons.contains(button))
			buttons.push(button);
	}

	public static function unregister(button:TouchButton):Void
	{
		buttons.remove(button);
	}

	public static function addBlocker(sprite:FlxSprite):Void
	{
		if (!blockers.contains(sprite))
			blockers.push(sprite);
	}

	public static function removeBlocker(sprite:FlxSprite):Void
	{
		blockers.remove(sprite);
	}

	public static function addSwipeState(state:FlxState):Void
	{
		if (!swipeStates.contains(state))
			swipeStates.push(state);
	}

	public static function removeSwipeState(state:FlxState):Void
	{
		swipeStates.remove(state);
	}

	public static function inject(key:String):Void
	{
		injected.set(key, frame + 1);
	}

	public static function isBlocked(touch:FlxTouch):Bool
	{
		for (blocker in blockers)
			if (blocker.exists && blocker.visible && touch.overlaps(blocker, blocker.getCameras()[0]))
				return true;
		return false;
	}

	public static function topState():FlxState
	{
		var state:FlxState = FlxG.state;
		while (state != null && state.subState != null)
			state = state.subState;
		return state;
	}

	static function swiped(key:String):Bool
	{
		return switch (key)
		{
			case 'ui_up': TouchUtil.swipe(SwipeDirection.DOWN);
			case 'ui_down': TouchUtil.swipe(SwipeDirection.UP);
			case 'ui_left': TouchUtil.swipe(SwipeDirection.RIGHT);
			case 'ui_right': TouchUtil.swipe(SwipeDirection.LEFT);
			default: false;
		}
	}

	public static function check(key:String, state:FlxInputState):Bool
	{
		var top:FlxState = topState();

		if (state == JUST_PRESSED || state == PRESSED)
		{
			#if android
			if (state == JUST_PRESSED && (key == 'back' || key == 'pause') && FlxG.android.justReleased.BACK)
				return true;
			#end

			if (injected.get(key) == frame)
				return true;

			if (swipeStates.contains(top) && swiped(key))
				return true;
		}

		for (button in buttons)
			if (button.owner == top && button.key == key && button.check(state))
				return true;
		return false;
	}

	public static function anyTouchJustPressed():Bool
	{
		for (touch in FlxG.touches.list)
			if (touch.justPressed && !isBlocked(touch))
				return true;
		return false;
	}

	public static function anyTouchPressed():Bool
	{
		for (touch in FlxG.touches.list)
			if (touch.pressed && !isBlocked(touch))
				return true;
		return false;
	}
}
#end
