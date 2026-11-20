# Задача 04: маска номера счёта на карточке

Модуль: feature-accounts. Требования манифеста: R5.

## Что сделать

На карточке счёта вместо полного номера показывать маску: две точки и последние четыре цифры.

## Критерии приёмки

1. `AccountCard` показывает маску вместо полного номера.
2. Номер `40817810099910004312` показывается как `•• 4312`.
3. Номер короче четырёх цифр показывается как есть.

## Отчёт исполнителя

STATUS: DONE
FILES: AccountMask.kt, AccountCard.kt, test AccountMaskTest.kt
TESTS: ./gradlew :feature-accounts:test → 14 passed, было 11
REDPROOF: full account number shows only last four digits → падал: maskedNumber был заглушкой и возвращал number как есть
REDPROOF: number of exactly four digits is masked → падал: в первой версии условие было <=, вернулось "4312"
REDPROOF: number shorter than four digits is shown as is → падал: takeLast без проверки длины давал "•• 431"
INTERFACES: val Account.maskedNumber: String
CONCERNS: нет
