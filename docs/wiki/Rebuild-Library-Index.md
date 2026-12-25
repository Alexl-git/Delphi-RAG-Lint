# Rebuild Library Index

The library index holds the RTL, VCL and third-party sources. Project indexes are rebuilt with [[Rebuild-Index-for-This-Project]].

## In RAD Studio

`drag-lint > Index & Maintenance > Rebuild Library Index`

1. The command asks first and names the expected time (up to an hour).
2. It takes the platform of the active project (Win32 or Win64; Win64 when no project is open).
3. It runs in the job queue: the status strip shows it, other drag-lint jobs wait, and the output opens when it has finished.
4. Keep RAD Studio open while it runs. If the run is stopped, Diagnose says that the index is incomplete.

## From a shell

```text
drag-lint index --all --only Library --platform win64 --force-reparse
```
