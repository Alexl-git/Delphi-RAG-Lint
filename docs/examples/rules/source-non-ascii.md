---
rule: source-non-ascii
no-proof: the files of the examples are plain ASCII, so the character cannot stand in them; [ue] stands for it here
---

# source-non-ascii

The file is read with the code page of the computer that opens it. Somewhere else the character becomes another one. With its number it is the same everywhere.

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
