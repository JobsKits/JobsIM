// ContactAlphabet.kt
// JobsIM
// Created by Jobs on 2026年12月12日，星期六.

package com.jobs.im

import android.icu.text.AlphabeticIndex
import java.text.Collator
import java.util.Locale

internal object ContactAlphabet {
    private val locale = Locale.SIMPLIFIED_CHINESE
    private val index = AlphabeticIndex<Person>(locale).buildImmutableIndex()

    fun groups(contacts: List<Person>): Map<String, List<Person>> {
        val collator = Collator.getInstance(locale)
        return contacts.sortedWith(compareBy(collator, Person::name))
            .groupBy { person ->
                val label = index.getBucket(index.getBucketIndex(person.name))?.label.orEmpty()
                label.singleOrNull()?.takeIf { it in 'A'..'Z' }?.toString() ?: "#"
            }
            .toSortedMap(compareBy { if (it == "#") "ZZ" else it })
    }
}
