# Memory use experiment

A session grew from about 12.15 to 16.82 GiB. The first patch adds counters to r21. The second applies on top and accounts for snapshot allocations when deciding when to send work to the graphics chip.

The short test displayed no frames and made no snapshots. It established neither the cause nor a fix. This experiment sets no hard overall memory limit and was never installed.
