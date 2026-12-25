---
rule: file-header
no-proof: the rule needs a configured header text
no-compile: the comment stands before the unit line
---

# file-header

A file without the agreed header lacks the copyright and licence notice that the team or a customer requires.

## Wrong

```pascal
unit Orders;

interface

implementation

end.
```

## Right

```pascal
// Copyright (c) Example Ltd. All rights reserved.
unit Orders;

interface

implementation

end.
```
