# gputop

htop for the Apple Silicon GPU. It needs no sudo and has no dependencies beyond the Swift compiler in Xcode or
the Command Line Tools.

It targets macOS 14 or later and needs Swift 6. So far it has only been tested on an M4 Pro with macOS 27.3.

## Install

    git clone https://github.com/rishabhc32/gputop.git
    cd gputop
    make install    # builds it and copies it to ~/.local/bin

## Use

    gputop          # live view
    gputop -l       # start with a flat list instead of the tree
    gputop -d 2     # refresh every 2 s
    gputop --json   # one snapshot, for scripts

Press F1 or `h` for the keys. The mouse works too: click a column to sort, click a row to select it.

Processes are shown as a tree, as in htop. F5 or `t` switches to a flat list and back. `+` and `-` expand and
collapse a branch, `*` does all of them. A collapsed row shows the total of its branch. The tree holds the
processes connected to the GPU and their parents. Helpers that `launchd` started are placed under the app macOS
holds responsible for them.

## Where the numbers come from

| Shown | Source |
|---|---|
| GPU, Clock | GPU P-state residency from IOReport, averaged over the whole refresh interval |
| Power | GPU energy counter from IOReport |
| Ren, Til, Mem | `PerformanceStatistics` of the GPU driver. Ren and Til leave out compute work |
| GPU%, GPU TIME | GPU time the driver keeps for each process |
| CPU%, MEM | `proc_pid_rusage`. MEM is the process footprint, GPU memory included |
| Temp, fans | SMC sensors: the average and hottest of the GPU ones |

- IOReport and the SMC keys are private Apple interfaces, so a macOS update can break them.
- CPU% and MEM show `-` for other users' processes such as WindowServer unless you run `sudo gputop`.
- macOS does not report GPU memory per process.

## Code

A Swift package. `make test` runs the unit tests and `make format` applies Apple's swift-format.

| Folder | Contents |
|---|---|
| `Sources/gputop` | The executable, which only calls the library |
| `Sources/GPUTopKit/Hardware` | Reads the GPU, the sensors and the processes |
| `Sources/GPUTopKit/Model` | Snapshots, and the logic for sorting, filtering and the tree |
| `Sources/GPUTopKit/Terminal` | Draws styled text and decodes keys |
| `Sources/GPUTopKit/Interface` | The views, and what each key does |
| `Sources/CPrivateAPIs` | C declarations of the private Apple APIs |

## License

[MIT](LICENSE)
