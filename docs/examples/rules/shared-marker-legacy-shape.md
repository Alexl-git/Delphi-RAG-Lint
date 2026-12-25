---
rule: shared-marker-legacy-shape
---

# shared-marker-legacy-shape

The dl:shared tag counts only as the first thing in its own comment. Behind another comment the unit reads as unshared, and adding a project drops the listed ones.

## Wrong

```pascal
const
  MaxRetries = 3; // limit for all clients // dl:shared Client, Server
```

## Right

```pascal
const
  MaxRetries = 3; // dl:shared Client, Server // limit for all clients
```
