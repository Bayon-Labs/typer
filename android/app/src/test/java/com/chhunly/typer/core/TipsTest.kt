package com.chhunly.typer.core

import org.junit.Assert.assertEquals
import org.junit.Test

class TipsTest {
    private fun ctx(idle: Boolean = true, composing: Boolean = false, suggestions: Int = 0, sing: Boolean = true) =
        Tip.Context(idle, composing, suggestions, sing)

    @Test fun oneAtATimeInOrder() {
        assertEquals(null, Tip.current(emptySet(), ctx()))  // pick waits for a Phrase; layout must not jump ahead
        assertEquals(Tip.PICK, Tip.current(emptySet(), ctx(composing = true, suggestions = 3)))
        assertEquals(Tip.LIST, Tip.current(setOf(Tip.PICK), ctx(composing = true, suggestions = 3)))
        assertEquals(null, Tip.current(setOf(Tip.PICK), ctx(composing = true, suggestions = 1)))
        assertEquals(Tip.LAYOUT, Tip.current(setOf(Tip.PICK, Tip.LIST), ctx()))
        assertEquals(null, Tip.current(setOf(Tip.PICK, Tip.LIST), ctx(sing = false)))
        assertEquals(Tip.MODE, Tip.current(setOf(Tip.PICK, Tip.LIST, Tip.LAYOUT), ctx()))
        assertEquals(null, Tip.current(Tip.entries.toSet(), ctx()))
        assertEquals(null, Tip.current(emptySet(), ctx(idle = false, composing = true, suggestions = 3)))
    }
}
