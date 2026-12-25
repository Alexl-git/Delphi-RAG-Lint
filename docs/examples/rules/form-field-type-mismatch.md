---
rule: form-field-type-mismatch
---

# form-field-type-mismatch

The form file creates an object of one class and the field claims another. Calls through the field reach the wrong object.

## Wrong

```pascal
unit Ex_form_field_type_mismatch;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TNameEdit = class(TEdit)
  end;
  TPriceEdit = class(TEdit)
  end;

  TSearch = class(TForm)
    edtCode: TPriceEdit;
  end;

var
  Search: TSearch;

implementation

{$R *.dfm}

end.
```

```dfm
object Search: TSearch
  object edtCode: TNameEdit
  end
end
```

## Right

```pascal
unit Ex_form_field_type_mismatch;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TNameEdit = class(TEdit)
  end;
  TPriceEdit = class(TEdit)
  end;

  TSearch = class(TForm)
    edtCode: TNameEdit;
  end;

var
  Search: TSearch;

implementation

{$R *.dfm}

end.
```

```dfm
object Search: TSearch
  object edtCode: TNameEdit
  end
end
```
