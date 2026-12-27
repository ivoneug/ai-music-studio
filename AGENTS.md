# AI Music Studio

Перед развитием приложения сверяться с [ROADMAP.md](ROADMAP.md). После проверки
этапа обновлять план. Для YuE2 сверять сохранённые токены при продолжении и ремастере.

Нативное окно macOS для локальной генерации MiniMax Music 3 и YuE2 на Apple Silicon.
За основу взяты архитектура и инструменты Xcode Pilot. Никаких HTTP-серверов.
SwiftUI, AppKit, Combine, AVFoundation, Swift 5, macOS 14 (обе настройки в project.yml).
Проект без App Sandbox, с Hardened Runtime. При запуске под XCTest не запускать генерацию.

## 1. Структура

AIMusicStudio/App — точка входа, Flows — Root и Studio, Provider — логика,
Repositories — библиотека, Core — процессы, файлы и парсеры, Common — UI и утилиты,
Models — Plain, DTOModels и Mappers, Resources — каталоги, строки и SwiftGen.
UnitTests — XCTest. В Scripts — XcodeGen, SwiftGen и подготовка движка.

## 2. Команды

Перед первой генерацией проекта запустить `./Scripts/engine.sh` (CMake, Git, Metal).
Весам не место в git и app bundle. Для ручной установки служит `./Scripts/models.sh`.

Генерация проекта (после изменения структуры файлов, ресурсов, строк — **обязательно**):

```bash
cd Scripts && ./generateProject.sh
```

Линт (тот же запуск, что в postCompile-скрипте таргета):

```bash
swiftlint
```

Сборка и тесты — **всегда** с отдельным `-derivedDataPath` вне репозитория:

```bash
xcodebuild -project AIMusicStudio.xcodeproj -scheme AIMusicStudio -destination 'platform=macOS,arch=arm64' -derivedDataPath ~/Library/Developer/Xcode/DerivedData/AIMusicStudio-agent build
```

```bash
xcodebuild -project AIMusicStudio.xcodeproj -scheme AIMusicStudio -destination 'platform=macOS,arch=arm64' -derivedDataPath ~/Library/Developer/Xcode/DerivedData/AIMusicStudio-agent test
```

## 3. Архитектура: слои и их обязанности

Поток зависимостей строго односторонний:

```
View → ViewModel → Provider → Core Service / Repository
         ↑
    Coordinator (владеет ViewModel'ями, маршрутизация)
```

- **View** — только верстка и вызовы методов ViewModel.
- **ViewModel** — `@MainActor final class ...: ObservableObject` (или `IdentifiableObject`).
  Состояние — `@Published private(set)`, наружу — методы-интенты (`start(_:)`, `copy(_:)`).
  Если ViewModel не помещается в 400 строк, интенты выносятся в `XViewModel+Actions.swift`.
- **ViewModelFactory** — `enum XViewModelFactory { static func build(with navigation:) -> XViewModel }`,
  резолвит зависимости через `@Dependency` и передаёт в `init`.
- **Coordinator** владеет моделями экранов и управляет выбранным разделом.
- **Provider** отвечает за сценарий пользователя, пара XProvider + XProviderProtocol.
  Состояние отдаётся свойствами и publisher: AnyPublisher<Void, Never>.
- **Core Service** — класс с протоколом. Парсеры — enum со static-методами и тестами.
- **Repository** — хранение треков и избранного.

## 4. Dependency Injection

Три локатора, каждый — `enum` с `ServiceLocatorProtocol`: `ServiceLocator` (Core),
`ProviderLocator` (провайдеры, их зависимости берутся из `ServiceLocator.resolve(...)` или из
`resolver` для других провайдеров), `RepositoryLocator`.

- `ServiceResolver.register` строит экземпляр сразу, поэтому зависимость регистрируется **раньше**
  того, кто её использует.
- Новый сервис/провайдер обязательно регистрируется в соответствующем `makeLocator()`.
- В коде зависимости достаются `@Dependency` / `@RepositoryDependency`; предпочтительно — в фабрике.

## 5. Навигация

RootCoordinator.NavigationEvent + CurrentValueSubject, переданный фабрикой.
Разделы в NavigationSplitView. Плеер и состояние генерации общие.

## 6. Combine и конкурентность

- Подписки — в `private var cancellables`, вся привязка — в `bindPublishers()`, вызываемом из `init`;
  `[weak self]` в `sink`; UI — `.receive(on: DispatchQueue.main)` или `.throttle(..., scheduler: DispatchQueue.main)`.
- Состояние провайдеров меняется только на главном потоке (`@MainActor`-методы, `Task { @MainActor in }`).
- ProcessService.stream читает stdout/stderr пачками. ProcessHandle.cancel останавливает дочерний процесс.
- Не блокировать MainActor чтением весов и анализом звука.

## 7. Кодстайл

Проверяется SwiftLint (`.swiftlint.yml` скопирован из шаблона, whitelist-политика, большинство правил — `error`).

- Хедер файла: `// Copyright (c) <ГОД> Evgeniy Ivon. All rights reserved.` (`Scripts/templates/IDETemplateMacros.plist`).
- Запрещены `!`, `as!`, `try!`, файлы > 400 строк. `return` после `guard`/`if` — всегда с новой
  строки, `case` в `switch` — тело с новой строки.
- Длина строки: warning 140, error 150. Импорты отсортированы (`@testable import` идёт первым).
- Секции через `// MARK: -`: `Nested types` → `Properties` → `Computed properties` → `Init/Deinit` →
  `Internal methods` → `Private methods`; во View — `Properties` → `Computed properties` → `Layout`.
- Магические числа и строки — в `private enum Constants` в конце файла.
- Соответствия протоколам — в отдельных `extension` с `// MARK: - XProtocol`.
- `final class` по умолчанию; `private(set)` для наружу-читаемого состояния.
- Отступы — только `Margin.x4`, `Margin.x(3)`, без хардкода.
- Комментарии и док-строки в коде — **только на английском**.

## 8. Ресурсы (SwiftGen)

- `Resources/Generated/` (Colors, Images, Localizations) — генерируется, в git не попадает.
  Шаблоны в `Scripts/SwiftGen/Templates` адаптированы под AppKit (`nsColor`, `nsImage`).
- Цвета — только `Colors.x.color` / `Colors.x.nsColor` (light/dark варианты в `Colors.xcassets`).
  SF Symbols — `Image(systemName:)`.
- Строки — только `Localizations.…`. Источник — `Resources/Localization/en.lproj/Localizable.strings`,
  вторая локаль — `ru`. Набор ключей и плейсхолдеры (`%@`, `%d`) в обеих локалях обязаны совпадать.
  Строки со счётчиком — в `Localizable.stringsdict` (ru: `one`/`few`/`many`/`other`).
- Ключи — дот-нотация по экрану: `studio.duration`, `studio.generate`.
## 9. Движок

- Запускать mm-synth, mm-lm, yue-transcribe и yue-synth через Process с аргументами и JSON DTO, без интерполяции текста в shell.
- Сохранять EVICT_STRICT, не запускать две генерации одновременно. Изменения C++ хранить
  патчем в Scripts, после обновления проверить применение к чистой версии движка.
- Проверять SHA-256 весов. Не логировать тексты и промпты. Не коммитить результаты.
- Для контрольного замера использовать 15, 30 и 60 секунд последовательно.
- UI показывает данные движка, оценка времени относится только к текущей фазе.

## 10. Git

- Ветка по умолчанию — `main`. Сообщения коммитов — на английском, Conventional Commits, с маленькой
  буквы, в прошедшем времени, без точки: `feat: added audio export`, `fix: fixed progress parsing`.
- Типы: `feat`, `fix`, `chore` (конфиги, скрипты), `test`, `docs`.
- Одна логическая правка — один коммит; `git add` конкретных файлов.
- `.xcodeproj` и `Resources/Generated` — артефакты генерации, в коммит не попадают.
- Пуш — только по явной просьбе.

## 11. Чек-лист для нового экрана

1. `Flows/<Name>/` → `<Name>View.swift`, `<Name>ViewModel.swift`, `<Name>ViewModelFactory.swift`,
   подкомпоненты в `Flows/<Name>/View/`.
2. Нужна логика — `Provider/<Name>/` (`XProvider` + `XProviderProtocol`), регистрация в `ProviderLocator`.
3. Событие в RootCoordinator.NavigationEvent и подписка в bindPublishers().
4. Обе локали и цвета, затем генерация, SwiftLint и тесты.
