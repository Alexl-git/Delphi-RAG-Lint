# Rule examples: concurrency

All groups: [Rule examples](Rule-Examples).

## com-in-thread-without-coinitialize

Code that runs on a worker thread (Execute of a TThread descendant, an anonymous thread, a task, or a routine of the same unit it calls) creates a COM object -- CreateOleObject, CreateComObject, CoCreateInstance, CoXxx.Create, an ADO component, the default XML document -- and nothing it reaches calls CoInitialize: COM is initialised per thread (CWE-665). Needs --db

COM must be started once in every thread that uses it. The VCL does that for the main thread only, so in a worker thread the call fails with "CoInitialize has not been called".

Default: ON, warning. The code uses `System.SysUtils, System.Classes, System.Win.ComObj, Winapi.ActiveX`.

**Wrong**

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

**Right**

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

## monitor-wait-not-in-loop

TMonitor.Wait or a TConditionVariableCS / TConditionVariableMutex WaitFor with no while / repeat around it: a spurious or timed-out wake-up goes on as if the condition held

A wait can end without the awaited event, after a timeout or a spurious wake-up. The condition has to be tested again.

Default: OFF, warning. The code uses `Winapi.Windows`.

**Wrong**

```pascal
type
  TQueue = class
  private
    FCount: Integer;
  public
    procedure Clear;
    procedure WaitForItem;
  end;

procedure TQueue.Clear;
begin
  FCount := 0;
end;

procedure TQueue.WaitForItem;
begin
  TMonitor.Enter(Self);
  try
    if FCount = 0 then
      TMonitor.Wait(Self, INFINITE);
  finally
    TMonitor.Exit(Self);
  end;
end;
```

**Right**

```pascal
type
  TQueue = class
  private
    FCount: Integer;
  public
    procedure Clear;
    procedure WaitForItem;
  end;

procedure TQueue.Clear;
begin
  FCount := 0;
end;

procedure TQueue.WaitForItem;
begin
  TMonitor.Enter(Self);
  try
    while FCount = 0 do
      TMonitor.Wait(Self, INFINITE);
  finally
    TMonitor.Exit(Self);
  end;
end;
```

## object-freed-while-task-runs

A local object used by the code of a TTask or an anonymous thread is freed by the routine that started it, with no wait in between: the code can run after the Free (CWE-416). Needs --db

The task runs later, on another thread. By then the routine that started it has already freed the list, so the task works with an object that no longer exists. Wait for the task before you free what it uses.

Default: ON, warning. The code uses `System.SysUtils, System.Classes, System.Threading`.

**Wrong**

```pascal
procedure ExportNames;
var
  Names: TStringList;
begin
  Names := TStringList.Create;
  try
    Names.Add('Anna');
    TTask.Run(
      procedure
      begin
        Names.SaveToFile('names.txt', TEncoding.UTF8);
      end);
  finally
    Names.Free;
  end;
end;
```

**Right**

```pascal
procedure ExportNames;
var
  Names: TStringList;
  Task: ITask;
begin
  Names := TStringList.Create;
  try
    Names.Add('Anna');
    Task := TTask.Run(
      procedure
      begin
        Names.SaveToFile('names.txt', TEncoding.UTF8);
      end);
    // more work here, at the same time
    Task.Wait;
  finally
    Names.Free;
  end;
end;
```

**Delphi 5**

TTask came with Delphi XE7 and anonymous methods with Delphi 2009. In older versions put the work into a class that descends from TThread; it creates and frees the object in its Execute.

## shared-database-component-in-thread

Code that runs on a worker thread uses a connection or dataset (TCustomConnection, TDataSet descendant) of a data module or form reached through a unit-level variable, with no lock: a connection and its datasets serve one thread at a time (CWE-362). Reading Params or ConnectionDefName to open an own connection is not reported. A thread that is the only user of the module is safe, which the code cannot show. Needs --db

A FireDAC connection may be used by one thread at a time. A worker that uses the connection of the data module disturbs the main thread.

Default: OFF, warning. The code uses `System.Classes, System.SysUtils, FireDAC.Comp.Client`.

**Wrong**

```pascal
type
  TData = class(TDataModule)
    Query: TFDQuery;
  end;

  TCleaner = class(TThread)
  protected
    procedure Execute; override;
  end;

var
  Data: TData;

procedure TCleaner.Execute;
begin
  try
    Data.Query.ExecSQL;
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

**Right**

```pascal
type
  TCleaner = class(TThread)
  private
    FDefinition: string;
  public
    constructor Create(const ADefinition: string);
  protected
    procedure Execute; override;
  end;

constructor TCleaner.Create(const ADefinition: string);
begin
  inherited Create(True);
  FDefinition := ADefinition;
end;

procedure TCleaner.Execute;
var
  Query: TFDQuery;
begin
  try
    Query := TFDQuery.Create(nil);
    try
      Query.ConnectionName := FDefinition;
      Query.ExecSQL('DELETE FROM LOG WHERE ID < 100');
    finally
      Query.Free;
    end;
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## task-synchronize-deadlock

A form or frame method waits (TParallel.For, Wait, Value, TTask.WaitForAll / WaitForAny without a time limit) for a task whose code calls TThread.Synchronize: the main thread cannot run the call it waits for (CWE-833). Silent when the project sets a pool Interactive. Needs --db

The form waits for the task, and the task waits for the form's thread to run its Synchronize. Neither goes on.

Default: OFF, warning. The code uses `System.Classes, System.SysUtils, System.Threading, Vcl.Forms`.

**Wrong**

```pascal
type
  TMainForm = class(TForm)
  private
    FError: string;
    procedure Log(const AText: string);
  public
    property LastError: string read FError;
    procedure Load;
  end;

procedure TMainForm.Log(const AText: string);
begin
  FError := AText;
end;

procedure TMainForm.Load;
var
  Task: ITask;
begin
  Task := TTask.Run(
    procedure
    begin
      try
        TThread.Synchronize(nil,
          procedure
          begin
            Caption := 'loading';
          end);
      except
        on E: Exception do
          Log(E.Message);
      end;
    end);
  Task.Wait;
end;
```

**Right**

```pascal
type
  TMainForm = class(TForm)
  private
    FError: string;
    procedure Log(const AText: string);
  public
    property LastError: string read FError;
    procedure Load;
  end;

procedure TMainForm.Log(const AText: string);
begin
  FError := AText;
end;

procedure TMainForm.Load;
begin
  TTask.Run(
    procedure
    begin
      try
        TThread.Queue(nil,
          procedure
          begin
            Caption := 'loading';
          end);
      except
        on E: Exception do
          Log(E.Message);
      end;
    end);
end;
```

## thread-execute-called-directly

Execute of a TThread descendant is called like a plain method (T.Execute): the body runs on the calling thread and no thread starts (CWE-572) -- call Start. Not reported: inherited Execute and a call through Self. Needs --db

Execute is an ordinary method: called directly it runs on the calling thread, and the window freezes until it is done. Start creates the thread and lets it call Execute.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
type
  TImportThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TImportThread.Execute;
begin
  try
    Sleep(1000);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;

procedure RunImport(AImport: TImportThread);
begin
  AImport.Execute;
end;
```

**Right**

```pascal
type
  TImportThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TImportThread.Execute;
begin
  try
    Sleep(1000);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;

procedure RunImport(AImport: TImportThread);
begin
  AImport.Start;
end;
```

**Delphi 5**

TThread has no Start there: create the thread suspended and call `Resume`.

## thread-not-waited-for

A thread is started and nobody waits for it before the program ends: it can use what is freed already, or begin after the memory manager is gone

A program does not wait for its threads. When the main thread leaves the message loop, it finalizes every unit, gives the memory of the RTL back, and only then does Windows stop the other threads. A thread that is still at work uses lists and connections that are freed. One that was created a moment before takes its first step after the memory manager is gone: an access violation at the end of the program, on some machines only and seldom. `Free` of a TThread waits, and so do `WaitFor` and `WaitForSingleObject(Handle, INFINITE)`. A wait with a time limit that then lets go does not help.

Default: OFF, warning. The code uses `Winapi.Windows, System.Classes, System.SysUtils, System.IOUtils, Vcl.Forms`.

**Wrong**

```pascal
type
  TMailThread = class(TThread)
  protected
    procedure Execute; override;
  end;
  TMailForm = class(TForm)
    procedure SendClick(Sender: TObject);
  end;
procedure TMailThread.Execute;
begin
  try
    TFile.WriteAllText('mail.txt', 'Hello', TEncoding.UTF8);
  except
    on E: EInOutError do OutputDebugString(PChar(E.Message));
  end;
end;

procedure TMailForm.SendClick(Sender: TObject);
begin
  TMailThread.Create(False);
end;
```

**Right**

```pascal
type
  TMailThread = class(TThread)
  protected
    procedure Execute; override;
  end;
  TMailForm = class(TForm)
    procedure SendClick(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FMail: TMailThread;
  end;
procedure TMailThread.Execute;
begin
  try
    TFile.WriteAllText('mail.txt', 'Hello', TEncoding.UTF8);
  except
    on E: EInOutError do OutputDebugString(PChar(E.Message));
  end;
end;

procedure TMailForm.SendClick(Sender: TObject);
begin
  FreeAndNil(FMail);
  FMail := TMailThread.Create(False);
end;

procedure TMailForm.FormDestroy(Sender: TObject);
begin
  FreeAndNil(FMail);
end;
```

## thread-resume-suspend

TThread.Resume / Suspend are deprecated since Delphi 2010: a suspended thread keeps its locks. Start the thread with Start and let it wait on a TEvent.

Resume was made for debuggers and can start a thread twice or not at all. The compiler warns, and one day the method is gone.

Default: ON, info. The code uses `System.Classes`.

**Wrong**

```pascal
procedure StartWorker(AWorker: TThread);
begin
  AWorker.Resume;
end;
```

**Right**

```pascal
procedure StartWorker(AWorker: TThread);
begin
  AWorker.Start;
end;
```

**Delphi 5**

Start came with Delphi 2010. In older versions Resume is correct for a thread that was created suspended.

## threadvar-set-in-initialization

A threadvar is assigned only in the initialization section and read by a routine of the unit: initialization runs on the main thread, so every other thread reads the default (CWE-665). Needs --db

The initialization section runs on the main thread only. Every other thread sees the variable still empty.

Default: OFF, warning.

**Wrong**

```pascal
unit Depths;

interface

function Current: Integer;

implementation

threadvar
  Depth: Integer;

function Current: Integer;
begin
  Result := Depth;
end;

initialization
  Depth := 10;

end.
```

**Right**

```pascal
unit Depths;

interface

function Current: Integer;

implementation

threadvar
  Depth: Integer;

function Current: Integer;
begin
  if Depth = 0 then
    Depth := 10;
  Result := Depth;
end;

end.
```

## waitfor-result-ignored

The TWaitResult of WaitFor(\<timeout>) is discarded: a timeout or an abandoned wait goes unnoticed (CWE-252). Test the result (= wrSignaled).

WaitFor also returns when the time is up. Code that does not look at the result goes on as if the data had arrived.

Default: ON, warning. The code uses `System.SysUtils, System.SyncObjs`.

**Wrong**

```pascal
const
  TimeoutMs = 5000;

procedure ProcessWhenReady(AReady: TEvent; const AProcess: TProc);
begin
  AReady.WaitFor(TimeoutMs);
  AProcess();
end;
```

**Right**

```pascal
const
  TimeoutMs = 5000;

// False: the data did not arrive in time and nothing was processed.
function ProcessWhenReady(AReady: TEvent; const AProcess: TProc): Boolean;
begin
  Result := AReady.WaitFor(TimeoutMs) = wrSignaled;
  if Result then
    AProcess();
end;
```

**Delphi 5**

Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
