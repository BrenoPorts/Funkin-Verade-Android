package options;

class MobileSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Configurações Mobile';
		rpcTitle = 'Mobile Settings Menu';

		var option:Option = new Option('Hitbox Invisível',
			'Se ativado, a hitbox não vai aparecer quando você tocar na tela.',
			'invisibleHitbox',
			BOOL);
		addOption(option);

		var option:Option = new Option('Botão de Pause Invisível',
			'Se ativado, o botão de pause fica invisível, mas continua funcionando.',
			'invisiblePauseButton',
			BOOL);
		addOption(option);

		super();
	}
}
