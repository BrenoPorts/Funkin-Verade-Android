package backend;

class MusicBeatSubstate extends flixel.FlxSubState
{
	private var curSection:Int = 0;
	private var stepsToDo:Int = 0;

	private var lastBeat:Float = 0;
	private var lastStep:Float = 0;

	private var curStep:Int = 0;
	private var curBeat:Int = 0;

	private var curDecStep:Float = 0;
	private var curDecBeat:Float = 0;
	private var controls(get, never):Controls;

	inline function get_controls():Controls
		return Controls.instance;

	#if mobile
	public var hitbox:mobile.Hitbox;
	public var backButton:mobile.MobileButton;
	public var pauseButton:mobile.MobileButton;
	public var mobileCamera:FlxCamera;

	function getMobileCamera():FlxCamera
	{
		if (mobileCamera == null || !FlxG.cameras.list.contains(mobileCamera))
			mobileCamera = mobile.MobileControls.createCamera();
		return mobileCamera;
	}
	#end

	public function addMobileMenu(withBackButton:Bool = true):Void
	{
		#if mobile
		mobile.MobileInput.addSwipeState(this);
		if (withBackButton)
			addBackButton();
		#end
	}

	public function addBackButton():Void
	{
		#if mobile
		backButton = mobile.MobileControls.createBackButton(this, getMobileCamera());
		add(backButton);
		#end
	}

	public function addPauseButton():Void
	{
		#if mobile
		pauseButton = mobile.MobileControls.createPauseButton(this, getMobileCamera());
		add(pauseButton);
		#end
	}

	public function addHitbox():Void
	{
		#if mobile
		hitbox = mobile.MobileControls.createHitbox(this, getMobileCamera());
		add(hitbox);
		#end
	}

	public function setMobileControlsVisible(value:Bool):Void
	{
		#if mobile
		if (mobileCamera != null)
			mobileCamera.visible = value;
		#end
	}

	public function touchList(items:Array<Dynamic>, selected:Int, change:Int->Void):Void
	{
		#if mobile
		mobile.MobileControls.handleList(this, cast items, selected, change);
		#end
	}

	public function touchOptionList(labels:Array<Dynamic>, extras:Array<Dynamic>, selected:Int, change:Int->Void, isToggle:Bool):Void
	{
		#if mobile
		mobile.MobileControls.handleOptionList(this, cast labels, cast extras, selected, change, isToggle);
		#end
	}

	public function touchTap(?object:flixel.FlxBasic, key:String):Bool
	{
		#if mobile
		return mobile.MobileControls.handleTap(this, object, key);
		#else
		return false;
		#end
	}

	override function destroy()
	{
		#if mobile
		mobile.MobileInput.removeSwipeState(this);
		mobile.MobileControls.destroyCamera(mobileCamera);
		mobileCamera = null;
		hitbox = null;
		backButton = null;
		pauseButton = null;
		#end
		super.destroy();
	}

	override function update(elapsed:Float)
	{
		final oldStep:Int = curStep;

		updateCurStep();
		updateBeat();

		if (oldStep != curStep)
		{
			if (curStep > 0) stepHit();

			if (PlayState.SONG != null)
			{
				if (oldStep < curStep)
					updateSection();
				else
					rollbackSection();
			}
		}

		super.update(elapsed);
	}

	private function updateSection():Void
	{
		if(stepsToDo < 1) stepsToDo = Math.round(getBeatsOnSection() * 4);
		while(curStep >= stepsToDo)
		{
			curSection++;
			var beats:Float = getBeatsOnSection();
			stepsToDo += Math.round(beats * 4);
			sectionHit();
		}
	}

	private function rollbackSection():Void
	{
		if(curStep < 0) return;

		var lastSection:Int = curSection;
		curSection = 0;
		stepsToDo = 0;
		for (i in 0...PlayState.SONG.notes.length)
		{
			if (PlayState.SONG.notes[i] != null)
			{
				stepsToDo += Math.round(getBeatsOnSection() * 4);
				if(stepsToDo > curStep) break;
				
				curSection++;
			}
		}

		if(curSection > lastSection) sectionHit();
	}

	private function updateBeat():Void
	{
		curBeat = Math.floor(curStep / 4);
		curDecBeat = curDecStep/4;
	}

	private function updateCurStep():Void
	{
		var lastChange = Conductor.getBPMFromSeconds(Conductor.songPosition);

		var shit = ((Conductor.songPosition - ClientPrefs.data.noteOffset) - lastChange.songTime) / lastChange.stepCrochet;
		curDecStep = lastChange.stepTime + shit;
		curStep = lastChange.stepTime + Math.floor(shit);
	}

	public function stepHit():Void
	{
		if (curStep % 4 == 0)
			beatHit();
	}

	public function beatHit():Void
	{
		//do literally nothing dumbass
	}
	
	public function sectionHit():Void
	{
		//yep, you guessed it, nothing again, dumbass
	}
	
	function getBeatsOnSection()
	{
		var val:Null<Float> = 4;
		if(PlayState.SONG != null && PlayState.SONG.notes[curSection] != null) val = PlayState.SONG.notes[curSection].sectionBeats;
		return val == null ? 4 : val;
	}
}
