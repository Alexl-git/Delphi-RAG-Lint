---
rule: web-route-any-method
units: Web.HTTPApp
---

# web-route-any-method

A route that accepts every method can change data through a plain link or an image tag on another site.

## Wrong

```pascal
procedure Configure(AAction: TWebActionItem);
begin
  AAction.PathInfo := '/orders/delete';
  AAction.MethodType := mtAny;
end;
```

## Right

```pascal
procedure Configure(AAction: TWebActionItem);
begin
  AAction.PathInfo := '/orders/delete';
  AAction.MethodType := mtPost;
end;
```
