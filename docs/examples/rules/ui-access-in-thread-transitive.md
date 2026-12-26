---
rule: ui-access-in-thread-transitive
units: System.Classes, System.IOUtils, System.SysUtils, Vcl.Forms
scope: project
library: yes
also: ui-access-in-thread-typed
---

# ui-access-in-thread-transitive

Only the main thread may touch a window. Here the thread does it through another method, so it does not show where the thread is written.

## Wrong

```pascal
type
  TCountThread = class(TThread)
  strict private
    FForm: TForm;
    procedure ShowDone;
  protected
    procedure Execute; override;
  public
    constructor Create(AForm: TForm);
  end;

procedure LogError(const AText: string);
begin
  TFile.AppendAllText(ChangeFileExt(ParamStr(0), '.log'), AText + sLineBreak, TEncoding.UTF8);
end;

constructor TCountThread.Create(AForm: TForm);
begin
  inherited Create(False);
  FForm := AForm;
end;

procedure TCountThread.ShowDone;
begin
  FForm.Caption := 'done';
end;

procedure TCountThread.Execute;
begin
  try
    Sleep(1000);
    ShowDone;
  except
    on E: Exception do
      LogError(E.Message);
  end;
end;
```

## Right

```pascal
type
  TCountThread = class(TThread)
  strict private
    FForm: TForm;
    procedure ShowDone;
  protected
    procedure Execute; override;
  public
    constructor Create(AForm: TForm);
  end;

procedure LogError(const AText: string);
begin
  TFile.AppendAllText(ChangeFileExt(ParamStr(0), '.log'), AText + sLineBreak, TEncoding.UTF8);
end;

constructor TCountThread.Create(AForm: TForm);
begin
  inherited Create(False);
  FForm := AForm;
end;

procedure TCountThread.ShowDone;
begin
  FForm.Caption := 'done';
end;

procedure TCountThread.Execute;
begin
  try
    Sleep(1000);
    Synchronize(ShowDone);
  except
    on E: Exception do
      LogError(E.Message);
  end;
end;
```

## Delphi 5

TFile and TPath came with Delphi 2010. Read and write the text with a TStringList, and join a folder and a name with `IncludeTrailingBackslash(Folder) + Name`. TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows. `strict private` came with Delphi 2005. In older versions write `private`.
