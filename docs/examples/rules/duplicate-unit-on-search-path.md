---
rule: duplicate-unit-on-search-path
no-proof: the rule looks at the folders of the search path
---

# duplicate-unit-on-search-path

Both folders hold a Shapes.pas, and the first folder wins. Another developer has the folders in another order and compiles another program. Keep one copy of the file.

## Wrong

```text
Search path:  Lib;LibOld
Lib\Shapes.pas
LibOld\Shapes.pas
```

## Right

```text
Search path:  Lib
Lib\Shapes.pas
```
