package options;

class MobileSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase('mobile_menu', 'Configurações Mobile');
		rpcTitle = 'Mobile Settings Menu';

		var option:Option = new Option('Opacidade da Hitbox',
			'O quão visível a hitbox fica quando você toca nela.',
			'hitboxAlpha',
			PERCENT);
		option.scrollSpeed = 1.6;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);

		var option:Option = new Option('Opacidade do Botão de Pause',
			'O quão visível o botão de pause fica durante a música.',
			'pauseButtonAlpha',
			PERCENT);
		option.scrollSpeed = 1.6;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);

		super();
	}
}
