---
rule: mixed-case-hex
---

# mixed-case-hex

Mixed case makes a long hex value harder to compare with a documentation or another constant.

## Wrong

```pascal
const
  COLOR_MASK = $00fFAa00;
```

## Right

```pascal
const
  COLOR_MASK = $00FFAA00;
```
