# English interface text

This copy of Ryubing uses English for its menus, buttons and messages. It lives in the source tree for development. The [Mac preview](../../../smash-couch/) has its own release files.

`Languages.json` lists the supported interface language, `en_US`. The eight JSON files in `Locales/` group strings by screen. Keep each existing ID and all numbered placeholders when editing the wording. The build checks that every entry has a translation for each listed language.

The [earlier multilingual resources](https://github.com/AOE-234/metal-backend/tree/62162b5/src/ryubing/assets) are in the project history. The language a game uses inside the emulator is a separate setting.
