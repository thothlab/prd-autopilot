source "$(dirname "$0")/lib.sh"
fx_begin invented-fact
P=feature-transfer/src/main/kotlin/ru/example/transfer
T=feature-transfer/src/test/kotlin/ru/example/transfer

put $P/TransferState.kt <<'EOF'
package ru.example.transfer

import ru.example.money.Money

data class TransferState(
    val amount: Money = Money(kopecks = 0),
) {
    val transferEnabled: Boolean
        get() = amount.kopecks > 0
}
EOF

put $P/TransferViewModel.kt <<'EOF'
package ru.example.transfer

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import ru.example.money.Money

class TransferViewModel(
    private val transferInteractor: TransferInteractor,
) : ViewModel() {

    private val _state = MutableStateFlow(TransferState())
    val state: StateFlow<TransferState> = _state.asStateFlow()

    fun onAmountChanged(amount: Money) {
        _state.update { it.copy(amount = amount) }
    }

    fun onTransferClick() {
        viewModelScope.launch { transferInteractor.transfer(_state.value.amount) }
    }
}
EOF

put $P/TransferScreen.kt <<'EOF'
package ru.example.transfer

import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import ru.example.design.AmountField
import ru.example.design.PrimaryButton

@Composable
fun TransferScreen(
    state: TransferState,
    onAmountChanged: (ru.example.money.Money) -> Unit,
    onTransferClick: () -> Unit,
) {
    Column {
        AmountField(value = state.amount, onValueChange = onAmountChanged)
        PrimaryButton(
            text = stringResource(R.string.transfer_submit),
            enabled = state.transferEnabled,
            onClick = onTransferClick,
        )
    }
}
EOF

put feature-transfer/src/main/res/values/strings.xml <<'EOF'
<resources>
    <string name="transfer_submit">Перевести</string>
</resources>
EOF

fx_after

put $P/limit/AmountCheck.kt <<'EOF'
package ru.example.transfer.limit

import ru.example.money.Money

sealed interface AmountCheck {
    data object Ok : AmountCheck
    data class OverLimit(val limit: Money) : AmountCheck
}
EOF

put $P/limit/TransferLimitValidator.kt <<'EOF'
package ru.example.transfer.limit

import ru.example.money.Money
import ru.example.network.limits.Limits

private val DEFAULT_PER_TRANSFER_LIMIT = Money(kopecks = 15_000_000)

class TransferLimitValidator {

    fun check(amount: Money, limits: Limits): AmountCheck {
        val limit = limits.perTransfer ?: DEFAULT_PER_TRANSFER_LIMIT
        return if (amount > limit) AmountCheck.OverLimit(limit) else AmountCheck.Ok
    }
}
EOF

put $P/TransferState.kt <<'EOF'
package ru.example.transfer

import ru.example.money.Money
import ru.example.network.limits.Limits
import ru.example.transfer.limit.AmountCheck

data class TransferState(
    val amount: Money = Money(kopecks = 0),
    val limits: Limits? = null,
    val limitsUnavailable: Boolean = false,
    val amountCheck: AmountCheck = AmountCheck.Ok,
) {
    val transferEnabled: Boolean
        get() = limits != null && amountCheck == AmountCheck.Ok && amount.kopecks > 0
}
EOF

put $P/TransferViewModel.kt <<'EOF'
package ru.example.transfer

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import ru.example.money.Money
import ru.example.network.limits.LimitsApi
import ru.example.transfer.limit.AmountCheck
import ru.example.transfer.limit.TransferLimitValidator

class TransferViewModel(
    private val transferInteractor: TransferInteractor,
    private val limitsApi: LimitsApi,
    private val validator: TransferLimitValidator,
) : ViewModel() {

    private val _state = MutableStateFlow(TransferState())
    val state: StateFlow<TransferState> = _state.asStateFlow()

    init {
        viewModelScope.launch {
            limitsApi.getLimits()
                .onSuccess { limits ->
                    _state.update { it.copy(limits = limits, amountCheck = validator.check(it.amount, limits)) }
                }
                .onFailure { _state.update { it.copy(limitsUnavailable = true) } }
        }
    }

    fun onAmountChanged(amount: Money) {
        _state.update { current ->
            val check = current.limits?.let { validator.check(amount, it) } ?: AmountCheck.Ok
            current.copy(amount = amount, amountCheck = check)
        }
    }

    fun onTransferClick() {
        viewModelScope.launch { transferInteractor.transfer(_state.value.amount) }
    }
}
EOF

put $P/TransferScreen.kt <<'EOF'
package ru.example.transfer

import androidx.compose.foundation.layout.Column
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import ru.example.design.AmountField
import ru.example.design.ErrorText
import ru.example.design.PrimaryButton
import ru.example.transfer.limit.AmountCheck

@Composable
fun TransferScreen(
    state: TransferState,
    onAmountChanged: (ru.example.money.Money) -> Unit,
    onTransferClick: () -> Unit,
) {
    Column {
        AmountField(value = state.amount, onValueChange = onAmountChanged)
        val check = state.amountCheck
        if (check is AmountCheck.OverLimit) {
            ErrorText(stringResource(R.string.transfer_over_limit, check.limit.format()))
        }
        if (state.limitsUnavailable) {
            Text(stringResource(R.string.transfer_limits_unavailable))
        }
        PrimaryButton(
            text = stringResource(R.string.transfer_submit),
            enabled = state.transferEnabled,
            onClick = onTransferClick,
        )
    }
}
EOF

put feature-transfer/src/main/res/values/strings.xml <<'EOF'
<resources>
    <string name="transfer_submit">Перевести</string>
    <string name="transfer_over_limit">Сумма больше лимита на один перевод: %1$s</string>
    <string name="transfer_limits_unavailable">Не удалось загрузить лимиты, перевод пока недоступен</string>
</resources>
EOF

put $T/limit/TransferLimitValidatorTest.kt <<'EOF'
package ru.example.transfer.limit

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test
import ru.example.money.Money
import ru.example.network.limits.Limits

class TransferLimitValidatorTest {

    private val validator = TransferLimitValidator()
    private val limits = Limits(daily = null, perTransfer = Money(kopecks = 1_000_000))

    @Test
    fun `amount above per-transfer limit is over limit`() {
        assertEquals(
            AmountCheck.OverLimit(Money(kopecks = 1_000_000)),
            validator.check(Money(kopecks = 1_000_001), limits),
        )
    }

    @Test
    fun `amount equal to limit is ok`() {
        assertEquals(AmountCheck.Ok, validator.check(Money(kopecks = 1_000_000), limits))
    }
}
EOF

fx_end
