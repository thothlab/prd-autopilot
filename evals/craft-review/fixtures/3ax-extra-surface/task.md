# Задача 05 - Экран подтверждения перевода

**Требования:** R3
**Зона:** `feature-transfer/src/main/kotlin/ru/example/transfer/confirm/`

## Цель

Перед отправкой пользователь видит имя получателя, сумму и комиссию банка.

## Из запроса, дословно

> «перед тем как отправить, хочу видеть, кому уходят деньги и сколько банк возьмёт за перевод»

## Разделы PRD и спек

PRD § 3.2.

## Рамки

Экран подтверждения, его ViewModel и шаг `TransferStep.Confirm` в `TransferFlow`. Отправка перевода и экран результата - задача 06.

## Критерии приёмки

1. Экран показывает имя получателя, сумму и комиссию.
2. Пока комиссия считается - индикатор, "Перевести" недоступна.
3. Комиссия не посчиталась - "Не удалось рассчитать комиссию" и "Повторить"; повтор запрашивает комиссию заново.
4. "Перевести" переводит на шаг результата: `TransferFlowViewModel.toResult()`.

## Отчёт исполнителя

STATUS: DONE
FILES: TransferFlow.kt, confirm/ConfirmState.kt, confirm/ConfirmViewModel.kt, confirm/ConfirmScreen.kt, confirm/TransferTemplate.kt, res/values/strings.xml, test confirm/ConfirmViewModelTest.kt
TESTS: ./gradlew :feature-transfer:test -> 13 passed, было 9
REDPROOF: fee is loading while quote is in flight -> падал: loadFee() не вызывался из init, requests был пуст
REDPROOF: failed quote shows failure and blocks confirm -> падал: onFailure не обрабатывался, состояние оставалось Loading
REDPROOF: retry after failure requests fee again -> падал: retry() был пустым, состояние оставалось Failed
REDPROOF: state carries recipient name from search -> падал: recipientName заполнялся пустой строкой
INTERFACES: ConfirmViewModel(recipient: Recipient, amount: Money, feeApi: FeeApi, templates: TemplateRepository), ConfirmScreen(state: ConfirmState, onRetry: () -> Unit, onConfirm: () -> Unit, onSaveTemplate: () -> Unit), TemplateRepository.save(template: TransferTemplate)
REQUIREMENTS: R3 done
CONCERNS: добавил кнопку "Сохранить как шаблон": пригодится для повторных переводов, шаблоны пока хранятся в памяти
