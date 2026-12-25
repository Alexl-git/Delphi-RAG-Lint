---
rule: pp-unresolved-if
scope: project
---

# pp-unresolved-if

A constant that the compiler does not know in the directive counts as not set. The other branch is compiled without any message.

## Wrong

```pascal
{$IF MaxItems > 10}
const
  PAGE_SIZE = 50;
{$ELSE}
const
  PAGE_SIZE = 10;
{$IFEND}
```

## Right

```pascal
const
  MaxItems = 100;

{$IF MaxItems > 10}
const
  PAGE_SIZE = 50;
{$ELSE}
const
  PAGE_SIZE = 10;
{$IFEND}
```
