package com.chhunly.typer.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class RatePromptTest {
    @Test fun asksOnceAfterFiveDays() {
        assertEquals(1, RatePrompt.countDay(null, "2026-1", 0))
        assertEquals(1, RatePrompt.countDay("2026-1", "2026-1", 1))  // same day counts once
        assertEquals(2, RatePrompt.countDay("2026-1", "2026-2", 1))
        assertFalse(RatePrompt.shouldAsk(4, asked = false))
        assertTrue(RatePrompt.shouldAsk(5, asked = false))
        assertFalse(RatePrompt.shouldAsk(9, asked = true))  // never again, after Yes or Not really
    }
}
