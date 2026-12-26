---
rule: main-thread-deadlock
scope: project
also: wait-while-holding-lock
---

# main-thread-deadlock

The thread keeps the lock while Synchronize waits for the main thread. When the user clicks the button at that moment, the main thread waits for the lock. Neither goes on, and the window freezes.

## Wrong

```pascal
unit ImportForms;

interface

uses
  System.Classes, System.SyncObjs, Vcl.Forms, Vcl.StdCtrls;

type
  TImportThread = class(TThread)
  private
    FGate: TCriticalSection;
    FRowCount: Integer;
    FError: string;
    procedure ShowProgress;
  protected
    procedure Execute; override;
  public
    constructor Create;
    destructor Destroy; override;
    function RowCount: Integer;
    property Error: string read FError;
  end;

  TImportForm = class(TForm)
    CountButton: TButton;
    procedure CountButtonClick(Sender: TObject);
  private
    FImport: TImportThread;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

implementation

uses
  System.SysUtils;

{$R *.dfm}

constructor TImportThread.Create;
begin
  inherited Create(False);
  FGate := TCriticalSection.Create;
end;

destructor TImportThread.Destroy;
begin
  inherited Destroy;
  FGate.Free;
end;

procedure TImportThread.ShowProgress;
begin
  Application.Title := 'Importing';
end;

procedure TImportThread.Execute;
begin
  try
    FGate.Enter;
    try
      Inc(FRowCount);
      Synchronize(ShowProgress);
    finally
      FGate.Leave;
    end;
  except
    on E: Exception do
      FError := E.Message;
  end;
end;

function TImportThread.RowCount: Integer;
begin
  FGate.Enter;
  try
    Result := FRowCount;
  finally
    FGate.Leave;
  end;
end;

constructor TImportForm.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FImport := TImportThread.Create;
end;

destructor TImportForm.Destroy;
begin
  FImport.Free;
  inherited Destroy;
end;

procedure TImportForm.CountButtonClick(Sender: TObject);
begin
  CountButton.Caption := IntToStr(FImport.RowCount);
end;

end.
```

```dfm
object ImportForm: TImportForm
  Caption = 'Import'
  ClientHeight = 80
  ClientWidth = 200
  object CountButton: TButton
    Left = 16
    Top = 16
    Width = 160
    Height = 25
    Caption = 'Rows so far'
    TabOrder = 0
    OnClick = CountButtonClick
  end
end
```

## Right

```pascal
unit ImportForms;

interface

uses
  System.Classes, System.SyncObjs, Vcl.Forms, Vcl.StdCtrls;

type
  TImportThread = class(TThread)
  private
    FGate: TCriticalSection;
    FRowCount: Integer;
    FError: string;
    procedure ShowProgress;
  protected
    procedure Execute; override;
  public
    constructor Create;
    destructor Destroy; override;
    function RowCount: Integer;
    property Error: string read FError;
  end;

  TImportForm = class(TForm)
    CountButton: TButton;
    procedure CountButtonClick(Sender: TObject);
  private
    FImport: TImportThread;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

implementation

uses
  System.SysUtils;

{$R *.dfm}

constructor TImportThread.Create;
begin
  inherited Create(False);
  FGate := TCriticalSection.Create;
end;

destructor TImportThread.Destroy;
begin
  inherited Destroy;
  FGate.Free;
end;

procedure TImportThread.ShowProgress;
begin
  Application.Title := 'Importing';
end;

procedure TImportThread.Execute;
begin
  try
    FGate.Enter;
    try
      Inc(FRowCount);
    finally
      FGate.Leave;
    end;
    Synchronize(ShowProgress);
  except
    on E: Exception do
      FError := E.Message;
  end;
end;

function TImportThread.RowCount: Integer;
begin
  FGate.Enter;
  try
    Result := FRowCount;
  finally
    FGate.Leave;
  end;
end;

constructor TImportForm.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FImport := TImportThread.Create;
end;

destructor TImportForm.Destroy;
begin
  FImport.Free;
  inherited Destroy;
end;

procedure TImportForm.CountButtonClick(Sender: TObject);
begin
  CountButton.Caption := IntToStr(FImport.RowCount);
end;

end.
```

```dfm
object ImportForm: TImportForm
  Caption = 'Import'
  ClientHeight = 80
  ClientWidth = 200
  object CountButton: TButton
    Left = 16
    Top = 16
    Width = 160
    Height = 25
    Caption = 'Rows so far'
    TabOrder = 0
    OnClick = CountButtonClick
  end
end
```
