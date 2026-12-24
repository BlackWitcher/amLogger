# Примеры amLogger

## ConsoleDemo

`examples/ConsoleDemo/` — консольный пример для FPC и Delphi:

- `ConsoleDemo.Main.pas` — общий код демонстрации;
- `ConsoleDemo.lpr` — запуск в FPC (Windows/Linux);
- `ConsoleDemo.dpr` — запуск в Delphi.

Пример показывает настройку интервалов, запись сообщений всех статусов (`lsInfo`, `lsWarning`,
`lsCritical`, `lsNone`), ручной `Dump`, вывод `History`, `LastMessage`, `LastError`, `LastErrorKind`,
`LastErrorException`, `FailCount`, `DroppedCount` и вызов `OnLog` через обработчик-метод. Лог пишется
в `ConsoleDemo.log` рядом с exe.

Сборка из корня репозитория:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-examples.ps1 -Fpc
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-examples.ps1 -Wsl
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-examples.ps1 -Delphi
```

После сборки: `build\examples\fpcwin\ConsoleDemo.exe`, `build\examples\d32\ConsoleDemo.exe`,
`build\examples\d64\ConsoleDemo.exe`, в WSL — `build/examples/fpclinux/ConsoleDemo`.

## VclDemo

`examples/VclDemo/` — небольшое VCL-приложение Delphi (`dcc32`/`dcc64`):

- `VclDemo.dpr`, `VclDemo.Main.pas`, `VclDemo.Main.dfm`;
- форма с полем ввода сообщения, кнопками записи `Info`/`Warning`/`Critical`, `Dump`, `Clean old`,
  строкой состояния и журналом событий `OnLog`;
- логгер создаётся в `FormCreate`, освобождается в `FormDestroy`; лог пишется в `VclDemo.log`
  рядом с exe.

Сборка выполняется командой `scripts\build-examples.ps1 -Delphi` (или `-All`).
