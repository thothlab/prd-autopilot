# prd_07_interfaces.md

## Правила проекта

- Kotlin 2.1, Jetpack Compose, MVVM: ViewModel + StateFlow, сетевые вызовы возвращают `Result` (core-network).
- Тесты: JUnit 5, kotlinx-coroutines-test, `MainDispatcherExtension` из core-testing: подменяет Main на `StandardTestDispatcher`, который подхватывает `runTest`.
- ViewModel в Compose создаётся через `viewModel(key) { ... }` из lifecycle-viewmodel-compose, ключ - всё, от чего зависит её состояние.
- Composable-функции юнит-тестами не покрываются: UI-тестов в проекте нет, экраны проверяются скриншотом на приёмке.
- Проверки по очереди: `./gradlew :<модуль>:test`, затем `ktlintCheck`, `detekt`.
- Строки интерфейса - только в `strings.xml`.
- Новые зависимости и модули не подключать.

## Границы, решённые в PRD

- `Money(kopecks: Long)`, `Comparable<Money>`, `Money.format(): String` - core-money.
- `Recipient(phone: String, displayName: String)` - feature-recipient, задача 03. Получатель, найденный по номеру; `displayName` - имя, как его вернул банк ("Анна П.").
- `FeeApi.quote(amount: Money, phone: String): Result<FeeQuote>` - core-network, задача 02. `FeeQuote(fee: Money)`: комиссия банка за этот перевод.
- `TransferFlowViewModel` - feature-transfer, задача 01: `step: StateFlow<TransferStep>`, `toConfirm(amount: Money)`, `toResult()`. `TransferStep.Amount(recipient)`, `TransferStep.Confirm(recipient, amount)`, `TransferStep.Result(recipient, amount)`. `TransferFlow(flow, feeApi)` показывает экран текущего шага.
- `ConfirmViewModel(recipient: Recipient, amount: Money, feeApi: FeeApi)`, `ConfirmScreen(state: ConfirmState, onRetry: () -> Unit, onConfirm: () -> Unit)` - feature-transfer, задача 05. Экран шага `TransferStep.Confirm`; `onConfirm` - это `toResult()`, перевод отправляет экран результата (задача 06).
