package mobile;

class BuildStamp
{
	public static macro function get():haxe.macro.Expr
	{
		return macro $v{Std.string(Date.now().getTime())};
	}
}
