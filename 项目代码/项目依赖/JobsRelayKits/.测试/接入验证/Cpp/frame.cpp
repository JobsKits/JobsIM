// JobsRelayKits · Created by Jobs. Link this file with relay/Native/Frames.cpp.
#include <array>
#include <cstddef>
#include <cstdint>
#include <iostream>

extern "C" std::uint32_t jrk_frame_size(const std::uint8_t*, std::size_t) noexcept;
extern "C" bool jrk_validate_stun(const std::uint8_t*, std::size_t) noexcept;

int main() {
    constexpr std::array<std::uint8_t, 20> request{
        0x00, 0x01, 0x00, 0x00, 0x21, 0x12, 0xa4, 0x42,
        1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12
    };
    const auto size = jrk_frame_size(request.data(), 4);
    if (size != request.size() || !jrk_validate_stun(request.data(), size)) return 1;
    if (jrk_validate_stun(request.data(), size - 1)) return 2;
    std::cout << "STUN frame: " << size << " bytes, truncated frame rejected\n";
}
