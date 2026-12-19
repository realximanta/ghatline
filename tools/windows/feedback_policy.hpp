// GHATLINE: bounded, expiring per-wheel force commands (not global motor gain).
#pragma once
#include <charconv>
#include <cstdint>
#include <string_view>
namespace ghatline {
constexpr int hard_cap = 180;              // thousandths of full torque
constexpr int command_age_ms = 150;
constexpr int effect_ms = 100;             // device-side expiry survives process failure
constexpr int idle_ms = 300;               // native loop kills a stalled stream
enum class Kind { force, stop, bad };
struct Command { Kind kind; int value; };
template<class T> inline bool number(std::string_view s, T& out) {
    if (s.empty()) return false;
    auto r = std::from_chars(s.data(), s.data() + s.size(), out);
    return r.ec == std::errc{} && r.ptr == s.data() + s.size();
}
inline Command parse(std::string_view line, std::int64_t now, std::int64_t& last) {
    if (line == "Q") return {Kind::stop, 0};
    if (line.substr(0,2) != "F " || line.size() > 48) return {Kind::bad, 0};
    line.remove_prefix(2);
    auto p = line.find(' ');
    std::int64_t stamp = 0;
    int value = 0;
    if (p == std::string_view::npos || !number(line.substr(0,p),stamp) ||
        !number(line.substr(p+1),value) || stamp <= last || stamp <= 0 ||
        stamp > now || stamp < now-command_age_ms || value < -hard_cap || value > hard_cap)
        return {Kind::bad, 0};
    last = stamp;
    return {Kind::force, value};
}
inline bool self_test() {
    std::int64_t last = 0;
    auto good = parse("F 1000 -180", 1001, last);
    if (good.kind != Kind::force || good.value != -180) return false;
    for (auto line : {"F 1000 90","F 1001 181","F 1001 -181","F 1001 1x","F 1001 nan",
                      "F 1001 2 3","F -3 12","F 3000 12","FF 1020 0","F 0 0","Q stuff"})
        if (parse(line, 1020, last).kind != Kind::bad) return false;
    if (parse("F 1001 0", 2000, last).kind != Kind::bad) return false;
    if (parse("F 2000 180", 2000, last).kind != Kind::force) return false;
    return parse("Q", 2000, last).kind == Kind::stop;
}
}
