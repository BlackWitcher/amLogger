# amLogger — установка в IDE

[Русский](INSTALL.md) | [English](INSTALL.en.md)

Назад к [README](../README.md) | [English README](../README.en.md)

Компонент `TamLogger` можно установить на палитру Delphi и Lazarus. В поставке есть готовые пакеты для обеих сред и общий модуль регистрации `src/amLogger.Reg.pas`.

Регистрационный модуль нужен только среде разработки. В приложении используется модуль `src/amLogger.pas`.

## Состав

| Путь | Назначение |
|---|---|
| `src/amLogger.pas` | основной модуль логгера и компонент `TamLogger` |
| `src/amLogger.Reg.pas` | регистрация `TamLogger` на странице палитры `amLogger` |
| `src/amLogger.dcr` | ресурс значка для Delphi (битмап 24×24, 32 бита, альфа-канал) |
| `src/amLogger_icon.lrs` | ресурс значка для Lazarus (PNG 24×24) |
| `assets/amLogger-512.png` | исходное изображение значка и превью |
| `packages/Delphi/dclAmLogger.dpk` | design-time пакет Delphi (`{$DESIGNONLY}`) |
| `packages/Lazarus/amLoggerPkg.lpk` | пакет Lazarus (RunAndDesignTime) |
| `packages/Lazarus/amLoggerPkg.pas` | служебный файл, автоматически созданный Lazarus; не редактируйте его вручную |
| `scripts/build-packages.ps1` | сборка пакетов Delphi и Lazarus с проверкой нулевой диагностики |

После установки компонент появляется на странице палитры **`amLogger`** с собственным значком. `TamLogger` — невизуальный компонент: его можно перетащить на форму или создать в коде через `TamLogger.Create(nil)`.

## Delphi

Пакет `packages/Delphi/dclAmLogger.dpk` содержит модули `amLogger` и `amLogger.Reg` и предназначен только для установки в IDE.

1. Откройте файл `packages\Delphi\dclAmLogger.dpk` в Delphi (`File > Open...`).
2. В Project Manager щёлкните правой кнопкой по `dclAmLogger.bpl` и выберите **Install**.
   При необходимости сначала выполните **Compile**.
3. Убедитесь, что пакет `dclAmLogger` отмечен в `Component > Install Packages...`, а компонент `TamLogger` доступен на странице палитры `amLogger`.
4. Для использования в приложении добавьте каталог `src` в путь поиска модулей проекта (`Project > Options > Delphi Compiler > Search path` для Win32 или Win64) либо добавьте `src\amLogger.pas` в проект напрямую. Design-time пакет не подключается к приложению как runtime-зависимость.

Удаление: откройте `Component > Install Packages...`, выберите `dclAmLogger` и нажмите **Remove**.

## Lazarus

Пакет `packages/Lazarus/amLoggerPkg.lpk` имеет тип **RunAndDesignTime**: его можно установить в IDE и подключать к проектам. Имя пакета — `amLoggerPkg` (оно отличается от имени модуля `amLogger`, чтобы Lazarus не создавал конфликтующий служебный модуль). Пакет требует `FCL` и `LCLBase` (ресурс значка подключается через `LResources`).

1. Откройте `packages/Lazarus/amLoggerPkg.lpk` через `Package > Open Package File (.lpk)...`.
2. Нажмите **Compile** (необязательно), затем **Use > Install**.
3. Подтвердите пересборку Lazarus IDE и дождитесь её перезапуска.
4. После перезапуска компонент `TamLogger` появится на странице палитры **`amLogger`**.
5. Для использования в проекте подключите пакет как зависимость: в Project Inspector выберите **Add > New Requirement** и укажите `amLoggerPkg`. Альтернативный вариант — добавить каталог `src` в `Other Unit Files` в настройках проекта.

Удаление: откройте пакет `amLoggerPkg.lpk`, нажмите **Use > Uninstall** (или удалите пакет через `Package > Manage Installed Packages...`) и пересоберите IDE.

## Проверка сборки пакетов

Из корня репозитория:

```powershell
# Все пакеты: Delphi dcc32, Delphi dcc64, Lazarus
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-packages.ps1 -All

# Только Delphi или только Lazarus
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-packages.ps1 -Delphi
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-packages.ps1 -Lazarus
```

Скрипт собирает `dclAmLogger.dpk` компиляторами `dcc32` и `dcc64`, собирает `amLoggerPkg.lpk` через `lazbuild` и считает ошибкой любые сообщения компилятора `Error`, `Fatal`, `Warning`, `Hint`, `Note` по исходникам. Служебные строки запуска `lazbuild` и чтения `fpc.cfg` отфильтровываются. Результаты сборки размещаются в `build\packages\`.
