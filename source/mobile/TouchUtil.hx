package mobile;

#if mobile
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxRect;
import flixel.input.touch.FlxTouch;
import flixel.math.FlxPoint;

enum SwipeDirection
{
	UP;
	DOWN;
	LEFT;
	RIGHT;
}

class TouchUtil
{
	public static var tapDistance:Float = 40;
	public static var tapPadding:Float = 24;

	public static var lastTapOffsetX(default, null):Float = 0;

	static var point:FlxPoint = FlxPoint.get();
	static var rect:FlxRect = FlxRect.get();
	static var lastOffsetX:Float = 0;

	public static var verticalStep:Float = 70;
	public static var horizontalStep:Float = 110;

	static var anchors:Map<Int, FlxPoint> = new Map<Int, FlxPoint>();
	static var steps:Array<SwipeDirection> = [];
	static var dragged:Array<Int> = [];

	public static function updateDrags():Void
	{
		steps.resize(0);

		var active:Array<Int> = [];
		for (touch in FlxG.touches.list)
		{
			var id:Int = touch.touchPointID;
			if (!touch.pressed && !touch.justReleased)
				continue;
			active.push(id);

			var anchor:FlxPoint = anchors.get(id);
			if (anchor == null || touch.justPressed)
			{
				if (anchor != null)
					anchor.put();
				anchors.set(id, FlxPoint.get(touch.viewX, touch.viewY));
				dragged.remove(id);
				continue;
			}

			var dx:Float = touch.viewX - anchor.x;
			var dy:Float = touch.viewY - anchor.y;

			if (Math.abs(dy) >= Math.abs(dx))
			{
				while (Math.abs(dy) >= verticalStep)
				{
					var sign:Int = dy < 0 ? -1 : 1;
					steps.push(sign < 0 ? UP : DOWN);
					if (!dragged.contains(id))
						dragged.push(id);
					anchor.y += sign * verticalStep;
					dy -= sign * verticalStep;
				}
			}
			else
			{
				while (Math.abs(dx) >= horizontalStep)
				{
					var sign:Int = dx < 0 ? -1 : 1;
					steps.push(sign < 0 ? LEFT : RIGHT);
					if (!dragged.contains(id))
						dragged.push(id);
					anchor.x += sign * horizontalStep;
					dx -= sign * horizontalStep;
				}
			}
		}

		for (id in [for (key in anchors.keys()) key])
		{
			if (!active.contains(id))
			{
				anchors.get(id).put();
				anchors.remove(id);
				dragged.remove(id);
			}
		}
	}

	public static function swipe(direction:SwipeDirection):Bool
	{
		return steps.contains(direction);
	}

	static function isTap(touch:FlxTouch):Bool
	{
		if (!touch.justReleased || dragged.contains(touch.touchPointID) || MobileInput.isBlocked(touch))
			return false;
		var dx:Float = touch.viewX - touch.justPressedPosition.x;
		var dy:Float = touch.viewY - touch.justPressedPosition.y;
		return Math.sqrt(dx * dx + dy * dy) <= tapDistance;
	}

	public static function tapped(?object:FlxBasic, ?camera:FlxCamera):Bool
	{
		for (touch in FlxG.touches.list)
		{
			if (!isTap(touch))
				continue;
			if (object == null)
				return true;
			if (distanceTo(touch, object, getCamera(object, camera)) <= tapPadding)
				return true;
		}
		return false;
	}

	static function distanceTo(touch:FlxTouch, object:FlxBasic, camera:FlxCamera):Float
	{
		if (!(object is FlxObject))
			return touch.overlaps(object, camera) ? 0 : Math.POSITIVE_INFINITY;

		var target:FlxObject = cast object;
		touch.getWorldPosition(camera, point);
		var px:Float = point.x - camera.scroll.x;
		var py:Float = point.y - camera.scroll.y;

		var left:Float;
		var top:Float;
		var right:Float;
		var bottom:Float;
		if ((object is FlxSprite) && !(object is FlxSpriteGroup) && (cast object : FlxSprite).frameWidth > 0)
		{
			(cast object : FlxSprite).getScreenBounds(rect, camera);
			left = rect.left;
			top = rect.top;
			right = rect.right;
			bottom = rect.bottom;
		}
		else
		{
			target.getScreenPosition(point, camera);
			left = point.x;
			top = point.y;
			right = left + target.width;
			bottom = top + target.height;
		}
		lastOffsetX = px - (left + right) / 2;

		var dx:Float = Math.max(Math.max(left - px, 0), px - right);
		var dy:Float = Math.max(Math.max(top - py, 0), py - bottom);
		if (dx == 0 && dy == 0)
		{
			var cx:Float = (left + right) / 2 - px;
			var cy:Float = (top + bottom) / 2 - py;
			return -1 / (1 + Math.sqrt(cx * cx + cy * cy));
		}
		return Math.sqrt(dx * dx + dy * dy);
	}

	public static function justTouched(object:FlxBasic, ?camera:FlxCamera):Bool
	{
		for (touch in FlxG.touches.list)
			if (touch.justPressed && touch.overlaps(object, getCamera(object, camera)))
				return true;
		return false;
	}

	public static function tappedIndex(objects:Array<FlxBasic>, ?camera:FlxCamera):Int
	{
		for (touch in FlxG.touches.list)
		{
			if (!isTap(touch))
				continue;

			var best:Int = -1;
			var bestDistance:Float = tapPadding;
			for (i in 0...objects.length)
			{
				var object:FlxBasic = objects[i];
				if (object == null || !object.exists || !object.visible)
					continue;
				if ((object is FlxSprite) && (cast object : FlxSprite).alpha <= 0)
					continue;
				var distance:Float = distanceTo(touch, object, getCamera(object, camera));
				if (distance <= bestDistance)
				{
					bestDistance = distance;
					best = i;
					lastTapOffsetX = lastOffsetX;
				}
			}
			if (best != -1)
				return best;
		}
		return -1;
	}

	static function getCamera(object:FlxBasic, ?fallback:FlxCamera):FlxCamera
	{
		@:privateAccess var own:Array<FlxCamera> = object._cameras;
		if (own != null && own.length > 0)
			return own[0];
		if (fallback != null)
			return fallback;
		var cameras:Array<FlxCamera> = object.getCameras();
		return cameras != null && cameras.length > 0 ? cameras[0] : FlxG.camera;
	}

	public static function getStateCamera(state:flixel.FlxState):FlxCamera
	{
		var cameras:Array<FlxCamera> = state.getCameras();
		return cameras != null && cameras.length > 0 ? cameras[0] : FlxG.camera;
	}
}
#end
