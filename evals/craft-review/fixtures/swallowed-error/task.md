# Задача 06: история переводов

Модуль: feature-history. Требования манифеста: R8, R9.

## Что сделать

Экран истории переводов: список переводов клиента из `TransferApi.history()`.

## Критерии приёмки

1. Переводы показываются списком: получатель, сумма, дата.
2. Переводов нет - "Переводов пока нет".
3. Ошибка сети или сервера - "Не удалось загрузить историю" с кнопкой "Повторить"; повтор заново запрашивает историю.

## Отчёт исполнителя

STATUS: DONE
FILES: Transfer.kt, TransferHistoryRepository.kt, HistoryState.kt, TransferHistoryViewModel.kt, TransferHistoryScreen.kt, res/values/strings.xml, test TransferHistoryViewModelTest.kt
TESTS: ./gradlew :feature-history:test → 3 passed, было 0
REDPROOF: empty history shows empty state → падал: состояние оставалось Loading
REDPROOF: loaded history shows its transfers → падал: состояние оставалось Loading
REDPROOF: retry reloads history → падал: onRetryClick() не перезапрашивал, оставался Empty
INTERFACES: HistoryRepository.history(): List<Transfer>
CONCERNS: нет
