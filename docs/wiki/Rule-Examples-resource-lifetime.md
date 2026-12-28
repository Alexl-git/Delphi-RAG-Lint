# Rule examples: resource lifetime

All groups: [Rule examples](Rule-Examples).

## abstract-method-instantiation

TFoo.Create on a class with an unimplemented abstract method -- raises EAbstractError (store-backed)

The class inherits an abstract method and does not implement it. The compiler only warns; the program stops with EAbstractError as soon as the method is called.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
type
  TExporter = class
  public
    procedure Save(ALines: TStrings); virtual; abstract;
  end;

  TCsvExporter = class(TExporter)
  end;

function NewExporter: TExporter;
begin
  Result := TCsvExporter.Create;
end;
```

**Right**

```pascal
type
  TExporter = class
  public
    procedure Save(ALines: TStrings); virtual; abstract;
  end;

  TCsvExporter = class(TExporter)
  public
    procedure Save(ALines: TStrings); override;
  end;

procedure TCsvExporter.Save(ALines: TStrings);
begin
  ALines.SaveToFile('export.csv', TEncoding.UTF8);
end;

function NewExporter: TExporter;
begin
  Result := TCsvExporter.Create;
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

## class-passed-as-interface

Object of a reference-counted class passed to an interface parameter

A const parameter does not count the reference. The new object has a count of 0: it is never freed, or already freed after the first use inside. A variable of the interface type counts correctly.

Default: OFF, warning.

**Wrong**

```pascal
type
  IJob = interface
    ['{D2A4B6C8-1E3F-4A5B-8C7D-9E0F1A2B3C01}']
    procedure Execute;
  end;

  TJob = class(TInterfacedObject, IJob)
  public
    procedure Execute;
  end;

procedure TJob.Execute;
begin
  Writeln('done');
end;

procedure Run(const AJob: IJob);
begin
  AJob.Execute;
end;

procedure RunOnce;
begin
  Run(TJob.Create);
end;
```

**Right**

```pascal
type
  IJob = interface
    ['{D2A4B6C8-1E3F-4A5B-8C7D-9E0F1A2B3C01}']
    procedure Execute;
  end;

  TJob = class(TInterfacedObject, IJob)
  public
    procedure Execute;
  end;

procedure TJob.Execute;
begin
  Writeln('done');
end;

procedure Run(const AJob: IJob);
begin
  AJob.Execute;
end;

procedure RunOnce;
var
  Job: IJob;
begin
  Job := TJob.Create;
  Run(Job);
end;
```

## com-string-ownership

SysFreeString on a Delphi string, or SysAllocString copied into one

Delphi frees a WideString itself. SysFreeString frees it a second time, and the program crashes later in another place.

Default: OFF, warning. The code uses `Winapi.ActiveX`.

**Wrong**

```pascal
procedure PrintTitle(const ATitle: WideString);
var
  Title: WideString;
begin
  Title := ATitle + '!';
  Writeln(Title);
  SysFreeString(PWideChar(Title));
end;
```

**Right**

```pascal
procedure PrintTitle(const ATitle: WideString);
var
  Title: WideString;
begin
  Title := ATitle + '!';
  Writeln(Title);
end;
```

## container-items-leak

Objects added to a container that does not own them are never freed

A plain list holds references only. Freeing the list does not free the objects in it, so all of them leak. TObjectList owns its items and frees them.

Default: ON, warning. The code uses `System.Generics.Collections`.

**Wrong**

```pascal
type
  TPage = class
  end;

procedure ShowPages;
var
  Pages: TList<TPage>;
begin
  Pages := TList<TPage>.Create;
  try
    Pages.Add(TPage.Create);
    Pages.Add(TPage.Create);
    Writeln(Pages.Count);
  finally
    Pages.Free;
  end;
end;
```

**Right**

```pascal
type
  TPage = class
  end;

procedure ShowPages;
var
  Pages: TObjectList<TPage>;
begin
  Pages := TObjectList<TPage>.Create(True);
  try
    Pages.Add(TPage.Create);
    Pages.Add(TPage.Create);
    Writeln(Pages.Count);
  finally
    Pages.Free;
  end;
end;
```

**Delphi 5**

Use TObjectList of the unit Contnrs; it owns its items too.

## create-inside-try

Object constructed inside the try..finally that frees it, with no value before -- construct before the try

When Create raises, Lines was never assigned. The finally block then frees a random address, and the access violation hides the real error.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure PrintFile(const AFileName: string);
var
  Lines: TStringList;
begin
  try
    Lines := TStringList.Create;
    Lines.LoadFromFile(AFileName, TEncoding.UTF8);
    Writeln(Lines.Text);
  finally
    Lines.Free;
  end;
end;
```

**Right**

```pascal
procedure PrintFile(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(AFileName, TEncoding.UTF8);
    Writeln(Lines.Text);
  finally
    Lines.Free;
  end;
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

## destructor-not-nil-safe

Destructor dereferences a field that a raising constructor may have left nil

When a constructor raises, Delphi calls the destructor of the half-built object. If the file cannot be opened, FLog is still nil there. Free may be called on nil, any other method may not.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
type
  TImporter = class
  strict private
    FSource: TFileStream;
    FLog: TStringList;
  public
    constructor Create(const AFileName: string);
    destructor Destroy; override;
  end;

constructor TImporter.Create(const AFileName: string);
begin
  inherited Create;
  FSource := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  FLog := TStringList.Create;
end;

destructor TImporter.Destroy;
begin
  FLog.SaveToFile('import.log', TEncoding.UTF8);
  FLog.Free;
  FSource.Free;
  inherited;
end;
```

**Right**

```pascal
type
  TImporter = class
  strict private
    FSource: TFileStream;
    FLog: TStringList;
  public
    constructor Create(const AFileName: string);
    destructor Destroy; override;
  end;

constructor TImporter.Create(const AFileName: string);
begin
  inherited Create;
  FSource := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  FLog := TStringList.Create;
end;

destructor TImporter.Destroy;
begin
  if Assigned(FLog) then
    FLog.SaveToFile('import.log', TEncoding.UTF8);
  FLog.Free;
  FSource.Free;
  inherited;
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows. `strict private` came with Delphi 2005. In older versions write `private`.

## destructor-without-override

Destructor not declared 'override' -- hides the inherited destructor (leak)

Free calls the virtual destructor of TObject. A Destroy without override is a new method that nobody calls, so the list is never freed.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    constructor Create;
    destructor Destroy;
  end;

constructor TCart.Create;
begin
  inherited Create;
  FItems := TStringList.Create;
end;

destructor TCart.Destroy;
begin
  FItems.Free;
  inherited;
end;
```

**Right**

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
  end;

constructor TCart.Create;
begin
  inherited Create;
  FItems := TStringList.Create;
end;

destructor TCart.Destroy;
begin
  FItems.Free;
  inherited;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## field-created-not-freed

Field created in a constructor is never freed by any method of the class -- the object leaks when the owner is destroyed

The object that creates a field owns it. Without a destructor that frees the field, every cart leaks its list.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    constructor Create;
  end;

constructor TCart.Create;
begin
  inherited Create;
  FItems := TStringList.Create;
end;
```

**Right**

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
  end;

constructor TCart.Create;
begin
  inherited Create;
  FItems := TStringList.Create;
end;

destructor TCart.Destroy;
begin
  FItems.Free;
  inherited;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## field-free-without-nil

Field freed outside the destructor keeps its dangling reference

After Close the object lives on, and its field still points to the freed stream. The destructor frees it a second time.

Default: OFF, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
type
  TRecorder = class
  strict private
    FStream: TStream;
  public
    destructor Destroy; override;
    procedure Close;
  end;

procedure TRecorder.Close;
begin
  FStream.Free;
end;

destructor TRecorder.Destroy;
begin
  FStream.Free;
  inherited;
end;
```

**Right**

```pascal
type
  TRecorder = class
  strict private
    FStream: TStream;
  public
    destructor Destroy; override;
    procedure Close;
  end;

procedure TRecorder.Close;
begin
  FreeAndNil(FStream);
end;

destructor TRecorder.Destroy;
begin
  FStream.Free;
  inherited;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## field-object-overwritten

A class field that still holds an object the class made is given a new one, so the old object is never freed: created twice on one path, once per loop pass, or created at construction and replaced by a method (CWE-401). Needs --db. Free it first

The constructor made a list already. Reload puts a new one in its place, and the old list can never be freed. Emptying the list is enough.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Reload(const AFileName: string);
  end;

constructor TCart.Create;
begin
  inherited Create;
  FItems := TStringList.Create;
end;

destructor TCart.Destroy;
begin
  FItems.Free;
  inherited;
end;

procedure TCart.Reload(const AFileName: string);
begin
  FItems := TStringList.Create;
  FItems.LoadFromFile(AFileName, TEncoding.UTF8);
end;
```

**Right**

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Reload(const AFileName: string);
  end;

constructor TCart.Create;
begin
  inherited Create;
  FItems := TStringList.Create;
end;

destructor TCart.Destroy;
begin
  FItems.Free;
  inherited;
end;

procedure TCart.Reload(const AFileName: string);
begin
  FItems.Clear;
  FItems.LoadFromFile(AFileName, TEncoding.UTF8);
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows. `strict private` came with Delphi 2005. In older versions write `private`.

## field-ownership-unclear

Field created by the class, never freed by it and handed out -- ownership unclear

Who frees the list? The class does not, and the caller cannot know that he should. Either the class owns it and frees it, or the name says that the caller gets a new object.

Default: OFF, hint. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TReport = class
  strict private
    FLines: TStringList;
  public
    constructor Create;
    function Lines: TStringList;
  end;

constructor TReport.Create;
begin
  inherited;
  FLines := TStringList.Create;
end;

function TReport.Lines: TStringList;
begin
  Result := FLines;
end;
```

**Right**

```pascal
type
  TReport = class
  strict private
    FLines: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    function Lines: TStrings;
  end;

constructor TReport.Create;
begin
  inherited;
  FLines := TStringList.Create;
end;

destructor TReport.Destroy;
begin
  FLines.Free;
  inherited;
end;

function TReport.Lines: TStrings;
begin
  Result := FLines;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## free-of-owned-item

Item freed by hand although its OwnsObjects container frees it too -- double free

A TObjectList that owns its items frees them itself. Freed by hand as well, the item is destroyed twice. Delete removes the item and frees it.

Default: ON, warning. The code uses `System.Classes, System.Generics.Collections`.

**Wrong**

```pascal
procedure DropFirst(const ANames: array of string);
var
  Pages: TObjectList<TStringList>;
  Page: TStringList;
  Name: string;
begin
  Pages := TObjectList<TStringList>.Create(True);
  try
    for Name in ANames do
      Pages.Add(TStringList.Create);
    Page := Pages[0];
    Page.Free;
    Writeln(Pages.Count);
  finally
    Pages.Free;
  end;
end;
```

**Right**

```pascal
procedure DropFirst(const ANames: array of string);
var
  Pages: TObjectList<TStringList>;
  Name: string;
begin
  Pages := TObjectList<TStringList>.Create(True);
  try
    for Name in ANames do
      Pages.Add(TStringList.Create);
    Pages.Delete(0);
    Writeln(Pages.Count);
  finally
    Pages.Free;
  end;
end;
```

**Delphi 5**

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array. The generic lists came with Delphi 2009. In older versions use TObjectList of the unit Contnrs or TList of the unit Classes, with a type cast on reading.

## free-of-parameter

Free of a by-value or const parameter -- the caller's reference now dangles

The caller still holds its reference and does not know that the object is gone. Whoever creates an object frees it.

Default: OFF, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure SaveReport(ALines: TStrings);
begin
  ALines.SaveToFile('report.txt', TEncoding.UTF8);
  ALines.Free;
end;
```

**Right**

```pascal
// The caller keeps the list and frees it.
procedure SaveReport(ALines: TStrings);
begin
  ALines.SaveToFile('report.txt', TEncoding.UTF8);
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

## freeandnil-on-interface

FreeAndNil on an interface reference

An interface is counted, not freed by hand. FreeAndNil treats the reference as an object and destroys memory at the wrong address. Assign nil to let go of it.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  TDocument = class
  strict private
    FPrinter: IInterface;
  public
    procedure Close;
  end;

procedure TDocument.Close;
begin
  FreeAndNil(FPrinter);
end;
```

**Right**

```pascal
type
  TDocument = class
  strict private
    FPrinter: IInterface;
  public
    procedure Close;
  end;

procedure TDocument.Close;
begin
  FPrinter := nil;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## freeonterminate-then-wait

WaitFor or Free on a thread that has FreeOnTerminate set -- the thread may already be gone

With FreeOnTerminate the thread object destroys itself as soon as the work is done. WaitFor may then use an object that is already gone.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure RunAndWait(AWorker: TThread);
begin
  AWorker.FreeOnTerminate := True;
  AWorker.Start;
  AWorker.WaitFor;
end;
```

**Right**

```pascal
// FreeOnTerminate stays False: the caller frees the thread.
procedure RunAndWait(AWorker: TThread);
begin
  AWorker.Start;
  AWorker.WaitFor;
end;
```

## fresh-instance-as-argument

Freshly created object passed to a parameter that the callee only reads (CWE-401)

The object is created for the call and the routine only reads it. Nobody keeps a reference, so nobody can free it.

Default: OFF, info.

**Wrong**

```pascal
type
  TNames = class
  private
    FCount: Integer;
    FLast: string;
  public
    procedure Add(const AName: string);
    property Count: Integer read FCount;
    property Last: string read FLast;
  end;

procedure TNames.Add(const AName: string);
begin
  Inc(FCount);
  FLast := AName;
end;

procedure Print(ANames: TNames);
begin
  Writeln(ANames.Count);
end;

procedure Run;
begin
  Print(TNames.Create);
end;
```

**Right**

```pascal
type
  TNames = class
  private
    FCount: Integer;
    FLast: string;
  public
    procedure Add(const AName: string);
    property Count: Integer read FCount;
    property Last: string read FLast;
  end;

procedure TNames.Add(const AName: string);
begin
  Inc(FCount);
  FLast := AName;
end;

procedure Print(ANames: TNames);
begin
  Writeln(ANames.Count);
end;

procedure Run;
var
  Names: TNames;
begin
  Names := TNames.Create;
  try
    Print(Names);
  finally
    Names.Free;
  end;
end;
```

## guarded-variable-reassigned

The local variable a try .. finally frees is given another object inside the block: the first object is never freed, or the finally frees one the block did not create (CWE-401). Needs --db. Use a second variable

The finally block frees only the object that the variable holds at the end. The first one is never freed.

Default: OFF, warning.

**Wrong**

```pascal
type
  TNames = class
  private
    FCount: Integer;
    FLast: string;
  public
    procedure Add(const AName: string);
    property Count: Integer read FCount;
    property Last: string read FLast;
  end;

procedure TNames.Add(const AName: string);
begin
  Inc(FCount);
  FLast := AName;
end;

procedure Build;
var
  Names: TNames;
begin
  Names := TNames.Create;
  try
    Names.Add('a');
    Names := TNames.Create;
    Names.Add('b');
  finally
    Names.Free;
  end;
end;
```

**Right**

```pascal
type
  TNames = class
  private
    FCount: Integer;
    FLast: string;
  public
    procedure Add(const AName: string);
    property Count: Integer read FCount;
    property Last: string read FLast;
  end;

procedure TNames.Add(const AName: string);
begin
  Inc(FCount);
  FLast := AName;
end;

procedure Build;
var
  Names: TNames;
begin
  Names := TNames.Create;
  try
    Names.Add('a');
    Names.Add('b');
  finally
    Names.Free;
  end;
end;
```

## handle-leak

Windows handle is not closed

Windows keeps the file open until the handle is closed or the program ends. Other programs cannot delete it, and a server runs out of handles.

Default: ON, warning. The code uses `System.SysUtils, Winapi.Windows`.

**Wrong**

```pascal
function FileSizeOf(const AFileName: string): Int64;
var
  Handle: THandle;
begin
  Handle := CreateFile(PChar(AFileName), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  if Handle = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  if not GetFileSizeEx(Handle, Result) then
    RaiseLastOSError;
end;
```

**Right**

```pascal
function FileSizeOf(const AFileName: string): Int64;
var
  Handle: THandle;
begin
  Handle := CreateFile(PChar(AFileName), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  if Handle = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
      if not GetFileSizeEx(Handle, Result) then
      RaiseLastOSError;
  finally
    CloseHandle(Handle);
  end;
end;
```

**Delphi 5**

RaiseLastOSError came with Delphi 6. In Delphi 5 the routine is RaiseLastWin32Error.

## interface-object-mixing

Object aliased into an interface AND manually freed in the same routine -- dual-handle double-free risk

The interface releases the object when its last reference goes. A manual Free then destroys it a second time, or first.

Default: OFF, info.

**Wrong**

```pascal
type
  ILogger = interface
    ['{4B1F6C3E-9A52-4E17-8D2B-6F0A1C7E5B93}']
    procedure Log;
  end;
  TLogger = class(TInterfacedObject, ILogger)
    procedure Log;
  end;

procedure TLogger.Log;
begin
  Writeln('x');
end;

procedure Run;
var
  Logger: TLogger;
  Intf: ILogger;
begin
  Logger := TLogger.Create;
  try
    Intf := Logger;
    Intf.Log;
  finally
    Logger.Free;
  end;
end;
```

**Right**

```pascal
type
  ILogger = interface
    ['{4B1F6C3E-9A52-4E17-8D2B-6F0A1C7E5B93}']
    procedure Log;
  end;
  TLogger = class(TInterfacedObject, ILogger)
    procedure Log;
  end;

procedure TLogger.Log;
begin
  Writeln('x');
end;

procedure Run;
var
  Logger: ILogger;
begin
  Logger := TLogger.Create;
  Logger.Log;
end;
```

## interfaced-object-nil-leak

Object reference of a TInterfacedObject descendant is set to nil while it holds a fresh instance -- an object reference holds no count, so nil releases nothing and the instance leaks

An object reference does not count. Setting it to nil releases nothing, so the object is never destroyed.

Default: OFF, warning.

**Wrong**

```pascal
type
  ILogger = interface
    ['{4B1F6C3E-9A52-4E17-8D2B-6F0A1C7E5B93}']
  end;
  TLogger = class(TInterfacedObject, ILogger)
  public
    Level: Integer;
  end;

procedure Run;
var
  Logger: TLogger;
begin
  Logger := TLogger.Create;
  try
    Logger.Level := 1;
  finally
    Logger := nil;
  end;
end;
```

**Right**

```pascal
type
  ILogger = interface
    ['{4B1F6C3E-9A52-4E17-8D2B-6F0A1C7E5B93}']
  end;
  TLogger = class(TInterfacedObject, ILogger)
  public
    Level: Integer;
  end;

procedure Run;
var
  Logger: TLogger;
begin
  Logger := TLogger.Create;
  try
    Logger.Level := 1;
  finally
    Logger.Free;
  end;
end;
```

## mismatched-alloc-free

Memory released by a call from a different family than the one that allocated it (GetMem/Dispose, New/FreeMem, ...) -- heap corruption

New and Dispose belong together, and so do GetMem and FreeMem. FreeMem works here only by luck: as soon as somebody adds a string to the record, its text is never released.

Default: ON, warning.

**Wrong**

```pascal
type
  PPoint3D = ^TPoint3D;
  TPoint3D = record
    X, Y, Z: Double;
  end;

procedure PrintOrigin;
var
  Point: PPoint3D;
begin
  New(Point);
  try
    Point^ := Default(TPoint3D);
    Writeln(Point^.X:0:2);
  finally
    FreeMem(Point);
  end;
end;
```

**Right**

```pascal
type
  PPoint3D = ^TPoint3D;
  TPoint3D = record
    X, Y, Z: Double;
  end;

procedure PrintOrigin;
var
  Point: PPoint3D;
begin
  New(Point);
  try
    Point^ := Default(TPoint3D);
    Writeln(Point^.X:0:2);
  finally
    Dispose(Point);
  end;
end;
```

## new-object-read-and-dropped

A member of an object that a getter or function has just built for this one expression: Bag.Names.Add(S), where reading Names creates a new list every time. Nobody can free the object (CWE-401) and changes to it are lost. Proven by the ownership facts of the index; needs --db

Every read of Score builds a new object. The points go into an object that nobody keeps: they are lost and the memory leaks. A property that returns an object should return the same one each time.

Default: ON, warning.

**Wrong**

```pascal
type
  TScore = class
  strict private
    FPoints: Integer;
  public
    property Points: Integer read FPoints write FPoints;
  end;

  TPlayer = class
  strict private
    function GetScore: TScore;
  public
    property Score: TScore read GetScore;
  end;

function TPlayer.GetScore: TScore;
begin
  Result := TScore.Create;
end;

procedure Win(APlayer: TPlayer);
begin
  APlayer.Score.Points := 3;
end;
```

**Right**

```pascal
type
  TScore = class
  strict private
    FPoints: Integer;
  public
    property Points: Integer read FPoints write FPoints;
  end;

  TPlayer = class
  strict private
    FScore: TScore;
  public
    constructor Create;
    destructor Destroy; override;
    property Score: TScore read FScore;
  end;

constructor TPlayer.Create;
begin
  inherited Create;
  FScore := TScore.Create;
end;

destructor TPlayer.Destroy;
begin
  FScore.Free;
  inherited;
end;

procedure Win(APlayer: TPlayer);
begin
  APlayer.Score.Points := 3;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## ota-notifier-not-removed

IDE notifier / wizard / binding registered through the Open Tools API is never removed -- the IDE calls freed code after unload

The IDE keeps the notifier after your package is unloaded and then calls code that is no longer in memory. Keep the index and remove the notifier when your object goes.

Default: ON, warning. The code uses `ToolsAPI`.

**Wrong**

```pascal
type
  TIdeWatcher = class
  public
    constructor Create(const ANotifier: IOTAIDENotifier);
  end;

constructor TIdeWatcher.Create(const ANotifier: IOTAIDENotifier);
begin
  inherited Create;
  (BorlandIDEServices as IOTAServices).AddNotifier(ANotifier);
end;
```

**Right**

```pascal
type
  TIdeWatcher = class
  strict private
    FIndex: Integer;
  public
    constructor Create(const ANotifier: IOTAIDENotifier);
    destructor Destroy; override;
  end;

constructor TIdeWatcher.Create(const ANotifier: IOTAIDENotifier);
begin
  inherited Create;
  FIndex := (BorlandIDEServices as IOTAServices).AddNotifier(ANotifier);
end;

destructor TIdeWatcher.Destroy;
begin
  (BorlandIDEServices as IOTAServices).RemoveNotifier(FIndex);
  inherited;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## process-handles-not-closed

CreateProcess returns a process and a thread handle, and the routine does not close both

CreateProcess gives back two handles, `hProcess` and `hThread`. Both stay open until they are closed, also when the started program has ended. A program that starts tools all day collects two for each start. Off by default: 11 findings in 23 code bases, all of them right, too few for a figure.

Default: OFF, warning. The code uses `Winapi.Windows, System.SysUtils`.

**Wrong**

```pascal
procedure RunConverter;
var
  Command: string;
  Info: TStartupInfo;
  Proc: TProcessInformation;
begin
  Command := '"C:\Program Files\Acme\Convert.exe"';
  UniqueString(Command);
  FillChar(Info, SizeOf(Info), 0);
  Info.cb := SizeOf(Info);
  if CreateProcess(nil, PChar(Command), nil, nil, False, 0, nil, nil, Info, Proc) then
  begin
    WaitForSingleObject(Proc.hProcess, INFINITE);
    CloseHandle(Proc.hProcess);
  end;
end;
```

**Right**

```pascal
procedure RunConverter;
var
  Command: string;
  Info: TStartupInfo;
  Proc: TProcessInformation;
begin
  Command := '"C:\Program Files\Acme\Convert.exe"';
  UniqueString(Command);
  FillChar(Info, SizeOf(Info), 0);
  Info.cb := SizeOf(Info);
  if CreateProcess(nil, PChar(Command), nil, nil, False, 0, nil, nil, Info, Proc) then
  begin
    CloseHandle(Proc.hThread);
    try
      WaitForSingleObject(Proc.hProcess, INFINITE);
    finally
      CloseHandle(Proc.hProcess);
    end;
  end;
end;
```

## property-replaces-owned-object

A property stores a foreign object in the field where the class keeps an object it created and frees: the first is lost, the second is freed twice; lint-all only

One line, Report.Lines := Memo.Lines, and two things go wrong. The list that the report created is never freed, and at the end the report frees the lines of the memo. The crash comes later and in another place. Give the property a setter that copies the content with Assign.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TReport = class
  private
    FLines: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    property Lines: TStringList read FLines write FLines;
  end;

constructor TReport.Create;
begin
  inherited Create;
  FLines := TStringList.Create;
end;

destructor TReport.Destroy;
begin
  FLines.Free;
  inherited Destroy;
end;
```

**Right**

```pascal
type
  TReport = class
  private
    FLines: TStringList;
    procedure SetLines(const Value: TStringList);
  public
    constructor Create;
    destructor Destroy; override;
    property Lines: TStringList read FLines write SetLines;
  end;

constructor TReport.Create;
begin
  inherited Create;
  FLines := TStringList.Create;
end;

destructor TReport.Destroy;
begin
  FLines.Free;
  inherited Destroy;
end;

procedure TReport.SetLines(const Value: TStringList);
begin
  FLines.Assign(Value);
end;
```

## raw-memory-leak

GetMem or New without release

Memory from GetMem belongs to you until FreeMem. Without a finally block it is also lost when the read raises.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure SkipBytes(Source: TStream; ACount: Integer);
var
  Buffer: Pointer;
begin
  GetMem(Buffer, ACount);
  Source.ReadBuffer(Buffer^, ACount);
end;
```

**Right**

```pascal
procedure SkipBytes(Source: TStream; ACount: Integer);
var
  Buffer: Pointer;
begin
  GetMem(Buffer, ACount);
  try
    Source.ReadBuffer(Buffer^, ACount);
  finally
    FreeMem(Buffer);
  end;
end;
```

## redundant-assigned-free

'if Assigned(X) then X.Free' -- the guard is redundant; Free and FreeAndNil already handle nil.

Free tests for nil itself. The extra test says nothing and makes the reader look for a reason.

Default: OFF, info. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    destructor Destroy; override;
  end;

destructor TCart.Destroy;
begin
  if Assigned(FItems) then
    FItems.Free;
  inherited;
end;
```

**Right**

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    destructor Destroy; override;
  end;

destructor TCart.Destroy;
begin
  FItems.Free;
  inherited;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## stream-buffer-after-free

Pointer into a memory stream buffer (S.Memory, @S.Bytes\[n], Pointer(S.Bytes)) is used after the stream was freed -- it dangles. A TBytes copy of S.Bytes is reference-counted and stays silent

The pointer points into the buffer of the stream. After Free the buffer is gone.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure ShowFirst;
var
  Stream: TMemoryStream;
  Data: PByte;
begin
  Stream := TMemoryStream.Create;
  try
    Stream.Size := 16;
    Data := Stream.Memory;
  finally
    Stream.Free;
  end;
  Writeln(Data^);
end;
```

**Right**

```pascal
procedure ShowFirst;
var
  Stream: TMemoryStream;
  Data: PByte;
begin
  Stream := TMemoryStream.Create;
  try
    Stream.Size := 16;
    Data := Stream.Memory;
    Writeln(Data^);
  finally
    Stream.Free;
  end;
end;
```

## unprotected-object-free

Object created + freed without try-finally

When LoadFromFile raises, for example because the file is missing, the line with Free is never reached and the list leaks.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure PrintFile(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  Lines.LoadFromFile(AFileName, TEncoding.UTF8);
  Writeln(Lines.Text);
  Lines.Free;
end;
```

**Right**

```pascal
procedure PrintFile(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(AFileName, TEncoding.UTF8);
    Writeln(Lines.Text);
  finally
    Lines.Free;
  end;
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

## unused-guard-interface

A routine that returns a lock / guard interface is called as a statement -- the interface is released at once and the guard protects nothing (CWE-667)

The guard is released at the end of the statement that creates it, so nothing is protected afterwards.

Default: OFF, warning.

**Wrong**

```pascal
type
  IGuard = interface
    ['{2B7E5A10-6C2D-4E8F-A913-0D5C7B2E9F41}']
  end;

  TGuard = class(TInterfacedObject, IGuard)
  end;

  TCache = class
  private
    FCount: Integer;
  public
    function Lock: IGuard;
    procedure Clear;
    property Count: Integer read FCount;
  end;

function TCache.Lock: IGuard;
begin
  Result := TGuard.Create;
end;

procedure TCache.Clear;
begin
  Lock;
  FCount := 0;
end;
```

**Right**

```pascal
type
  IGuard = interface
    ['{2B7E5A10-6C2D-4E8F-A913-0D5C7B2E9F41}']
  end;

  TGuard = class(TInterfacedObject, IGuard)
  end;

  TCache = class
  private
    FCount: Integer;
    FHeld: IGuard;
  public
    function Lock: IGuard;
    procedure Clear;
    property Count: Integer read FCount;
  end;

function TCache.Lock: IGuard;
begin
  Result := TGuard.Create;
end;

procedure TCache.Clear;
begin
  FHeld := Lock;
  try
    FCount := 0;
  finally
    FHeld := nil;
  end;
end;
```

## use-after-free

Object used after it was freed (Free, Destroy, DisposeOf, FreeAndNil)

After Free the variable still holds the old address. Reading through it often works in a test, because the memory was not used again yet, and fails later.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure CountNames(const AFileName: string);
var
  Names: TStringList;
begin
  Names := TStringList.Create;
  try
    Names.LoadFromFile(AFileName, TEncoding.UTF8);
  finally
    Names.Free;
  end;
  Writeln(Names.Count);
end;
```

**Right**

```pascal
procedure CountNames(const AFileName: string);
var
  Names: TStringList;
begin
  Names := TStringList.Create;
  try
    Names.LoadFromFile(AFileName, TEncoding.UTF8);
    Writeln(Names.Count);
  finally
    Names.Free;
  end;
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
