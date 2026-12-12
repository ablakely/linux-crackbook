# Runtime-PM regression and hardware qualification matrix

No runtime-PM kernel implementation exists in this checkpoint. This is the required test matrix for any future opt-in patch; a test passing in one stage does not authorize the next.

| Gate | Regression/observation | Pass condition |
| --- | --- | --- |
| Default behavior | Boot without the experimental PM parameter and read switcheroo/sysfs state | Radeon remains powered; no PM mode selected; existing hybrid/PRIME baseline unchanged |
| Guards | Table-driven DMI, board, GMUX type/version, PCI BDF/vendor/device/subsystem and removable/Thunderbolt mismatch tests | Only exact qualified MacBookPro11,5 + indexed GMUX + `8086:0d26`/`1002:6821` reaches opt-in mode |
| Suspend preconditions | Inject busy DRM clients, active scanout/leases, fences, open render nodes, and active HDA audio | Suspend is refused until every dependent client is idle |
| Suspend sequence | Fault-inject driver quiesce, PCI save, GMUX write/GPE timeout and route readback failures | No power cut after a failed prerequisite; error returned; useful logs; deterministic rollback |
| Powered-off access | Exercise delayed work, hotplug, AC/DC notifications, AUX, panel PS, debugfs and error handlers while state is off | No AMD register/AUX access while off; inactive eDP stays disconnected; no surprise wake loop |
| Resume sequence | Inject GMUX on timeout, missing PCI function, bad config readback, bridge restore error and BAR/master restore error | No MMIO until power and PCI configuration are validated; error leaves a recoverable state |
| PRIME wake | Launch/close repeated Intel-to-Radeon PRIME workloads and inspect runtime transitions | Resume precedes first access; activity prevents suspend; return to idle only after all references close |
| Audio coupling | HDA playback, HDMI/DP audio, idle, stream open/close, driver unbind/rebind | Audio use holds the GPU power dependency; wake order is GPU then audio; no HDA access during power-off |
| Display routing | Internal Intel eDP, every Radeon-attached external output, hotplug/unplug while GPU is idle | Internal panel stays stable; external route wakes Radeon before access; switcheroo routes read back correctly |
| System sleep | Suspend/resume from both Radeon active and runtime-suspended states, repeated cycles | Correct GMUX and PCI state restored; no black screen, reset, missing device, or stuck runtime reference |
| Long-run safety | Repeated idle/wake cycles, thermal/fan monitoring, dmesg and PCI config capture | No GPU reset, ring timeout, config mismatch, stuck power state, fan/thermal regression, or recovery loss |

All physical gates require separately authorized manual activation and a preserved stock LTS/Radeon recovery path plus tested SSH recovery. Never set `power/control=auto`, `amdgpu.runpm=1/2`, or otherwise trigger the transition during source/build work.
