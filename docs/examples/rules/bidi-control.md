---
rule: bidi-control
no-proof: the example files are plain ASCII, and the character is not
no-compile: the character is only written as [U+202E] here
---

# bidi-control

The character U+202E turns the direction of the text around. The editor then shows a comment where the compiler sees code, or the other way round, and a reviewer approves something he cannot see. It is written as [U+202E] here.

## Wrong

```pascal
procedure DeleteAccount(AIsAdmin: Boolean);
begin
  {[U+202E] } if AIsAdmin then {[U+202E] only for admins }
    Writeln('deleted');
end;
```

## Right

```pascal
procedure DeleteAccount(AIsAdmin: Boolean);
begin
  // only for admins
  if AIsAdmin then
    Writeln('deleted');
end;
```
