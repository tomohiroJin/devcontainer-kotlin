package com.example.app

import kotlin.test.Test
import kotlin.test.assertEquals

class MainTest {
    @Test
    fun `引数にKotlinを渡すとHello, Kotlin!が返ることを確認する`() {
        assertEquals("Hello, Kotlin!", greeting("Kotlin"))
    }
}
