#!/bin/sh

pause() {
  if [ "$GITHUB_ACTIONS" != "true" ]; then
    read -rsn 1 -p "Press any key to continue. . ." _
  fi
  echo ""
  
  exit
}

echo Making local haxelib and setting it up...
mkdir ~/haxelib && haxelib setup ~/haxelib

echo Installing dependencies...
echo This might take a few moments depending on your internet speed.
haxelib install lime 8.3.2
haxelib install openfl 9.5.2
haxelib install flixel 6.2.1 --skip-dependencies
haxelib install flixel-addons 4.0.1 --skip-dependencies
haxelib install hscript-iris 1.1.3
haxelib install tjson 1.4.0
haxelib install hxdiscord_rpc 1.3.0
haxelib install hxvlc 2.3.2 --skip-dependencies
haxelib git flxanimate https://github.com/Dot-Stuff/flxanimate 0188d47c982913eb10fad7bd75f062ddfc680f4b
haxelib git linc_luajit https://github.com/superpowers04/linc_luajit daf0664aee99aa8b8d6bdd1eda993a1c3a399067
haxelib git android-manager https://github.com/BrenninhoTools/android-manager 5986cd6e747e8f9052e55b38adf92eb8cafd8e88
pause
