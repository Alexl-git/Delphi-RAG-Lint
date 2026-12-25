---
rule: dangling-else
---

# dangling-else

The else belongs to the inner if, whatever the indentation says. A guest who is not a member gets no answer at all, and a member without a card is called a guest. begin..end says what is meant.

## Wrong

```pascal
procedure Greet(AMember, AHasCard: Boolean);
begin
  if AMember then
    if AHasCard then
      Writeln('Welcome back')
  else
    Writeln('Hello, guest');
end;
```

## Right

```pascal
procedure Greet(AMember, AHasCard: Boolean);
begin
  if AMember then
  begin
    if AHasCard then
      Writeln('Welcome back');
  end
  else
    Writeln('Hello, guest');
end;
```
