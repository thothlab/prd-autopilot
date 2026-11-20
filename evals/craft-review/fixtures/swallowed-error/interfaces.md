# prd_07_interfaces.md

## Правила проекта

- Kotlin 2.1, Jetpack Compose, MVVM: ViewModel + StateFlow, сетевые вызовы возвращают `Result` (core-network).
- Тесты: JUnit 5, kotlinx-coroutines-test, `MainDispatcherExtension` из core-testing.
- Composable-функции юнит-тестами не покрываются: UI-тестов в проекте нет, экраны проверяются скриншотом на приёмке.
- Проверки по очереди: `./gradlew :<модуль>:test`, затем `ktlintCheck`, `detekt`.
- Строки интерфейса - только в `strings.xml`.
- Новые зависимости и модули не подключать.

## Границы, решённые в PRD

- `TransferApi.history(): List<TransferDto>` - core-network, задача 01. Suspend-метод Retrofit: при ошибке сети бросает `IOException`, при ответе не 2xx - `HttpException`.
- `TransferDto(id: String, recipientName: String, amountKopecks: Long, createdAt: String)` - core-network, `createdAt` в ISO-8601.
- `EmptyState`, `ErrorState(text, actionText, onAction)`, `Progress`, `TransferRow` - core-design.
