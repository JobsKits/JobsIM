// The stream adapter never retains Rust memory. Wire length excludes channel padding.
#include <cstdint>
#include <cstddef>

static std::uint16_t word(const std::uint8_t *p) noexcept {
    return static_cast<std::uint16_t>((p[0] << 8) | p[1]);
}

extern "C" std::uint32_t jrk_frame_size(const std::uint8_t *data, std::size_t len) noexcept {
    if (!data || len < 4) return 0;
    const auto type = word(data);
    const auto payload = word(data + 2);
    if (type < 0x4000 && payload % 4 == 0) return 20u + payload;
    if (type >= 0x4000 && type <= 0x7fff) return 4u + payload;
    return 0;
}

// Bound allocation work before handing an untrusted datagram to the STUN decoder.
extern "C" bool jrk_validate_stun(const std::uint8_t *data, std::size_t len) noexcept {
    if (!data || len < 20 || data[0] >= 64 || jrk_frame_size(data, len) != len) return false;
    if (word(data + 4) != 0x2112 || word(data + 6) != 0xa442) return false;
    unsigned count = 0;
    bool signedPartEnded = false;
    for (std::size_t pos = 20; pos < len; ) {
        if (++count > 64 || len - pos < 4) return false;
        const auto tag = word(data + pos);
        const auto size = word(data + pos + 2);
        pos += 4 + ((size + 3u) & ~3u);
        if (pos > len || (signedPartEnded && tag != 0x8028)) return false;
        if (tag == 0x8028 && (size != 4 || pos != len)) return false;
        if (tag == 0x0008) {
            if (size != 20) return false;
            signedPartEnded = true;
        }
    }
    return true;
}
