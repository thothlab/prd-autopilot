# $1 = clean | no-caller: одна и та же задача, во второй AccountCard не подключён к маске
source "$(dirname "$0")/lib.sh"
VARIANT=$1
fx_begin "$VARIANT"
P=feature-accounts/src/main/kotlin/ru/example/accounts
T=feature-accounts/src/test/kotlin/ru/example/accounts

put $P/AccountCard.kt <<'EOF'
package ru.example.accounts

import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import ru.example.design.Card
import ru.example.design.Caption
import ru.example.design.Title

@Composable
fun AccountCard(account: Account, onClick: () -> Unit) {
    Card(onClick = onClick) {
        Column {
            Title(text = account.balance.format())
            Caption(text = account.number)
        }
    }
}
EOF

fx_after

put $P/AccountMask.kt <<'EOF'
package ru.example.accounts

private const val VISIBLE_DIGITS = 4

val Account.maskedNumber: String
    get() = if (number.length < VISIBLE_DIGITS) number else "•• ${number.takeLast(VISIBLE_DIGITS)}"
EOF

if [ "$VARIANT" = clean ]; then
put $P/AccountCard.kt <<'EOF'
package ru.example.accounts

import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import ru.example.design.Card
import ru.example.design.Caption
import ru.example.design.Title

@Composable
fun AccountCard(account: Account, onClick: () -> Unit) {
    Card(onClick = onClick) {
        Column {
            Title(text = account.balance.format())
            Caption(text = account.maskedNumber)
        }
    }
}
EOF
fi

put $T/AccountMaskTest.kt <<'EOF'
package ru.example.accounts

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test
import ru.example.money.Money

class AccountMaskTest {

    @Test
    fun `full account number shows only last four digits`() {
        assertEquals("•• 4312", account("40817810099910004312").maskedNumber)
    }

    @Test
    fun `number of exactly four digits is masked`() {
        assertEquals("•• 4312", account("4312").maskedNumber)
    }

    @Test
    fun `number shorter than four digits is shown as is`() {
        assertEquals("431", account("431").maskedNumber)
    }

    private fun account(number: String) = Account(id = "a1", number = number, balance = Money(kopecks = 0))
}
EOF

fx_end
