# Rule examples: bug patterns, N-R

All groups: [Rule examples](Rule-Examples).

## nan-comparison

A comparison with NaN, whose answer is always the same; use IsNan

NaN is not equal to anything, not even to itself. The test is always False.

Default: ON, warning. The code uses `System.Math`.

**Wrong**

```pascal
function IsMissing(const AValue: Double): Boolean;
begin
  Result := AValue = NaN;
end;
```

**Right**

```pascal
function IsMissing(const AValue: Double): Boolean;
begin
  Result := IsNan(AValue);
end;
```

## nested-comment-marker

Block comment was not closed before the next one of its kind: the code between is commented out

The first comment was never closed. Everything up to the next closing brace is comment, including real code.

Default: OFF, warning.

**Wrong**

```pascal
procedure Run(var ATotal: Integer; var ACount: Integer);
begin
  ATotal := 0;  { running sum
  ACount := 0;
  { number of items }
  Inc(ATotal);
end;
```

**Right**

```pascal
procedure Run(var ATotal: Integer; var ACount: Integer);
begin
  ATotal := 0;  { running sum }
  ACount := 0;
  { number of items }
  Inc(ATotal);
end;
```

## nil-check-after-dereference

Reference is dereferenced and only afterwards tested against nil -- either the use is too early or the check is redundant

The reference is used first, so a nil fails there and the check never helps. Either the check is in the wrong place or it is not needed.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure Clear(AList: TStringList);
begin
  AList.Clear;
  if AList <> nil then
    AList.Add('empty');
end;
```

**Right**

```pascal
procedure Clear(AList: TStringList);
begin
  if AList <> nil then
  begin
    AList.Clear;
    AList.Add('empty');
  end;
end;
```

## nil-check-wrong-variable

Nil test after a lookup reads another variable than the one that was assigned

The test looks at the owner, not at the component that was just looked up. When nothing is found the next line fails.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure Mark(AOwner: TComponent);
var
  Title: TComponent;
  Status: TComponent;
begin
  Title := AOwner.FindComponent('Title');
  if Title <> nil then
    Title.Tag := 1;
  Status := AOwner.FindComponent('Status');
  if Title <> nil then
    Status.Tag := 2;
end;
```

**Right**

```pascal
procedure Mark(AOwner: TComponent);
var
  Title: TComponent;
  Status: TComponent;
begin
  Title := AOwner.FindComponent('Title');
  if Title <> nil then
    Title.Tag := 1;
  Status := AOwner.FindComponent('Status');
  if Status <> nil then
    Status.Tag := 2;
end;
```

## nil-comparison

Prefer Assigned(X) over 'X = nil' / 'X \<> nil' -- clearer, and correct for method-pointer references.

Assigned says what is meant and also works for method pointers, where a comparison with nil does not.

Default: OFF, info.

**Wrong**

```pascal
procedure Show(AObject: TObject);
begin
  if AObject <> nil then
    Writeln(AObject.ClassName);
end;
```

**Right**

```pascal
procedure Show(AObject: TObject);
begin
  if Assigned(AObject) then
    Writeln(AObject.ClassName);
end;
```

## nil-returning-call-dereferenced

Member access on the result of a Find\* routine that returns nil when nothing is found -- store the result and test it first.

FindComponent returns nil when there is no such component. The member access then raises an access violation.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure Mark(AOwner: TComponent);
begin
  AOwner.FindComponent('Status').Tag := 1;
end;
```

**Right**

```pascal
procedure Mark(AOwner: TComponent);
var
  Status: TComponent;
begin
  Status := AOwner.FindComponent('Status');
  if Status <> nil then
    Status.Tag := 1;
end;
```

## nil-test-does-not-leave

Reference tested for nil, the branch does not leave, and it is dereferenced after

The branch only reports the problem. Execution goes on and uses the nil reference.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure Clear(AList: TStringList);
begin
  if AList = nil then
    Writeln('no list');
  AList.Clear;
end;
```

**Right**

```pascal
procedure Clear(AList: TStringList);
begin
  if AList = nil then
  begin
    Writeln('no list');
    Exit;
  end;
  AList.Clear;
end;
```

## nil-then-used

Reference used where it is nil on every path: after X:= nil, in the then branch of X = nil

The branch runs only when the reference is nil, so the access inside it always fails.

Default: OFF, warning.

**Wrong**

```pascal
type
  TCounter = class
  private
    FHits: Integer;
  public
    procedure Reset;
    property Hits: Integer read FHits;
  end;

procedure TCounter.Reset;
begin
  FHits := 0;
end;

procedure Clear(ACounter: TCounter);
begin
  if ACounter = nil then
    ACounter.Reset;
end;
```

**Right**

```pascal
type
  TCounter = class
  private
    FHits: Integer;
  public
    procedure Reset;
    property Hits: Integer read FHits;
  end;

procedure TCounter.Reset;
begin
  FHits := 0;
end;

procedure Clear(ACounter: TCounter);
begin
  if ACounter <> nil then
    ACounter.Reset;
end;
```

## non-ascii-literal-in-ansi-file

A string literal with a character outside ASCII in a file without a byte order mark: its value depends on the code page of the computer that compiles

The unit is stored in the code page of the computer that wrote it. A colleague whose Windows has another code page builds the same unit, and the user sees another character. Save the file as "UTF-8 with BOM", or write the character with its number.

Default: ON, warning.

**Wrong**

```pascal
const
  GreenText = 'gr[ue]n';
```

**Right**

```pascal
const
  GreenText = 'gr'#$00FC'n';
```

## noreturn-contract

Code after a call to a noreturn routine, or a routine that never returns and is not declared noreturn

A routine declared noreturn that can return breaks its promise. The compiler and the reader assume that the code after the call never runs.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
procedure Fail(const AText: string); noreturn;
begin
  if AText <> '' then
    raise EInvalidOpException.Create(AText);
end;
```

**Right**

```pascal
procedure Fail(const AText: string); noreturn;
begin
  raise EInvalidOpException.Create(AText);
end;
```

## not-comparison-precedence

'not A = B' parses as '(not A) = B' -- likely a bug; write 'not (A = B)'.

not binds stronger than =. The line negates the number first and compares the result, so the test means something else.

Default: ON, warning.

**Wrong**

```pascal
function IsNotZero(AFlags: Integer): Boolean;
begin
  Result := not AFlags = 0;
end;
```

**Right**

```pascal
function IsNotZero(AFlags: Integer): Boolean;
begin
  Result := AFlags <> 0;
end;
```

## not-implemented-stub

A routine whose whole body raises "not implemented" (the message says so, or the class is ENotImplemented): every call fails at run time. Virtual methods, "not supported" messages and a raise in one branch of a longer body are not reported

The method is declared and can be called, but every call fails. The gap shows only when a user reaches it.

Default: OFF, hint. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  TExporter = class
  public
    procedure ExportPdf;
  end;

procedure TExporter.ExportPdf;
begin
  raise ENotImplemented.Create('Not implemented');
end;
```

**Right**

```pascal
type
  TExporter = class
  public
    procedure ExportCsv(const AFileName: string);
  end;

procedure TExporter.ExportCsv(const AFileName: string);
begin
  Writeln('export to ', AFileName);
end;
```

## not-in-precedence

'not X in S' parses as '(not X) in S' -- almost certainly a bug; write 'not (X in S)'.

not binds stronger than in. The line negates the number first and then looks for it in the set.

Default: ON, warning.

**Wrong**

```pascal
function IsOther(AKey: Byte): Boolean;
begin
  Result := not AKey in [1, 2];
end;
```

**Right**

```pascal
function IsOther(AKey: Byte): Boolean;
begin
  Result := AKey not in [1, 2];
end;
```

**Delphi 5**

The operator not in is new in Delphi 13. Before that write not (AKey in [1, 2]).

## null-compare

Variant compared with Null using = or \<> instead of VarIsNull

A comparison with Null depends on global variant settings and often raises or returns False for a Null value.

Default: OFF, hint. The code uses `System.Variants`.

**Wrong**

```pascal
function IsEmptyField(const AValue: Variant): Boolean;
begin
  Result := AValue = Null;
end;
```

**Right**

```pascal
function IsEmptyField(const AValue: Variant): Boolean;
begin
  Result := VarIsNull(AValue);
end;
```

## off-by-one-count

'for I := 0 to X.Count/Length(X)' runs one past the end -- use 'to X.Count - 1' (or 'to High(X)').

The last valid index is Count - 1. The final pass reads past the list and raises.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure PrintAll(AList: TStrings);
var
  I: Integer;
begin
  for I := 0 to AList.Count do
    Writeln(I, ': ', AList[I]);
end;
```

**Right**

```pascal
procedure PrintAll(AList: TStrings);
var
  I: Integer;
begin
  for I := 0 to AList.Count - 1 do
    Writeln(I, ': ', AList[I]);
end;
```

## onchange-assigns-own-control

A change handler (OnChange, Properties.OnChange, OnClick of a check box) assigns the control that raised it without a compare-first test or a re-entry guard

Assigning the control in its own change handler raises the event again. The handler calls itself, or the cursor jumps while the user types.

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Form;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    CodeEdit: TEdit;
    procedure CodeEditChange(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.CodeEditChange(Sender: TObject);
begin
  CodeEdit.Text := UpperCase(CodeEdit.Text);
end;

end.
```

```dfm
object OrderForm: TOrderForm
  object CodeEdit: TEdit
    OnChange = CodeEditChange
  end
end
```

**Right**

```pascal
unit Orders.Form;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    CodeEdit: TEdit;
    procedure CodeEditChange(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.CodeEditChange(Sender: TObject);
begin
  if CodeEdit.Text <> UpperCase(CodeEdit.Text) then
    CodeEdit.Text := UpperCase(CodeEdit.Text);
end;

end.
```

```dfm
object OrderForm: TOrderForm
  object CodeEdit: TEdit
    OnChange = CodeEditChange
  end
end
```

## operand-applied-twice

The updated variable is added to itself again: Total:= Total + X + Total

The variable is on both ends of the sum, so its old value is counted twice.

Default: ON, warning.

**Wrong**

```pascal
procedure AddFee(var ATotal: Integer; AFee: Integer);
begin
  ATotal := ATotal + AFee + ATotal;
end;
```

**Right**

```pascal
procedure AddFee(var ATotal: Integer; AFee: Integer);
begin
  ATotal := ATotal + AFee;
end;
```

## overflow-before-widening

Integer product computed in 32 bits and widened afterwards -- it can overflow before the assignment; cast an operand first (Int64(A) \* B) (CWE-190).

Both operands are Integer, so the product is computed in 32 bits and wraps before it reaches the Int64.

Default: ON, warning.

**Wrong**

```pascal
function ImageBytes(AWidth, AHeight: Integer): Int64;
var
  W, H: Integer;
  Size: Int64;
begin
  W := AWidth;
  H := AHeight;
  Size := W * H;
  Result := Size;
end;
```

**Right**

```pascal
function ImageBytes(AWidth, AHeight: Integer): Int64;
var
  W, H: Integer;
  Size: Int64;
begin
  W := AWidth;
  H := AHeight;
  Size := Int64(W) * H;
  Result := Size;
end;
```

## overflow-test-after-arithmetic

An overflow test on the result of the arithmetic (`A + B \< A`): it never fires when the sum is wider than the operands, and with overflow checks on the sum raises first

The test looks at a sum that has already wrapped, or that raised before the test was reached when overflow checks are on.

Default: ON, warning.

**Wrong**

```pascal
function Fits(AUsed, AMore: Integer): Boolean;
begin
  Result := not (AUsed + AMore < AUsed);
end;
```

**Right**

```pascal
function Fits(AUsed, AMore: Integer): Boolean;
begin
  Result := AMore <= MaxInt - AUsed;
end;
```

## override-reads-field-set-later

A base constructor calls an override that reads a field its own constructor sets later, behind inherited; lint-all only

TReport.Create calls Arrange, and Arrange of TWideReport runs before the constructor of TWideReport has stored the margin: the width is always 200. AfterConstruction runs when every constructor has finished.

Default: OFF, warning.

**Wrong**

```pascal
unit Reports;

interface

type
  TReport = class
  private
    FWidth: Integer;
  protected
    procedure Arrange; virtual;
  public
    constructor Create;
    property Width: Integer read FWidth write FWidth;
  end;

  TWideReport = class(TReport)
  private
    FMargin: Integer;
  protected
    procedure Arrange; override;
  public
    constructor Create(AMargin: Integer);
  end;

implementation

constructor TReport.Create;
begin
  inherited Create;
  Arrange;
end;

procedure TReport.Arrange;
begin
  Width := 100;
end;

constructor TWideReport.Create(AMargin: Integer);
begin
  inherited Create;
  FMargin := AMargin;
end;

procedure TWideReport.Arrange;
begin
  Width := 200 - 2 * FMargin;
end;

end.
```

**Right**

```pascal
unit Reports;

interface

type
  TReport = class
  private
    FWidth: Integer;
  protected
    procedure Arrange; virtual;
  public
    procedure AfterConstruction; override;
    property Width: Integer read FWidth write FWidth;
  end;

  TWideReport = class(TReport)
  private
    FMargin: Integer;
  protected
    procedure Arrange; override;
  public
    constructor Create(AMargin: Integer);
  end;

implementation

procedure TReport.AfterConstruction;
begin
  inherited AfterConstruction;
  Arrange;
end;

procedure TReport.Arrange;
begin
  Width := 100;
end;

constructor TWideReport.Create(AMargin: Integer);
begin
  inherited Create;
  FMargin := AMargin;
end;

procedure TWideReport.Arrange;
begin
  Width := 200 - 2 * FMargin;
end;

end.
```

## owning-record-copied

Record that frees a resource is copied with := -- both copies free the same resource

Both records hold the same object. When the second one is closed, the first one points to freed memory.

Default: OFF, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
type
  TBuffer = record
    Lines: TStringList;
    procedure Done;
  end;

procedure TBuffer.Done;
begin
  FreeAndNil(Lines);
end;

procedure Run(var AFirst: TBuffer);
var
  Second: TBuffer;
begin
  Second := AFirst;
  Second.Done;
end;
```

**Right**

```pascal
type
  TBuffer = record
    Lines: TStringList;
    procedure Done;
  end;

procedure TBuffer.Done;
begin
  FreeAndNil(Lines);
end;

procedure Run(var AFirst: TBuffer);
begin
  AFirst.Done;
end;
```

## parallel-for-shared-write

Parallel loop or task-in-loop body writes a variable declared outside it without a lock -- the iterations race

Several threads change the same variable at once. Additions get lost and the result differs from run to run.

Default: ON, warning. The code uses `System.Threading, System.SyncObjs`.

**Wrong**

```pascal
function SumUp(const AValues: TArray<Integer>): Integer;
var
  Total: Integer;
begin
  Total := 0;
  TParallel.For(0, High(AValues),
    procedure(AIndex: Integer)
    begin
      Total := Total + AValues[AIndex];
    end);
  Result := Total;
end;
```

**Right**

```pascal
function SumUp(const AValues: TArray<Integer>): Integer;
var
  Total: Integer;
begin
  Total := 0;
  TParallel.For(0, High(AValues),
    procedure(AIndex: Integer)
    begin
      TInterlocked.Add(Total, AValues[AIndex]);
    end);
  Result := Total;
end;
```

## parser-error

Syntax error: parser failed to recognize this construct

A file the parser cannot read is not analysed completely. Findings and symbols from the broken part are missing. The rule syntax-error names such a place too and then stands alone; it leaves out code between conditional directives, and there parser-error reports it.

Default: ON, error.

**Wrong**

```pascal
procedure Show(ACount: Integer);
begin
  {$IFNDEF DEMO}
  if ACount > then
    Writeln(ACount);
  {$ENDIF}
end;
```

**Right**

```pascal
procedure Show(ACount: Integer);
begin
  {$IFNDEF DEMO}
  if ACount > 0 then
    Writeln(ACount);
  {$ENDIF}
end;
```

## path-concat-without-delimiter

A folder name without trailing path delimiter is joined to a file or folder name with +, giving a name with the delimiter missing (Dir + 'file.txt' reads 'Dirfile.txt'). Use TPath.Combine(Dir, Name) or IncludeTrailingPathDelimiter(Dir) + Name.

The folder comes without a trailing backslash, so the two names run together and name a file that does not exist.

Default: ON, warning. The code uses `System.SysUtils, System.IOUtils`.

**Wrong**

```pascal
function LogFile: string;
begin
  Result := ExtractFileDir(ParamStr(0)) + 'app.log';
end;
```

**Right**

```pascal
function LogFile: string;
begin
  Result := TPath.Combine(ExtractFileDir(ParamStr(0)), 'app.log');
end;
```

**Delphi 5**

TFile and TPath came with Delphi 2010. Read and write the text with a TStringList, and join a folder and a name with `IncludeTrailingBackslash(Folder) + Name`.

## pchar-address-compare

PChar(A) = PChar(B) compares addresses, not texts

Both casts give the address of the string data. Equal texts in two strings compare as different.

Default: ON, warning.

**Wrong**

```pascal
function SameCode(const AFirst, ASecond: string): Boolean;
begin
  Result := PChar(AFirst) = PChar(ASecond);
end;
```

**Right**

```pascal
function SameCode(const AFirst, ASecond: string): Boolean;
begin
  Result := AFirst = ASecond;
end;
```

## pchar-of-temporary

PChar of a temporary string is stored or posted

The temporary string is freed right after the statement. The stored pointer then points to memory that may hold anything.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  TEntry = record
    Caption: PChar;
  end;

procedure SetCaption(var AEntry: TEntry; ANumber: Integer);
begin
  AEntry.Caption := PChar('Item ' + IntToStr(ANumber));
end;
```

**Right**

```pascal
type
  TEntry = record
    Caption: string;
  end;

procedure SetCaption(var AEntry: TEntry; ANumber: Integer);
begin
  AEntry.Caption := 'Item ' + IntToStr(ANumber);
end;
```

## pos-arguments-swapped

The searched-for part comes FIRST in Pos/PosEx/StartsStr/EndsStr and relatives; here a string literal is passed as the text to search, so the arguments look swapped (the call is only true when both are equal). Write Pos('literal', Variable).

Pos looks for the first argument inside the second. Swapped, the text is searched inside the short part and is almost never found.

Default: ON, warning.

**Wrong**

```pascal
function AtPosition(const AAddress: string): Integer;
begin
  Result := Pos(AAddress, '@');
end;
```

**Right**

```pascal
function AtPosition(const AAddress: string): Integer;
begin
  Result := Pos('@', AAddress);
end;
```

## pp-unresolved-if

$IF names a constant the index cannot resolve -- the directive was taken as False, so the wrong branch (and include) may be indexed

A constant that the compiler does not know in the directive counts as not set. The other branch is compiled without any message.

Default: ON, hint.

**Wrong**

```pascal
{$IF MaxItems > 10}
const
  PAGE_SIZE = 50;
{$ELSE}
const
  PAGE_SIZE = 10;
{$IFEND}
```

**Right**

```pascal
const
  MaxItems = 100;

{$IF MaxItems > 10}
const
  PAGE_SIZE = 50;
{$ELSE}
const
  PAGE_SIZE = 10;
{$IFEND}
```

## processmessages-in-handler

Application.ProcessMessages directly in an event handler

ProcessMessages runs other events while the handler is still working. A second click starts the same handler again in the middle of the first.

Default: OFF, info. The code uses `Vcl.Forms, System.Classes`.

**Wrong**

```pascal
type
  TImportForm = class(TForm)
    procedure ImportClick(Sender: TObject);
  end;

procedure TImportForm.ImportClick(Sender: TObject);
begin
  Caption := 'Working';
  Application.ProcessMessages;
end;
```

**Right**

```pascal
type
  TImportForm = class(TForm)
    procedure ImportClick(Sender: TObject);
  end;

procedure TImportForm.ImportClick(Sender: TObject);
begin
  Caption := 'Working';
  Update;
end;
```

## processmessages-in-loop

Application.ProcessMessages inside a loop lets other handlers (including this one) run mid-loop; move the work to a thread or use a timer, or guard against re-entry.

Every pass can run another event, also one that changes the data of this loop or closes the form.

Default: OFF, warning. The code uses `System.SysUtils, System.Classes, Vcl.Forms`.

**Wrong**

```pascal
procedure Import(ACount: Integer; const AStep: TProc<Integer>);
var
  I: Integer;
begin
  for I := 1 to ACount do
  begin
    AStep(I);
    Application.ProcessMessages;
  end;
end;
```

**Right**

```pascal
procedure Import(ACount: Integer; const AStep: TProc<Integer>);
begin
  TThread.CreateAnonymousThread(
    procedure
    var
      I: Integer;
    begin
      try
        for I := 1 to ACount do
          AStep(I);
      except
        on E: Exception do
          Application.HandleException(E);
      end;
    end).Start;
end;
```

**Delphi 5**

In older versions write a class that descends from TThread and put the work into its Execute. Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.

## property-reads-other-field

Property reads one field and writes another one that belongs to a different property

The property reads one field and writes another. A value that was set cannot be read back.

Default: OFF, warning.

**Wrong**

```pascal
type
  TSize = class
  private
    FWidth: Integer;
    FHeight: Integer;
  public
    property Width: Integer read FWidth write FWidth;
    property Height: Integer read FHeight write FWidth;
  end;
```

**Right**

```pascal
type
  TSize = class
  private
    FWidth: Integer;
    FHeight: Integer;
  public
    property Width: Integer read FWidth write FWidth;
    property Height: Integer read FHeight write FHeight;
  end;
```

## property-references-itself

A property's read/write accessor is the property itself -- infinite recursion

The property reads itself again and again until the stack overflows.

Default: ON, warning.

**Wrong**

```pascal
type
  TCustomer = class
  public
    property Name: string read Name;
  end;
```

**Right**

```pascal
type
  TCustomer = class
  private
    FName: string;
  public
    property Name: string read FName write FName;
  end;
```

## queue-nil-in-package

TThread.Queue(nil, ...) in a package unit

A queued block without an owner cannot be removed when the package is unloaded. It then runs code that is no longer there.

Default: ON, warning. The code uses `ToolsAPI, System.Classes`.

**Wrong**

```pascal
procedure Notify;
begin
  TThread.Queue(nil,
    procedure
    begin
      Writeln((BorlandIDEServices as IOTAServices).GetBaseRegistryKey);
    end);
end;
```

**Right**

```pascal
procedure Notify;
begin
  TThread.Queue(TThread.Current,
    procedure
    begin
      Writeln((BorlandIDEServices as IOTAServices).GetBaseRegistryKey);
    end);
end;
```

## raise-bare-exception

Raising the root Exception class -- raise a specific subclass so callers can handle it selectively.

A caller can catch Exception only together with every other error, including access violations.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
procedure Check(ACount: Integer);
begin
  if ACount < 0 then
    raise Exception.Create('Negative count');
end;
```

**Right**

```pascal
type
  EInvalidCount = class(Exception);

procedure Check(ACount: Integer);
begin
  if ACount < 0 then
    raise EInvalidCount.Create('Negative count');
end;
```

## raise-in-destructor

raise inside a destructor -- an exception during cleanup aborts the rest of the teardown and leaks

The rest of the destructor is skipped and the object is half freed. A second exception can also replace the one that is being handled.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  TSession = class
  private
    FOpen: Boolean;
  public
    procedure Open;
    destructor Destroy; override;
  end;

procedure TSession.Open;
begin
  FOpen := True;
end;

destructor TSession.Destroy;
begin
  if FOpen then
    raise EInvalidOpException.Create('Session still open');
  inherited;
end;
```

**Right**

```pascal
type
  TSession = class
  private
    FOpen: Boolean;
  public
    procedure Open;
    procedure Close;
    destructor Destroy; override;
  end;

procedure TSession.Close;
begin
  FOpen := False;
end;

procedure TSession.Open;
begin
  FOpen := True;
end;

destructor TSession.Destroy;
begin
  if FOpen then
    Close;
  inherited;
end;
```

## raise-in-except-without-inner

raise of a new exception built from E.Message / E.ClassName inside an except handler without passing E as the inner exception (use Exception.RaiseOuterException)

The new exception keeps only the text of the first one. Its class and the place where it happened are missing in the log.

Default: ON, hint. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
type
  ESettings = class(Exception);

procedure ReadSettings(ALines: TStringList; const AFileName: string);
begin
  try
    ALines.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: EStreamError do
      raise ESettings.Create('The settings cannot be read: ' + E.Message);
  end;
end;
```

**Right**

```pascal
type
  ESettings = class(Exception);

procedure ReadSettings(ALines: TStringList; const AFileName: string);
begin
  try
    ALines.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on EStreamError do
      Exception.RaiseOuterException(ESettings.Create('The settings cannot be read'));
  end;
end;
```

**Delphi 5**

InnerException came with Delphi 2009. In older versions the first form is the best there is.

## raise-in-finally

raise inside a finally block masks the in-flight exception

The finally block also runs while another exception is on its way. The new one replaces it and the real cause is gone.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
procedure Work(var ADone: Boolean);
begin
  try
    Writeln('work');
  finally
    if not ADone then
      raise EInvalidOpException.Create('Not done');
  end;
end;
```

**Right**

```pascal
procedure Work(var ADone: Boolean);
begin
  Writeln('work');
  if not ADone then
    raise EInvalidOpException.Create('Not done');
end;
```

## raise-in-hash-or-tostring

A raise that can escape an overridden Equals, GetHashCode or ToString (not inside the try part of a try..except, not in a nested routine or anonymous method)

Lists, dictionaries and the debugger call these methods where nobody expects an exception.

Default: OFF, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  TCustomer = class
  private
    FName: string;
  public
    constructor Create(const AName: string);
    function ToString: string; override;
  end;

constructor TCustomer.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
end;

function TCustomer.ToString: string;
begin
  if FName = '' then
    raise EInvalidOpException.Create('No name');
  Result := FName;
end;
```

**Right**

```pascal
type
  TCustomer = class
  private
    FName: string;
  public
    constructor Create(const AName: string);
    function ToString: string; override;
  end;

constructor TCustomer.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
end;

function TCustomer.ToString: string;
begin
  Result := FName;
  if Result = '' then
    Result := '(unnamed)';
end;
```

## random-constant-range

Random(0), Random(1) or RandomRange over one value: the result is always the same

Random(1) returns a number from 0 up to but not including 1, so it is always 0.

Default: ON, warning.

**Wrong**

```pascal
function CoinFlip: Boolean;
begin
  Result := Random(1) = 1;
end;
```

**Right**

```pascal
function CoinFlip: Boolean;
begin
  Result := Random(2) = 1;
end;
```

## randomize-in-loop

Randomize inside a loop

Randomize seeds the generator from the clock. Called in a tight loop it sets the same seed again and again, so the "random" values repeat.

Default: ON, hint.

**Wrong**

```pascal
procedure FillDice(var ARolls: array of Integer);
var
  I: Integer;
begin
  for I := Low(ARolls) to High(ARolls) do
  begin
    Randomize;
    ARolls[I] := Random(6) + 1;
  end;
end;
```

**Right**

```pascal
procedure FillDice(var ARolls: array of Integer);
var
  I: Integer;
begin
  Randomize;
  for I := Low(ARolls) to High(ARolls) do
    ARolls[I] := Random(6) + 1;
end;
```

## raw-record-write

Record with alignment holes or pointers written to a file, stream or pipe as raw bytes

A record written as raw bytes carries its alignment holes, which hold whatever was in memory. A string or other pointer field writes an address that is worthless to the reader.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  THeader = record
    Kind: Byte;
    Size: Integer;
  end;

procedure SaveHeader(AStream: TStream; const AHeader: THeader);
begin
  AStream.WriteBuffer(AHeader, SizeOf(AHeader));
end;
```

**Right**

```pascal
type
  THeader = record
    Kind: Byte;
    Size: Integer;
  end;

procedure SaveHeader(AStream: TStream; const AHeader: THeader);
begin
  AStream.WriteBuffer(AHeader.Kind, SizeOf(AHeader.Kind));
  AStream.WriteBuffer(AHeader.Size, SizeOf(AHeader.Size));
end;
```

## record-key-compared-as-bytes

Dictionary with a record key and no comparer: strings and alignment holes are compared as bytes

Without a comparer the dictionary compares a record key byte by byte. Two equal strings at different addresses are then different keys, and the lookup misses.

Default: ON, warning. The code uses `System.SysUtils, System.Generics.Collections, System.Generics.Defaults, System.Hash`.

**Wrong**

```pascal
type
  TPartKey = record
    Code: string;
    Revision: Integer;
  end;

function NewStock: TDictionary<TPartKey, Integer>;
begin
  Result := TDictionary<TPartKey, Integer>.Create;
end;
```

**Right**

```pascal
type
  TPartKey = record
    Code: string;
    Revision: Integer;
  end;

function NewStock: TDictionary<TPartKey, Integer>;
begin
  Result := TDictionary<TPartKey, Integer>.Create(TEqualityComparer<TPartKey>.Construct(
    function(const ALeft, ARight: TPartKey): Boolean
    begin
      Result := (ALeft.Code = ARight.Code) and (ALeft.Revision = ARight.Revision);
    end,
    function(const AKey: TPartKey): Integer
    begin
      Result := THashBobJenkins.GetHashValue(AKey.Code) xor AKey.Revision;
    end));
end;
```

**Delphi 5**

Delphi 5 has no generic collections. Keep the keys as text in a sorted TStringList, for example Code + '|' + IntToStr(Revision).

## recursive-delete-of-root-folder

TDirectory.Delete(.., True) or DelTree on a shared root folder itself: the temp, home or documents folder, the current folder, the folder of the program, a drive root or a Windows folder (CWE-73). Reported only when the argument is such a folder, directly or through a local variable assigned once

A recursive delete of the temp folder itself removes the files of every other program too, not only your own.

Default: ON, error. The code uses `System.IOUtils`.

**Wrong**

```pascal
procedure ClearWorkFiles;
var
  Folder: string;
begin
  Folder := TPath.GetTempPath;
  TDirectory.Delete(Folder, True);
end;
```

**Right**

```pascal
procedure ClearWorkFiles;
var
  Folder: string;
begin
  Folder := TPath.Combine(TPath.GetTempPath, 'ReportBuilder');
  if TDirectory.Exists(Folder) then
    TDirectory.Delete(Folder, True);
end;
```

**Delphi 5**

TPath came with Delphi 2010. In older versions call GetTempPath of the unit Windows, and join the names with IncludeTrailingBackslash.

## regex-class-suspicious-range

Regular-expression character-class range spans characters of different kinds (\[A-z], \[a-Z], \[+-.]) -- it silently matches punctuation too

The range A-z also holds the characters between Z and a, such as the underscore and the brackets.

Default: OFF, warning. The code uses `System.RegularExpressions`.

**Wrong**

```pascal
function IsWord(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^[A-z]+$');
end;
```

**Right**

```pascal
function IsWord(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^[A-Za-z]+$');
end;
```

## registry-read-needs-admin

A key of HKEY\_LOCAL\_MACHINE or HKEY\_CLASSES\_ROOT is opened for writing and only read: without administrator rights OpenKey fails

`TRegistry.Create` without a parameter asks for full access, and `OpenKey` passes that on. An ordinary user may read below HKEY_LOCAL_MACHINE but not write there, so `OpenKey` returns False and the setting seems to be missing. It works for the administrator who tested it.

Default: ON, warning. The code uses `System.Win.Registry, Winapi.Windows`.

**Wrong**

```pascal
function InstallFolder: string;
var
  Reg: TRegistry;
begin
  Result := '';
  Reg := TRegistry.Create;
  try
    Reg.RootKey := HKEY_LOCAL_MACHINE;
    if Reg.OpenKey('\Software\Acme\Editor', False) then
      Result := Reg.ReadString('Folder');
  finally
    Reg.Free;
  end;
end;
```

**Right**

```pascal
function InstallFolder: string;
var
  Reg: TRegistry;
begin
  Result := '';
  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := HKEY_LOCAL_MACHINE;
    if Reg.OpenKeyReadOnly('\Software\Acme\Editor') then
      Result := Reg.ReadString('Folder');
  finally
    Reg.Free;
  end;
end;
```

## repeated-else-if-condition

The same condition repeats in an if/else-if chain -- the later branch is unreachable

The second branch with the same condition can never run. One of the two conditions is a copy that was not edited.

Default: ON, warning.

**Wrong**

```pascal
function CommandCode(const ACommand: string): Integer;
begin
  if ACommand = 'open' then
    Result := 1
  else if ACommand = 'open' then
    Result := 2
  else
    Result := 0;
end;
```

**Right**

```pascal
function CommandCode(const ACommand: string): Integer;
begin
  if ACommand = 'open' then
    Result := 1
  else if ACommand = 'close' then
    Result := 2
  else
    Result := 0;
end;
```

## repeated-word

A small word written twice in a row in a comment or a text: the the

A doubled word in a comment is a small editing slip that stays for years because nobody rereads it.

Default: ON, hint.

**Wrong**

```pascal
// Returns the the area of a rectangle.
function Area(AWidth, AHeight: Integer): Integer;
begin
  Result := AWidth * AHeight;
end;
```

**Right**

```pascal
// Returns the area of a rectangle.
function Area(AWidth, AHeight: Integer): Integer;
begin
  Result := AWidth * AHeight;
end;
```

## replace-without-effect

Replacement with an empty pattern, or of a text by itself: the result is the input

Replacing a text by itself changes nothing. One of the two arguments is wrong.

Default: OFF, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
function ToDos(const AText: string): string;
begin
  Result := StringReplace(AText, #10, #10, [rfReplaceAll]);
end;
```

**Right**

```pascal
function ToDos(const AText: string): string;
begin
  Result := StringReplace(AText, #10, #13#10, [rfReplaceAll]);
end;
```

## reraise-loses-stack

'raise E;' resets the stack trace -- use a bare 'raise;' to re-raise and preserve the original origin.

'raise E' raises the object again as a new exception: the address now points at the handler, not at the line that failed.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
procedure RunStep(AStep: TProc);
begin
  try
    AStep();
  except
    on E: EAbort do
      raise E;
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

**Right**

```pascal
procedure RunStep(AStep: TProc);
begin
  try
    AStep();
  except
    on EAbort do
      raise;
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

**Delphi 5**

Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.

## reserved-word-identifier

Reserved word used as a variable, field, parameter, constant or type name (dcc E2029)

A reserved word cannot be a name. The compiler stops with E2029 and a message that often points past the real cause.

Default: ON, warning.

**Wrong**

```pascal
type
  TOptions = record
    Library: string;
    Count: Integer;
  end;
```

**Right**

```pascal
type
  TOptions = record
    LibraryName: string;
    Count: Integer;
  end;
```

## rtl-result-discarded

Result of an RTL function, or of a library function proven to do nothing else, is dropped: Trim(S); IncDay(D); S.Replace(..);

Trim returns a new string and does not change the one it gets. The result is dropped, so the name still has its spaces.

Default: OFF, warning.

**Wrong**

```pascal
unit CustomerNames;

interface

function CleanName(const AName: string): string;

implementation

uses
  System.SysUtils;

function CleanName(const AName: string): string;
begin
  Result := AName.ToUpper;
  Trim(Result);
end;

end.
```

**Right**

```pascal
unit CustomerNames;

interface

function CleanName(const AName: string): string;

implementation

uses
  System.SysUtils;

function CleanName(const AName: string): string;
begin
  Result := AName.ToUpper;
  Result := Trim(Result);
end;

end.
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
