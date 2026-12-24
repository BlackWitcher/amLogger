# Скрипты amLogger

## `build-examples.ps1`

Сборка примеров с ключами `-Fpc`, `-Wsl`, `-Delphi`, `-All`:

- `-Fpc` — FPC 3.2.2 Windows `x86_64-win64`, `examples/ConsoleDemo/ConsoleDemo.lpr`;
- `-Wsl` — FPC 3.2.2 в WSL Ubuntu 22.04 (`x86_64-linux`), `examples/ConsoleDemo/ConsoleDemo.lpr`;
- `-Delphi` — Delphi Studio 37.0 `dcc32`/`dcc64`, `examples/ConsoleDemo/ConsoleDemo.dpr` и `examples/VclDemo/VclDemo.dpr`;
- `-All` — все четыре конфигурации (режим по умолчанию без ключей).

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-examples.ps1 -All
```

Результаты: `build/examples/fpcwin`, `build/examples/fpclinux`, `build/examples/d32`, `build/examples/d64`.
Код возврата `0` — все конфигурации собраны; `1` — есть ошибки сборки или любые сообщения компилятора
(`Error`/`Fatal`/`Warning`/`Hint`/`Note` и итоговые `warning(s) issued`/`note(s) issued`/`hint(s) issued`).

## `build-packages.ps1`

Сборка пакетов установки компонента в IDE с проверкой отсутствия диагностик:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-packages.ps1 -All
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-packages.ps1 -Delphi
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-packages.ps1 -Lazarus
```

- Delphi: `packages\Delphi\dclAmLogger.dpk` собирается `dcc32` (Win32) и `dcc64` (Win64), результат — `dclAmLogger.bpl`;
- Lazarus: `packages\Lazarus\amLoggerPkg.lpk` собирается `lazbuild`, результат — `amLogger.ppu`;
- результаты размещаются в `build\packages\delphi32`, `build\packages\delphi64`, `build\packages\lazarus`;
- ошибкой считаются любые сообщения `Error`/`Fatal`/`Warning`/`Hint`/`Note` по исходникам; служебные строки запуска `lazbuild`/`lazarus` и чтения `fpc.cfg` (`(11030)`/`(11031)`) отфильтровываются.

## Пути к инструментам

В публикуемых скриптах нет привязки к конкретным каталогам установки. В `scripts/tools.ps1` используются заглушки `<Lazarus_FPC_Bin_Path>`, `<Lazarus_Bin_Path>`, `<Delphi_Bin_Path>` и `<WSL_Distro>`. В локальной копии можно либо заменить заглушки реальными путями (не коммитить их), либо задать переменные окружения, либо добавить инструменты в `PATH`:

| Переменная | Назначение | Если не задана |
|---|---|---|
| `AMLOGGER_FPC` | путь к `fpc.exe` для Windows-сборки | ищется `fpc.exe` в `PATH` |
| `AMLOGGER_DELPHI_ROOT` | каталог установки Delphi (содержит `bin\rsvars.bat`, `lib\win32\release`, `lib\win64\release`) | Delphi-конфигурации завершаются ошибкой с подсказкой |
| `AMLOGGER_LAZBUILD` | путь к `lazbuild.exe` | ищется `lazbuild.exe` в `PATH` |
| `AMLOGGER_WSL_DISTRO` | имя дистрибутива WSL для Linux-конфигураций | используется дистрибутив WSL по умолчанию |

Пример настройки через переменные окружения в текущей сессии PowerShell:

```powershell
$env:AMLOGGER_FPC = '<путь к fpc.exe>'
$env:AMLOGGER_DELPHI_ROOT = '<каталог установки Delphi>'
$env:AMLOGGER_LAZBUILD = '<путь к lazbuild.exe>'
$env:AMLOGGER_WSL_DISTRO = '<имя дистрибутива WSL>'
```

Для локальной разработки без изменения отслеживаемого `scripts/tools.ps1` можно создать неотслеживаемый файл `scripts/local.tools.ps1` с переменными `$FpcWinExe`, `$DelphiRoot`, `$LazbuildExe` и `$WslDistro` (он подключается автоматически и не должен попадать в репозиторий). Общие функции поиска инструментов находятся в `scripts/tools.ps1`; значения `$FpcWinExe`, `$DelphiRoot`, `$LazbuildExe` и `$WslDistro` формируются при запуске скриптов.
