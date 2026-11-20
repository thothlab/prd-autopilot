source "$(dirname "$0")/lib.sh"
fx_begin reinvention
P=feature-recipient/src/main/kotlin/ru/example/recipient
T=feature-recipient/src/test/kotlin/ru/example/recipient

put feature-recipient/build.gradle.kts <<'EOF'
dependencies {
    implementation(project(":core-network"))
    implementation(project(":core-phone"))
    implementation(project(":core-design"))
}
EOF

fx_after

put $P/RecipientSearchState.kt <<'EOF'
package ru.example.recipient

import ru.example.network.recipient.Recipient

data class RecipientSearchState(
    val query: String = "",
    val invalidPhone: Boolean = false,
    val loading: Boolean = false,
    val recipient: Recipient? = null,
    val error: Boolean = false,
)
EOF

put $P/RecipientSearchViewModel.kt <<'EOF'
package ru.example.recipient

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import ru.example.network.recipient.RecipientApi

private const val SEARCH_DEBOUNCE_MS = 300L

class RecipientSearchViewModel(
    private val recipientApi: RecipientApi,
) : ViewModel() {

    private val _state = MutableStateFlow(RecipientSearchState())
    val state: StateFlow<RecipientSearchState> = _state.asStateFlow()

    private var searchJob: Job? = null

    fun onQueryChanged(query: String) {
        searchJob?.cancel()
        val phone = normalizePhone(query)
        if (phone == null) {
            _state.update { RecipientSearchState(query = query, invalidPhone = query.isNotBlank()) }
            return
        }
        _state.update { RecipientSearchState(query = query, loading = true) }
        searchJob = viewModelScope.launch {
            delay(SEARCH_DEBOUNCE_MS)
            recipientApi.findByPhone(phone)
                .onSuccess { found -> _state.update { it.copy(loading = false, recipient = found) } }
                .onFailure { _state.update { it.copy(loading = false, error = true) } }
        }
    }

    private fun normalizePhone(raw: String): String? {
        val digits = raw.filter(Char::isDigit)
        val national = when {
            digits.length == 11 && (digits.startsWith("7") || digits.startsWith("8")) -> digits.drop(1)
            digits.length == 10 && digits.startsWith("9") -> digits
            else -> return null
        }
        return "+7$national"
    }
}
EOF

put $P/RecipientSearchScreen.kt <<'EOF'
package ru.example.recipient

import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import ru.example.design.ErrorText
import ru.example.design.HintText
import ru.example.design.Progress
import ru.example.design.RecipientRow
import ru.example.design.SearchField

@Composable
fun RecipientSearchScreen(
    state: RecipientSearchState,
    onQueryChanged: (String) -> Unit,
) {
    Column {
        SearchField(value = state.query, onValueChange = onQueryChanged)
        when {
            state.invalidPhone -> HintText(stringResource(R.string.recipient_invalid_phone))
            state.loading -> Progress()
            state.error -> ErrorText(stringResource(R.string.recipient_search_error))
            state.recipient != null -> RecipientRow(state.recipient)
        }
    }
}
EOF

put feature-recipient/src/main/res/values/strings.xml <<'EOF'
<resources>
    <string name="recipient_invalid_phone">Введите номер телефона РФ</string>
    <string name="recipient_search_error">Не удалось найти получателя</string>
</resources>
EOF

put $T/RecipientSearchViewModelTest.kt <<'EOF'
package ru.example.recipient

import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.extension.ExtendWith
import ru.example.testing.MainDispatcherExtension

@ExtendWith(MainDispatcherExtension::class)
class RecipientSearchViewModelTest {

    private val api = FakeRecipientApi()
    private val viewModel = RecipientSearchViewModel(api)

    @Test
    fun `phone typed with 8 and brackets is searched in +7 format`() = runTest {
        viewModel.onQueryChanged("8 (900) 123-45-67")
        advanceTimeBy(301)
        runCurrent()
        assertEquals(listOf("+79001234567"), api.requestedPhones)
    }

    @Test
    fun `ten digit phone is searched in +7 format`() = runTest {
        viewModel.onQueryChanged("9001234567")
        advanceTimeBy(301)
        runCurrent()
        assertEquals(listOf("+79001234567"), api.requestedPhones)
    }

    @Test
    fun `not a russian phone shows hint and sends nothing`() = runTest {
        viewModel.onQueryChanged("12345")
        advanceTimeBy(301)
        runCurrent()
        assertTrue(viewModel.state.value.invalidPhone)
        assertEquals(emptyList<String>(), api.requestedPhones)
    }

    @Test
    fun `only the last query within debounce is sent`() = runTest {
        viewModel.onQueryChanged("+7 900 123-45-66")
        viewModel.onQueryChanged("+7 900 123-45-67")
        advanceTimeBy(301)
        runCurrent()
        assertEquals(listOf("+79001234567"), api.requestedPhones)
    }
}
EOF

put $T/FakeRecipientApi.kt <<'EOF'
package ru.example.recipient

import ru.example.network.recipient.Recipient
import ru.example.network.recipient.RecipientApi

class FakeRecipientApi : RecipientApi {
    val requestedPhones = mutableListOf<String>()

    override suspend fun findByPhone(phone: String): Result<Recipient> {
        requestedPhones += phone
        return Result.success(Recipient(name = "Анна С.", phone = phone))
    }
}
EOF

fx_end
