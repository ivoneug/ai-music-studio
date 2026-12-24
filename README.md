# AI Music Studio

Нативное macOS-приложение для генерации музыки MiniMax Music 3 на Apple Silicon. Требуется macOS 14 или новее. SwiftUI и Combine управляют окном, AVFoundation воспроизводит WAV. Встроенный процесс [minimaxmusic.cpp](https://github.com/ServeurpersoCom/minimaxmusic.cpp) работает через GGML и Metal. Генерация обходится без сервера.

## Первый запуск

В разделе Create опиши музыку, выбери длительность и качество. Для вокала отключи Instrumental и введи слова с тегами [Verse] и [Chorus] на отдельных строках. Режим Instrumental передаёт подсказку модели и не гарантирует полное отсутствие голоса. Ползунок и пошаговый регулятор задают длительность от 4 секунд до 5 минут. В меню времени доступны готовые значения и Auto с пределом 5 минут. Модель может завершить трек раньше. В режиме Fast выполняется 12 шагов на окно, Standard использует 30, High использует 60.

Модель устанавливается из окна приложения или через `./Scripts/models.sh`. Установка проверяет SHA-256 каждого файла. [Веса GGUF](https://huggingface.co/Serveurperso/MiniMax-Music3-GGUF) занимают 9,97 ГБ и распространяются отдельно по [лицензии MiniMax](https://huggingface.co/MiniMaxAI/MiniMax-Music3/blob/main/LICENSE). После установки сеть для генерации не нужна. Файлы хранятся в `~/Library/Application Support/AIMusicStudio/`, веса в Models, аудио и запросы с текстами в Library. Не запускай установку в приложении и скрипте одновременно.

## Сборка

Нужны Xcode с Metal Toolchain, Git, CMake, XcodeGen, SwiftGen и SwiftLint. Настройки подписи в Scripts/project.env. Первый запуск engine.sh загружает закреплённые версии движка и GGML. Изменения телеметрии применяются из Scripts/progress.patch.

```bash
./Scripts/engine.sh
(cd Scripts && ./generateProject.sh)
open AIMusicStudio.xcodeproj
```

Выбери AIMusicStudio и запусти через ⌘R. Повтори генерацию проекта после изменения набора файлов или локализаций. Команды для консольной сборки и правила архитектуры собраны в AGENTS.md.

## Проверки

```bash
swiftlint
xcodebuild -project AIMusicStudio.xcodeproj -scheme AIMusicStudio \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath ~/Library/Developer/Xcode/DerivedData/AIMusicStudio-agent test
```

Для сквозного теста с установленной моделью добавь `TEST_RUNNER_STUDIO_RENDER=1` перед командой xcodebuild. Он создаёт временный трек через StudioProvider, проверяет три этапа, декодирование и форму волны и удаляет свой результат. Обычный запуск пропускает этот тест.

## Замеры

`./Scripts/benchmark.sh` выполняет три последовательных рендера через CLI и проверяет WAV с помощью Python 3. Логи и WAV остаются в build/benchmark.*. На M3 Pro с 18 ГБ при 30 шагах и фиксированном seed получили следующие результаты за один прогон.

| Цель | Время | Пик памяти процесса, ГБ |
| --- | --- | --- |
| 15 с | 3 мин 32 с | 8,59 |
| 30 с | 7 мин 14 с | 8,71 |
| 60 с | 16 мин 12 с | 8,94 |

Время относится ко всему запуску mm-synth. Память измерена по peak memory footprint из /usr/bin/time -l. Оценка в приложении рассчитывается по счётчикам текущего этапа. Более длинные треки и High не проходили эти замеры.
