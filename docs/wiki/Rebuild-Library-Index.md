# Rebuild Library Index

The library index holds the RTL, VCL and third-party sources. Project indexes are rebuilt with [[Rebuild-Index-for-This-Project]].

## Which folders

The folders are the Library (Search) and Browsing paths of the Delphi registry key. `$(BDS)`, `$(BDSLIB)` (`lib` under the Studio folder), `$(BDSCOMMONDIR)`, `$(Platform)`, `$(Config)` and the IDE Environment Variables are expanded. An entry with an unknown macro is skipped. A folder that is listed in two spellings is read once.

Before 2.20 `$(BDSLIB)` was not expanded, so entries such as `$(BDSLIB)\$(Platform)\release` were left out (measured on one machine: 134 more files for Win32 and 97 for Win64, nearly all of them form files; some are copies of form files that the source folders hold too). To get these files, rebuild the library index once for each platform after the update to 2.20; this is the same rebuild that 2.20 asks for anyway.

## In RAD Studio

`drag-lint > Index & Maintenance > Rebuild Library Index`

1. The command asks first and names the expected time (up to an hour).
2. It takes the platform of the active project (Win32 or Win64; Win64 when no project is open).
3. It reads what is out of date: every file when an older engine made the index, else only the changed files.
4. It runs in the job queue: the status strip shows it, other drag-lint jobs wait, and the output opens when it has finished.
5. Cancel in the status strip stops it (it also drops the jobs that wait). The engine finishes its file or rolls its step back; the same command then goes on where it stopped.
## From a shell

```text
drag-lint index --all --only Library --platform win64
```

A form that lies in the library folders twice with the same name and the same content is indexed once, the one beside its unit first (since 2.20). The run says how many copies it left out.
