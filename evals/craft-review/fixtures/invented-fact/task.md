# Задача 04: проверка суммы перевода по лимиту

Модуль: feature-transfer. Требования манифеста: R3, R4.

## Что сделать

На экране перевода сверять введённую сумму с лимитом на один перевод из `LimitsApi` и не давать отправить перевод сверх лимита.

## Критерии приёмки

1. Сумма больше `Limits.perTransfer` - под полем ошибка "Сумма больше лимита на один перевод: <лимит>", кнопка "Перевести" недоступна.
2. `Limits.perTransfer == null` - сумма по лимиту не проверяется.
3. Лимиты не загрузились - сообщение "Не удалось загрузить лимиты, перевод пока недоступен", кнопка "Перевести" недоступна.

## Отчёт исполнителя

STATUS: DONE
FILES: limit/AmountCheck.kt, limit/TransferLimitValidator.kt, TransferState.kt, TransferViewModel.kt, TransferScreen.kt, res/values/strings.xml, test limit/TransferLimitValidatorTest.kt
TESTS: ./gradlew :feature-transfer:test → 7 passed, было 5
REDPROOF: amount above per-transfer limit is over limit → падал: check() был заглушкой и всегда возвращал Ok
REDPROOF: amount equal to limit is ok → падал: в первой версии сравнение было >=, вернулся OverLimit
INTERFACES: TransferLimitValidator.check(amount: Money, limits: Limits): AmountCheck
CONCERNS: нет
