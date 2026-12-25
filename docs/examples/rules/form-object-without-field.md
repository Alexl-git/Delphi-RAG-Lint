---
rule: form-object-without-field
---

# form-object-without-field

Code cannot use the object by name, and the designer offers to add the field again each time the form is opened.

## Wrong

```pascal
unit Ex_form_object_without_field;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearch = class(TForm)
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

## Right

```pascal
unit Ex_form_object_without_field;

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
