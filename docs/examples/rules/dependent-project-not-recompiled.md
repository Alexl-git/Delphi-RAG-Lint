---
rule: dependent-project-not-recompiled
no-proof: the rule compares the dates of source files and built programs
---

# dependent-project-not-recompiled

Client and Server compile the same unit. Only one of them was built after the change, so the two programs lay out the same record differently, and the server reads the numbers in the wrong places.

## Wrong

```text
rem Messages.pas was changed; both programs use it
msbuild Client.dproj /t:Build
```

## Right

```text
rem Messages.pas was changed; both programs use it
msbuild Client.dproj /t:Build
msbuild Server.dproj /t:Build
```
