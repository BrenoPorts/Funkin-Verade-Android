package backend;

import flixel.FlxSubState;
import flixel.FlxState;
import backend.PsychCamera;

class MusicBeatState extends flixel.addons.transition.FlxTransitionableState
{
	private var curSection:Int = 0;
	private var stepsToDo:Int = 0;

	private var curStep:Int = 0;
	private var curBeat:Int = 0;

	private var curDecStep:Float = 0;
	private var curDecBeat:Float = 0;
	public var controls(get, never):Controls;
	private function get_controls()
	{
		return Controls.instance;
	}

	var _psychCameraInitialized:Bool = false;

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

	override function openSubState(subState:flixel.FlxSubState)
	{
		setMobileControlsVisible(false);
		super.openSubState(subState);
	}

	override function closeSubState()
	{
		super.closeSubState();
		setMobileControlsVisible(true);
	}

	public var variables:Map<String, Dynamic> = new Map<String, Dynamic>();
	public static function getVariables()
		return getState().variables;

	/**
	 * Set this to a class path, if you want to use a custom trans substate instead of the flixel ones
	 */
	public static var customTransClass:String = "";

	override function create()
	{
		#if MODS_ALLOWED Mods.updatedOnState = false; #end
		#if ACHIEVEMENTS_ALLOWED
		@:privateAccess if (Achievements.achievementsUnlocked.length == (Achievements._originalLength - 1))
			Achievements.unlock('walktrough');
		#end

		if (!_psychCameraInitialized) initPsychCamera();
		super.create();
	}

	public function initPsychCamera():PsychCamera
	{
		var camera = new PsychCamera();
		FlxG.cameras.reset(camera);
		FlxG.cameras.setDefaultDrawTarget(camera, true);
		_psychCameraInitialized = true;
		//trace('initialized psych camera ' + Sys.cpuTime());
		return camera;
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
		
		stagesFunc(function(stage:BaseStage) stage.update(elapsed));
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

	override function finishTransOut()
	{
		transOutFinished = true;
		if (_onExit != null) _onExit();
	}

	override function transitionIn()
	{
		final cls:Class<FlxSubState> = cast Type.resolveClass(customTransClass);
		if (cls == null && hasTransIn) // Uses the TILE or FADE transition (base FlxTransitionableState transitions)
		{
			super.transitionIn();
			return;
		}

		if (FlxTransitionableState.skipNextTransIn)
		{
			FlxTransitionableState.skipNextTransIn = false;
			finishTransIn();
			return;
		}

		if (transIn == null)
		{
			finishTransIn();
			return;
		}

		final trans:FlxSubState = Type.createInstance(cls, [transIn, true]);
		trans.closeCallback = finishTransIn;
		openSubState(trans);
	}
	
	override function transitionOut(?OnExit:Void->Void)
	{
		final cls:Class<FlxSubState> = cast Type.resolveClass(customTransClass);
		if (cls == null && hasTransOut) // Uses the TILE or FADE transition (base FlxTransitionableState transitions)
		{
			super.transitionOut(OnExit);
			return;
		}
		_onExit = OnExit;

		if (transOut == null)
		{
			finishTransOut();
			return;
		}

		final trans:FlxSubState = Type.createInstance(cls, [transOut, false]);
		trans.closeCallback = finishTransOut;
		openSubState(trans);
	}

	override function startOutro(onOutroComplete:() -> Void)
	{
		if (_exiting) return;

		_exiting = true;
		transitionOut(onOutroComplete);
			
		if (FlxTransitionableState.skipNextTransOut)
		{
			FlxTransitionableState.skipNextTransOut = false;
			finishTransOut();
		}
	}

	public static function getState():MusicBeatState {
		return cast (FlxG.state, MusicBeatState);
	}

	public function stepHit():Void
	{
		stagesFunc(function(stage:BaseStage) {
			stage.curStep = curStep;
			stage.curDecStep = curDecStep;
			stage.stepHit();
		});

		if (curStep % 4 == 0)
			beatHit();
	}

	public var stages:Array<BaseStage> = [];
	public function beatHit():Void
	{
		//trace('Beat: ' + curBeat);
		stagesFunc(function(stage:BaseStage) {
			stage.curBeat = curBeat;
			stage.curDecBeat = curDecBeat;
			stage.beatHit();
		});
	}

	public function sectionHit():Void
	{
		//trace('Section: ' + curSection + ', Beat: ' + curBeat + ', Step: ' + curStep);
		stagesFunc(function(stage:BaseStage) {
			stage.curSection = curSection;
			stage.sectionHit();
		});
	}

	function stagesFunc(func:BaseStage->Void)
	{
		for (stage in stages)
			if(stage != null && stage.exists && stage.active)
				func(stage);
	}

	function getBeatsOnSection()
	{
		var val:Null<Float> = 4;
		if(PlayState.SONG != null && PlayState.SONG.notes[curSection] != null) val = PlayState.SONG.notes[curSection].sectionBeats;
		return val == null ? 4 : val;
	}
}
