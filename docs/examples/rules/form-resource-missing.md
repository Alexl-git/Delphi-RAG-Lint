---
rule: form-resource-missing
---

# form-resource-missing

Without the resource line the form file is not linked in. Creating the form raises EResNotFound.

## Wrong

```pascal
unit Ex_form_resource_missing;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearch = class(TForm)
  end;

var
  Search: TSearch;

implementation

end.
```

```dfm
object Search: TSearch
end
```

## Right

```pascal
unit Ex_form_resource_missing;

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
end
```
