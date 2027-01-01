# Rule examples: bug patterns, A-D

All groups: [Rule examples](Rule-Examples).

## abs-of-smallest-integer

Abs or negation of the smallest integer, and Abs of a hash value: the result stays negative

Integer has one more negative value than positive ones, so Abs(Low(Integer)) stays negative. A hash can have that value: once in four billion keys the index is negative and the program fails.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
function BucketOf(const AKey: string; ABucketCount: Integer): Integer;
begin
  Result := Abs(AKey.GetHashCode) mod ABucketCount;
end;
```

**Right**

```pascal
function BucketOf(const AKey: string; ABucketCount: Integer): Integer;
begin
  Result := (AKey.GetHashCode and MaxInt) mod ABucketCount;
end;
```

## absolute-overlay

Variable declared absolute over another variable

Two names, one place in memory. A change to one changes the other, and the text of the second line does not show it. The result also depends on the order of the bytes.

Default: OFF, hint.

**Wrong**

```pascal
function LowWord(AValue: Integer): Word;
var
  Value: Integer;
  Words: array[0..1] of Word absolute Value;
begin
  Value := AValue;
  Result := Words[0];
end;
```

**Right**

```pascal
function LowWord(AValue: Integer): Word;
begin
  Result := Word(AValue and $FFFF);
end;
```

## abstract-method-not-overridden

Class leaves an inherited abstract method open

The class looks finished, but one inherited method has no body. Whoever creates it gets a compiler warning at best, and EAbstractError when the method is called.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
type
  TExporter = class
  public
    procedure Save(const AText: string); virtual; abstract;
  end;

  TCsvExporter = class(TExporter)
  public
    function FileExtension: string;
  end;

function TCsvExporter.FileExtension: string;
begin
  Result := '.csv';
end;
```

**Right**

```pascal
type
  TExporter = class
  public
    procedure Save(const AText: string); virtual; abstract;
  end;

  TCsvExporter = class(TExporter)
  public
    function FileExtension: string;
    procedure Save(const AText: string); override;
  end;

function TCsvExporter.FileExtension: string;
begin
  Result := '.csv';
end;

procedure TCsvExporter.Save(const AText: string);
begin
  Writeln('export' + FileExtension + ': ' + AText);
end;
```

## address-of-local-returned

Address of a local variable or by-value parameter is returned -- it dangles once the routine exits

The local variable is gone when the function returns; the next call uses its place on the stack. The caller reads a point that changes by itself.

Default: ON, warning. The code uses `System.Types`.

**Wrong**

```pascal
function CenterOf(const ARect: TRect): PPoint;
var
  Center: TPoint;
begin
  Center := ARect.CenterPoint;
  Result := @Center;
end;
```

**Right**

```pascal
function CenterOf(const ARect: TRect): TPoint;
begin
  Result := ARect.CenterPoint;
end;
```

## address-of-nested-routine

Address of a nested routine taken

A nested routine gets a hidden extra parameter that Windows does not pass. It may work in a 32-bit test and then read a wrong address in the 64-bit program.

Default: ON, warning. The code uses `Winapi.Windows`.

**Wrong**

```pascal
procedure ListWindows;

  function PrintHandle(AWindow: HWND; AData: LPARAM): BOOL; stdcall;
  begin
    Writeln(AWindow);
    Result := True;
  end;

begin
  EnumWindows(@PrintHandle, 0);
end;
```

**Right**

```pascal
function PrintHandle(AWindow: HWND; AData: LPARAM): BOOL; stdcall;
begin
  Writeln(AWindow);
  Result := True;
end;

procedure ListWindows;
begin
  EnumWindows(@PrintHandle, 0);
end;
```

## ambiguous-unit-reference

Name declared by two used units: the last one in the uses list wins

Both units declare Convert, and the last one in the uses list wins. Somebody sorts the list, everything still compiles, and the results are different. Names that say what they do cannot be mixed up; where you cannot rename, write MetricUnits.Convert.

Default: OFF, warning.

**Wrong**

```pascal
unit MetricUnits;

interface

function Convert(AValue: Double): Double;

implementation

function Convert(AValue: Double): Double;
begin
  Result := AValue * 2.54;
end;

end.
```

```pascal
unit ImperialUnits;

interface

function Convert(AValue: Double): Double;

implementation

function Convert(AValue: Double): Double;
begin
  Result := AValue / 2.54;
end;

end.
```

```pascal
unit Distances;

interface

procedure PrintDistance(AInches: Double);

implementation

uses
  MetricUnits, ImperialUnits;

procedure PrintDistance(AInches: Double);
begin
  Writeln(Convert(AInches):0:2);
end;

end.
```

**Right**

```pascal
unit MetricUnits;

interface

function InchesToCentimetres(AValue: Double): Double;

implementation

function InchesToCentimetres(AValue: Double): Double;
begin
  Result := AValue * 2.54;
end;

end.
```

```pascal
unit ImperialUnits;

interface

function CentimetresToInches(AValue: Double): Double;

implementation

function CentimetresToInches(AValue: Double): Double;
begin
  Result := AValue / 2.54;
end;

end.
```

```pascal
unit Distances;

interface

procedure PrintDistance(AInches: Double);

implementation

uses
  MetricUnits;

procedure PrintDistance(AInches: Double);
begin
  Writeln(InchesToCentimetres(AInches):0:2);
end;

end.
```

## anonymous-thread-not-started

Anonymous thread is created but never started

CreateAnonymousThread only creates the thread, suspended. Without Start the code never runs, nobody is told, and the thread object leaks.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure SaveInBackground(const ASave: TProc);
begin
  TThread.CreateAnonymousThread(ASave);
end;
```

**Right**

```pascal
procedure SaveInBackground(const ASave: TProc);
begin
  TThread.CreateAnonymousThread(ASave).Start;
end;
```

## argument-exception-unknown-parameter

Argument exception names a parameter the routine does not have

The message names a parameter that was renamed long ago. The caller looks for ACount in the documentation and does not find it. With nameof the compiler checks the name.

Default: OFF, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
procedure SetPageSize(ARows: Integer);
begin
  if ARows <= 0 then
    raise EArgumentOutOfRangeException.Create('ACount');
  Writeln(ARows);
end;
```

**Right**

```pascal
procedure SetPageSize(ARows: Integer);
begin
  if ARows <= 0 then
    raise EArgumentOutOfRangeException.Create(nameof(ARows));
  Writeln(ARows);
end;
```

**Delphi 5**

nameof came with Delphi 13. In older versions write the name as a text: `'ARows'`.

## arguments-in-swapped-order

Two arguments of a call carry the names of each other's parameters: they stand in the wrong order; lint-all only

Both parameters are strings, so the compiler is content, and the program copies the old file over the new one. Put the arguments in the order of the declaration. When two values are turned round on purpose, leave the rule off.

Default: OFF, warning.

**Wrong**

```pascal
procedure CopyData(const ASource, ATarget: string);
begin
  Writeln(ASource, ' > ', ATarget);
end;

procedure Backup(const Source, Target: string);
begin
  CopyData(Target, Source);
end;
```

**Right**

```pascal
procedure CopyData(const ASource, ATarget: string);
begin
  Writeln(ASource, ' > ', ATarget);
end;

procedure Backup(const Source, Target: string);
begin
  CopyData(Source, Target);
end;
```

## assign-misses-property

Assign, AssignTo, CopyFrom or Clone copies most properties of the class and leaves out one; lint-all only

Somebody added a property and did not think of Assign. The copy looks right, and only the new value is the old one. Copy it as well. When the property must not be copied, name it in a comment inside Assign: then the rule is silent, and the next reader knows it too.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TPen = class(TPersistent)
  private
    FColor: Integer;
    FWidth: Integer;
    FStyle: Integer;
    FMode: Integer;
  public
    procedure Assign(Source: TPersistent); override;
    function IsInverted: Boolean;
  published
    property Color: Integer read FColor write FColor;
    property Width: Integer read FWidth write FWidth;
    property Style: Integer read FStyle write FStyle;
    property Mode: Integer read FMode write FMode;
  end;

function TPen.IsInverted: Boolean;
begin
  Result := FMode = 1;
end;

procedure TPen.Assign(Source: TPersistent);
begin
  if Source is TPen then
  begin
    FColor := TPen(Source).Color;
    FWidth := TPen(Source).Width;
    FStyle := TPen(Source).Style;
  end
  else
    inherited Assign(Source);
end;
```

**Right**

```pascal
type
  TPen = class(TPersistent)
  private
    FColor: Integer;
    FWidth: Integer;
    FStyle: Integer;
    FMode: Integer;
  public
    procedure Assign(Source: TPersistent); override;
    function IsInverted: Boolean;
  published
    property Color: Integer read FColor write FColor;
    property Width: Integer read FWidth write FWidth;
    property Style: Integer read FStyle write FStyle;
    property Mode: Integer read FMode write FMode;
  end;

function TPen.IsInverted: Boolean;
begin
  Result := FMode = 1;
end;

procedure TPen.Assign(Source: TPersistent);
begin
  if Source is TPen then
  begin
    FColor := TPen(Source).Color;
    FWidth := TPen(Source).Width;
    FStyle := TPen(Source).Style;
    FMode := TPen(Source).Mode;
  end
  else
    inherited Assign(Source);
end;
```

## assign-override-unsafe-cast

Assign(Source: TPersistent) override that hard-casts Source without an is test, or never reaches inherited Assign for a Source of another class. Source as T is a checked cast and is not reported

Assign may be called with any persistent object. The hard cast reads the fields of a foreign object: garbage or an access violation. With inherited, the caller gets a clear error instead.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TPageSetup = class(TPersistent)
  strict private
    FTitle: string;
  public
    procedure Assign(Source: TPersistent); override;
  end;

procedure TPageSetup.Assign(Source: TPersistent);
begin
  FTitle := TPageSetup(Source).FTitle;
end;
```

**Right**

```pascal
type
  TPageSetup = class(TPersistent)
  strict private
    FTitle: string;
  public
    procedure Assign(Source: TPersistent); override;
  end;

procedure TPageSetup.Assign(Source: TPersistent);
begin
  if Source is TPageSetup then
    FTitle := TPageSetup(Source).FTitle
  else
    inherited;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## assignment-narrows

Wider integer assigned to a narrower integer variable

An Integer ends at 2 GB. A larger size is cut off without an error and may even become negative.

Default: OFF, warning.

**Wrong**

```pascal
function BlocksFor(AFileSize: Int64): Int64;
const
  BlockSize = 512;
var
  Size: Integer;
begin
  Size := AFileSize;
  Result := (Size + BlockSize - 1) div BlockSize;
end;
```

**Right**

```pascal
function BlocksFor(AFileSize: Int64): Int64;
const
  BlockSize = 512;
var
  Size: Int64;
begin
  Size := AFileSize;
  Result := (Size + BlockSize - 1) div BlockSize;
end;
```

## bad-bit-mask

Bit-mask test that is always true or always false (e.g. X and 0 or X or -1 compared) -- the mask is wrong

"or" sets the bit instead of testing it, so the result is never 0 and every record counts as locked.

Default: ON, warning.

**Wrong**

```pascal
function IsLocked(AFlags: Integer): Boolean;
begin
  Result := (AFlags or $04) <> 0;
end;
```

**Right**

```pascal
function IsLocked(AFlags: Integer): Boolean;
begin
  Result := (AFlags and $04) <> 0;
end;
```

## bare-except

Bare except (no 'on E: ... do'), or an else behind the handlers, catches every exception, even EOutOfMemory -- catch a specific exception class.

An except without a type also catches the access violation you would want to know about. Name the error you expect and let all others through.

Default: OFF, info. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    ANames.Clear;
  end;
end;
```

**Right**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: EFOpenError do
      Writeln('No names loaded: ' + E.Message);
  end;
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

## bare-free-in-finally

Free without a receiver in a finally section frees Self, the local object of the method is left

In a method, Free alone means Self.Free. The exporter destroys itself, the next access crashes, and the list leaks.

Default: OFF, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
type
  TExporter = class
  public
    procedure Save(const AFileName: string);
  end;

procedure TExporter.Save(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Add('export');
    Lines.SaveToFile(AFileName, TEncoding.UTF8);
  finally
    Free;
  end;
end;
```

**Right**

```pascal
type
  TExporter = class
  public
    procedure Save(const AFileName: string);
  end;

procedure TExporter.Save(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Add('export');
    Lines.SaveToFile(AFileName, TEncoding.UTF8);
  finally
    Lines.Free;
  end;
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

## bare-reraise-outside-handler

Bare raise outside every except handler: no exception to re-raise, fails at run time

"raise" alone throws the current exception again. Here there is none, so the program stops with a runtime error that has nothing to do with the amount.

Default: OFF, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    raise;
end;
```

**Right**

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    raise EOrderError.Create('The amount must be positive');
end;
```

## begin-end-pair-not-in-finally

BeginUpdate/EndUpdate style pair whose closing call is missing or not in a finally -- an exception leaves the resource held

When something between the two calls raises, EndUpdate is never called. The list on the screen stays frozen until the program is restarted.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure FillNumbers(ATarget: TStrings; ASource: TStrings);
begin
  ATarget.BeginUpdate;
  ATarget.Clear;
  ATarget.AddStrings(ASource);
  ATarget.EndUpdate;
end;
```

**Right**

```pascal
procedure FillNumbers(ATarget: TStrings; ASource: TStrings);
begin
  ATarget.BeginUpdate;
  try
    ATarget.Clear;
    ATarget.AddStrings(ASource);
  finally
    ATarget.EndUpdate;
  end;
end;
```

## blocking-call-in-main-thread

Form or frame method waits with no time limit (WaitFor, WaitForSingleObject INFINITE, TTask.WaitForAll, TThread.Sleep) -- the UI freezes

WaitFor stops the thread that draws the window. The program shows "not responding" until the worker is done, so the worker might as well not exist. Let the thread report when it ends.

Default: ON, warning.

**Wrong**

```pascal
unit MainForms;

interface

uses
  System.Classes, Vcl.Forms;

type
  TMainForm = class(TForm)
  public
    procedure RunJob(AJob: TThread);
  end;

implementation

{$R *.dfm}

procedure TMainForm.RunJob(AJob: TThread);
begin
  AJob.Start;
  AJob.WaitFor;
  Caption := 'Done';
end;

end.
```

```dfm
object MainForm: TMainForm
  Caption = 'Jobs'
end
```

**Right**

```pascal
unit MainForms;

interface

uses
  System.Classes, Vcl.Forms;

type
  TMainForm = class(TForm)
  strict private
    procedure JobDone(Sender: TObject);
  public
    procedure RunJob(AJob: TThread);
  end;

implementation

{$R *.dfm}

procedure TMainForm.RunJob(AJob: TThread);
begin
  AJob.OnTerminate := JobDone;
  AJob.Start;
end;

procedure TMainForm.JobDone(Sender: TObject);
begin
  Caption := 'Done';
end;

end.
```

```dfm
object MainForm: TMainForm
  Caption = 'Jobs'
end
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## boolean-comparison-precedence

Boolean comparison whose and / or binds tighter than the comparison

"and" binds tighter than "=", so this means (AActive and ALocked) = False. A user who is neither active nor locked may log in.

Default: ON, warning.

**Wrong**

```pascal
function MayLogIn(AActive, ALocked: Boolean): Boolean;
begin
  Result := AActive and ALocked = False;
end;
```

**Right**

```pascal
function MayLogIn(AActive, ALocked: Boolean): Boolean;
begin
  Result := AActive and not ALocked;
end;
```

## buffer-length-in-bytes

SizeOf of an array of Char given to a routine that counts characters (GetModuleFileName, StrPLCopy): the buffer is only half as long as the routine believes

`GetModuleFileName` wants the length of the buffer in characters. `SizeOf` gives bytes, and since Delphi 2009 a `Char` has two of them. Windows then believes that the buffer is twice as long as it is, and a long path is written over the variables behind it. With short texts nothing happens, so such a line can work for years.

Default: ON, warning. The code uses `Winapi.Windows, System.SysUtils`.

**Wrong**

```pascal
function ProgramFile: string;
var
  Buffer: array[0..MAX_PATH] of Char;
begin
  GetModuleFileName(HInstance, Buffer, SizeOf(Buffer));
  Result := Buffer;
end;
```

**Right**

```pascal
function ProgramFile: string;
var
  Buffer: array[0..MAX_PATH] of Char;
begin
  GetModuleFileName(HInstance, Buffer, Length(Buffer));
  Result := Buffer;
end;
```

## case-magic-numbers

Case label is a literal -- consider naming the constant

What is status 2? Nobody knows without the database manual, and a new status is easily forgotten. An enumeration names the values.

Default: OFF, info.

**Wrong**

```pascal
function StatusText(AStatus: Integer): string;
begin
  case AStatus of
    1: Result := 'open';
    2: Result := 'shipped';
    3: Result := 'paid';
  else
    Result := 'unknown';
  end;
end;
```

**Right**

```pascal
type
  TOrderStatus = (osUnknown, osOpen, osShipped, osPaid);

function StatusText(AStatus: TOrderStatus): string;
begin
  case AStatus of
    osOpen: Result := 'open';
    osShipped: Result := 'shipped';
    osPaid: Result := 'paid';
  else
    Result := 'unknown';
  end;
end;
```

## cast-before-free

Free is TObject's own method (Destroy is virtual): the cast adds nothing -- a wrong hard cast is not checked, and `as` raises EInvalidCast BEFORE freeing (the object leaks). Write X.Free.

Free is there for every object. The cast adds nothing, and with "as" a wrong type raises an exception before anything is freed.

Default: OFF, hint. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TOwner = class
  strict private
    FSource: TObject;
  public
    constructor Create(ASource: TObject);
    destructor Destroy; override;
  end;

constructor TOwner.Create(ASource: TObject);
begin
  inherited Create;
  FSource := ASource;
end;

destructor TOwner.Destroy;
begin
  (FSource as TStream).Free;
  inherited;
end;
```

**Right**

```pascal
type
  TOwner = class
  strict private
    FSource: TObject;
  public
    constructor Create(ASource: TObject);
    destructor Destroy; override;
  end;

constructor TOwner.Create(ASource: TObject);
begin
  inherited Create;
  FSource := ASource;
end;

destructor TOwner.Destroy;
begin
  FSource.Free;
  inherited;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## catch-all-not-handled

`on E: Exception do` whose statement neither raises, logs nor reads the exception. An empty handler is try-except-swallowed's; a specific exception class is not reported

All errors are answered with an empty list: the missing file, but also the access violation from a mistake in the program. Nobody will ever hear of it.

Default: OFF, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: Exception do
      ANames.Clear;
  end;
end;
```

**Right**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: EFOpenError do
      Writeln('No names loaded: ' + E.Message);
  end;
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

## char-count-as-bytes

Character count used as a byte count

Since Delphi 2009 a Char has two bytes. Length counts characters, WriteBuffer counts bytes, so only the first half of the text reaches the file.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure WriteText(ATarget: TStream; const AText: string);
begin
  ATarget.WriteBuffer(PChar(AText)^, Length(AText));
end;
```

**Right**

```pascal
procedure WriteText(ATarget: TStream; const AText: string);
begin
  ATarget.WriteBuffer(PChar(AText)^, Length(AText) * SizeOf(Char));
end;
```

**Delphi 5**

A Char has one byte there, and both versions write the same. Write `SizeOf(Char)` anyway: the code then survives the update.

## char-range-almost-complete

Character range misses the last of its class: a..y, A..Y, 0..8

The last letter is missing. Every name with a z in it is refused, and the test did not contain one.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
function IsLowerLetter(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['a'..'y']);
end;
```

**Right**

```pascal
function IsLowerLetter(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['a'..'z']);
end;
```

## char-to-pchar

PChar of a Char variable: the character code becomes the address. Cast a one-character string instead: PChar(string(C)).

A Char is a number, and the cast takes that number for an address. Windows reads memory at address 65 and the program stops with an access violation.

Default: ON, warning. The code uses `Winapi.Windows`.

**Wrong**

```pascal
procedure ShowDrive(ALetter: Char);
begin
  SetConsoleTitle(PChar(ALetter));
end;
```

**Right**

```pascal
procedure ShowDrive(ALetter: Char);
begin
  SetConsoleTitle(PChar(string(ALetter)));
end;
```

## character-of-empty-string

S\[1] or S\[Length(S)] of a text that the routine never tested for being empty: an access violation for an empty string

An empty string has no first character. `S[1]` then reads from address 0 and is an access violation, or a range error with range checks on. The usual victim is a routine that worked for years until somebody left a field blank.  Off by default: 15 of 26 findings read in 10 code bases were right (58 %). In the others the text cannot be empty, and the reason is no test in the code: the name of a font or of a registry key, a text the program itself stored. With `--db` a parameter is not reported when every caller is known and passes a text it tested.

Default: OFF, warning.

**Wrong**

```pascal
function IsComment(const ALine: string): Boolean;
begin
  Result := ALine[1] = '#';
end;
```

**Right**

```pascal
function IsComment(const ALine: string): Boolean;
begin
  Result := (ALine <> '') and (ALine[1] = '#');
end;
```

## classname-string-compare

Comparing ClassName (or ClassNameIs) to a string literal is fragile -- use 'is' or InheritsFrom().

The text matches only this very class. A descendant of TButton is not found, and neither is anything after the class was renamed; the compiler cannot help with a text.

Default: OFF, warning. The code uses `Vcl.Controls, Vcl.StdCtrls`.

**Wrong**

```pascal
procedure DisableButton(AControl: TControl);
begin
  if AControl.ClassName = 'TButton' then
    AControl.Enabled := False;
end;
```

**Right**

```pascal
procedure DisableButton(AControl: TControl);
begin
  if AControl is TButton then
    AControl.Enabled := False;
end;
```

## closure-captures-loop-local

Anonymous method captures a local assigned inside the loop and runs later -- every closure sees the last value

An anonymous method captures the variable, not its value. All three run after the loop and print 3. A function call makes a new variable for each of them.

Default: ON, warning. The code uses `System.SysUtils, System.Generics.Collections`.

**Wrong**

```pascal
procedure FillQueue(AQueue: TList<TProc>);
var
  I: Integer;
  Number: Integer;
begin
  for I := 1 to 3 do
  begin
    Number := I;
    AQueue.Add(
      procedure
      begin
        Writeln(Number);
      end);
  end;
end;
```

**Right**

```pascal
function PrintJob(ANumber: Integer): TProc;
begin
  Result :=
    procedure
    begin
      Writeln(ANumber);
    end;
end;

procedure FillQueue(AQueue: TList<TProc>);
var
  I: Integer;
begin
  for I := 1 to 3 do
    AQueue.Add(PrintJob(I));
end;
```

**Delphi 5**

Anonymous methods need Delphi 2009. In older versions use a small object with a method and a field for the number.

## code-after-exit

Unreachable code after a statement that always leaves (Exit/raise/Break/Continue/Halt)

Exit leaves at once, so the line below it never runs. The log stays empty, and nobody knows why.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
function FindName(ANames, ALog: TStrings; const AName: string): Boolean;
begin
  Result := ANames.IndexOf(AName) >= 0;
  if not Result then
  begin
    Exit;
    ALog.Add('Not found: ' + AName);
  end;
end;
```

**Right**

```pascal
function FindName(ANames, ALog: TStrings; const AName: string): Boolean;
begin
  Result := ANames.IndexOf(AName) >= 0;
  if not Result then
    ALog.Add('Not found: ' + AName);
end;
```

## collection-modified-in-loop

Collection is modified while it is being iterated -- items are skipped or EListError is raised; iterate 'downto 0' or collect first.

After Delete the next item moves to the current index and is skipped, and at the end the index lies behind the list. Backwards, nothing moves that was not visited yet.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure RemoveEmpty(ANames: TStrings);
var
  I: Integer;
begin
  for I := 0 to ANames.Count - 1 do
    if ANames[I] = '' then
      ANames.Delete(I);
end;
```

**Right**

```pascal
procedure RemoveEmpty(ANames: TStrings);
var
  I: Integer;
begin
  for I := ANames.Count - 1 downto 0 do
    if ANames[I] = '' then
      ANames.Delete(I);
end;
```

## comment-in-form-file

A comment in a text form file: the format has none, and the build stops without naming the line

Form files know no comments. The build ends with "Error opening file" and the name of the form, without a line, and Delphi cannot open the form. Write the note into the unit.

Default: ON, error.

**Wrong**

```pascal
unit OrderNote;

interface

uses
  Vcl.Forms;

type
  TOrderNoteForm = class(TForm)
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderNoteForm: TOrderNoteForm
  Caption = 'Note'
  ClientHeight = 200 // room for the long note
  ClientWidth = 400
end
```

**Right**

```pascal
unit OrderNote;

interface

uses
  Vcl.Forms;

type
  // The form file gives it a height of 200: room for the long note
  TOrderNoteForm = class(TForm)
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderNoteForm: TOrderNoteForm
  Caption = 'Note'
  ClientHeight = 200
  ClientWidth = 400
end
```

## compare-result-equals-literal

The CompareStr family returns any positive or negative value, not only 1 and -1: comparing the result with 1 / -1 misses most results. Test the sign (> 0, \< 0) instead.

CompareText returns the difference between two characters, not just 1. For "a" and "z" that is 25, and the names stay in the wrong order.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
function IsAfter(const ALeft, ARight: string): Boolean;
begin
  Result := CompareText(ALeft, ARight) = 1;
end;
```

**Right**

```pascal
function IsAfter(const ALeft, ARight: string): Boolean;
begin
  Result := CompareText(ALeft, ARight) > 0;
end;
```

## comparison-same-operands

Both operands are identical -- the result is constant or the operand itself; likely a typo.

A value is always equal to itself, so this part tests nothing. It should have been the other point; copy and paste.

Default: ON, warning. The code uses `System.Types`.

**Wrong**

```pascal
function SamePlace(const AFirst, ASecond: TPoint): Boolean;
begin
  Result := (AFirst.X = ASecond.X) and (AFirst.Y = AFirst.Y);
end;
```

**Right**

```pascal
function SamePlace(const AFirst, ASecond: TPoint): Boolean;
begin
  Result := (AFirst.X = ASecond.X) and (AFirst.Y = ASecond.Y);
end;
```

## component-default-mismatch

Property default value differs from the value the constructor sets -- forms that kept the default load the wrong value

A value equal to the default is not written to the form file. The designer shows 10, nothing is saved, and the running program has the 5 of the constructor.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TPager = class(TComponent)
  strict private
    FRows: Integer;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Rows: Integer read FRows write FRows default 10;
  end;

constructor TPager.Create(AOwner: TComponent);
begin
  inherited;
  FRows := 5;
end;
```

**Right**

```pascal
type
  TPager = class(TComponent)
  strict private
    FRows: Integer;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Rows: Integer read FRows write FRows default 10;
  end;

constructor TPager.Create(AOwner: TComponent);
begin
  inherited;
  FRows := 10;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## component-missing-free-notification

Component-typed property stores a linked component without FreeNotification -- the field dangles when that component is freed

When somebody deletes the linked control, the field still points to it. The next access crashes, often in the form designer. FreeNotification asks the control to say goodbye.

Default: ON, warning. The code uses `System.Classes, Vcl.Controls`.

**Wrong**

```pascal
type
  THintLink = class(TComponent)
  strict private
    FControl: TControl;
  published
    property Control: TControl read FControl write FControl;
  end;
```

**Right**

```pascal
type
  THintLink = class(TComponent)
  strict private
    FControl: TControl;
    procedure SetControl(AControl: TControl);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  published
    property Control: TControl read FControl write SetControl;
  end;

procedure THintLink.SetControl(AControl: TControl);
begin
  if Assigned(FControl) then
    FControl.RemoveFreeNotification(Self);
  FControl := AControl;
  if Assigned(FControl) then
    FControl.FreeNotification(Self);
end;

procedure THintLink.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FControl) then
    FControl := nil;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## component-setter-without-invalidate

Property setter changes a field Paint reads but never calls Invalidate -- the control shows the old value

The property has the new value, but the screen shows the old one until another window covers the control by chance.

Default: OFF, hint. The code uses `Vcl.Controls`.

**Wrong**

```pascal
type
  TBadge = class(TCustomControl)
  strict private
    FCount: Integer;
    procedure SetCount(AValue: Integer);
  protected
    procedure Paint; override;
  published
    property Count: Integer read FCount write SetCount default 0;
  end;

procedure TBadge.SetCount(AValue: Integer);
begin
  FCount := AValue;
end;

procedure TBadge.Paint;
begin
  if FCount > 0 then
    Canvas.Rectangle(ClientRect);
end;
```

**Right**

```pascal
type
  TBadge = class(TCustomControl)
  strict private
    FCount: Integer;
    procedure SetCount(AValue: Integer);
  protected
    procedure Paint; override;
  published
    property Count: Integer read FCount write SetCount default 0;
  end;

procedure TBadge.SetCount(AValue: Integer);
begin
  if AValue = FCount then
    Exit;
  FCount := AValue;
  Invalidate;
end;

procedure TBadge.Paint;
begin
  if FCount > 0 then
    Canvas.Rectangle(ClientRect);
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## const-string-param-mutated

A routine mutates a const string parameter in place: P.Insert(..) (TStringHelper.Insert is System.Insert(Value, Self, ..) and writes through the caller's string, which corrupts the heap), Insert(.., P, ..), Delete(P, ..), SetLength(P, ..), UniqueString(P) or a write through PChar(P)\[I]. A non-const parameter, a local copy, P.Remove and P.Replace are not flagged. Copy first: Result:= P; System.Insert(.., Result, ..)

const promises that the text stays as it is, so the compiler does not count this reference. Insert then changes the text of the caller, or writes into memory that is gone. Change a copy.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
function WithSign(const AAmount: string): string;
begin
  AAmount.Insert(0, '+');
  Result := AAmount;
end;
```

**Right**

```pascal
function WithSign(const AAmount: string): string;
begin
  Result := AAmount;
  Insert('+', Result, 1);
end;
```

## constant-condition

Condition is always the same constant -- likely dead code or a logic error.

Somebody switched the test off to try something and forgot it. The line reads like a decision, but it is none.

Default: ON, warning.

**Wrong**

```pascal
procedure Ship(APaid: Boolean);
begin
  if True then
    Writeln('shipped')
  else
    Writeln('waiting for ', APaid);
end;
```

**Right**

```pascal
procedure Ship(APaid: Boolean);
begin
  if APaid then
    Writeln('shipped')
  else
    Writeln('waiting for payment');
end;
```

## constant-index-out-of-range

Index outside the declared array bounds or behind the last element (A\[Length(A)]), or S\[0] on a 1-based string -- range error or memory overrun

The array ends at 6. The program reads the memory behind it: another variable, or an access violation.

Default: ON, warning.

**Wrong**

```pascal
type
  TWeekHours = array[0..6] of Integer;

function LastDay(const AHours: TWeekHours): Integer;
begin
  Result := AHours[7];
end;
```

**Right**

```pascal
type
  TWeekHours = array[0..6] of Integer;

function LastDay(const AHours: TWeekHours): Integer;
begin
  Result := AHours[High(AHours)];
end;
```

## constructor-call-on-instance

Constructor called on an existing instance -- nothing is allocated; write 'X := TFoo.Create(..)'.

No object is created here. The constructor runs on the variable, which holds nothing yet, and the program stops with an access violation.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure PrintSorted(const AText: string);
var
  Lines: TStringList;
begin
  Lines.Create;
  try
    Lines.Text := AText;
    Lines.Sort;
    Writeln(Lines.Text);
  finally
    Lines.Free;
  end;
end;
```

**Right**

```pascal
procedure PrintSorted(const AText: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Text := AText;
    Lines.Sort;
    Writeln(Lines.Text);
  finally
    Lines.Free;
  end;
end;
```

## contradictory-condition

A condition that is always True or always False: comparisons that exclude each other, or a test decided earlier

No number is below 1 and above 12 at the same time. The check never says no, and month 13 goes into the database.

Default: OFF, warning.

**Wrong**

```pascal
function IsBadMonth(AMonth: Integer): Boolean;
begin
  Result := (AMonth < 1) and (AMonth > 12);
end;
```

**Right**

```pascal
function IsBadMonth(AMonth: Integer): Boolean;
begin
  Result := (AMonth < 1) or (AMonth > 12);
end;
```

## control-char

Control character or invalid UTF-8 byte in the source text

A character that nobody can see came in with copy and paste. The compiler reports an error on a line that looks correct, or the text in the program has one character too many. It is written as [NUL] here.

Default: ON, warning.

**Wrong**

```pascal
const
  Greeting = 'Hello[NUL] world';
```

**Right**

```pascal
const
  Greeting = 'Hello world';
```

## control-flow-in-finally

Exit/Break/Continue/Halt inside a finally block

Halt in a finally block ends the program at once. An exception that is on its way is never shown, and the outer finally blocks do not run. The compiler refuses Exit, Break and Continue there for the same reason.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure WriteAll(ANames, ATarget: TStrings);
begin
  try
    ATarget.AddStrings(ANames);
  finally
    if ATarget.Count = 0 then
      Halt(1);
  end;
end;
```

**Right**

```pascal
procedure WriteAll(ANames, ATarget: TStrings);
begin
  ATarget.AddStrings(ANames);
  if ATarget.Count = 0 then
    raise EListError.Create('No names to write');
end;
```

## copy-paste-assignment

Run of similar assignments where one right-hand side repeats another -- likely a copy-paste typo; silent when the source's type (a record or class of the unit without ancestor) has no member of the left-hand name

The third line was copied from the second and changed on one side only. Every address gets its town as its zip code.

Default: OFF, hint.

**Wrong**

```pascal
type
  TAddress = record
    Street, Town, Zip: string;
  end;

procedure CopyAddress(const ASource: TAddress; var ATarget: TAddress);
begin
  ATarget.Street := ASource.Street;
  ATarget.Town := ASource.Town;
  ATarget.Zip := ASource.Town;
end;
```

**Right**

```pascal
type
  TAddress = record
    Street, Town, Zip: string;
  end;

procedure CopyAddress(const ASource: TAddress; var ATarget: TAddress);
begin
  ATarget.Street := ASource.Street;
  ATarget.Town := ASource.Town;
  ATarget.Zip := ASource.Zip;
end;
```

## count-never-negative

Count or Length compared so that the answer is always the same: it is never below 0

An empty list has the count 0. `Count >= 0` is therefore true for every list, and the line behind it runs for an empty one too. Off by default: 3 findings in 23 code bases; the comparison is always true, but in 2 of them another condition decides.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
function FirstLine(const ALines: TStrings): string;
begin
  Result := '';
  if ALines.Count >= 0 then
    Result := ALines[0];
end;
```

**Right**

```pascal
function FirstLine(const ALines: TStrings): string;
begin
  Result := '';
  if ALines.Count > 0 then
    Result := ALines[0];
end;
```

## createprocess-readonly-commandline

CreateProcess with a read-only command line

CreateProcessW writes into the command line. A constant lies in memory that may not be written, so the call can stop with an access violation, though only on some machines.

Default: ON, warning. The code uses `Winapi.Windows`.

**Wrong**

```pascal
const
  ReportOptions = 'report /all';

procedure RunReport(const AProgram: string);
var
  Startup: TStartupInfo;
  Process: TProcessInformation;
begin
  Startup := Default(TStartupInfo);
  Startup.cb := SizeOf(Startup);
  if CreateProcess(PChar(AProgram), PChar(ReportOptions), nil, nil, False, 0, nil, nil, Startup, Process) then
  begin
    CloseHandle(Process.hThread);
    CloseHandle(Process.hProcess);
  end;
end;
```

**Right**

```pascal
const
  ReportOptions = 'report /all';

procedure RunReport(const AProgram: string);
var
  Startup: TStartupInfo;
  Process: TProcessInformation;
  CommandLine: string;
begin
  Startup := Default(TStartupInfo);
  Startup.cb := SizeOf(Startup);
  CommandLine := ReportOptions;
  UniqueString(CommandLine);
  if CreateProcess(PChar(AProgram), PChar(CommandLine), nil, nil, False, 0, nil, nil, Startup, Process) then
  begin
    CloseHandle(Process.hThread);
    CloseHandle(Process.hProcess);
  end;
end;
```

**Delphi 5**

Delphi 5 calls the ANSI version, which copies the text. Write the variable anyway: the code then survives the update.

## createprocess-unquoted-path

Program path in a CreateProcess / WinExec command line that holds a runtime value or a space and is not wrapped in double quotes (CWE-428)

Without quotation marks Windows first looks for C:\Program.exe. Whoever puts a program there gets it started, with the rights of your user. Name the program in the first parameter, and put quotation marks around the path.

Default: OFF, warning. The code uses `Winapi.Windows`.

**Wrong**

```pascal
procedure RunReport;
var
  Startup: TStartupInfo;
  Process: TProcessInformation;
  CommandLine: string;
begin
  Startup := Default(TStartupInfo);
  Startup.cb := SizeOf(Startup);
  CommandLine := 'C:\Program Files\Shop\report.exe /all';
  UniqueString(CommandLine);
  if CreateProcess(nil, PChar(CommandLine), nil, nil, False, 0, nil, nil, Startup, Process) then
  begin
    CloseHandle(Process.hThread);
    CloseHandle(Process.hProcess);
  end;
end;
```

**Right**

```pascal
procedure RunReport(const AProgram: string);
var
  Startup: TStartupInfo;
  Process: TProcessInformation;
  CommandLine: string;
begin
  Startup := Default(TStartupInfo);
  Startup.cb := SizeOf(Startup);
  CommandLine := '"' + AProgram + '" /all';
  UniqueString(CommandLine);
  if CreateProcess(PChar(AProgram), PChar(CommandLine), nil, nil, False, 0, nil, nil, Startup, Process) then
  begin
    CloseHandle(Process.hThread);
    CloseHandle(Process.hProcess);
  end;
end;
```

## criticalsection-not-released

Critical section acquired without a matching Leave/Release/TMonitor.Exit in finally

If Add raises an exception, Leave is never called. The next thread waits for ever, and the program hangs without any message.

Default: ON, error. The code uses `System.SyncObjs, System.Classes`.

**Wrong**

```pascal
procedure AddLine(ALock: TCriticalSection; ALines: TStrings; const AText: string);
begin
  ALock.Enter;
  ALines.Add(AText);
  ALock.Leave;
end;
```

**Right**

```pascal
procedure AddLine(ALock: TCriticalSection; ALines: TStrings; const AText: string);
begin
  ALock.Enter;
  try
    ALines.Add(AText);
  finally
    ALock.Leave;
  end;
end;
```

## dangling-else

An else indented like an outer if belongs to the inner one

The else belongs to the inner if, whatever the indentation says. A guest who is not a member gets no answer at all, and a member without a card is called a guest. begin..end says what is meant.

Default: ON, warning.

**Wrong**

```pascal
procedure Greet(AMember, AHasCard: Boolean);
begin
  if AMember then
    if AHasCard then
      Writeln('Welcome back')
  else
    Writeln('Hello, guest');
end;
```

**Right**

```pascal
procedure Greet(AMember, AHasCard: Boolean);
begin
  if AMember then
  begin
    if AHasCard then
      Writeln('Welcome back');
  end
  else
    Writeln('Hello, guest');
end;
```

## dataset-active-in-form

A dataset is saved as open, or a connection as connected, in the form file: creating the form opens the database

The designer opened the query to see the columns and the form was saved like that. Now every start of the program reads the table while the form is created: on a machine without the database the form does not open at all, and nothing in the code shows why.

Default: ON, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Connection: TFDConnection
    Connected = True
  end
  object Orders: TFDQuery
    Active = True
    Connection = Connection
    SQL.Strings = (
      'select ID, CUSTOMER from ORDERS')
  end
end
```

**Right**

```pascal
unit OrderData;

interface

uses
  System.Classes, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Connection: TFDConnection;
    Orders: TFDQuery;
  public
    procedure OpenOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.OpenOrders;
begin
  Orders.Open;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Connection: TFDConnection
  end
  object Orders: TFDQuery
    Connection = Connection
    SQL.Strings = (
      'select ID, CUSTOMER from ORDERS')
  end
end
```

## dataset-edit-without-post

Dataset Edit/Append/Insert whose record is changed but never posted or cancelled

The new value is only in the edit buffer. The next Close or Next throws it away, or saves it, depending on the kind of dataset.

Default: ON, warning. The code uses `Data.DB, FireDAC.Comp.Client`.

**Wrong**

```pascal
procedure RenameCustomer(ATable: TFDTable; const AName: string);
begin
  ATable.Edit;
  ATable.FieldByName('NAME').AsString := AName;
end;
```

**Right**

```pascal
procedure RenameCustomer(ATable: TFDTable; const AName: string);
begin
  ATable.Edit;
  ATable.FieldByName('NAME').AsString := AName;
  ATable.Post;
end;
```

## dataset-event-reenters

An event of a dataset makes the dataset fire the same event again (Post in BeforePost, a move in AfterScroll), or moves or edits it in OnCalcFields; lint-all only

Post fires AfterPost, and the handler posts again. The program stops with a stack overflow, or the record is saved many times. Set the value in BeforePost, before the record is written.

Default: OFF, warning.

**Wrong**

```pascal
unit OrderData;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient;

type
  TOrderForm = class(TForm)
    Orders: TClientDataSet;
    procedure OrdersAfterPost(DataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OrdersAfterPost(DataSet: TDataSet);
begin
  DataSet.Edit;
  DataSet.FieldByName('STATE').AsString := 'saved';
  DataSet.Post;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  object Orders: TClientDataSet
    AfterPost = OrdersAfterPost
  end
end
```

**Right**

```pascal
unit OrderData;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient;

type
  TOrderForm = class(TForm)
    Orders: TClientDataSet;
    procedure OrdersBeforePost(DataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OrdersBeforePost(DataSet: TDataSet);
begin
  DataSet.FieldByName('STATE').AsString := 'saved';
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  object Orders: TClientDataSet
    BeforePost = OrdersBeforePost
  end
end
```

## dataset-loop-without-disablecontrols

A loop walks a dataset that a grid or edit control of the same form shows, without DisableControls: every record is drawn; lint-all only

The grid shows the dataset. Each Next moves its row and draws it, so the loop takes many times longer than the work in it, and the user sees the rows run by.

Default: OFF, hint.

**Wrong**

```pascal
unit OrderList;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient, Vcl.DBGrids;

type
  TOrderListForm = class(TForm)
    Orders: TClientDataSet;
    OrdersSource: TDataSource;
    OrdersGrid: TDBGrid;
  public
    function OrderCount: Integer;
  end;

implementation

{$R *.dfm}

function TOrderListForm.OrderCount: Integer;
begin
  Result := 0;
  Orders.First;
  while not Orders.Eof do
  begin
    Inc(Result);
    Orders.Next;
  end;
end;

end.
```

```dfm
object OrderListForm: TOrderListForm
  Caption = 'Orders'
  object OrdersGrid: TDBGrid
    DataSource = OrdersSource
  end
  object Orders: TClientDataSet
  end
  object OrdersSource: TDataSource
    DataSet = Orders
  end
end
```

**Right**

```pascal
unit OrderList;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient, Vcl.DBGrids;

type
  TOrderListForm = class(TForm)
    Orders: TClientDataSet;
    OrdersSource: TDataSource;
    OrdersGrid: TDBGrid;
  public
    function OrderCount: Integer;
  end;

implementation

{$R *.dfm}

function TOrderListForm.OrderCount: Integer;
begin
  Result := 0;
  Orders.DisableControls;
  try
    Orders.First;
    while not Orders.Eof do
    begin
      Inc(Result);
      Orders.Next;
    end;
  finally
    Orders.EnableControls;
  end;
end;

end.
```

```dfm
object OrderListForm: TOrderListForm
  Caption = 'Orders'
  object OrdersGrid: TDBGrid
    DataSource = OrdersSource
  end
  object Orders: TClientDataSet
  end
  object OrdersSource: TDataSource
    DataSet = Orders
  end
end
```

## debug-display-placeholder

DebuggerDisplay attribute placeholder names no member of the decorated type

The debugger shows an error text instead of the name, because the property was renamed and the attribute was not.

Default: OFF, warning.

**Wrong**

```pascal
type
  DebuggerDisplayAttribute = class(TCustomAttribute)
  public
    constructor Create(const AText: string);
  end;

  [DebuggerDisplay('{Title}')]
  TArticle = class
  strict private
    FName: string;
  public
    property Name: string read FName write FName;
  end;

constructor DebuggerDisplayAttribute.Create(const AText: string);
begin
  inherited Create;
  Writeln(AText);
end;
```

**Right**

```pascal
type
  DebuggerDisplayAttribute = class(TCustomAttribute)
  public
    constructor Create(const AText: string);
  end;

  [DebuggerDisplay('{Name}')]
  TArticle = class
  strict private
    FName: string;
  public
    property Name: string read FName write FName;
  end;

constructor DebuggerDisplayAttribute.Create(const AText: string);
begin
  inherited Create;
  Writeln(AText);
end;
```

## delimited-text-without-strict

DelimitedText is parsed after Delimiter was set, but StrictDelimiter is never set in this routine: without it the list also splits at every blank and honours the quote character. Set StrictDelimiter := True next to the Delimiter assignment.

"New York;Rome" becomes three towns, because without StrictDelimiter every blank separates too.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure ReadTowns(ATowns: TStrings; const ALine: string);
begin
  ATowns.Delimiter := ';';
  ATowns.DelimitedText := ALine;
end;
```

**Right**

```pascal
procedure ReadTowns(ATowns: TStrings; const ALine: string);
begin
  ATowns.Delimiter := ';';
  ATowns.StrictDelimiter := True;
  ATowns.DelimitedText := ALine;
end;
```

**Delphi 5**

StrictDelimiter came with Delphi 2006. In older versions search the separator with Pos and cut the parts with Copy.

## destroy-called-directly

Destroy called instead of Free

If the constructor failed, the variable is nil, and Destroy on nil is an access violation. Free asks first.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure SaveDefaults(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Add('language=en');
    Lines.SaveToFile(AFileName, TEncoding.UTF8);
  finally
    Lines.Destroy;
  end;
end;
```

**Right**

```pascal
procedure SaveDefaults(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Add('language=en');
    Lines.SaveToFile(AFileName, TEncoding.UTF8);
  finally
    Lines.Free;
  end;
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

## dfm-action-and-onclick

A control has an Action and its own OnClick -- the OnClick handler runs instead of the action unless it calls the action itself

The button has an action, but its click runs another routine. The menu item with the same action saves, the button closes the window, and nobody who reads the action list can explain it.

Default: ON, warning.

**Wrong**

```pascal
unit MainForms;

interface

uses
  System.Classes, System.Actions, Vcl.Forms, Vcl.StdCtrls, Vcl.ActnList;

type
  TMainForm = class(TForm)
    Actions: TActionList;
    SaveAction: TAction;
    SaveButton: TButton;
    procedure SaveActionExecute(Sender: TObject);
    procedure SaveButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TMainForm.SaveActionExecute(Sender: TObject);
begin
  Caption := 'Saved';
end;

procedure TMainForm.SaveButtonClick(Sender: TObject);
begin
  Close;
end;

end.
```

```dfm
object MainForm: TMainForm
  object SaveButton: TButton
    Action = SaveAction
    OnClick = SaveButtonClick
  end
  object Actions: TActionList
    object SaveAction: TAction
      Caption = 'Save'
      OnExecute = SaveActionExecute
    end
  end
end
```

**Right**

```pascal
unit MainForms;

interface

uses
  System.Classes, System.Actions, Vcl.Forms, Vcl.StdCtrls, Vcl.ActnList;

type
  TMainForm = class(TForm)
    Actions: TActionList;
    SaveAction: TAction;
    SaveButton: TButton;
    procedure SaveActionExecute(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TMainForm.SaveActionExecute(Sender: TObject);
begin
  Caption := 'Saved';
end;

end.
```

```dfm
object MainForm: TMainForm
  object SaveButton: TButton
    Action = SaveAction
  end
  object Actions: TActionList
    object SaveAction: TAction
      Caption = 'Save'
      OnExecute = SaveActionExecute
    end
  end
end
```

## dfm-circular-datasource

Master/detail or data source links in the form file form a cycle

The orders wait for the customers, and the customers for the orders. Opening the form raises "circular data link", or the tables follow each other without end.

Default: ON, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Customers: TClientDataSet
    MasterSource = OrderSource
    MasterFields = 'CUSTOMER_ID'
  end
  object CustomerSource: TDataSource
    DataSet = Customers
  end
  object Orders: TClientDataSet
    MasterSource = CustomerSource
    MasterFields = 'ID'
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
end
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Customers: TClientDataSet
  end
  object CustomerSource: TDataSource
    DataSet = Customers
  end
  object Orders: TClientDataSet
    MasterSource = CustomerSource
    MasterFields = 'ID'
  end
end
```

## dfm-conflicting-accelerator

Two sibling captions (or two items of one menu level) use the same Alt key -- the second one can not be reached by its underlined letter

Alt+S is there twice. The key only moves the focus from one button to the other, and the user who works without a mouse has to try.

Default: ON, info.

**Wrong**

```dfm
object EditForm: TEditForm
  object SaveButton: TButton
    Caption = '&Save'
    ModalResult = 1
  end
  object SearchButton: TButton
    Caption = '&Search'
    ModalResult = 4
  end
end
```

**Right**

```dfm
object EditForm: TEditForm
  object SaveButton: TButton
    Caption = '&Save'
    ModalResult = 1
  end
  object SearchButton: TButton
    Caption = 'S&earch'
    ModalResult = 4
  end
end
```

## dfm-conflicting-shortcut

Two actions of one action list, or two items of one menu, carry the same shortcut -- only one of them runs

Two actions want Ctrl+S (16467). Only the first one ever gets it, and nobody finds out why the key does not search.

Default: ON, warning.

**Wrong**

```dfm
object MainForm: TMainForm
  object Actions: TActionList
    object SaveAction: TAction
      Caption = 'Save'
      ShortCut = 16467
    end
    object SearchAction: TAction
      Caption = 'Search'
      ShortCut = 16467
    end
  end
end
```

**Right**

```dfm
object MainForm: TMainForm
  object Actions: TActionList
    object SaveAction: TAction
      Caption = 'Save'
      ShortCut = 16467
    end
    object SearchAction: TAction
      Caption = 'Search'
      ShortCut = 16454
    end
  end
end
```

## dfm-control-field-type-mismatch

Data-aware control does not suit the type of the persistent field it is bound to

The user has to type True or False into the edit field, and "yes" is an error. A check box asks the question the right way.

Default: ON, warning.

**Wrong**

```dfm
object OrderForm: TOrderForm
  object Orders: TClientDataSet
    object OrdersPaid: TBooleanField
      FieldName = 'PAID'
    end
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object PaidEdit: TDBEdit
    DataField = 'PAID'
    DataSource = OrderSource
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  object Orders: TClientDataSet
    object OrdersPaid: TBooleanField
      FieldName = 'PAID'
    end
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object PaidBox: TDBCheckBox
    DataField = 'PAID'
    DataSource = OrderSource
  end
end
```

## dfm-duplicate-binding

Two input controls in the form file are bound to the same data source and field

Both fields show the same column. The second was copied and never pointed at the last name, so the user types the last name over the first one.

Default: ON, warning.

**Wrong**

```dfm
object CustomerForm: TCustomerForm
  object FirstNameEdit: TDBEdit
    DataField = 'FIRST_NAME'
    DataSource = CustomerSource
  end
  object LastNameEdit: TDBEdit
    DataField = 'FIRST_NAME'
    DataSource = CustomerSource
  end
end
```

**Right**

```dfm
object CustomerForm: TCustomerForm
  object FirstNameEdit: TDBEdit
    DataField = 'FIRST_NAME'
    DataSource = CustomerSource
  end
  object LastNameEdit: TDBEdit
    DataField = 'LAST_NAME'
    DataSource = CustomerSource
  end
end
```

## dfm-hint-inactive

A control stores a Hint but ShowHint is False and ParentShowHint is False -- the hint is never shown

Somebody wrote a help text for the user, and nobody will ever see it, because both switches for hints are off.

Default: OFF, hint.

**Wrong**

```dfm
object MainForm: TMainForm
  object SaveButton: TButton
    Action = SaveAction
    Hint = 'Saves the order and closes the window'
    ParentShowHint = False
    ShowHint = False
  end
end
```

**Right**

```dfm
object MainForm: TMainForm
  object SaveButton: TButton
    Action = SaveAction
    Hint = 'Saves the order and closes the window'
    ParentShowHint = False
    ShowHint = True
  end
end
```

## dfm-master-without-fields

Dataset has a MasterSource but no MasterFields in the form file

The link is only half there. The table with the order lines shows the lines of all orders, and nobody notices as long as the test data has one order.

Default: ON, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object OrderLines: TClientDataSet
    MasterSource = OrderSource
  end
end
```

**Right**

```dfm
object OrderModule: TOrderModule
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object OrderLines: TClientDataSet
    IndexFieldNames = 'ORDER_ID'
    MasterSource = OrderSource
    MasterFields = 'ID'
  end
end
```

## dfm-required-field-without-control

Required persistent field has no visible data-aware control

The field must have a value, but the window has no place to enter one. The user fills in everything he sees and gets "Field TOWN must have a value".

Default: ON, warning.

**Wrong**

```dfm
object CustomerForm: TCustomerForm
  object Customers: TClientDataSet
    object CustomersName: TStringField
      FieldName = 'NAME'
    end
    object CustomersTown: TStringField
      FieldName = 'TOWN'
      Required = True
    end
  end
  object CustomerSource: TDataSource
    DataSet = Customers
  end
  object NameEdit: TDBEdit
    DataField = 'NAME'
    DataSource = CustomerSource
  end
end
```

**Right**

```dfm
object CustomerForm: TCustomerForm
  object Customers: TClientDataSet
    object CustomersName: TStringField
      FieldName = 'NAME'
    end
    object CustomersTown: TStringField
      FieldName = 'TOWN'
      Required = True
    end
  end
  object CustomerSource: TDataSource
    DataSet = Customers
  end
  object NameEdit: TDBEdit
    DataField = 'NAME'
    DataSource = CustomerSource
  end
  object TownEdit: TDBEdit
    DataField = 'TOWN'
    DataSource = CustomerSource
  end
end
```

## dictionary-get-without-check

Dictionary read with no key check -- raises when the key is missing

A name that is not in the list raises EListError, and "Item not found" does not say which name. TryGetValue asks and reads in one step.

Default: ON, warning. The code uses `System.Classes, System.Generics.Collections`.

**Wrong**

```pascal
function LineTotal(APrices: TDictionary<string, Currency>; const AArticle: string; AQuantity: Integer): Currency;
begin
  Result := APrices[AArticle] * AQuantity;
end;
```

**Right**

```pascal
function LineTotal(APrices: TDictionary<string, Currency>; const AArticle: string; AQuantity: Integer): Currency;
var
  Price: Currency;
begin
  if not APrices.TryGetValue(AArticle, Price) then
    raise EListError.CreateFmt('No price for %s', [AArticle]);
  Result := Price * AQuantity;
end;
```

## division-by-zero-flow

`X / V`, `X div V` or `X mod V` where a `V := 0` definition of the local reaches the division on at least one path (flow-sensitive, per routine). A divisor tested in an earlier condition or comparison is not reported; a literal 0 or zero constant divisor is division-by-zero-literal's

With an empty list the counter is still 0 at the division. The program works for years and stops at the first customer without orders.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
function AverageLength(ALines: TStrings): Integer;
var
  Count, Sum: Integer;
  Line: string;
begin
  Count := 0;
  Sum := 0;
  for Line in ALines do
  begin
    Inc(Sum, Length(Line));
    Count := Count + 1;
  end;
  Result := Sum div Count;
end;
```

**Right**

```pascal
function AverageLength(ALines: TStrings): Integer;
var
  Count, Sum: Integer;
  Line: string;
begin
  Result := 0;
  Count := 0;
  Sum := 0;
  for Line in ALines do
  begin
    Inc(Sum, Length(Line));
    Count := Count + 1;
  end;
  if Count > 0 then
    Result := Sum div Count;
end;
```

**Delphi 5**

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.

## division-by-zero-literal

Float division by a literal zero (X / 0, X / 0.0) -- always raises EZeroDivide at runtime

A zero that was meant as "fill in later". The line raises EZeroDivide every time.

Default: ON, warning.

**Wrong**

```pascal
function PerDay(ATotal: Double): Double;
begin
  Result := ATotal / 0;
end;
```

**Right**

```pascal
function PerDay(ATotal: Double; ADays: Integer): Double;
begin
  Result := 0;
  if ADays > 0 then
    Result := ATotal / ADays;
end;
```

## dll-export-unsafe

Exported routine has no calling convention

Delphi passes the parameters in registers, all other languages expect them on the stack. In a 32-bit DLL the caller gets wrong numbers or a crash, and the 64-bit test does not show it.

Default: ON, warning.

**Wrong**

```pascal
library Prices;

function AddTax(APrice: Integer): Integer;
begin
  Result := APrice + APrice div 5;
end;

exports
  AddTax;

begin
end.
```

**Right**

```pascal
library Prices;

function AddTax(APrice: Integer): Integer; stdcall;
begin
  Result := APrice + APrice div 5;
end;

exports
  AddTax;

begin
end.
```

## doc-deprecated-without-directive

Comment calls a routine or a type deprecated, the declaration has no deprecated directive

Only people who read the comment know that the routine is old. With the directive the compiler tells everybody who still calls it, and names the new one.

Default: ON, hint.

**Wrong**

```pascal
unit Totals;

interface

/// <summary>Deprecated: use PrintTotal.</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintSum(ATotal: Integer);

implementation

procedure PrintSum(ATotal: Integer);
begin
  Writeln('Sum: ', ATotal);
end;

end.
```

**Right**

```pascal
unit Totals;

interface

/// <summary>Deprecated: use PrintTotal.</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintSum(ATotal: Integer); deprecated 'use PrintTotal';

implementation

procedure PrintSum(ATotal: Integer);
begin
  Writeln('Sum: ', ATotal);
end;

end.
```

**Delphi 5**

The directive `deprecated` came with Delphi 6, the text after it with Delphi 2009.

## double-checked-locking

Double-checked locking: if F = nil then lock; if F = nil then F := ..Create. A field or unit global F; TInterlocked.CompareExchange and \[volatile] end the case

The first test reads the field without the lock. Another thread can see the pointer before the object behind it is ready. Always take the lock; it costs almost nothing.

Default: OFF, warning. The code uses `System.SysUtils, System.Classes, System.SyncObjs`.

**Wrong**

```pascal
type
  TCache = class
  strict private
    FLock: TCriticalSection;
    FNames: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    function Names: TStringList;
  end;

constructor TCache.Create;
begin
  inherited;
  FLock := TCriticalSection.Create;
end;

destructor TCache.Destroy;
begin
  FNames.Free;
  FLock.Free;
  inherited;
end;

function TCache.Names: TStringList;
begin
  if FNames = nil then
  begin
    FLock.Enter;
    try
      if FNames = nil then
        FNames := TStringList.Create;
    finally
      FLock.Leave;
    end;
  end;
  Result := FNames;
end;
```

**Right**

```pascal
type
  TCache = class
  strict private
    FLock: TCriticalSection;
    FNames: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    function Names: TStringList;
  end;

constructor TCache.Create;
begin
  inherited;
  FLock := TCriticalSection.Create;
end;

destructor TCache.Destroy;
begin
  FNames.Free;
  FLock.Free;
  inherited;
end;

function TCache.Names: TStringList;
begin
  FLock.Enter;
  try
    if FNames = nil then
      FNames := TStringList.Create;
    Result := FNames;
  finally
    FLock.Leave;
  end;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## dunitx-attribute-hygiene

DUnitX fixture without a test, \[Ignore] without a reason, or \[Setup] / \[TearDown] used twice in one fixture

The test is switched off, and nobody knows why or until when. After a year it is still off, and the code it tested is broken.

Default: ON, warning. The code uses `DUnitX.TestFramework`.

**Wrong**

```pascal
type
  [TestFixture]
  TTaxTest = class
  public
    [Test]
    [Ignore]
    procedure RoundsUp;
  end;

procedure TTaxTest.RoundsUp;
begin
  Assert.AreEqual(2, Round(1.6));
end;
```

**Right**

```pascal
type
  [TestFixture]
  TTaxTest = class
  public
    [Test]
    [Ignore('waits for the new tax table of January')]
    procedure RoundsUp;
  end;

procedure TTaxTest.RoundsUp;
begin
  Assert.AreEqual(2, Round(1.6));
end;
```

## duplicate-dictionary-key

The same constant key is added to a dictionary twice: Add raises, AddOrSetValue loses a value

The second Add raises EListError at the start of the program. With AddOrSetValue it would be worse: the first value would be lost without a word.

Default: OFF, warning. The code uses `System.Generics.Collections`.

**Wrong**

```pascal
procedure FillMonths(AMonths: TDictionary<string, Integer>);
begin
  AMonths.Add('jan', 1);
  AMonths.Add('feb', 2);
  AMonths.Add('jan', 3);
end;
```

**Right**

```pascal
procedure FillMonths(AMonths: TDictionary<string, Integer>);
begin
  AMonths.Add('jan', 1);
  AMonths.Add('feb', 2);
  AMonths.Add('mar', 3);
end;
```

## duplicate-exception-handler

Two 'on \<Class>' handlers for the same class in one try -- the second is unreachable

Only the first handler for a class ever runs. The second one looks like a plan for this error, but the user never sees its message.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on EFOpenError do
      Writeln('The file cannot be opened');
    on EReadError do
      Writeln('The file cannot be read');
    on EFOpenError do
      Writeln('Is the file open in another program?');
  end;
end;
```

**Right**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on EFOpenError do
      Writeln('The file cannot be opened. Is it open in another program?');
    on EReadError do
      Writeln('The file cannot be read');
  end;
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

## duplicate-interface-guid

Two interfaces declare the same GUID

The interface was copied together with its GUID. Supports asks only for the number, so it finds the wrong interface and calls its methods. In the editor Ctrl+Shift+G writes a new one.

Default: ON, warning.

**Wrong**

```pascal
type
  IReader = interface
    ['{C1F0A6D2-3B47-4E58-9A6C-7D8E9F0A1B01}']
    function ReadLine: string;
  end;

  IWriter = interface
    ['{C1F0A6D2-3B47-4E58-9A6C-7D8E9F0A1B01}']
    procedure WriteLine(const ALine: string);
  end;
```

**Right**

```pascal
type
  IReader = interface
    ['{C1F0A6D2-3B47-4E58-9A6C-7D8E9F0A1B01}']
    function ReadLine: string;
  end;

  IWriter = interface
    ['{5E2B7C94-81DA-4F36-B0C5-2A3B4C5D6E02}']
    procedure WriteLine(const ALine: string);
  end;
```

## duplicate-logical-operand

The same Boolean operand twice in one and / or chain

The same question twice. The second one should ask for the street; copy and paste. Addresses without a street get through.

Default: ON, warning.

**Wrong**

```pascal
function IsComplete(const AName, AStreet, ATown: string): Boolean;
begin
  Result := (AName <> '') and (ATown <> '') and (ATown <> '');
  if not Result then
    Writeln('Incomplete: ', AStreet);
end;
```

**Right**

```pascal
function IsComplete(const AName, AStreet, ATown: string): Boolean;
begin
  Result := (AName <> '') and (AStreet <> '') and (ATown <> '');
  if not Result then
    Writeln('Incomplete: ', AStreet);
end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
