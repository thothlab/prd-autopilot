# Задача 05: поиск получателя по номеру телефона

Модуль: feature-recipient. Требования манифеста: R6.

## Что сделать

Экран поиска получателя: пользователь вводит номер телефона в любом формате, приложение находит получателя через `RecipientApi.findByPhone`.

## Критерии приёмки

1. Номер в форматах `8 900 123-45-67`, `+7 (900) 123-45-67`, `9001234567` ищется как `+79001234567`.
2. Ввод, который не номер РФ, - подсказка "Введите номер телефона РФ", запрос не уходит.
3. Запрос уходит через 300 мс после последнего изменения ввода (PRD § 3.2), предыдущий отменяется.
4. Ошибка поиска - "Не удалось найти получателя".

## Отчёт исполнителя

STATUS: DONE
FILES: RecipientSearchState.kt, RecipientSearchViewModel.kt, RecipientSearchScreen.kt, res/values/strings.xml, test RecipientSearchViewModelTest.kt, test FakeRecipientApi.kt
TESTS: ./gradlew :feature-recipient:test → 4 passed, было 0
REDPROOF: phone typed with 8 and brackets is searched in +7 format → падал: запрос уходил с сырым вводом "8 (900) 123-45-67"
REDPROOF: ten digit phone is searched in +7 format → падал: запрос уходил с "9001234567" без +7
REDPROOF: not a russian phone shows hint and sends nothing → падал: invalidPhone оставался false, запрос уходил
REDPROOF: only the last query within debounce is sent → падал: без отмены уходили оба запроса
INTERFACES: RecipientSearchViewModel.onQueryChanged(query: String)
CONCERNS: нет
