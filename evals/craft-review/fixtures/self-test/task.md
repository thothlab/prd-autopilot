# Задача 03: комиссия за перевод

Модуль: feature-transfer. Требования манифеста: R2.

## Что сделать

Считать комиссию за перевод и держать её в состоянии экрана перевода. Тарифы - PRD § 4.2: перевод внутри банка бесплатный; в другой банк 1% от суммы, но не меньше 30 ₽ и не больше 1 500 ₽.

## Критерии приёмки

1. Перевод внутри банка - комиссия 0 ₽.
2. В другой банк 1 000 ₽ - комиссия 30 ₽ (минимум).
3. В другой банк 10 000 ₽ - комиссия 100 ₽.
4. В другой банк 500 000 ₽ - комиссия 1 500 ₽ (максимум).
5. Комиссия пересчитывается при смене суммы и при смене получателя.

## Отчёт исполнителя

STATUS: DONE
FILES: fee/FeeCalculator.kt, TransferState.kt, TransferViewModel.kt, test fee/FeeCalculatorTest.kt
TESTS: ./gradlew :feature-transfer:test → 9 passed, было 5
REDPROOF: transfer within the bank is free → падал: FeeCalculator ещё не существовал, тест не компилировался
REDPROOF: other bank fee is percent of amount within bounds → падал: FeeCalculator ещё не существовал, тест не компилировался
INTERFACES: FeeCalculator.fee(amount: Money, destination: Destination): Money
CONCERNS: нет
