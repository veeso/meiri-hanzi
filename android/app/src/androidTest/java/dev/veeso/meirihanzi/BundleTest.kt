// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class BundleTest {
    @Test fun installedCatalog() {
        val ctx = InstrumentationRegistry.getInstrumentation().targetContext
        val files = ctx.assets.list("")!!.toSet()
        val required = setOf("lessons.json", "schedules.json", "word-orders.json",
            "catalog.json", "strokes.json", "ARPHICPL.TXT", "CC-BY-SA-4.0.txt",
            "LICENSE-Unicode.txt", "LICENSE-ofou-hsk.txt")
        assertTrue(files.containsAll(required))
        assertTrue(files.intersect(setOf("seeds.json", "batches.json",
            "word-summaries.json", "curation.json")).isEmpty())
        required.forEach { name -> ctx.assets.open(name).use { assertTrue(it.read() >= 0) } }
    }
}
