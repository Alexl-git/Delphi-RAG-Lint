---
rule: line-too-long
no-proof: the wrong version needs a line of more than 1020 characters
---

# line-too-long

Beyond 1023 characters the compiler stops with F2069, depending on where in the file the line happens to be. The same code then compiles one day and not the next.

## Wrong

```text
  SQL := 'SELECT id, name, street, city, country, phone, mail ... (more than 1020 characters on one line)';
```

## Right

```text
  SQL := 'SELECT id, name, street, city, country, phone, mail' +
    ' FROM customers' +
    ' WHERE active = 1';
```
