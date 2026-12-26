---
rule: file-header
config: {"header": "// Copyright (c) Example Ltd."}
---

# file-header

A file without the agreed header lacks the copyright and licence notice that the team or a customer requires.

## Wrong

```text Orders.pas
unit Orders;

interface

const
  MaxLines = 100;

implementation

end.
```

## Right

```text Orders.pas
// Copyright (c) Example Ltd.
unit Orders;

interface

const
  MaxLines = 100;

implementation

end.
```
