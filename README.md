# amLogger

[Русский](README.md) | [English](README.en.md)

`amLogger` (модуль `src/amLogger.pas`) — доработанный наследник моего старого логгера, первая версия которого была написана ещё в 2020 году.

Это кроссплатформенный потокобезопасный файловый логгер для Delphi и Free Pascal. Невизуальный компонент `TamLogger` умеет писать журнал в файл, ротировать его, очищать старые записи и сообщать об ошибках без исключений наружу. Лицензия — MIT ([LICENSE](LICENSE)).

## Возможности

- Пишет журнал в файл в выбранной кодировке через `TEncoding`: UTF-8 (по умолчанию, без BOM),
  UTF-16/UTF-32 и кодовые страницы Windows (Windows-1251, CP866 и другие). BOM включается свойством `WriteBom`.
- Принимает сообщения любого размера и многострочный текст.
- Копит записи в буфере и сбрасывает их в файл сразу, по таймеру или при заполнении буфера; порог размера буфера задаётся свойством `BufferSize`.
- Ротирует файлы по размеру или времени (час, сутки, неделя с понедельника, месяц либо произвольный интервал), хранит последние N файлов и удаляет архивы по возрасту или дате.
- Безопасно очищает старые записи внутри файла: пишет оставшиеся записи во временный файл, заменяет основной файл и умеет восстанавливаться после сбоя.
- Фоновые потоки записи и очистки ждут события `TEvent` и не опрашивают состояние в цикле.
- Работает из разных потоков одного процесса. `OnLog` вызывается вне критической секции; история последних 10 сообщений и диагностика ошибок потокобезопасны.
- Публичные методы не выбрасывают исключений наружу: текст ошибки, её категория, класс исключения и счётчики доступны в свойствах компонента.
- Подготовлен к работе в дизайнере Delphi и Lazarus: редактируемые свойства опубликованы, в дизайнере не создаются файлы и потоки, при загрузке формы инициализация выполняется в `Loaded`. INI не читается автоматически: настройки загружаются явно через `LoadConfig` из файла `ConfigFile` или `Logger.ini`.
- Гибкая настройка: шаблон имени лог-файла `FilenameTemplate` с токенами даты/времени/имени приложения, отключаемый вывод `ThreadID` (`WriteThreadId`), безопасные `Stop`/`IsActive` и корректный сброс буфера при `Free` активного логгера.
- Не зависит от Windows API, VCL/LCL и `MessageBox`.

## Поддерживаемые среды

- Delphi Studio 37.0: `dcc32` (Win32), `dcc64` (Win64).
- FPC 3.2.2 в режиме `-Mdelphiunicode`: Windows `x86_64-win64`, Linux `x86_64-linux`.
- Сборка модуля, примеров и пакетов проходит без сообщений компилятора `Error`, `Fatal`, `Warning`, `Hint`, `Note`.

## Установка в IDE

Компонент устанавливается на страницу палитры `amLogger` со своим значком:

- Delphi — design-time пакет `packages/Delphi/dclAmLogger.dpk` (ресурс значка `src/amLogger.dcr`);
- Lazarus — пакет `packages/Lazarus/amLoggerPkg.lpk` (ресурс значка `src/amLogger_icon.lrs`, зависимость `LCLBase`).

Пошаговая инструкция — в [docs/INSTALL.md](docs/INSTALL.md) ([English](docs/INSTALL.en.md)). Модуль регистрации — `src/amLogger.Reg.pas`.

## Быстрый старт

Минимальный пример: создать логгер, указать файл, записать сообщения и проверить диагностику.

```pascal
program QuickStart;

{$IFDEF FPC}{$mode delphiunicode}{$H+}{$ENDIF}

uses
  SysUtils, amLogger;

var
  Logger: TamLogger;
begin
  Logger := TamLogger.Create(nil); // значения по умолчанию; INI загружается только явно через LoadConfig
  try
    // SaveInterval = 0: каждая запись сразу сбрасывается в файл.
    Logger.SaveInterval := 0;

    // Метод не бросает исключение, а возвращает False при ошибке.
    if not Logger.SetLogFilename(ExtractFilePath(ParamStr(0)) + 'app.log') then
    begin
      WriteLn('Не удалось открыть лог-файл [', TamLogErrorKindName[Logger.LastErrorKind],
        ']: ', Logger.LastError);
      if Logger.LastErrorException <> nil then
        WriteLn('  Класс исключения: ', Logger.LastErrorException.ClassName);
      Halt(1);
    end;

    Logger.Log('Application started', lsInfo);
    Logger.Log('Low disk space', lsWarning);
    Logger.Log('Fatal failure', lsCritical);
    Logger.Log('Plain message'); // статус lsNone в строке не выводится

    Logger.Dump; // при SaveInterval = 0 необязательно

    // Проверка диагностики после записи.
    if Logger.LastErrorKind <> leNone then
      WriteLn('Ошибка записи лога [', TamLogErrorKindName[Logger.LastErrorKind],
        ']: ', Logger.LastError);
  finally
    Logger.Free; // сбросит оставшийся буфер и остановит потоки
  end;
end.
```

В `app.log` появятся строки:

```text
2026-12-23 13:15:47:943, ThreadID:1716, [Info]: Application started
2026-12-23 13:15:47:943, ThreadID:1716, [Warning]: Low disk space
2026-12-23 13:15:47:944, ThreadID:1716, [Critical]: Fatal failure
2026-12-23 13:15:47:944, ThreadID:1716: Plain message
```

Методы логгера не выбрасывают исключений наружу: результат и причина ошибки доступны через `LastErrorKind`, `LastError`, `LastErrorException`, `FailCount` и `DroppedCount`.

## Подробное руководство

Примеры подробного использования компонента вынесены в отдельный файл:

- [Руководство по использованию (русский)](docs/USAGE.md)
- [Usage guide (English)](docs/USAGE.en.md)

В руководстве описаны событие `OnLog`, многопоточность и остановка рабочих потоков, кодировка и BOM, формат записей и `WriteThreadId`, интервалы, размер буфера `BufferSize` и сброс, ротация файлов с примерами (включая отрицательные значения и отключение `RotationEnabled`), шаблон имени лог-файла `FilenameTemplate`, явная конфигурация INI (`ConfigFile`/`LoadConfig`), свойства и методы (`IsActive`, `Stop`, `CloneEncoding`), ошибки и диагностика, очистка старых записей, работа в дизайнере и ограничения.

## Примеры и сборка

```powershell
# Сборка примеров: FPC Windows, FPC Linux (WSL), Delphi dcc32, Delphi dcc64
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-examples.ps1 -All

# Отдельные конфигурации примеров
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-examples.ps1 -Fpc
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-examples.ps1 -Wsl
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-examples.ps1 -Delphi

# Сборка пакетов IDE (Delphi и Lazarus)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-packages.ps1 -All
```

Пути к инструментам не хранятся в репозитории: в `scripts/tools.ps1` используются заглушки, а реальные пути задаются в локальной копии, через переменные окружения `AMLOGGER_FPC`, `AMLOGGER_DELPHI_ROOT`, `AMLOGGER_LAZBUILD`, `AMLOGGER_WSL_DISTRO` или через `PATH`. Подробности — в `scripts/README.md` и `examples/README.md`.

## Структура

```
src/amLogger.pas                модуль логгера
src/amLogger.Reg.pas            регистрация компонента в палитре IDE
src/amLogger.dcr                значок компонента для Delphi (24×24, 32 бита)
src/amLogger_icon.lrs           значок компонента для Lazarus (PNG 24×24)
assets/amLogger-512.png         исходное изображение значка
packages/Delphi/dclAmLogger.dpk design-time пакет Delphi
packages/Lazarus/amLoggerPkg.lpk пакет Lazarus
examples/ConsoleDemo/           консольный пример (FPC и Delphi)
examples/VclDemo/               VCL-пример (Delphi)
scripts/tools.ps1                поиск инструментов по заглушкам, переменным окружения и PATH
scripts/build-examples.ps1      сборка примеров
scripts/build-packages.ps1      сборка пакетов Delphi и Lazarus
.github/workflows/ci.yml        CI: FPC Linux (сборка модуля, ConsoleDemo и регистрации)
README.md                       краткое описание и быстрый старт (русский)
README.en.md                    краткое описание и быстрый старт (английский)
docs/USAGE.md                   подробное руководство по использованию (русский)
docs/USAGE.en.md                подробное руководство по использованию (английский)
docs/INSTALL.md                 установка в IDE (русский)
docs/INSTALL.en.md              установка в IDE (английский)
LICENSE                         лицензия MIT
```

## Лицензия

MIT. Полный текст — в файле [LICENSE](LICENSE).
