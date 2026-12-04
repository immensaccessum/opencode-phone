# opencode-phone

OpenCode на самом телефоне: агент в Termux, экран — приложение OpenCode. Приложение не умеет пару с `localhost`, поэтому скрипт поднимает туннель OpenTunnel до этого же Termux. Порт в локальной сети не открывается.

В окне Termux с [F-Droid](https://f-droid.org/packages/com.termux/), не через отладку:

```bash
pkg update -y && pkg install -y curl ca-certificates && curl -fsSL https://raw.githubusercontent.com/immensaccessum/opencode-phone/main/termux-opencode.sh | bash
```

Дальше два нажатия. «Разрешить» на доступ к файлам, затем в приложении «Создать пару» один раз. Повторное нажатие сжигает одноразовый код. Если приложения ещё нет, скрипт откроет его страницу в Play — поставь и запусти `opencode-phone` ещё раз.

После перезагрузки телефона сервер гаснет, пара остаётся. В Termux:

```bash
opencode-phone
```

Эта команда снова поднимает сервер и открывает приложение. Новую пару она не создаёт.

Бинарник OpenCode берётся из сообщества [bd-loser/opencode-bionic](https://github.com/bd-loser/opencode-bionic). Официальной сборки агента под Android нет.
