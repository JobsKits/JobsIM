package com.jobskits.remote

fun checkKotlin(): Boolean {
    val session = Session()
    try {
        if (!session.start() || !session.request()) return false
        val grant = session.grant(30_000)
        return session.accept(grant, 1) && session.revoke() && !session.accept(grant, 2)
    } finally {
        session.close()
    }
}
