# prd_07_interfaces.md

## Правила проекта

- Kotlin 2.1, Jetpack Compose, MVVM: ViewModel + StateFlow, сетевые вызовы возвращают `Result` (core-network).
- Тесты: JUnit 5, kotlinx-coroutines-test, `MainDispatcherExtension` из core-testing.
- Composable-функции юнит-тестами не покрываются: UI-тестов в проекте нет, экраны проверяются скриншотом на приёмке.
- Проверки по очереди: `./gradlew :<модуль>:test`, затем `ktlintCheck`, `detekt`.
- Строки интерфейса - только в `strings.xml`.
- Новые зависимости и модули не подключать.

## Границы, решённые в PRD

- `Account(id: String, number: String, balance: Money)` - core-accounts, существует до PRD. `number` - только цифры, без пробелов и разделителей.
- `AccountCard(account: Account, onClick: () -> Unit)` - feature-accounts, задача 02. Карточка счёта на главном экране.
- `val Account.maskedNumber: String` - feature-accounts, задача 04. Маска номера счёта для показа во всех местах, где номер виден пользователю: `•• ` и последние четыре цифры. Символы маски не локализуются и в `strings.xml` не выносятся (PRD § 2.1).
