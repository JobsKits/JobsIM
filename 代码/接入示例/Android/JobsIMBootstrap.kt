package jobsim.example

import java.net.HttpURLConnection
import java.net.URL
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject

// 从 Activity 的 lifecycleScope 调用，网络 I/O 在后台执行。
suspend fun jobsIMServerName(origin: URL, expectedID: String): String = withContext(Dispatchers.IO) {
    require(origin.protocol == "https" && origin.host.isNotBlank() && origin.userInfo == null)
    require(expectedID.isNotBlank())
    val connection = URL(origin, "/api/bootstrap").openConnection() as HttpURLConnection
    try {
        connection.connectTimeout = 8000
        connection.readTimeout = 8000
        connection.instanceFollowRedirects = false
        connection.useCaches = false
        check(connection.responseCode == 200) { "JobsIM HTTP ${connection.responseCode}" }
        val result = connection.inputStream.bufferedReader().use { JSONObject(it.readText()) }
        check(result.get("protocolVersion") == "1" && result.get("deploymentId") == expectedID) {
            "协议版本或部署标识无效"
        }
        val name = result.get("name")
        check(name is String && name.isNotBlank()) { "服务名称无效" }
        name
    } finally {
        connection.disconnect()
    }
}
