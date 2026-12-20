# Compare frame pacing on a real Android phone

In the M4 trip book, tap **Record frame test** before **Start drive**. Leave the
quality tier and other settings unchanged during the drive. The first three
seconds are ignored. For a useful comparison, drive the same section of Val
Sera with the same weather, car, camera and traffic each time. Try a ten-minute
run on Balanced, then change only the quality setting for a second run.

Pause to view the sample count, p50/p95/p99 frame intervals in milliseconds
and frames above 50 ms. A 30 FPS target has a 33.3 ms frame budget; a good
median alone can hide stutters. Backgrounding ends the recording. The intervals
are measured between actual game-process frames on the device, **not** the
display's presentation or GPU render time. The run stops after at most 18,000
intervals. The memory counter covers Godot's engine static allocations only;
it is not total Android app RAM, GPU memory, temperature or battery usage.

Only the latest report is written, to the app-private
`user://android-m4-last-frame-test.json`. No account, network, telemetry or
automatic graphics changes are involved. To compare runs, take a screenshot
of the paused result before starting the next one. Reviewers without a phone
can reproduce the meter tests in headless CI; synthetic timings from the
test runner cannot establish phone FPS.
