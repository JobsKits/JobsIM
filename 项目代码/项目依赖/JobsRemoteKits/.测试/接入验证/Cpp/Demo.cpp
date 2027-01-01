#include "RemoteSession.hpp"

#include <chrono>
#include <iostream>
#include <sstream>
#include <string>

extern "C" int jr_desktop_contract();

using namespace jobs::remote;
using Clock = std::chrono::steady_clock;

int main(int argc, char** argv) {
    if (argc == 2 && std::string(argv[1]) == "--verify") {
        const int result = jr_desktop_contract();
        std::cout << "JobsRemoteKits Desktop contract " << result << '\n';
        return result;
    }
    Session session;
    if (!session.valid()) return 1;
    const auto origin = Clock::now();
    const auto now = [origin]() {
        return std::chrono::duration<double, std::milli>(Clock::now() - origin).count();
    };
    uint32_t grant = 0;
    uint32_t sequence = 0;
    std::cout << "JobsRemoteKits · 本地授权练习，只操作示例坐标，未连接远端。\n"
              << "画面 400 × 240，映射目标 800 × 480。输入 click 300 120 试一次。\n"
              << "share 开始 | request 申请 | deny 拒绝 | allow 允许 30 秒\n"
              << "revoke 收回 | stop 结束共享 | quit 退出\n";
    for (;;) {
        constexpr const char* phases[]{"未共享", "仅观看", "待授权", "控制中"};
        std::cout << phases[static_cast<unsigned>(session.phase(now()))] << " > " << std::flush;
        std::string line;
        if (!std::getline(std::cin, line)) break;
        std::istringstream input(line);
        std::string command;
        input >> command;
        if (command == "quit") break;
        bool success = false;
        if (command == "share") success = session.start();
        else if (command == "request") success = session.request();
        else if (command == "deny") success = session.deny();
        else if (command == "allow") {
            if (const auto revision = session.grant(now(), 30000)) {
                grant = revision;
                sequence = 0;
                success = true;
            }
        } else if (command == "revoke") success = session.revoke();
        else if (command == "stop") success = session.stop();
        else if (command == "click") {
            double x, y;
            if (input >> x >> y) {
                auto point = session.accept(Position::fromView(x, y, 400, 240),
                                            800, 480, grant, ++sequence, now());
                success = point.valid();
                if (success) std::cout << "已接受 (" << point.x << ", " << point.y << ")\n";
            }
        }
        if (!success) std::cout << "已拦截，请检查命令、坐标或控制权限。\n";
    }
    return 0;
}
