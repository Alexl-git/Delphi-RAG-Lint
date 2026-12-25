---
rule: unneeded-forward-declaration
---

# unneeded-forward-declaration

A forward declaration of a routine or class that is declared before its first use anyway is one more place to keep in step.

## Wrong

```pascal
type
  TNode = class;

  TNode = class
    Next: TNode;
  end;
```

## Right

```pascal
type
  TNode = class
    Next: TNode;
  end;
```
