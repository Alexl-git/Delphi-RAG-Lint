---
rule: missing-const-param
---

# missing-const-param

A string passed by value costs a reference count and an exception frame on every call. const also tells the reader that it stays as it is.

## Wrong

```pascal
procedure Greet(AName: string);
begin
  Writeln('Hello ', AName);
end;
```

## Right

```pascal
procedure Greet(const AName: string);
begin
  Writeln('Hello ', AName);
end;
```
