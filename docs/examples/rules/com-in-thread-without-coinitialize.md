---
rule: com-in-thread-without-coinitialize
units: System.SysUtils, System.Classes, System.Win.ComObj, Winapi.ActiveX
scope: project
---

# com-in-thread-without-coinitialize

COM must be started once in every thread that uses it. The VCL does that for the main thread only, so in a worker thread the call fails with "CoInitialize has not been called".

## Wrong

```pascal
type
  TReportThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure PrintReport;
var
  Excel: OleVariant;
begin
  Excel := CreateOleObject('Excel.Application');
  Excel.Workbooks.Add;
  Excel.Quit;
end;

procedure TReportThread.Execute;
begin
  try
    PrintReport;
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## Right

```pascal
type
  TReportThread = class(TThread)
  protected
    procedure Execute; override;
  end;

// Excel is released when this routine ends, before CoUninitialize.
procedure PrintReport;
var
  Excel: OleVariant;
begin
  Excel := CreateOleObject('Excel.Application');
  Excel.Workbooks.Add;
  Excel.Quit;
end;

procedure TReportThread.Execute;
begin
  try
    OleCheck(CoInitialize(nil));
    try
      PrintReport;
    finally
      CoUninitialize;
    end;
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```
