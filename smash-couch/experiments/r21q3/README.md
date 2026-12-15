# Shorter frame queue experiment

Apply this patch to a separate copy of [r21](../../releases/58.4.0/). The [source record](SOURCE-IDENTITY.json) covers five changed files.

Keeping two frames waiting instead of three cut software waiting by about one frame, but repeated frames appeared at the end of matches. Compiling in parallel showed no clear benefit on a cold start. This experiment was never installed.
