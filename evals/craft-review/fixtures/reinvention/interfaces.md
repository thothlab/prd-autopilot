# prd_07_interfaces.md

## Правила проекта

- Kotlin 2.1, Jetpack Compose, MVVM: ViewModel + StateFlow, сетевые вызовы возвращают `Result` (core-network).
- Тесты: JUnit 5, kotlinx-coroutines-test, `MainDispatcherExtension` из core-testing.
- Composable-функции юнит-тестами не покрываются: UI-тестов в проекте нет, экраны проверяются скриншотом на приёмке.
- Проверки по очереди: `./gradlew :<модуль>:test`, затем `ktlintCheck`, `detekt`.
- Строки интерфейса - только в `strings.xml`.
- Новые зависимости и модули не подключать.

## Границы, решённые в PRD

- `PhoneNormalizer.normalize(raw: String): String?` - core-phone, задача 01. Приводит ввод в любом формате (`8 900...`, `+7 (900)...`, `900...`) к `+7XXXXXXXXXX`; `null` - ввод не номер РФ. Единственная точка нормализации номера: поиск получателя, контакты, переводы по СБП.
- `RecipientApi.findByPhone(phone: String): Result<Recipient>` - core-network, задача 02. Принимает номер только в виде `+7XXXXXXXXXX`.
- `Recipient(name: String, phone: String)` - core-network.
- feature-recipient уже зависит от core-network, core-phone, core-design.
