---
rule: form-field-without-object
---

# form-field-without-object

Nothing assigns the field when the form loads. The first access through it raises an access violation.

## Wrong

```pascal
unit Ex_form_field_without_object;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearch = class(TForm)
    lblHint: TLabel;
  end;

var
  Search: TSearch;

implementation

{$R *.dfm}

end.
```

```dfm
object Search: TSearch
end
```

## Right

```pascal
unit Ex_form_field_without_object;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearch = class(TForm)
    lblHint: TLabel;
  end;

var
  Search: TSearch;

implementation

{$R *.dfm}

end.
```

```dfm
object Search: TSearch
  object lblHint: TLabel
  end
end
```
