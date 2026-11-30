package mobile;

#if android
import flixel.FlxState;
import flixel.util.typeLimit.NextState;
import haxe.io.Path;
import openfl.utils.Assets as OpenFlAssets;

class CopyState extends FlxState
{
	static inline var FRAME_BUDGET:Float = 0.014;
	static inline var BAR_WIDTH:Int = 900;
	static inline var BAR_HEIGHT:Int = 24;

	var nextState:NextState;
	var files:Array<String> = [];
	var index:Int = 0;
	var failed:Int = 0;
	var finished:Bool = false;
	var createdDirs:Map<String, Bool> = new Map<String, Bool>();

	var bar:FlxSprite;
	var label:FlxText;

	public function new(nextState:NextState)
	{
		super();
		this.nextState = nextState;
	}

	override function create()
	{
		super.create();

		for (id in OpenFlAssets.list())
			if (id.startsWith('assets/') && !files.contains(id))
				files.push(id);

		var barBG:FlxSprite = new FlxSprite().makeGraphic(BAR_WIDTH + 8, BAR_HEIGHT + 8, FlxColor.WHITE);
		barBG.screenCenter();
		barBG.y += 60;
		add(barBG);

		var barFill:FlxSprite = new FlxSprite(barBG.x + 4, barBG.y + 4).makeGraphic(BAR_WIDTH, BAR_HEIGHT, FlxColor.BLACK);
		add(barFill);

		bar = new FlxSprite(barFill.x, barFill.y).makeGraphic(1, BAR_HEIGHT, 0xFFFFC857);
		bar.origin.set();
		bar.scale.x = 0;
		add(bar);

		label = new FlxText(0, barBG.y - 90, FlxG.width, '', 32);
		label.setFormat(null, 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		add(label);

		updateLabel();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (finished)
			return;

		var start:Float = Sys.time();
		while (index < files.length)
		{
			copyFile(files[index]);
			index++;
			if (Sys.time() - start >= FRAME_BUDGET)
				break;
		}

		updateLabel();

		if (index >= files.length)
		{
			finished = true;
			StorageUtil.markCopied();
			Language.reloadPhrases();
			FlxG.switchState(nextState);
		}
	}

	function copyFile(id:String):Void
	{
		try
		{
			var directory:String = Path.directory(id);
			if (directory.length > 0 && !createdDirs.exists(directory))
			{
				if (!FileSystem.exists(directory))
					FileSystem.createDirectory(directory);
				createdDirs.set(directory, true);
			}

			var bytes = OpenFlAssets.getBytes(id);
			if (bytes != null)
				File.saveBytes(id, bytes);
			else
				failed++;
		}
		catch (e:Dynamic)
		{
			failed++;
		}
	}

	function updateLabel():Void
	{
		var progress:Float = files.length > 0 ? index / files.length : 1;
		bar.scale.x = BAR_WIDTH * progress;
		label.text = 'Preparando os arquivos do jogo...\n${index}/${files.length} (${Math.floor(progress * 100)}%)';
	}

	override function destroy()
	{
		files = null;
		createdDirs = null;
		nextState = null;
		super.destroy();
	}
}
#end
