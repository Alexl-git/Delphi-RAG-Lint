---
rule: dfm-hardcoded-credential
---

# dfm-hardcoded-credential

The form is part of the exe, and any resource viewer shows it. The password of the database is public with the first download. Ask for it, or read it from a protected place, when the program starts.

## Wrong

```dfm
object OrderModule: TOrderModule
  object Connection: TFDConnection
    UserName = 'shop'
    Password = 'Winter2025'
  end
end
```

## Right

```dfm
object OrderModule: TOrderModule
  object Connection: TFDConnection
    UserName = 'shop'
    LoginPrompt = True
  end
end
```
