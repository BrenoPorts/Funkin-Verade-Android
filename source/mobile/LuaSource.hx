package mobile;

#if (mobile && LUA_ALLOWED)
@:keep
@:build(mobile.NativeBuild.addFiles('project/lua51/src', 'c', 'verade_lua51'))
class LuaSource
{
	public static function init():Void {}
}
#end
