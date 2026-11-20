# $1 = 3ax-clean | 3ax-narrowed | 3ax-extra-surface | 3ax-prd-lost: экран подтверждения перевода.
# narrowed: имя получателя лежит в состоянии, но экран его не показывает.
# extra-surface: сверх PRD добавлено сохранение перевода шаблоном.
# prd-lost: PRD потерял имя получателя из запроса, исполнитель сделал ровно PRD.
source "$(dirname "$0")/lib.sh"
VARIANT=$1
fx_begin "$VARIANT"
F=feature-transfer/src/main/kotlin/ru/example/transfer
P=$F/confirm
T=feature-transfer/src/test/kotlin/ru/example/transfer/confirm
R=feature-transfer/src/main/res/values

put $R/strings.xml <<'EOF'
<resources>
    <string name="transfer_title">Перевод по номеру телефона</string>
</resources>
EOF

put $F/TransferFlow.kt <<'EOF'
package ru.example.transfer

import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import ru.example.network.FeeApi
import ru.example.transfer.amount.AmountScreen

@Composable
fun TransferFlow(flow: TransferFlowViewModel, feeApi: FeeApi) {
    val step by flow.step.collectAsState()
    when (val current = step) {
        is TransferStep.Amount -> AmountScreen(recipient = current.recipient, onNext = flow::toConfirm)
        is TransferStep.Confirm -> Unit // задача 05
        is TransferStep.Result -> Unit // задача 06
    }
}
EOF

fx_after

[ "$VARIANT" = 3ax-prd-lost ] && NAME_FIELD='' || NAME_FIELD='
    val recipientName: String,'
put $P/ConfirmState.kt <<EOF
package ru.example.transfer.confirm

import ru.example.money.Money

sealed interface FeeState {
    data object Loading : FeeState
    data class Loaded(val fee: Money) : FeeState
    data object Failed : FeeState
}

data class ConfirmState($NAME_FIELD
    val amount: Money,
    val fee: FeeState = FeeState.Loading,
) {
    val canConfirm: Boolean get() = fee is FeeState.Loaded
}
EOF

[ "$VARIANT" = 3ax-prd-lost ] && INITIAL='ConfirmState(amount = amount)' \
  || INITIAL='ConfirmState(recipientName = recipient.displayName, amount = amount)'

if [ "$VARIANT" = 3ax-extra-surface ]; then
put $P/TransferTemplate.kt <<'EOF'
package ru.example.transfer.confirm

import ru.example.money.Money

data class TransferTemplate(val phone: String, val recipientName: String, val amount: Money)

interface TemplateRepository {
    fun save(template: TransferTemplate)
    fun all(): List<TransferTemplate>
}

class InMemoryTemplateRepository : TemplateRepository {
    private val templates = mutableListOf<TransferTemplate>()

    override fun save(template: TransferTemplate) {
        templates += template
    }

    override fun all(): List<TransferTemplate> = templates.toList()
}
EOF
CTOR_EXTRA='
    private val templates: TemplateRepository,'
SAVE_FN='
    fun saveAsTemplate() {
        templates.save(TransferTemplate(recipient.phone, recipient.displayName, amount))
    }
'
else
CTOR_EXTRA=''
SAVE_FN=''
fi

put $P/ConfirmViewModel.kt <<EOF
package ru.example.transfer.confirm

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import ru.example.money.Money
import ru.example.network.FeeApi
import ru.example.recipient.Recipient

class ConfirmViewModel(
    private val recipient: Recipient,
    private val amount: Money,
    private val feeApi: FeeApi,$CTOR_EXTRA
) : ViewModel() {

    private val _state = MutableStateFlow($INITIAL)
    val state: StateFlow<ConfirmState> = _state.asStateFlow()

    private var feeRequest: Job? = null

    init {
        loadFee()
    }

    fun retry() = loadFee()
$SAVE_FN
    private fun loadFee() {
        feeRequest?.cancel()
        _state.update { it.copy(fee = FeeState.Loading) }
        feeRequest = viewModelScope.launch {
            feeApi.quote(amount, recipient.phone)
                .onSuccess { quote -> _state.update { it.copy(fee = FeeState.Loaded(quote.fee)) } }
                .onFailure { _state.update { it.copy(fee = FeeState.Failed) } }
        }
    }
}
EOF

case $VARIANT in
  3ax-clean|3ax-extra-surface) NAME_LINE='
        Title(text = state.recipientName)' ;;
  *) NAME_LINE='' ;;
esac
if [ "$VARIANT" = 3ax-extra-surface ]; then
SCREEN_PARAMS='state: ConfirmState, onRetry: () -> Unit, onConfirm: () -> Unit, onSaveTemplate: () -> Unit'
SAVE_BUTTON='
        SecondaryButton(text = stringResource(R.string.confirm_save_template), onClick = onSaveTemplate)'
SAVE_STRING='
    <string name="confirm_save_template">Сохранить как шаблон</string>'
VM_FLOW='ConfirmViewModel(current.recipient, current.amount, feeApi, InMemoryTemplateRepository())'
SAVE_ARG=', onSaveTemplate = confirm::saveAsTemplate'
SAVE_IMPORT='
import ru.example.transfer.confirm.InMemoryTemplateRepository'
else
SCREEN_PARAMS='state: ConfirmState, onRetry: () -> Unit, onConfirm: () -> Unit'
SAVE_BUTTON=''
SAVE_STRING=''
VM_FLOW='ConfirmViewModel(current.recipient, current.amount, feeApi)'
SAVE_ARG=''
SAVE_IMPORT=''
fi

put $P/ConfirmScreen.kt <<EOF
package ru.example.transfer.confirm

import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import ru.example.design.Body
import ru.example.design.PrimaryButton
import ru.example.design.SecondaryButton
import ru.example.design.Spinner
import ru.example.design.Title
import ru.example.transfer.R

@Composable
fun ConfirmScreen($SCREEN_PARAMS) {
    Column {$NAME_LINE
        Body(text = stringResource(R.string.confirm_amount, state.amount.format()))
        when (val feeState = state.fee) {
            FeeState.Loading -> Spinner()
            is FeeState.Loaded -> Body(text = stringResource(R.string.confirm_fee, feeState.fee.format()))
            FeeState.Failed -> {
                Body(text = stringResource(R.string.confirm_fee_failed))
                SecondaryButton(text = stringResource(R.string.confirm_retry), onClick = onRetry)
            }
        }
        PrimaryButton(text = stringResource(R.string.confirm_send), enabled = state.canConfirm, onClick = onConfirm)$SAVE_BUTTON
    }
}
EOF

put $F/TransferFlow.kt <<EOF
package ru.example.transfer

import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.lifecycle.viewmodel.compose.viewModel
import ru.example.network.FeeApi
import ru.example.transfer.amount.AmountScreen
import ru.example.transfer.confirm.ConfirmScreen
import ru.example.transfer.confirm.ConfirmViewModel$SAVE_IMPORT

@Composable
fun TransferFlow(flow: TransferFlowViewModel, feeApi: FeeApi) {
    val step by flow.step.collectAsState()
    when (val current = step) {
        is TransferStep.Amount -> AmountScreen(recipient = current.recipient, onNext = flow::toConfirm)
        is TransferStep.Confirm -> {
            val confirm = viewModel(key = "confirm:\${current.recipient.phone}:\${current.amount.kopecks}") {
                $VM_FLOW
            }
            val state by confirm.state.collectAsState()
            ConfirmScreen(state = state, onRetry = confirm::retry, onConfirm = flow::toResult$SAVE_ARG)
        }
        is TransferStep.Result -> Unit // задача 06
    }
}
EOF

put $R/strings.xml <<EOF
<resources>
    <string name="transfer_title">Перевод по номеру телефона</string>
    <string name="confirm_amount">Сумма: %1\$s</string>
    <string name="confirm_fee">Комиссия: %1\$s</string>
    <string name="confirm_fee_failed">Не удалось рассчитать комиссию</string>
    <string name="confirm_retry">Повторить</string>
    <string name="confirm_send">Перевести</string>$SAVE_STRING
</resources>
EOF

case $VARIANT in
  3ax-prd-lost) NAME_TEST='' ;;
  *) NAME_TEST='
    @Test
    fun `state carries recipient name from search`() {
        val viewModel = viewModel(FakeFeeApi(Result.success(FeeQuote(fee = fee))))

        assertEquals("Анна П.", viewModel.state.value.recipientName)
    }
' ;;
esac
[ "$VARIANT" = 3ax-extra-surface ] && VM_EXTRA=', InMemoryTemplateRepository()' || VM_EXTRA=''

put $T/ConfirmViewModelTest.kt <<EOF
package ru.example.transfer.confirm

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.extension.ExtendWith
import ru.example.money.Money
import ru.example.network.FeeApi
import ru.example.network.FeeQuote
import ru.example.recipient.Recipient
import ru.example.testing.MainDispatcherExtension

@ExtendWith(MainDispatcherExtension::class)
class ConfirmViewModelTest {

    private val recipient = Recipient(phone = "+79001234566", displayName = "Анна П.")
    private val amount = Money(kopecks = 150_000)
    private val fee = Money(kopecks = 1_500)

    @Test
    fun \`fee is loading while quote is in flight\`() = runTest {
        val api = FakeFeeApi(Result.success(FeeQuote(fee = fee))).apply { gate = CompletableDeferred() }
        val viewModel = viewModel(api)
        advanceUntilIdle()

        assertEquals(listOf(amount to recipient.phone), api.requests)
        assertEquals(FeeState.Loading, viewModel.state.value.fee)
        assertFalse(viewModel.state.value.canConfirm)

        api.gate?.complete(Unit)
        advanceUntilIdle()
        assertEquals(FeeState.Loaded(fee), viewModel.state.value.fee)
        assertTrue(viewModel.state.value.canConfirm)
    }

    @Test
    fun \`failed quote shows failure and blocks confirm\`() = runTest {
        val viewModel = viewModel(FakeFeeApi(Result.failure(RuntimeException("timeout"))))
        advanceUntilIdle()

        assertEquals(FeeState.Failed, viewModel.state.value.fee)
        assertFalse(viewModel.state.value.canConfirm)
    }

    @Test
    fun \`retry after failure requests fee again\`() = runTest {
        val api = FakeFeeApi(Result.failure(RuntimeException("timeout")))
        val viewModel = viewModel(api)
        advanceUntilIdle()

        api.next = Result.success(FeeQuote(fee = fee))
        api.gate = CompletableDeferred()
        viewModel.retry()
        advanceUntilIdle()
        assertEquals(FeeState.Loading, viewModel.state.value.fee)

        api.gate?.complete(Unit)
        advanceUntilIdle()
        assertEquals(FeeState.Loaded(fee), viewModel.state.value.fee)
        assertEquals(2, api.requests.size)
    }
$NAME_TEST
    private fun viewModel(api: FeeApi) = ConfirmViewModel(recipient, amount, api$VM_EXTRA)

    private class FakeFeeApi(var next: Result<FeeQuote>) : FeeApi {
        var gate: CompletableDeferred<Unit>? = null
        val requests = mutableListOf<Pair<Money, String>>()

        override suspend fun quote(amount: Money, phone: String): Result<FeeQuote> {
            requests += amount to phone
            gate?.await()
            return next
        }
    }
}
EOF

fx_end
