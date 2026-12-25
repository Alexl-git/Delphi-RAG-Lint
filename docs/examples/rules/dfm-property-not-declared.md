---
rule: dfm-property-not-declared
scope: project
no-proof: the rule needs the index of the Delphi library, to know what TForm and TComponent declare
---

# dfm-property-not-declared

The property was removed from the component, but the form file still sets it. The program compiles, and the window fails with "Property MaxRows does not exist" when it is opened.

## Wrong

```pascal
unit ReportForms;

interface

uses
  System.Classes, Vcl.Forms;

type
  TReportPager = class(TComponent)
  strict private
    FRows: Integer;
  published
    property Rows: Integer read FRows write FRows;
  end;

  TReportForm = class(TForm)
    Pager: TReportPager;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object ReportForm: TReportForm
  object Pager: TReportPager
    MaxRows = 50
  end
end
```

## Right

```pascal
unit ReportForms;

interface

uses
  System.Classes, Vcl.Forms;

type
  TReportPager = class(TComponent)
  strict private
    FRows: Integer;
  published
    property Rows: Integer read FRows write FRows;
  end;

  TReportForm = class(TForm)
    Pager: TReportPager;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object ReportForm: TReportForm
  object Pager: TReportPager
    Rows = 50
  end
end
```
