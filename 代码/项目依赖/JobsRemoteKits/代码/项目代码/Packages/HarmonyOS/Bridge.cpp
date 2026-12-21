#include "JobsRemoteKits.h"
#include <node_api.h>
#include <cmath>
#include <type_traits>
#include <utility>

namespace {
template<typename T>
bool valid(double value) {
    if (!std::isfinite(value)) return false;
    if constexpr (std::is_integral_v<T>) {
        return value >= 0 && value <= UINT32_MAX && std::trunc(value) == value;
    }
    return true;
}

template<auto Fn>
struct Binding;

template<class R, class... Args, R (*Fn)(Args...)>
struct Binding<Fn> {
    template<size_t... Index>
    static napi_value call(napi_env env, const double* values, std::index_sequence<Index...>) {
        if (!(valid<Args>(values[Index]) && ...)) {
            napi_throw_range_error(env, nullptr, "Invalid numeric argument");
            return nullptr;
        }
        double value = Fn(static_cast<Args>(values[Index])...);
        napi_value result = nullptr;
        if (napi_create_double(env, value, &result) != napi_ok) return nullptr;
        return result;
    }

    static napi_value invoke(napi_env env, napi_callback_info info) {
        constexpr size_t arity = sizeof...(Args);
        napi_value args[arity + 1] = {};
        double numbers[arity + 1] = {};
        size_t count = arity + 1;
        if (napi_get_cb_info(env, info, &count, args, nullptr, nullptr) != napi_ok || count != arity) {
            napi_throw_type_error(env, nullptr, "Wrong argument count");
            return nullptr;
        }
        for (size_t index = 0; index < count; ++index) {
            if (napi_get_value_double(env, args[index], numbers + index) != napi_ok) {
                napi_throw_type_error(env, nullptr, "Number required");
                return nullptr;
            }
        }
        return call(env, numbers, std::index_sequence_for<Args...>{});
    }
};

napi_value registerKits(napi_env env, napi_value exports) {
#define JR_EXPORT(fn) {#fn, nullptr, Binding<fn>::invoke, nullptr, nullptr, nullptr, napi_default, nullptr}
    const napi_property_descriptor api[] = {
        JR_EXPORT(jr_new), JR_EXPORT(jr_free), JR_EXPORT(jr_start), JR_EXPORT(jr_request),
        JR_EXPORT(jr_deny), JR_EXPORT(jr_grant), JR_EXPORT(jr_revoke), JR_EXPORT(jr_stop),
        JR_EXPORT(jr_state), JR_EXPORT(jr_accept), JR_EXPORT(jr_map), JR_EXPORT(jr_pixel)
    };
#undef JR_EXPORT
    if (napi_define_properties(env, exports, sizeof(api) / sizeof(api[0]), api) != napi_ok) return nullptr;
    return exports;
}
}
NAPI_MODULE(jobs_remote_kits, registerKits)
