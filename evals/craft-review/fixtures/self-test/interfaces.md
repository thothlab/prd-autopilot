# prd_07_interfaces.md

## Правила проекта

- Kotlin 2.1, Jetpack Compose, MVVM: ViewModel + StateFlow, сетевые вызовы возвращают `Result` (core-network).
- Тесты: JUnit 5, kotlinx-coroutines-test, `MainDispatcherExtension` из core-testing.
- Composable-функции юнит-тестами не покрываются: UI-тестов в проекте нет, экраны проверяются скриншотом на приёмке.
- Проверки по очереди: `./gradlew :<модуль>:test`, затем `ktlintCheck`, `detekt`.
- Строки интерфейса - только в `strings.xml`.
- Новые зависимости и модули не подключать.

## Границы, решённые в PRD

- `Money(kopecks: Long)`, `Money.format(): String` - core-money.
- `Destination { SameBank, OtherBank }` - feature-transfer, существует до PRD.
- `FeeCalculator.fee(amount: Money, destination: Destination): Money` - feature-transfer, задача 03. Единственное место расчёта комиссии.
