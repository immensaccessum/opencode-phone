# opencode-phone

OpenCode на самом телефоне: агент в Termux, экран — приложение OpenCode. Сервер слушает только `127.0.0.1`.

В Termux с [F-Droid](https://f-droid.org/packages/com.termux/):

```bash
curl -fsSL https://raw.githubusercontent.com/immensaccessum/opencode-phone/main/termux-opencode.sh | bash
```

Дальше нажми «Разрешить» на доступ к файлам. Если приложения ещё нет, скрипт откроет его страницу в Play — поставь и запусти `opencode-phone` ещё раз.

Бинарник OpenCode берётся из сообщества [bd-loser/opencode-bionic](https://github.com/bd-loser/opencode-bionic). Официальной сборки агента под Android нет.
