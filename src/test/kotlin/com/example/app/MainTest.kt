package com.example.app

import kotlin.test.Test
import kotlin.test.assertEquals

class MainTest {
    @Test
    fun `greeting embeds the given name`() {
        assertEquals("Hello, Kotlin!", greeting("Kotlin"))
    }
}
