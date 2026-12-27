---
rule: non-ascii-literal-in-ansi-file
no-proof: the files of the examples are plain ASCII, so the character cannot stand in them; [ue] stands for it here
---

# non-ascii-literal-in-ansi-file

The unit is stored in the code page of the computer that wrote it. A colleague whose Windows has another code page builds the same unit, and the user sees another character. Save the file as "UTF-8 with BOM", or write the character with its number.

## Wrong

```pascal
const
  GreenText = 'gr[ue]n';
```

## Right

```pascal
const
  GreenText = 'gr'#$00FC'n';
```
