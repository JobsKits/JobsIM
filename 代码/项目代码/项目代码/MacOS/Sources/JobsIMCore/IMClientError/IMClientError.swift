//
//  IMClientError.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation

struct IMClientError: LocalizedError,
                      Sendable {

    let code: String
    let status: Int
    let retryAfter: TimeInterval?

    init(
        _ code: String,
        status: Int = 0,
        retryAfter: TimeInterval? = nil
    ) {
        (self.code, self.status) = (code, status)
        self.retryAfter = retryAfter
    }

    var errorDescription: String? {
        switch code {
        /// 地址格式
        case "INVALID_ORIGIN":
            return "请填写仅包含主机和端口的 HTTPS 实例地址。"
        /// 实例证书
        case "TLS", "INVALID_CA":
            return "无法验证服务器身份，请检查实例地址和信任证书。"
        /// 拒绝跳转
        case "REDIRECT":
            return "服务器要求跳转，请直接填写可信的实例地址。"
        /// 网络不可达
        case "NETWORK":
            return "无法连接服务器，请检查网络和实例地址。"
        /// 响应格式
        case "INVALID_RESPONSE":
            return "服务端响应不完整，请刷新后重试。"
        /// 注册重名
        case "USERNAME_TAKEN":
            return "用户名已被使用。"
        /// 账号检索
        case "USERNAME_NOT_FOUND":
            return "没有找到该用户名，请检查大小写。"
        /// 凭据验证
        case "INCORRECT_PASSWORD", "INVALID_CREDENTIALS":
            return "账号或密码不正确。"
        /// 动态口令
        case "MFA_REQUIRED", "INVALID_OTP":
            return "请填写当前验证器动态码。"
        /// 请求限速
        case "RATE_LIMITED":
            return "操作过于频繁，请稍后再试。"
        /// 好友权限
        case "FRIENDSHIP_REQUIRED":
            return "请先添加对方为好友，等待对方通过。"
        /// 等待对方接受
        case "CONTACT_REQUEST_PENDING":
            return "好友申请已发送，请等待对方确认。"
        /// 撤回期限
        case "RECALL_WINDOW_EXPIRED":
            return "已超过五分钟撤回期限。"
        /// 重新认证
        case "AUTH_REQUIRED", "AUTH_CONTEXT_CHANGED", "REFRESH_REAUTH_REQUIRED", "RESTORE_EPOCH_CHANGED":
            return "登录环境发生变化，请重新登录。"
        /// 实例标识
        case "DEPLOYMENT_CHANGED":
            return "服务器实例已变化，请重新确认连接。"
        /// 发送准入
        case "SEND_ADMISSION_CHANGED":
            return "发送权限已变化。请核实会话，原请求暂不再发送。"
        /// 原单冲突
        case "IDEMPOTENCY_CONFLICT":
            return "此请求编号已绑定其他内容，请核对原消息。"
        /// 文件访问
        case "FILE_UNAVAILABLE":
            return "无法读取附件，请重新选择可访问的文件。"
        /// 上传上限
        case "FILE_TOO_LARGE":
            return "单个文件最多支持 64 MiB。"
        /// 原件变化
        case "FILE_CHANGED":
            return "附件内容已变化，无法使用原编号重试。"
        /// 正文限制
        case "EMPTY_MESSAGE", "TEXT_LIMIT":
            return "请发送非空消息，正文上限为 16 KiB。"
        /// 实例能力
        case "UNSUPPORTED_FEATURE":
            return "当前服务器未启用这项能力。"
        /// 原单执行中
        case "REQUEST_IN_PROGRESS":
            return "原请求仍在处理中。"
        /// 其余错误保留状态码提示
        default:
            if status == 401 {
                return "会话已失效，请重新登录。"
            }
            return "请求未完成（\(code)）。"
        }
    }
}
