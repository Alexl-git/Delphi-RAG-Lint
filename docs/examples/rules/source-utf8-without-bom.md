---
rule: source-utf8-without-bom
no-proof: the files of the examples are plain ASCII, so the character cannot stand in them; [ue] stands for it here
---

# source-utf8-without-bom

The editor saved the unit as UTF-8 without the mark at the start of the file. The compiler reads it in the code page of Windows, and the user sees two wrong characters. Save the file as "UTF-8 with BOM", or write the character with its number.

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
