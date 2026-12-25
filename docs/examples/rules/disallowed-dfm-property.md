---
rule: disallowed-dfm-property
---

# disallowed-dfm-property

Active = True opens the query while the form is loading, before anybody could set the parameters or catch an error. Without the network even the form designer cannot open the form. Open it in the code.

## Wrong

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    Active = True
  end
end
```

## Right

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
  end
end
```
