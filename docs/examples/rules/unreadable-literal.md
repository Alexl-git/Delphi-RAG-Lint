---
rule: unreadable-literal
---

# unreadable-literal

Nobody sees at a glance whether this is 10 or 100 million. Delphi 11 and later allow an underscore between the digits.

## Wrong

```pascal
const
  MaxFileSize = 100000000;
```

## Right

```pascal
const
  MaxFileSize = 100_000_000;
```

## Delphi 5

Digit separators need Delphi 11. In older versions write a product: `100 * 1000 * 1000`.
