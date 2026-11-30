package mobile;

#if android
import androidmanager.content.Context;
import haxe.io.Path;
import lime.system.System;
import sys.FileSystem;
import sys.io.File;

class StorageUtil
{
	static inline var MARKER:String = '.assets_stamp';
	static final STAMP:String = BuildStamp.get();

	public static function getStoragePath():String
	{
		var path:Null<String> = null;
		try
		{
			path = Context.getExternalFilesDir();
			if (path == null || path.length == 0)
				path = Context.getFilesDir();
		}
		catch (e:Dynamic) {}
		if (path == null || path.length == 0)
			path = System.applicationStorageDirectory;
		path = Path.addTrailingSlash(path);
		if (!FileSystem.exists(path))
			FileSystem.createDirectory(path);
		return path;
	}

	public static function needsCopy():Bool
	{
		try
		{
			return !FileSystem.exists(MARKER) || File.getContent(MARKER) != STAMP;
		}
		catch (e:Dynamic)
		{
			return true;
		}
	}

	public static function markCopied():Void
	{
		try
		{
			File.saveContent(MARKER, STAMP);
		}
		catch (e:Dynamic) {}
	}
}
#end
