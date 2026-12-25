---
rule: debug-display-placeholder
scope: project
---

# debug-display-placeholder

The debugger shows an error text instead of the name, because the property was renamed and the attribute was not.

## Wrong

```pascal
type
  DebuggerDisplayAttribute = class(TCustomAttribute)
  public
    constructor Create(const AText: string);
  end;

  [DebuggerDisplay('{Title}')]
  TArticle = class
  strict private
    FName: string;
  public
    property Name: string read FName write FName;
  end;

constructor DebuggerDisplayAttribute.Create(const AText: string);
begin
  inherited Create;
  Writeln(AText);
end;
```

## Right

```pascal
type
  DebuggerDisplayAttribute = class(TCustomAttribute)
  public
    constructor Create(const AText: string);
  end;

  [DebuggerDisplay('{Name}')]
  TArticle = class
  strict private
    FName: string;
  public
    property Name: string read FName write FName;
  end;

constructor DebuggerDisplayAttribute.Create(const AText: string);
begin
  inherited Create;
  Writeln(AText);
end;
```
