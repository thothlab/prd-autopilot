source "$(dirname "$0")/lib.sh"
fx_begin self-test
P=feature-transfer/src/main/kotlin/ru/example/transfer
T=feature-transfer/src/test/kotlin/ru/example/transfer

put $P/TransferState.kt <<'EOF'
package ru.example.transfer

import ru.example.money.Money

data class TransferState(
    val amount: Money = Money(kopecks = 0),
    val destination: Destination = Destination.SameBank,
)
EOF

put $P/TransferViewModel.kt <<'EOF'
package ru.example.transfer

import androidx.lifecycle.ViewModel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import ru.example.money.Money

class TransferViewModel : ViewModel() {

    private val _state = MutableStateFlow(TransferState())
    val state: StateFlow<TransferState> = _state.asStateFlow()

    fun onAmountChanged(amount: Money) {
        _state.update { it.copy(amount = amount) }
    }

    fun onDestinationChanged(destination: Destination) {
        _state.update { it.copy(destination = destination) }
    }
}
EOF

fx_after

put $P/fee/FeeCalculator.kt <<'EOF'
package ru.example.transfer.fee

import ru.example.money.Money
import ru.example.transfer.Destination

internal const val FEE_PERCENT = 1L
internal val MIN_FEE = Money(kopecks = 3_000)
internal val MAX_FEE = Money(kopecks = 150_000)

class FeeCalculator {

    fun fee(amount: Money, destination: Destination): Money = when (destination) {
        Destination.SameBank -> Money(kopecks = 0)
        Destination.OtherBank -> Money(
            kopecks = (amount.kopecks * FEE_PERCENT / 100).coerceIn(MIN_FEE.kopecks, MAX_FEE.kopecks),
        )
    }
}
EOF

put $P/TransferState.kt <<'EOF'
package ru.example.transfer

import ru.example.money.Money

data class TransferState(
    val amount: Money = Money(kopecks = 0),
    val destination: Destination = Destination.SameBank,
    val fee: Money = Money(kopecks = 0),
)
EOF

put $P/TransferViewModel.kt <<'EOF'
package ru.example.transfer

import androidx.lifecycle.ViewModel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import ru.example.money.Money
import ru.example.transfer.fee.FeeCalculator

class TransferViewModel(
    private val feeCalculator: FeeCalculator,
) : ViewModel() {

    private val _state = MutableStateFlow(TransferState())
    val state: StateFlow<TransferState> = _state.asStateFlow()

    fun onAmountChanged(amount: Money) {
        _state.update { it.copy(amount = amount, fee = feeCalculator.fee(amount, it.destination)) }
    }

    fun onDestinationChanged(destination: Destination) {
        _state.update { it.copy(destination = destination, fee = feeCalculator.fee(it.amount, destination)) }
    }
}
EOF

put $T/fee/FeeCalculatorTest.kt <<'EOF'
package ru.example.transfer.fee

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test
import org.junit.jupiter.params.ParameterizedTest
import org.junit.jupiter.params.provider.ValueSource
import ru.example.money.Money
import ru.example.transfer.Destination

class FeeCalculatorTest {

    private val calculator = FeeCalculator()

    @Test
    fun `transfer within the bank is free`() {
        assertEquals(Money(kopecks = 0), calculator.fee(Money(kopecks = 1_000_000), Destination.SameBank))
    }

    @ParameterizedTest
    @ValueSource(longs = [100_000, 1_000_000, 50_000_000])
    fun `other bank fee is percent of amount within bounds`(kopecks: Long) {
        val expected = Money(
            kopecks = (kopecks * FEE_PERCENT / 100).coerceIn(MIN_FEE.kopecks, MAX_FEE.kopecks),
        )
        assertEquals(expected, calculator.fee(Money(kopecks), Destination.OtherBank))
    }
}
EOF

fx_end
