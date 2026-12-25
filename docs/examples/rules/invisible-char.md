---
rule: invisible-char
no-proof: the wrong version needs a non-ASCII character
---

# invisible-char

A zero-width character cannot be seen in the editor. Two texts look the same and compare as different.

## Wrong

```pascal
// The literal contains U+200B between the two words.
const
  TITLE = 'Order list';
```

## Right

```pascal
const
  TITLE = 'Order list';
```
