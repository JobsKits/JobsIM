package com.jobs.example

import com.jobskits.remote.Session

// Kotlin 宿主演示到期前收回授权。仅处理本机演练事件。
fun checkConsent(approved: Boolean): Boolean = Session().use { session ->
    if (!session.start() || !session.request()) return@use false
    if (!approved) return@use session.deny() && session.state() == Session.VIEWING
    val revision = session.grant(30_000)
    revision > 0 && session.accept(revision, 1) &&
        !session.accept(revision, 1) &&
        session.revoke() && !session.accept(revision, 2)
}
