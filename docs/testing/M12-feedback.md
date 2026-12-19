# M12 · directional wheel feedback

Optional, Windows 10/11 x64 only. Calibration and steering do not require a motor.
The bridge uses a **directional constant-force effect** on the X axis of the selected
racing wheel via Windows.Gaming.Input. It does not send joystick vibration, change
the global motor gain, require administrator privileges, install a driver or use
the network. It never plays a demonstration pulse just to discover a device.

1. Keep the normal keyboard/gamepad setup until calibration is complete. Secure
   the wheel to its intended mount. In the driver’s own settings start at low
   force, especially for direct-drive hardware. Use the manufacturer’s stop
   control where fitted.
2. Calibrate the steering axis. With the vehicle in driving mode, press **F9**
   to arm this session. Support is deliberately conservative: Godot must expose
   USB vendor/product IDs and Windows must report exactly one matching racing
   wheel with an X-axis motor accepting a constant effect. Two identical wheels,
   virtual/remapped IDs, input-only wheels and unsupported drivers may have
   working steering but no force. No guessed match and no fallback to gamepad rumble.
3. At walking pace in open space, turn slightly left then right. Check that the
   force tends **toward center**, not farther into the turn. If it pulls in the
   wrong direction or is uncomfortable, press F9 to disarm and leave feedback off.
   Above walking pace compare dry and slippery surfaces and gravel. The model
   scales restoring torque with speed, steering and supplied grip, and adds a
   small surface-dependent ripple. This is an approximation, not steering-rack
   telemetry. The default setting requests at most **4.5%** of nominal normalized
   output; the independent protocol cap is 18%. Percent is not a torque rating.
4. Test pausing, leaving the car and changing focus. Force must stop. Return to
   driving and deliberately re-arm. After disconnection or exit, no command should
   restart on another wheel. Never unplug or change a mounted wheel under load.
5. Record Windows version, device/driver model, active bindings, left/right
   direction, pause/unfocus/unplug results. A successful CI smoke test is **not**
   a physical motor test. No physical wheel response is yet certified.

### Implementation and diagnostics

`GhatlineWheel.exe` is bundled next to `Ghatline.exe` and checks the game is the
foreground process. Game-side commands are nonblocking, expire after 150 ms and are
issued at most 20 times per second. Each device effect expires after 100 ms; the
helper stops on lost focus, parent exit, disconnect, closed pipe or missing heartbeat.
Disconnects are monitored on the original Windows device object. Only a successfully
loaded motor can report ready.

`GhatlineWheel.exe --self-test` exercises the protocol's malformed/stale command
rejection and ceiling without opening any motor. `GhatlineWheel.exe --probe` only
enumerates wheels/motors without loading an effect. A Windows Server runner with
no registered Gaming Input provider reports this explicitly; that is not a device
pass. To rebuild the helper: Windows SDK and Visual Studio C++ x64 Build Tools,
then `./tools/build_m12_ffb.ps1 -OutputDirectory ./out` in PowerShell.

Primary interface references: [Windows racing wheels and force feedback](https://learn.microsoft.com/en-us/windows/uwp/gaming/racing-wheel-and-force-feedback),
[device effect direction and duration](https://learn.microsoft.com/en-us/uwp/api/windows.gaming.input.forcefeedback.constantforceeffect.setparameters),
[Godot controller metadata](https://docs.godotengine.org/en/stable/classes/class_input.html#class-input-method-get-joy-info),
[Godot child pipes](https://docs.godotengine.org/en/stable/classes/class_os.html#class-os-method-execute-with-pipe).
