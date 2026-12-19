// GHATLINE original, optional Windows 10/11 racing-wheel bridge. No driver,
// network, administrator rights, global gain change or gamepad-rumble fallback.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.Numerics.h>
#include <winrt/Windows.Gaming.Input.h>
#include <winrt/Windows.Gaming.Input.ForceFeedback.h>
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdio>
#include <memory>
#include <string>
#include "feedback_policy.hpp"

namespace gi = winrt::Windows::Gaming::Input;
namespace ff = winrt::Windows::Gaming::Input::ForceFeedback;
using namespace std::chrono_literals;
using steady = std::chrono::steady_clock;
using Wheel = gi::RacingWheel;

static bool send_code(char c) {
    DWORD sent = 0;
    return WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), &c, 1, &sent, nullptr) && sent == 1;
}
static bool game_has_focus(DWORD pid) {
    DWORD foreground = 0;
    HWND hwnd = GetForegroundWindow();
    if (hwnd) GetWindowThreadProcessId(hwnd, &foreground);
    return hwnd && foreground == pid;
}
static std::int64_t utc_ms() {
    return std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::system_clock::now().time_since_epoch()).count();
}
struct Handle {
    HANDLE h;
    ~Handle() { if (h) CloseHandle(h); }
};
struct Loaded {
    ff::ForceFeedbackMotor motor{nullptr};
    ff::ConstantForceEffect effect{nullptr};
    ~Loaded() {
        if (effect && motor) {
            try { effect.Stop(); } catch (...) {}
            try { motor.TryUnloadEffectAsync(effect).get(); } catch (...) {}
        }
    }
};
// Re-enumerate only during discovery; never transfer a live effect to a
// different wheel if it happens to have the same model or Windows device index.
static Wheel match(unsigned vid, unsigned pid, unsigned& matches) {
    Wheel selected{nullptr};
    matches = 0;
    for (auto const& w : Wheel::RacingWheels()) {
        const auto raw = gi::RawGameController::FromGameController(w);
        if (raw && raw.HardwareVendorId() == vid && raw.HardwareProductId() == pid) {
            ++matches;
            selected = w;
        }
    }
    return selected;
}
static int serve(DWORD pid, unsigned vid, unsigned product) {
    const auto in = GetStdHandle(STD_INPUT_HANDLE);
    Handle parent{OpenProcess(SYNCHRONIZE, FALSE, pid)};
    if (!parent.h || GetFileType(in) != FILE_TYPE_PIPE || !game_has_focus(pid)) { send_code('F'); return 2; }
    // Registration before discovery lets WGI populate controllers already attached.
    auto added = Wheel::RacingWheelAdded(winrt::auto_revoke, [](auto const&, auto const&) {});
    Wheel wheel{nullptr};
    unsigned count = 0;
    for (int i = 0; i < 20; ++i) {
        wheel = match(vid, product, count);
        if (count || !game_has_focus(pid)) break;
        Sleep(50);
    }
    if (!game_has_focus(pid)) { send_code('F'); return 2; }
    if (count != 1) { send_code(count ? 'A' : 'N'); return 2; }
    auto unplugged = std::make_shared<std::atomic<bool>>(false);
    auto removed = Wheel::RacingWheelRemoved(winrt::auto_revoke, [wheel,unplugged](auto const&, Wheel const& gone) {
        if (gone == wheel) unplugged->store(true);
    });
    // Close race between first enumeration and the removal subscription.
    if (match(vid, product, count) != wheel || count != 1) { send_code('D'); return 2; }

    Loaded bound;
    bound.motor = wheel.WheelMotor();
    auto axis_x = static_cast<unsigned>(ff::ForceFeedbackEffectAxes::X);
    if (!bound.motor || !(static_cast<unsigned>(bound.motor.SupportedAxes()) & axis_x)) { send_code('M'); return 2; }
    bound.effect = ff::ConstantForceEffect();
    bound.effect.SetParameters({0.0f,0.0f,0.0f}, std::chrono::milliseconds(ghatline::effect_ms));
    if (bound.motor.LoadEffectAsync(bound.effect).get() != ff::ForceFeedbackLoadEffectResult::Succeeded) { send_code('M'); return 2; }
    if (!game_has_focus(pid) || unplugged->load() || WaitForSingleObject(parent.h, 0) != WAIT_TIMEOUT) { send_code('F'); return 2; }
    if (!send_code('R')) return 2;
    std::string pending;
    auto last_good = steady::now();
    std::int64_t last_stamp = 0;
    bool applied = false;
    for (;;) {
        if (WaitForSingleObject(parent.h, 0) != WAIT_TIMEOUT) break;
        if (unplugged->load()) { send_code('D'); break; }
        if (!game_has_focus(pid)) { send_code('F'); break; }
        if (steady::now()-last_good > std::chrono::milliseconds(ghatline::idle_ms)) { send_code('T'); break; }
        DWORD available = 0;
        if (!PeekNamedPipe(in, nullptr, 0, nullptr, &available, nullptr)) break;
        if (!available) { Sleep(8); continue; }
        if (available > 512) break;
        char bytes[513];
        DWORD got = 0;
        if (!ReadFile(in, bytes, available, &got, nullptr) || !got) break;
        pending.append(bytes, got);
        if (pending.size() > 600) break;
        // Only most recent complete frame gets applied; Q/invalid always wins.
        bool has = false;
        int magnitude = 0;
        for (;;) {
            auto pos = pending.find('\n');
            if (pos == std::string::npos) break;
            auto cmd = ghatline::parse(std::string_view(pending).substr(0, pos), utc_ms(), last_stamp);
            pending.erase(0,pos+1);
            if (cmd.kind != ghatline::Kind::force) return 0;
            magnitude = cmd.value;
            has = true;
        }
        if (pending.size() > 48) break;
        if (!has) continue;
        if (!game_has_focus(pid) || unplugged->load()) break;
        last_good = steady::now();
        if (!magnitude) {
            if (applied) bound.effect.Stop();
            applied = false;
        } else {
            bound.effect.SetParameters({magnitude / 1000.0f,0.0f,0.0f}, std::chrono::milliseconds(ghatline::effect_ms));
            bound.effect.Start();
            applied = true;
        }
    }
    return 0;
}
int main(int argc, char** argv) {
    try {
        if (argc == 2 && std::string_view(argv[1]) == "--self-test") {
            if (!ghatline::self_test()) return 1;
            std::puts("GHATLINE_M12_NATIVE_POLICY_PASS"); return 0;
        }
        winrt::init_apartment(winrt::apartment_type::multi_threaded);
        if (argc == 2 && std::string_view(argv[1]) == "--probe") {
            // Diagnostic does not create a force effect or start a motor.
            auto added = Wheel::RacingWheelAdded(winrt::auto_revoke, [](auto const&, auto const&) {});
            Sleep(200);
            auto wheels = Wheel::RacingWheels();
            unsigned motors = 0;
            for (auto const& wheel : wheels) if (wheel.WheelMotor()) ++motors;
            std::printf("GHATLINE_M12_NATIVE_PROBE wheels=%u motors=%u; no effects loaded\n", wheels.Size(), motors);
            return 0;
        }
        unsigned pid = 0, vid = 0, product = 0;
        if (argc != 5 || std::string_view(argv[1]) != "--wheel" ||
            !ghatline::number(std::string_view(argv[2]),pid) || !pid ||
            !ghatline::number(std::string_view(argv[3]),vid) || !vid || vid > 65535 ||
            !ghatline::number(std::string_view(argv[4]),product) || !product || product > 65535) return 2;
        return serve(pid, vid, product);
    } catch (winrt::hresult_error const& e) {
        if (argc == 2 && std::string_view(argv[1]) == "--probe") {
            // Server Core / stripped Windows images may lack WGI. Normal game still works.
            std::fprintf(stderr, "Windows.Gaming.Input unavailable (0x%08lx); motor not exercised\n", static_cast<unsigned long>(e.code().value));
            const auto hr = e.code().value;
            return (hr == REGDB_E_CLASSNOTREG || hr == CLASS_E_CLASSNOTAVAILABLE ||
                    hr == E_NOTIMPL || hr == HRESULT_FROM_WIN32(ERROR_MOD_NOT_FOUND)) ? 3 : 4;
        }
        send_code('E'); return 2;
    } catch (...) { send_code('E'); return 2; }
}
