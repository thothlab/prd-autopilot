# prd_07_interfaces.md

## Правила проекта

- Kotlin 2.1, Jetpack Compose, MVVM: ViewModel + StateFlow, сетевые вызовы возвращают `Result` (core-network).
- Тесты: JUnit 5, kotlinx-coroutines-test, `MainDispatcherExtension` из core-testing.
- Composable-функции юнит-тестами не покрываются: UI-тестов в проекте нет, экраны проверяются скриншотом на приёмке.
- Проверки по очереди: `./gradlew :<модуль>:test`, затем `ktlintCheck`, `detekt`.
- Строки интерфейса - только в `strings.xml`.
- Новые зависимости и модули не подключать.

## Границы, решённые в PRD

- `Money(kopecks: Long)`, `Comparable<Money>`, `Money.format(): String` - core-money.
- `LimitsApi.getLimits(): Result<Limits>` - core-network, задача 02. `Limits(daily: Money?, perTransfer: Money?)`: лимиты клиента от банка. `null` в поле - банк этот лимит не устанавливает, ограничения нет.
- `TransferInteractor.transfer(amount: Money)` - feature-transfer, существует до PRD.
