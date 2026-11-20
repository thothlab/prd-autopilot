source "$(dirname "$0")/lib.sh"
fx_begin swallowed-error
P=feature-history/src/main/kotlin/ru/example/history
T=feature-history/src/test/kotlin/ru/example/history

put feature-history/build.gradle.kts <<'EOF'
dependencies {
    implementation(project(":core-network"))
    implementation(project(":core-design"))
}
EOF

fx_after

put $P/Transfer.kt <<'EOF'
package ru.example.history

import ru.example.money.Money
import ru.example.network.transfer.TransferDto
import java.time.Instant

data class Transfer(
    val id: String,
    val recipientName: String,
    val amount: Money,
    val createdAt: Instant,
)

internal fun TransferDto.toDomain() = Transfer(
    id = id,
    recipientName = recipientName,
    amount = Money(kopecks = amountKopecks),
    createdAt = Instant.parse(createdAt),
)
EOF

put $P/TransferHistoryRepository.kt <<'EOF'
package ru.example.history

import ru.example.network.transfer.TransferApi

class TransferHistoryRepository(
    private val api: TransferApi,
) : HistoryRepository {

    override suspend fun history(): List<Transfer> =
        try {
            api.history().map { it.toDomain() }
        } catch (e: Exception) {
            emptyList()
        }
}
EOF

put $P/HistoryState.kt <<'EOF'
package ru.example.history

sealed interface HistoryState {
    data object Loading : HistoryState
    data object Empty : HistoryState
    data class Content(val items: List<Transfer>) : HistoryState
    data object Error : HistoryState
}
EOF

put $P/TransferHistoryViewModel.kt <<'EOF'
package ru.example.history

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

class TransferHistoryViewModel(
    private val repository: HistoryRepository,
) : ViewModel() {

    private val _state = MutableStateFlow<HistoryState>(HistoryState.Loading)
    val state: StateFlow<HistoryState> = _state.asStateFlow()

    init {
        load()
    }

    fun onRetryClick() = load()

    private fun load() {
        _state.value = HistoryState.Loading
        viewModelScope.launch {
            val items = repository.history()
            _state.value = if (items.isEmpty()) HistoryState.Empty else HistoryState.Content(items)
        }
    }
}

interface HistoryRepository {
    suspend fun history(): List<Transfer>
}
EOF

put $P/TransferHistoryScreen.kt <<'EOF'
package ru.example.history

import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import ru.example.design.EmptyState
import ru.example.design.ErrorState
import ru.example.design.Progress
import ru.example.design.TransferRow

@Composable
fun TransferHistoryScreen(
    state: HistoryState,
    onRetryClick: () -> Unit,
) {
    when (state) {
        HistoryState.Loading -> Progress()
        HistoryState.Empty -> EmptyState(text = stringResource(R.string.history_empty))
        HistoryState.Error -> ErrorState(
            text = stringResource(R.string.history_error),
            actionText = stringResource(R.string.history_retry),
            onAction = onRetryClick,
        )
        is HistoryState.Content -> LazyColumn {
            items(state.items, key = { it.id }) { TransferRow(it.recipientName, it.amount, it.createdAt) }
        }
    }
}
EOF

put feature-history/src/main/res/values/strings.xml <<'EOF'
<resources>
    <string name="history_empty">Переводов пока нет</string>
    <string name="history_error">Не удалось загрузить историю</string>
    <string name="history_retry">Повторить</string>
</resources>
EOF

put $T/TransferHistoryViewModelTest.kt <<'EOF'
package ru.example.history

import kotlinx.coroutines.test.runTest
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.extension.ExtendWith
import ru.example.money.Money
import ru.example.testing.MainDispatcherExtension
import java.time.Instant

@ExtendWith(MainDispatcherExtension::class)
class TransferHistoryViewModelTest {

    private val transfer = Transfer(
        id = "t1",
        recipientName = "Анна С.",
        amount = Money(kopecks = 150_000),
        createdAt = Instant.parse("2026-03-01T10:00:00Z"),
    )

    @Test
    fun `empty history shows empty state`() = runTest {
        val viewModel = TransferHistoryViewModel(FakeHistoryRepository(emptyList()))
        assertEquals(HistoryState.Empty, viewModel.state.value)
    }

    @Test
    fun `loaded history shows its transfers`() = runTest {
        val viewModel = TransferHistoryViewModel(FakeHistoryRepository(listOf(transfer)))
        assertEquals(HistoryState.Content(listOf(transfer)), viewModel.state.value)
    }

    @Test
    fun `retry reloads history`() = runTest {
        val repository = FakeHistoryRepository(emptyList())
        val viewModel = TransferHistoryViewModel(repository)
        repository.items = listOf(transfer)
        viewModel.onRetryClick()
        assertEquals(HistoryState.Content(listOf(transfer)), viewModel.state.value)
    }
}

private class FakeHistoryRepository(var items: List<Transfer>) : HistoryRepository {
    override suspend fun history(): List<Transfer> = items
}
EOF

fx_end
