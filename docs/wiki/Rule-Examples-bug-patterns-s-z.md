# Rule examples: bug patterns, S-Z

All groups: [Rule examples](Rule-Examples).

## same-call-twice-in-a-row

The same call with the same arguments stands twice in a row

One line was copied and not changed. The second list keeps its old content, and the first one is loaded twice.

Default: OFF, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure LoadLists(ANames, ACities: TStringList);
begin
  ANames.LoadFromFile('names.txt', TEncoding.UTF8);
  ANames.LoadFromFile('names.txt', TEncoding.UTF8);
  ACities.Sort;
end;
```

**Right**

```pascal
procedure LoadLists(ANames, ACities: TStringList);
begin
  ANames.LoadFromFile('names.txt', TEncoding.UTF8);
  ACities.LoadFromFile('cities.txt', TEncoding.UTF8);
  ACities.Sort;
end;
```

## same-variable-two-var-params

One variable passed to two parameters that can change it

Both parameters are the same variable inside the routine, so writing one changes the other while it is still needed.

Default: OFF, warning.

**Wrong**

```pascal
procedure Split(ATotal: Integer; var ALeft, ARight: Integer);
begin
  ALeft := ALeft + ATotal div 2;
  ARight := ARight + ATotal - ATotal div 2;
end;

function Half(ATotal: Integer): Integer;
begin
  Result := 0;
  Split(ATotal, Result, Result);
end;
```

**Right**

```pascal
procedure Split(ATotal: Integer; var ALeft, ARight: Integer);
begin
  ALeft := ALeft + ATotal div 2;
  ARight := ARight + ATotal - ATotal div 2;
end;

function Half(ATotal: Integer): Integer;
var
  Rest: Integer;
begin
  Result := 0;
  Rest := 0;
  Split(ATotal, Result, Rest);
end;
```

## screen-cursor-not-restored

Screen.Cursor set to a busy cursor and not restored in a finally: an exception or Exit leaves the hourglass on

An exception or Exit leaves the hourglass on, and the program looks busy although it is not.

Default: OFF, warning. The code uses `Vcl.Forms, Vcl.Controls, System.SysUtils`.

**Wrong**

```pascal
procedure Recalculate(AWork: TProc);
begin
  Screen.Cursor := crHourGlass;
  AWork();
  Screen.Cursor := crDefault;
end;
```

**Right**

```pascal
procedure Recalculate(AWork: TProc);
begin
  Screen.Cursor := crHourGlass;
  try
    AWork();
  finally
    Screen.Cursor := crDefault;
  end;
end;
```

**Delphi 5**

Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.

## self-as-interface-in-constructor

Self handed out as an interface while construction can still free the object

In AfterConstruction, after inherited, a TInterfacedObject has no reference yet. Handing out Self as an interface and letting it go frees the object before the caller ever sees it.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TWatcher = class(TInterfacedObject, IInterface)
  private
    FListeners: IInterfaceList;
  public
    procedure AfterConstruction; override;
  end;

procedure TWatcher.AfterConstruction;
var
  Me: IInterface;
begin
  inherited;
  Me := Self as IInterface;
  if FListeners <> nil then
    FListeners.Add(Me);
end;
```

**Right**

```pascal
type
  TWatcher = class(TInterfacedObject, IInterface)
  private
    FListeners: IInterfaceList;
  public
    procedure Register;
  end;

procedure TWatcher.Register;
var
  Me: IInterface;
begin
  Me := Self as IInterface;
  if FListeners <> nil then
    FListeners.Add(Me);
end;
```

## self-assignment

'X := X' is a no-op self-assignment -- likely a copy-paste error.

Assigning a variable to itself does nothing. The intended source is another name, usually the field or the parameter.  `lint-all` also reports a property that gets its own field, or the field its own property, as in `with Dest as TBox do Width := FWidth`: both names mean `Dest`, and nothing is copied.

Default: ON, warning.

**Wrong**

```pascal
type
  TBox = class
  private
    FWidth: Integer;
  public
    procedure Resize(AWidth: Integer);
    property Width: Integer read FWidth;
  end;

procedure TBox.Resize(AWidth: Integer);
begin
  FWidth := FWidth;
end;
```

**Right**

```pascal
type
  TBox = class
  private
    FWidth: Integer;
  public
    procedure Resize(AWidth: Integer);
    property Width: Integer read FWidth;
  end;

procedure TBox.Resize(AWidth: Integer);
begin
  FWidth := AWidth;
end;
```

## self-free-in-event-handler

A form frees itself in its own event handler -- the VCL still uses the object after the handler returns; use Release

The VCL goes on using the form after the handler returns. Release frees it later, when the message has been handled.

Default: ON, warning. The code uses `Vcl.Forms, Vcl.StdCtrls`.

**Wrong**

```pascal
type
  TInfoForm = class(TForm)
    CloseButton: TButton;
    procedure CloseButtonClick(Sender: TObject);
  end;

{$R *.dfm}

procedure TInfoForm.CloseButtonClick(Sender: TObject);
begin
  Free;
end;
```

```dfm
object InfoForm: TInfoForm
  object CloseButton: TButton
    OnClick = CloseButtonClick
  end
end
```

**Right**

```pascal
type
  TInfoForm = class(TForm)
    CloseButton: TButton;
    procedure CloseButtonClick(Sender: TObject);
  end;

{$R *.dfm}

procedure TInfoForm.CloseButtonClick(Sender: TObject);
begin
  Release;
end;
```

```dfm
object InfoForm: TInfoForm
  object CloseButton: TButton
    OnClick = CloseButtonClick
  end
end
```

## self-nil-test

Self tested for nil in a virtual method, where it never is nil

A virtual method is found through the object, so calling it on nil crashes before the first line. The test gives a safety that does not exist.

Default: ON, warning.

**Wrong**

```pascal
type
  TNode = class
  public
    function Describe: string; virtual;
  end;

function TNode.Describe: string;
begin
  if Self = nil then
    Exit('(none)');
  Result := ClassName;
end;
```

**Right**

```pascal
type
  TNode = class
  public
    function Describe: string; virtual;
  end;

function TNode.Describe: string;
begin
  Result := ClassName;
end;
```

**Delphi 5**

`Exit(Value)` came with Delphi 2009; in Delphi 5 assign Result and call Exit.

## setlength-uninitialized-read

A local string (string, AnsiString, RawByteString, UTF8String, WideString) read whole (X := S, Exit(S)) by the statement right after the SetLength(S, N) that first sized it: SetLength does not clear the characters it adds, so the value is heap garbage (CWE-908). Needs --db; declared types only; dynamic arrays are zero-filled by the RTL and not reported. Fill the string first or build it directly

SetLength on a string does not fill the new characters. Reading it at once gives whatever was in memory.

Default: OFF, warning.

**Wrong**

```pascal
function Blanks(ACount: Integer): string;
var
  S: string;
begin
  SetLength(S, ACount);
  Result := S;
end;
```

**Right**

```pascal
function Blanks(ACount: Integer): string;
begin
  Result := StringOfChar(' ', ACount);
end;
```

## shift-count-out-of-range

Shift count is not smaller than the operand width: a 32-bit value shifted by 32 or more (64-bit: 64 or more) does not give 0 -- the CPU masks the count, so the result is wrong (CWE-1335). Cast the operand first: Int64(X) shl N.

A 32-bit value shifted by 32 or more does not become 0: the processor uses only the low bits of the count, so the result is wrong.

Default: ON, warning.

**Wrong**

```pascal
function HighPart(AValue: Integer): Int64;
begin
  Result := AValue shl 32;
end;
```

**Right**

```pascal
function HighPart(AValue: Integer): Int64;
begin
  Result := Int64(AValue) shl 32;
end;
```

## sizeof-managed-type

SizeOf of a string / dynamic array / interface variable is the size of its POINTER (4 or 8), not of the data it refers to: used as a byte count it copies, fills or streams the wrong amount (CWE-467). Use Length(X) \* SizeOf(\<element>).

SizeOf of a string or dynamic array is the size of its pointer, 4 or 8 bytes, whatever the text or array holds.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure SaveName(AStream: TStream; const AName: string);
begin
  AStream.WriteBuffer(PChar(AName)^, SizeOf(AName));
end;
```

**Right**

```pascal
procedure SaveName(AStream: TStream; const AName: string);
begin
  AStream.WriteBuffer(PChar(AName)^, Length(AName) * SizeOf(Char));
end;
```

## sleep-in-vcl

Sleep() on the main thread freezes the VCL UI. Use TTimer for delays or TThread.Sleep in a background thread.

Sleep on the main thread stops the message loop: the window does not paint and Windows marks it as not responding.

Default: OFF, warning. The code uses `System.SysUtils, Vcl.Forms, Vcl.ExtCtrls`.

**Wrong**

```pascal
type
  TStatusForm = class(TForm)
    procedure HideLater(Sender: TObject);
  end;

procedure TStatusForm.HideLater(Sender: TObject);
begin
  Sleep(3000);
  Hide;
end;
```

**Right**

```pascal
type
  TStatusForm = class(TForm)
    procedure HideLater(Sender: TObject);
    procedure HideNow(Sender: TObject);
  end;

procedure TStatusForm.HideLater(Sender: TObject);
var
  Timer: TTimer;
begin
  Timer := TTimer.Create(Self);
  Timer.Interval := 3000;
  Timer.OnTimer := HideNow;
end;

procedure TStatusForm.HideNow(Sender: TObject);
begin
  (Sender as TTimer).Enabled := False;
  Hide;
end;
```

## source-utf8-without-bom

UTF-8 text in a unit without a byte order mark: dcc reads it in the ANSI code page and string literals compile garbled

The editor saved the unit as UTF-8 without the mark at the start of the file. The compiler reads it in the code page of Windows, and the user sees two wrong characters. Save the file as "UTF-8 with BOM", or write the character with its number.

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

## sql-add-without-clear

SQL.Add on a query whose SQL is not cleared before the first Add of the routine, followed by Open / ExecSQL / Execute / Prepare: the text is appended to the previous statement. Not reported for a parameter, a freshly created local or inside a with block

Add appends to the text the query already has. On the second call the statement is there twice and fails.

Default: OFF, warning. The code uses `FireDAC.Comp.Client, FireDAC.Stan.Param`.

**Wrong**

```pascal
type
  TCustomers = class
  private
    FQuery: TFDQuery;
  public
    procedure Load;
  end;

procedure TCustomers.Load;
begin
  FQuery.SQL.Add('SELECT ID FROM CUSTOMER');
  FQuery.Open;
end;
```

**Right**

```pascal
type
  TCustomers = class
  private
    FQuery: TFDQuery;
  public
    procedure Load;
  end;

procedure TCustomers.Load;
begin
  FQuery.SQL.Clear;
  FQuery.SQL.Add('SELECT ID FROM CUSTOMER');
  FQuery.Open;
end;
```

## sql-cursor-not-closed

Firebird cursor that is opened and never closed

A cursor that is never closed stays open until the transaction ends and holds resources on the server.

Default: OFF, hint. The code uses `FireDAC.Comp.Client`.

**Wrong**

```pascal
procedure Count(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('execute block as declare C cursor for (select ID from PART); ' +
    'declare ID integer; begin open C; fetch C into :ID; end');
end;
```

**Right**

```pascal
procedure Count(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('execute block as declare C cursor for (select ID from PART); ' +
    'declare ID integer; begin open C; fetch C into :ID; close C; end');
end;
```

## sql-date-primary-key

SQL primary key is a date or a time

Two rows can be written in the same moment, and a date or time as key then refuses the second one.

Default: OFF, hint. The code uses `FireDAC.Comp.Client`.

**Wrong**

```pascal
procedure CreateLog(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('create table LOG (CREATED timestamp primary key, TEXT varchar(80))');
end;
```

**Right**

```pascal
procedure CreateLog(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('create table LOG (ID bigint primary key, CREATED timestamp, TEXT varchar(80))');
end;
```

## sql-foreign-key-missing

SQL column is named after the key of another table and has no foreign key

The column names a customer, but the database does not know it. When the customer is deleted, his orders stay and point to nobody. The invoices show how it is meant. In a script without any foreign key the rule is silent: such a database does not use them.

Default: OFF, hint.

**Wrong**

```sql
create table CUSTOMER (
  CUSTOMER_ID integer not null primary key,
  NAME varchar(40) not null
);

create table INVOICE (
  ID integer not null primary key,
  CUSTOMER_ID integer not null references CUSTOMER (CUSTOMER_ID)
);

create table ORDERS (
  ID integer not null primary key,
  CUSTOMER_ID integer not null
);
```

**Right**

```sql
create table CUSTOMER (
  CUSTOMER_ID integer not null primary key,
  NAME varchar(40) not null
);

create table INVOICE (
  ID integer not null primary key,
  CUSTOMER_ID integer not null references CUSTOMER (CUSTOMER_ID)
);

create table ORDERS (
  ID integer not null primary key,
  CUSTOMER_ID integer not null,
  constraint FK_ORDERS_CUSTOMER foreign key (CUSTOMER_ID) references CUSTOMER (CUSTOMER_ID)
);
```

## sql-hidden-exception

Firebird WHEN ANY DO handler that does nothing hides every error

"when any do" with an empty body swallows every error: the block ends as if it had worked and the data is incomplete.

Default: ON, warning. The code uses `FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB`.

**Wrong**

```pascal
procedure AddStock(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('execute block as begin ' +
    'update PART set STOCK = STOCK + 1; ' +
    'when any do begin end end');
end;
```

**Right**

```pascal
procedure AddStock(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('execute block as begin ' +
    'update PART set STOCK = STOCK + 1; ' +
    'when any do begin insert into ERROR_LOG (MESSAGE) values (''stock''); exception; end end');
end;
```

## sql-insert-without-columns

SQL INSERT without a column list depends on the column order of the table

Without a column list the values are matched by position. A column added to the table later makes the statement fail or fill the wrong columns.

Default: ON, hint. The code uses `System.Classes`.

**Wrong**

```pascal
procedure PrepareInsert(ASQL: TStrings);
begin
  ASQL.Text := 'INSERT INTO CUSTOMER VALUES (:ID, :NAME, :CITY)';
end;
```

**Right**

```pascal
procedure PrepareInsert(ASQL: TStrings);
begin
  ASQL.Text := 'INSERT INTO CUSTOMER (ID, NAME, CITY) VALUES (:ID, :NAME, :CITY)';
end;
```

## sql-join-without-condition

SQL FROM lists two tables and no condition joins them

Two tables without a condition give every combination of their rows. With real data the result is huge and wrong.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure SelectOrders(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT C.NAME, O.TOTAL FROM CUSTOMER C, ORDERS O';
end;
```

**Right**

```pascal
procedure SelectOrders(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT C.NAME, O.TOTAL FROM CUSTOMER C JOIN ORDERS O ON O.CUSTOMER_ID = C.ID';
end;
```

## sql-joined-without-space

Two joined SQL strings have no blank between the words

The two strings are joined as they are: CUSTOMERWHERE is one word, and the statement fails when it runs.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure SelectActive(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT ID, NAME FROM CUSTOMER' +
    'WHERE ACTIVE = 1';
end;
```

**Right**

```pascal
procedure SelectActive(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT ID, NAME FROM CUSTOMER ' +
    'WHERE ACTIVE = 1';
end;
```

## sql-like-leading-wildcard

SQL LIKE pattern that begins with a wildcard cannot use an index

A pattern that starts with % cannot use an index, so every row of the table is read.

Default: OFF, hint. The code uses `FireDAC.Comp.Client`.

**Wrong**

```pascal
procedure Search(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT ID FROM CUSTOMER WHERE NAME LIKE ''%son''';
  AQuery.Open;
end;
```

**Right**

```pascal
procedure Search(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT ID FROM CUSTOMER WHERE NAME LIKE ''Jo%''';
  AQuery.Open;
end;
```

## sql-list-in-column

SQL column holds a list of values in one text

A list in one text column cannot be indexed, joined or checked. Each value belongs in its own row.

Default: OFF, hint. The code uses `FireDAC.Comp.Client`.

**Wrong**

```pascal
procedure FindTagged(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT ID FROM PART WHERE TAGS LIKE ''%,'' || :TAG || '',%''';
  AQuery.Open;
end;
```

**Right**

```pascal
procedure FindTagged(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT PART_ID FROM PART_TAG WHERE TAG = :TAG';
  AQuery.Open;
end;
```

## sql-null-comparison

SQL text compares with NULL by = or \<>, or has NULL in a NOT IN list: never true

A comparison with NULL by = or <> is never true, so the query returns no rows.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure SelectOpen(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT ID FROM ORDERS WHERE SHIPPED = NULL';
end;
```

**Right**

```pascal
procedure SelectOpen(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT ID FROM ORDERS WHERE SHIPPED IS NULL';
end;
```

## sql-random-order

SQL ORDER BY of a random value sorts the whole table

Sorting by a random value reads and sorts the whole table to return one row.

Default: OFF, hint. The code uses `FireDAC.Comp.Client, FireDAC.Stan.Param`.

**Wrong**

```pascal
procedure PickOne(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT FIRST 1 ID FROM PART ORDER BY RAND()';
  AQuery.Open;
end;
```

**Right**

```pascal
procedure PickOne(AQuery: TFDQuery; ARow: Integer);
begin
  AQuery.SQL.Text := 'SELECT FIRST 1 SKIP :SKIPPED ID FROM PART ORDER BY ID';
  AQuery.ParamByName('SKIPPED').AsInteger := ARow;
  AQuery.Open;
end;
```

## sql-table-without-primary-key

SQL table is created without a primary key

Without a primary key the same row can be stored twice, and no single row can be updated or deleted safely.

Default: ON, hint. The code uses `FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB`.

**Wrong**

```pascal
procedure CreatePartTable(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('create table PART (ID integer not null, NAME varchar(60))');
end;
```

**Right**

```pascal
procedure CreatePartTable(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('create table PART (ID integer not null primary key, NAME varchar(60))');
end;
```

## sql-unused-variable

Firebird procedure variable that is never used

A variable that nothing uses is left over from a change, or the statement that should fill it is missing.

Default: ON, hint. The code uses `FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB`.

**Wrong**

```pascal
procedure ClearLog(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('execute block as ' +
    'declare variable LIMIT_DATE date; ' +
    'begin delete from LOG where ID < 100; end');
end;
```

**Right**

```pascal
procedure ClearLog(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('execute block as ' +
    'begin delete from LOG where ID < 100; end');
end;
```

## sql-update-delete-without-where

UPDATE/DELETE literal without a WHERE clause changes every row -- add a WHERE, or mark an intended full-table statement with dl:ok.

Without WHERE the statement changes every row of the table.

Default: ON, warning. The code uses `FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB`.

**Wrong**

```pascal
procedure CloseOrder(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'UPDATE ORDERS SET STATUS = 2';
  AQuery.ExecSQL;
end;
```

**Right**

```pascal
procedure CloseOrder(AQuery: TFDQuery; AId: Integer);
begin
  AQuery.SQL.Text := 'UPDATE ORDERS SET STATUS = 2 WHERE ID = :ID';
  AQuery.ParamByName('ID').AsInteger := AId;
  AQuery.ExecSQL;
end;
```

## start-value-lost-in-trygetvalue

V:= 1; Map.TryGetValue(Key, V); -- a missing key writes Default(T), the start value is lost

A customer without a rate should pay the full price, factor 1. TryGetValue writes 0 into Result when the key is missing, so the customer pays nothing.

Default: OFF, warning.

**Wrong**

```pascal
unit Discounts;

interface

uses
  System.Generics.Collections;

function PriceFactor(ARates: TDictionary<string, Double>; const ACustomer: string): Double;

implementation

function PriceFactor(ARates: TDictionary<string, Double>; const ACustomer: string): Double;
begin
  Result := 1.0;
  ARates.TryGetValue(ACustomer, Result);
end;

end.
```

**Right**

```pascal
unit Discounts;

interface

uses
  System.Generics.Collections;

function PriceFactor(ARates: TDictionary<string, Double>; const ACustomer: string): Double;

implementation

function PriceFactor(ARates: TDictionary<string, Double>; const ACustomer: string): Double;
begin
  if not ARates.TryGetValue(ACustomer, Result) then
    Result := 1.0;
end;

end.
```

## stat-gated-destructive

Destructive act gated on a file-existence check (a failed stat answers False)

FileExists answers False also when the file cannot be checked, for example on a network drive that is gone for a moment. Then the code destroys the data it meant to keep.

Default: OFF, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
procedure Rotate(const ACurrent, ABackup: string);
begin
  if not FileExists(ABackup) then
    DeleteFile(ACurrent);
end;
```

**Right**

```pascal
procedure Rotate(const ACurrent, ABackup: string);
begin
  if not RenameFile(ACurrent, ABackup) then
    RaiseLastOSError;
end;
```

**Delphi 5**

RaiseLastOSError came with Delphi 6. In Delphi 5 the routine is RaiseLastWin32Error.

## stream-position-not-reset

A local memory stream is written and then read (LoadFromStream, Read\*, CopyFrom) with no Position := 0, Seek or Clear between: the read starts at the end

After writing, the position is at the end. Reading from there gives nothing.

Default: OFF, warning. The code uses `System.Classes, System.SysUtils`.

**Wrong**

```pascal
procedure Show(const AData: TBytes; ATarget: TStrings);
var
  Stream: TMemoryStream;
begin
  Stream := TMemoryStream.Create;
  try
    Stream.WriteBuffer(AData[0], Length(AData));
    ATarget.LoadFromStream(Stream);
  finally
    Stream.Free;
  end;
end;
```

**Right**

```pascal
procedure Show(const AData: TBytes; ATarget: TStrings);
var
  Stream: TMemoryStream;
begin
  Stream := TMemoryStream.Create;
  try
    Stream.WriteBuffer(AData[0], Length(AData));
    Stream.Position := 0;
    ATarget.LoadFromStream(Stream);
  finally
    Stream.Free;
  end;
end;
```

## stream-read-result-ignored

TStream.Read/Write result ignored -- a short transfer goes unnoticed; check the returned count or use ReadBuffer/WriteBuffer.

Read may return fewer bytes than asked for, at the end of a file or on a pipe. The rest of the buffer keeps old data.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure ReadHeader(AStream: TStream; var AHeader: array of Byte);
begin
  AStream.Read(AHeader[0], Length(AHeader));
end;
```

**Right**

```pascal
procedure ReadHeader(AStream: TStream; var AHeader: array of Byte);
begin
  AStream.ReadBuffer(AHeader[0], Length(AHeader));
end;
```

## string-equality-comparison

String compared with = -- consider SameText/SameStr semantics

= compares strings exactly, including case. SameText or SameStr says which comparison is meant.

Default: OFF, info. The code uses `System.SysUtils`.

**Wrong**

```pascal
function IsAdmin(const AName, AAdmin: string): Boolean;
begin
  Result := AName = AAdmin;
end;
```

**Right**

```pascal
function IsAdmin(const AName, AAdmin: string): Boolean;
begin
  Result := SameText(AName, AAdmin);
end;
```

## string-index-base

String positions are 1-based: Delete with index 0 deletes nothing, and Pos never returns -1 (it returns 0 for not found), so a comparison with -1 is always the same answer. Use 1 as the first index and compare Pos with 0.

String positions start at 1. Delete with index 0 deletes nothing at all, so the first characters stay where they are.

Default: ON, warning.

**Wrong**

```pascal
procedure DropPrefix(var ACode: string);
begin
  Delete(ACode, 0, 3);
end;
```

**Right**

```pascal
procedure DropPrefix(var ACode: string);
begin
  Delete(ACode, 1, 3);
end;
```

## stringlist-objects-leak

Object stored in a string list that does not own its objects

A TStringList does not free the objects stored in it unless OwnsObjects is set. Freeing the list leaves them all in memory.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure BuildIndex(const ANames: array of string);
var
  List: TStringList;
  Name: string;
begin
  List := TStringList.Create;
  try
    for Name in ANames do
      List.AddObject(Name, TStringStream.Create(Name));
  finally
    List.Free;
  end;
end;
```

**Right**

```pascal
procedure BuildIndex(const ANames: array of string);
var
  List: TStringList;
  Name: string;
begin
  List := TStringList.Create(True);
  try
    for Name in ANames do
      List.AddObject(Name, TStringStream.Create(Name));
  finally
    List.Free;
  end;
end;
```

**Delphi 5**

`Create(OwnsObjects)` came with Delphi 2009; before that free each Objects[I] before the list.

## stringlist-unsorted

Find or Duplicates used on a string list that is never sorted

Find searches by halving and expects a sorted list. In an unsorted list it misses entries that are there.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
function Contains(const AName: string): Boolean;
var
  Names: TStringList;
  Index: Integer;
begin
  Names := TStringList.Create;
  try
    Names.Add('Zoe');
    Names.Add('Adam');
    Result := Names.Find(AName, Index);
  finally
    Names.Free;
  end;
end;
```

**Right**

```pascal
function Contains(const AName: string): Boolean;
var
  Names: TStringList;
  Index: Integer;
begin
  Names := TStringList.Create;
  try
    Names.Sorted := True;
    Names.Add('Zoe');
    Names.Add('Adam');
    Result := Names.Find(AName, Index);
  finally
    Names.Free;
  end;
end;
```

## swap-without-temp

A := B; B := A does not swap -- A is already overwritten, so B is assigned to itself. Use a temporary.

After the first assignment both variables hold the same value. The old value of the first one is lost.

Default: ON, warning.

**Wrong**

```pascal
procedure Swap(var AFirst, ASecond: Integer);
begin
  AFirst := ASecond;
  ASecond := AFirst;
end;
```

**Right**

```pascal
procedure Swap(var AFirst, ASecond: Integer);
var
  Temp: Integer;
begin
  Temp := AFirst;
  AFirst := ASecond;
  ASecond := Temp;
end;
```

## synchronize-in-destructor

Synchronize called from the destructor of a thread class

The main thread may be waiting in Free for this thread. Synchronize then waits for the main thread and both stop for ever.

Default: ON, warning. The code uses `System.Classes, System.SysUtils`.

**Wrong**

```pascal
type
  TLoader = class(TThread)
  public
    destructor Destroy; override;
  end;

destructor TLoader.Destroy;
begin
  Synchronize(
    procedure
    begin
      Writeln('loader gone');
    end);
  inherited;
end;
```

**Right**

```pascal
type
  TLoader = class(TThread)
  public
    destructor Destroy; override;
  end;

destructor TLoader.Destroy;
begin
  TThread.Queue(nil,
    procedure
    begin
      Writeln('loader gone');
    end);
  inherited;
end;
```

**Delphi 5**

TThread.Queue and anonymous methods are not there. Post a message to the main window with PostMessage; it does not wait.

## syntax-error

Source has a syntax error

The unit does not parse. Nothing after the error can be trusted, neither by the compiler nor by the linter.

Default: ON, error.

**Wrong**

```pascal
function Twice(AValue: Integer): Integer;
begin
  Result := (AValue * 2;
end;
```

**Right**

```pascal
function Twice(AValue: Integer): Integer;
begin
  Result := AValue * 2;
end;
```

## task-captures-modified-local

An anonymous method dispatched to a task or thread captures a local that the routine assigns again after the dispatch (the capture is shared, not copied)

The task reads the variable when it runs, not when it is started. By then the variable may hold the next value.

Default: OFF, warning. The code uses `System.Threading, System.SysUtils`.

**Wrong**

```pascal
procedure Start;
var
  Number: Integer;
begin
  Number := 1;
  TTask.Run(
    procedure
    begin
      try
        Writeln(Number);
      except
        on E: Exception do
          Writeln(E.Message);
      end;
    end);
  Number := 2;
end;
```

**Right**

```pascal
procedure Run(ANumber: Integer);
begin
  TTask.Run(
    procedure
    begin
      try
        Writeln(ANumber);
      except
        on E: Exception do
          Writeln(E.Message);
      end;
    end);
end;

procedure Start;
begin
  Run(1);
end;
```

## task-exception-unobserved

TTask started with an unguarded body and never waited or read -- an exception raised in it is lost without a trace

An exception in a task that nobody waits for disappears. The work is not done and no message appears.

Default: ON, warning. The code uses `System.Threading, System.SysUtils`.

**Wrong**

```pascal
type
  TExporter = class
  private
    procedure Work;
  public
    procedure Start;
  end;

procedure TExporter.Work;
begin
  raise EInOutError.Create('disk full');
end;

procedure TExporter.Start;
begin
  TTask.Run(Work);
end;
```

**Right**

```pascal
type
  TExporter = class
  private
    procedure Work;
  public
    procedure Start;
  end;

procedure TExporter.Work;
begin
  try
    raise EInOutError.Create('disk full');
  except
    on E: Exception do
      Writeln('export failed: ' + E.Message);
  end;
end;

procedure TExporter.Start;
begin
  TTask.Run(Work);
end;
```

**Delphi 5**

Delphi XE7 brought TTask; before that use a TThread and catch in Execute.

## thread-configured-after-start

A member of a thread created running (Create(False)) is assigned after the Create -- Execute may already read it; create suspended, configure, then Start; needs an index for the TThread ancestry

A thread created with Create(False) is already running. A value set afterwards may arrive after Execute has read it.

Default: ON, warning. The code uses `System.Classes, System.SysUtils`.

**Wrong**

```pascal
type
  TCopier = class(TThread)
  private
    FSource: string;
  protected
    procedure Execute; override;
  public
    property Source: string read FSource write FSource;
  end;

procedure TCopier.Execute;
begin
  try
    Writeln(FSource);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;

function StartCopy(const APath: string): TCopier;
begin
  Result := TCopier.Create(False);
  Result.Source := APath;
end;
```

**Right**

```pascal
type
  TCopier = class(TThread)
  private
    FSource: string;
  protected
    procedure Execute; override;
  public
    property Source: string read FSource write FSource;
  end;

procedure TCopier.Execute;
begin
  try
    Writeln(FSource);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;

function StartCopy(const APath: string): TCopier;
begin
  Result := TCopier.Create(True);
  Result.Source := APath;
  Result.Start;
end;
```

## thread-loop-without-terminated

Loop in a thread's Execute path never tests Terminated

A loop that never looks at Terminated cannot be stopped by Terminate. The program hangs on exit when it waits for the thread.

Default: ON, warning. The code uses `System.Classes, System.SysUtils`.

**Wrong**

```pascal
type
  TPoller = class(TThread)
  private
    FActive: Boolean;
  protected
    procedure Execute; override;
  public
    procedure Deactivate;
  end;

procedure TPoller.Deactivate;
begin
  FActive := False;
end;

procedure TPoller.Execute;
begin
  try
    while FActive do
      Sleep(100);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

**Right**

```pascal
type
  TPoller = class(TThread)
  private
    FActive: Boolean;
  protected
    procedure Execute; override;
  public
    procedure Deactivate;
  end;

procedure TPoller.Deactivate;
begin
  FActive := False;
end;

procedure TPoller.Execute;
begin
  try
    while FActive and not Terminated do
      Sleep(100);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## thread-start-in-constructor

Start or Resume called inside a constructor of a TThread descendant -- Execute runs before a descendant's constructor finishes; inherited Create(False) alone is safe (AfterConstruction starts it); needs an index

Start inside a constructor lets Execute run while a descendant is still setting up its fields. A thread created with Create(False) starts by itself after construction.

Default: ON, warning. The code uses `System.Classes, System.SysUtils`.

**Wrong**

```pascal
type
  TWorker = class(TThread)
  protected
    procedure Execute; override;
  public
    constructor Create;
  end;

constructor TWorker.Create;
begin
  inherited Create(True);
  Start;
end;

procedure TWorker.Execute;
begin
  try
    Writeln('working');
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

**Right**

```pascal
type
  TWorker = class(TThread)
  protected
    procedure Execute; override;
  public
    constructor Create;
  end;

constructor TWorker.Create;
begin
  inherited Create(False);
end;

procedure TWorker.Execute;
begin
  try
    Writeln('working');
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## thread-unsafe-increment

Thread code increments a global or class var without a lock -- concurrent Inc/Dec lose updates; use TInterlocked

Inc is a read and a write. Two threads can read the same old value, and one count is lost.

Default: ON, warning. The code uses `System.Classes, System.SysUtils, System.SyncObjs`.

**Wrong**

```pascal
type
  TCounterThread = class(TThread)
  private
    class var FTotal: Integer;
  protected
    procedure Execute; override;
  end;

procedure TCounterThread.Execute;
begin
  try
    Inc(FTotal);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

**Right**

```pascal
type
  TCounterThread = class(TThread)
  private
    class var FTotal: Integer;
  protected
    procedure Execute; override;
  end;

procedure TCounterThread.Execute;
begin
  try
    TInterlocked.Increment(FTotal);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

**Delphi 5**

Delphi 5 has no TInterlocked; use InterlockedIncrement from the unit Windows.

## thread-use-after-free-on-terminate

Thread used after Start although it frees itself on termination

A thread with FreeOnTerminate may already be gone when the next line runs. The access reads freed memory.

Default: ON, warning. The code uses `System.Classes, System.SysUtils`.

**Wrong**

```pascal
function RunJob(AWork: TProc): TThreadID;
var
  Job: TThread;
begin
  Job := TThread.CreateAnonymousThread(AWork);
  Job.FreeOnTerminate := True;
  Job.Start;
  Result := Job.ThreadID;
end;
```

**Right**

```pascal
function RunJob(AWork: TProc): TThreadID;
var
  Job: TThread;
begin
  Job := TThread.CreateAnonymousThread(AWork);
  Job.FreeOnTerminate := True;
  Result := Job.ThreadID;
  Job.Start;
end;
```

**Delphi 5**

In older versions write a class that descends from TThread and put the work into its Execute. Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.

## thread-writes-global-unlocked

A unit-level variable written (G := .., SetLength, Include, ..) in Execute of a class the index proves descends from TThread, or in a routine of the same unit Execute reaches (plain, Self and inherited calls, objects of the unit, overrides, nested routines), with no lock on the path: the threads race on it (CWE-362). Inc / Dec / G := G + e are thread-unsafe-increment; anonymous-method (Synchronize / Queue) bodies are not followed. Needs --db

Another thread can read or write the variable at the same moment. The result is a lost update or a half-written value.

Default: OFF, warning. The code uses `System.Classes, System.SysUtils, System.SyncObjs`.

**Wrong**

```pascal
type
  TScanner = class(TThread)
  private
    procedure ReadNext;
  protected
    procedure Execute; override;
  end;

var
  LastName: string;

procedure TScanner.ReadNext;
begin
  LastName := 'scanned';
end;

procedure TScanner.Execute;
begin
  try
    ReadNext;
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

**Right**

```pascal
type
  TScanner = class(TThread)
  private
    FLastName: string;
    procedure ReadNext;
  protected
    procedure Execute; override;
  public
    property LastName: string read FLastName;
  end;

procedure TScanner.ReadNext;
begin
  FLastName := 'scanned';
end;

procedure TScanner.Execute;
begin
  try
    ReadNext;
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## threadvar-managed

threadvar of a managed type is never finalized

A string or interface in a threadvar is not released when its thread ends, so every thread leaks one.

Default: ON, warning.

**Wrong**

```pascal
threadvar
  LastMessage: string;

procedure Remember(const AMessage: string);
begin
  LastMessage := AMessage;
end;
```

**Right**

```pascal
threadvar
  LastCode: Integer;

procedure Remember(ACode: Integer);
begin
  LastCode := ACode;
end;
```

## transaction-without-rollback

Transaction is started and committed but never rolled back

Without a rollback a failed statement leaves the transaction open. Locks stay, and later commits write half of the work.

Default: ON, warning. The code uses `FireDAC.Comp.Client, System.SysUtils`.

**Wrong**

```pascal
procedure Transfer(AConnection: TFDConnection);
begin
  AConnection.StartTransaction;
  try
    AConnection.ExecSQL('UPDATE ACCOUNT SET BALANCE = BALANCE - 1 WHERE ID = 1');
    AConnection.Commit;
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

**Right**

```pascal
procedure Transfer(AConnection: TFDConnection);
begin
  AConnection.StartTransaction;
  try
    AConnection.ExecSQL('UPDATE ACCOUNT SET BALANCE = BALANCE - 1 WHERE ID = 1');
    AConnection.Commit;
  except
    AConnection.Rollback;
    raise;
  end;
end;
```

## try-except-swallowed

try..except swallows the exception (no raise/log)

The handler hides every error. The file is not deleted and nobody learns why.

Default: ON, warning. The code uses `System.SysUtils, System.IOUtils`.

**Wrong**

```pascal
procedure Remove(const AFileName: string);
begin
  try
    TFile.Delete(AFileName);
  except
  end;
end;
```

**Right**

```pascal
procedure Remove(const AFileName: string);
begin
  try
    TFile.Delete(AFileName);
  except
    on E: EInOutError do
      Writeln('cannot delete ' + AFileName + ': ' + E.Message);
  end;
end;
```

**Delphi 5**

TFile came with Delphi 2010. In older versions use `if not DeleteFile(Name) then RaiseLastWin32Error;` (RaiseLastOSError since Delphi 6).

## ui-access-in-thread

UI access (.Caption :=, .SetFocus, Application.ProcessMessages, ...) in thread code named in the same file: Execute of a class whose ancestry in that file reaches a \*thread\* name, or a lambda passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future or TParallel.For; never needs an index

The VCL may only be used from the main thread. From another thread the access works most of the time and crashes now and then.

Default: ON, warning. The code uses `System.Classes, System.SysUtils, Vcl.StdCtrls`.

**Wrong**

```pascal
type
  TLoadThread = class(TThread)
  private
    FStatus: TLabel;
  protected
    procedure Execute; override;
  end;

procedure TLoadThread.Execute;
begin
  try
    FStatus.Caption := 'done';
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

**Right**

```pascal
type
  TLoadThread = class(TThread)
  private
    FStatus: TLabel;
  protected
    procedure Execute; override;
  end;

procedure TLoadThread.Execute;
begin
  try
    Synchronize(
      procedure
      begin
        FStatus.Caption := 'done';
      end);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

**Delphi 5**

Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.

## ui-call-in-console-or-service

Dialog call proven reachable from a console program's main block or a Windows service method

A console program or a service has nobody who answers a dialog. The program hangs at the message box.

Default: ON, warning. The code uses `Vcl.Dialogs`.

**Wrong**

```pascal
program ImportTool;

{$APPTYPE CONSOLE}

uses
  Vcl.Dialogs;

begin
  ShowMessage('Import finished');
end.
```

**Right**

```pascal
program ImportTool;

{$APPTYPE CONSOLE}

begin
  Writeln('Import finished');
end.
```

## ui-call-reachable-in-console-or-service

Dialog reachable from a console program or a Windows service through other units (index walk: interface / virtual dispatch, any depth, initialization sections)

The program runs at night from the task scheduler. The unit opens a message box when it starts, nobody is there to click on OK, and the program never ends.

Default: OFF, warning.

**Wrong**

```pascal
unit Shop.Import;

interface

procedure ImportAll;

implementation

uses
  Vcl.Dialogs;

procedure CheckFolder;
begin
  if ParamCount = 0 then
    ShowMessage('No folder given');
end;

procedure ImportAll;
begin
  Writeln('Import finished');
end;

initialization
  CheckFolder;

end.
```

```pascal
program Import;

{$APPTYPE CONSOLE}

uses
  Shop.Import in 'Shop.Import.pas';

begin
  ImportAll;
end.
```

**Right**

```pascal
unit Shop.Import;

interface

procedure ImportAll;

implementation

procedure CheckFolder;
begin
  if ParamCount = 0 then
    Writeln(ErrOutput, 'No folder given');
end;

procedure ImportAll;
begin
  Writeln('Import finished');
end;

initialization
  CheckFolder;

end.
```

```pascal
program Import;

{$APPTYPE CONSOLE}

uses
  Shop.Import in 'Shop.Import.pas';

begin
  ImportAll;
end.
```

## ui-handler-reaches-blocking-wait

An event of a form reaches Sleep, WaitFor or a similar wait through other routines -- the window stands still

The window does not paint and does not answer until the wait is over. Windows writes "not responding" into its title. A timer waits without holding up the window.

Default: OFF, warning.

**Wrong**

```pascal
unit Shop.Main;

interface

uses
  System.SysUtils, Vcl.Forms, Vcl.StdCtrls;

type
  TMainForm = class(TForm)
    RetryButton: TButton;
    procedure RetryButtonClick(Sender: TObject);
    procedure SendLater;
  strict private
    FSent: Integer;
    procedure Send;
  end;

implementation

{$R *.dfm}

procedure TMainForm.Send;
begin
  FSent := FSent + 1;
  Caption := Format('Sent %d times', [FSent]);
end;

procedure TMainForm.SendLater;
begin
  Sleep(5000);
  Send;
end;

procedure TMainForm.RetryButtonClick(Sender: TObject);
begin
  SendLater;
end;

end.
```

```dfm
object MainForm: TMainForm
  ClientHeight = 200
  ClientWidth = 300
  object RetryButton: TButton
    OnClick = RetryButtonClick
  end
end
```

**Right**

```pascal
unit Shop.Main;

interface

uses
  System.SysUtils, Vcl.ExtCtrls, Vcl.Forms, Vcl.StdCtrls;

type
  TMainForm = class(TForm)
    RetryButton: TButton;
    RetryTimer: TTimer;
    procedure RetryButtonClick(Sender: TObject);
    procedure RetryTimerTimer(Sender: TObject);
  strict private
    FSent: Integer;
    procedure Send;
  end;

implementation

{$R *.dfm}

procedure TMainForm.Send;
begin
  FSent := FSent + 1;
  Caption := Format('Sent %d times', [FSent]);
end;

procedure TMainForm.RetryButtonClick(Sender: TObject);
begin
  RetryTimer.Enabled := True;
end;

procedure TMainForm.RetryTimerTimer(Sender: TObject);
begin
  RetryTimer.Enabled := False;
  Send;
end;

end.
```

```dfm
object MainForm: TMainForm
  ClientHeight = 200
  ClientWidth = 300
  object RetryButton: TButton
    OnClick = RetryButtonClick
  end
  object RetryTimer: TTimer
    Enabled = False
    Interval = 5000
    OnTimer = RetryTimerTimer
  end
end
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## unbalanced-begin-end

Unbalanced begin/end

The compiler reports the error far below, often in the last line of the unit. The place to look for is the block that was never closed.

Default: ON, warning.

**Wrong**

```pascal
procedure PrintAll(ACount: Integer);
begin
  for var I: Integer := 1 to ACount do
  begin
    Write(I);
    Writeln(' of ', ACount);
end;
```

**Right**

```pascal
procedure PrintAll(ACount: Integer);
begin
  for var I: Integer := 1 to ACount do
  begin
    Write(I);
    Writeln(' of ', ACount);
  end;
end;
```

**Delphi 5**

A variable declared inside the code came with Delphi 10.3. In older versions declare it in the var section of the routine.

## unchecked-conversion

User input (a control's Text, a grid cell, ParamStr) is converted straight away: invalid text raises EConvertError. Use TryStrToInt/StrToIntDef (TryStrToFloat, TryStrToDate ...) or wrap the conversion in a try..except that tells the user what is wrong.

Text that the user typed may not be a number. StrToInt then raises an exception with a technical message.

Default: OFF, hint. The code uses `System.SysUtils, Vcl.StdCtrls`.

**Wrong**

```pascal
function Quantity(AEdit: TEdit): Integer;
begin
  Result := StrToInt(AEdit.Text);
end;
```

**Right**

```pascal
function Quantity(AEdit: TEdit): Integer;
begin
  if not TryStrToInt(AEdit.Text, Result) then
    Result := 0;
end;
```

**Delphi 5**

The TryStrTo functions came with Delphi 6. In Delphi 5 use StrToIntDef for a whole number. For a date or an amount catch EConvertError and tell the user.

## unconditional-recursion

Routine calls itself on every path -- it recurses until the stack overflows

The routine calls itself on every path, so it never returns and ends with a stack overflow.

Default: ON, warning.

**Wrong**

```pascal
function Factorial(AValue: Integer): Int64;
begin
  Result := AValue * Factorial(AValue - 1);
end;
```

**Right**

```pascal
function Factorial(AValue: Integer): Int64;
begin
  Result := 1;
  if AValue > 1 then
    Result := AValue * Factorial(AValue - 1);
end;
```

## unrelated-class-cast

Hard cast between two classes neither of which descends from the other

The two classes have no common line of descent, so the cast makes one object look like something it is not. Its fields then read wrong memory.

Default: OFF, warning.

**Wrong**

```pascal
type
  TCustomer = class
    Name: string;
  end;

  TInvoice = class
    Number: string;
  end;

function Title(ACustomer: TCustomer): string;
begin
  Result := TInvoice(ACustomer).Number;
end;
```

**Right**

```pascal
type
  TCustomer = class
    Name: string;
  end;

  TInvoice = class
    Number: string;
  end;

function Title(ACustomer: TCustomer): string;
begin
  Result := ACustomer.Name;
end;
```

## unsafe-typecast-without-is

Hard cast TFoo(x) of an object reference with no guarding 'x is TFoo'; with a 1.44 index (ref\_types) also T(a.b) and T(F(x)), and only when the index and the library prove both ends are classes and the cast narrows (no record casts, no upcasts)

A hard cast is not checked. When the object is of another class, the program reads wrong memory.

Default: OFF, warning.

**Wrong**

```pascal
type
  TShape = class
  end;

  TCircle = class(TShape)
    Radius: Double;
  end;

function RadiusOf(AShape: TShape): Double;
begin
  Result := TCircle(AShape).Radius;
end;
```

**Right**

```pascal
type
  TShape = class
  end;

  TCircle = class(TShape)
    Radius: Double;
  end;

function RadiusOf(AShape: TShape): Double;
begin
  Result := (AShape as TCircle).Radius;
end;
```

## unsigned-compare-always-true

Unsigned value compared with 0 or with its own type maximum (>= 0 / \<= 255 on a Byte are always true, \< 0 / > 255 always false) -- the test can never decide anything; check for a signed/unsigned mix-up.

An unsigned value is never below zero, so the test always gives the same answer and the loop or check does not do what it seems to.

Default: ON, warning.

**Wrong**

```pascal
function IsValid(ACount: Cardinal): Boolean;
begin
  Result := ACount >= 0;
end;
```

**Right**

```pascal
function IsValid(ACount: Cardinal): Boolean;
begin
  Result := ACount > 0;
end;
```

## unsigned-loop-wraps-at-zero

A for loop with an unsigned counter that ends at X - 1: for X = 0 it runs through the whole range of the type

`ACount - 1` is -1 when there is nothing to do. As a `Cardinal` that is 4294967295, so the loop does not stay away: it starts, and runs until it hits memory that is not there. With an `Integer` counter the same loop does nothing.  Off by default: 22 places were read, and in 9 of them the number can be 0 (41 %). In the others it is a field or a global value that something else keeps above 0. With `--db` a parameter is not reported when every caller is known and passes a number it compared with 0.

Default: OFF, warning.

**Wrong**

```pascal
procedure ClearBytes(AData: PByte; ACount: Cardinal);
var
  I: Cardinal;
begin
  for I := 0 to ACount - 1 do
  begin
    AData^ := 0;
    Inc(AData);
  end;
end;
```

**Right**

```pascal
procedure ClearBytes(AData: PByte; ACount: Integer);
var
  I: Integer;
begin
  for I := 0 to ACount - 1 do
  begin
    AData^ := 0;
    Inc(AData);
  end;
end;
```

## uppercase-compare-always-false

UpperCase/LowerCase(...) compared to a literal in the opposite case -- the two can NEVER be equal, so '=' is always False and '\<>' always True. Correct the literal's case to match the conversion (or use SameText if a case-insensitive match was intended).

The upper-case result can never equal a literal with small letters, so the condition is always False.

Default: ON, error. The code uses `System.SysUtils`.

**Wrong**

```pascal
function IsYes(const AAnswer: string): Boolean;
begin
  Result := UpperCase(AAnswer) = 'Yes';
end;
```

**Right**

```pascal
function IsYes(const AAnswer: string): Boolean;
begin
  Result := SameText(AAnswer, 'Yes');
end;
```

## uppercase-compare

UpperCase/LowerCase(...) compared to a string literal allocates a new string on every evaluation -- SameText compares in place and is clearer. (The literal's case agrees with the conversion here, so the comparison is correct; a literal in the OPPOSITE case is reported separately as uppercase-compare-always-false.)

UpperCase builds a new string only to compare it. SameText compares in place and says what is meant.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
function IsYes(const AAnswer: string): Boolean;
begin
  Result := UpperCase(AAnswer) = 'YES';
end;
```

**Right**

```pascal
function IsYes(const AAnswer: string): Boolean;
begin
  Result := SameText(AAnswer, 'YES');
end;
```

## user-input-inside-transaction

Application.ProcessMessages or a dialog lets the user click while a database transaction is open, directly or through calls

ProcessMessages also runs the clicks that wait. The user can start the same work again, or close the program, while the transaction is open.

Default: OFF, warning. The code uses `FireDAC.Comp.Client, Vcl.Forms`.

**Wrong**

```pascal
procedure CloseOrders(AConnection: TFDConnection);
begin
  AConnection.StartTransaction;
  try
    AConnection.ExecSQL('update ORDERS set STATE = 2 where STATE = 1');
    Application.ProcessMessages;
    AConnection.ExecSQL('delete from CART where STATE = 1');
    AConnection.Commit;
  except
    AConnection.Rollback;
    raise;
  end;
end;
```

**Right**

```pascal
procedure CloseOrders(AConnection: TFDConnection);
begin
  AConnection.StartTransaction;
  try
    AConnection.ExecSQL('update ORDERS set STATE = 2 where STATE = 1');
    AConnection.ExecSQL('delete from CART where STATE = 1');
    AConnection.Commit;
  except
    AConnection.Rollback;
    raise;
  end;
  Application.ProcessMessages;
end;
```

## variant-record-punning

A field of a variant record read through the variable, field or Self that last wrote ANOTHER branch of the same variant part (on some path of the routine): the branches share storage, so the read reinterprets the bytes written -- type punning; needs the index (variant\_path, 1.63)

Both branches share the same bytes. Reading the other branch gives the bit pattern, not a converted value.

Default: OFF, warning.

**Wrong**

```pascal
type
  TNumber = record
    case Boolean of
      True: (AsInteger: Integer);
      False: (AsSingle: Single);
  end;

function Convert(AValue: Integer): Single;
var
  Number: TNumber;
begin
  Number.AsInteger := AValue;
  Result := Number.AsSingle;
end;
```

**Right**

```pascal
function Convert(AValue: Integer): Single;
begin
  Result := AValue;
end;
```

## virtual-method-in-constructor

Virtual/dynamic method called from a constructor

A constructor calls a virtual method before the descendant's constructor has run, so an override works with fields that are not set yet.

Default: OFF, warning.

**Wrong**

```pascal
type
  TShape = class
  public
    constructor Create;
    procedure Draw; virtual;
  end;

  TCircle = class(TShape)
  public
    procedure Draw; override;
  end;

constructor TShape.Create;
begin
  inherited Create;
  Draw;
end;

procedure TShape.Draw;
begin
  Writeln('shape');
end;

procedure TCircle.Draw;
begin
  Writeln('circle');
end;
```

**Right**

```pascal
type
  TShape = class
  public
    procedure AfterConstruction; override;
    procedure Draw; virtual;
  end;

  TCircle = class(TShape)
  public
    procedure Draw; override;
  end;

procedure TShape.AfterConstruction;
begin
  inherited;
  Draw;
end;

procedure TShape.Draw;
begin
  Writeln('shape');
end;

procedure TCircle.Draw;
begin
  Writeln('circle');
end;
```

## wait-while-holding-lock

Blocking call (Synchronize, WaitFor, Sleep, SendMessage, dialog) while a lock is held -- risk of deadlock

Other threads that need the lock wait as long as the sleep or wait lasts, and a wait for one of them never ends.

Default: ON, warning. The code uses `System.SyncObjs, System.Classes, Winapi.Windows`.

**Wrong**

```pascal
procedure Pause(ALock: TCriticalSection);
begin
  ALock.Enter;
  try
    Sleep(100);
  finally
    ALock.Leave;
  end;
end;
```

**Right**

```pascal
procedure Pause(ALock: TCriticalSection);
begin
  ALock.Enter;
  try
    Writeln('locked work');
  finally
    ALock.Leave;
  end;
  Sleep(100);
end;
```

## waitfor-synchronize-deadlock

A wait for a thread that calls Synchronize where nothing serves it: WaitForSingleObject on the main thread, or WaitFor in a worker that holds a lock the main thread waits for; lint-all only

WaitForSingleObject blocks the main thread, and the thread waits for the main thread to run its Synchronize. Neither goes on. TThread.WaitFor runs the Synchronize calls while it waits.

Default: OFF, warning. The code uses `Winapi.Windows, System.Classes, System.SysUtils, Vcl.Forms`.

**Wrong**

```pascal
type
  TWorker = class(TThread)
  private
    FState: string;
    procedure Report;
  protected
    procedure Execute; override;
  public
    property State: string read FState;
  end;

  TMainForm = class(TForm)
  private
    FWorker: TWorker;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

procedure TWorker.Report;
begin
  FState := 'done';
end;

procedure TWorker.Execute;
begin
  try
    Synchronize(Report);
  except
    on E: Exception do
      FState := E.Message;
  end;
end;

constructor TMainForm.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FWorker := TWorker.Create(False);
end;

destructor TMainForm.Destroy;
begin
  WaitForSingleObject(FWorker.Handle, INFINITE);
  FWorker.Free;
  inherited;
end;
```

**Right**

```pascal
type
  TWorker = class(TThread)
  private
    FState: string;
    procedure Report;
  protected
    procedure Execute; override;
  public
    property State: string read FState;
  end;

  TMainForm = class(TForm)
  private
    FWorker: TWorker;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

procedure TWorker.Report;
begin
  FState := 'done';
end;

procedure TWorker.Execute;
begin
  try
    Synchronize(Report);
  except
    on E: Exception do
      FState := E.Message;
  end;
end;

constructor TMainForm.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FWorker := TWorker.Create(False);
end;

destructor TMainForm.Destroy;
begin
  FWorker.WaitFor;
  FWorker.Free;
  inherited;
end;
```

## warnings-off-not-restored

Warnings switched off and never switched back on in the file

The warnings stay off for the rest of the file and hide real problems in code that comes later.

Default: ON, hint.

**Wrong**

```pascal
{$WARNINGS OFF}
procedure Reset(var ACount: Integer);
begin
  ACount := 0;
end;
```

**Right**

```pascal
{$WARNINGS OFF}
procedure Reset(var ACount: Integer);
begin
  ACount := 0;
end;
{$WARNINGS ON}
```

## with-hides-outer-symbol

A bare name inside a with body binds to the with-target while an outer scope declares the same name -- the compiler never warns

Inside the with block the name belongs to the target object, not to the parameter of the same name. The compiler does not warn.

Default: ON, warning.

**Wrong**

```pascal
type
  TBox = class
    Width: Integer;
    Height: Integer;
  end;

procedure Resize(ABox: TBox; Width: Integer);
begin
  with ABox do
    Height := Width;
end;
```

**Right**

```pascal
type
  TBox = class
    Width: Integer;
    Height: Integer;
  end;

procedure Resize(ABox: TBox; AWidth: Integer);
begin
  ABox.Height := AWidth;
end;
```

## with-takes-newer-member

Inside with a name means a member that TRect, TPoint or TSize has since Delphi XE2 (Width, Height, Size, Location), and an outer scope declares the same name: older code meant that one

Up to Delphi XE, TRect had only edges and corners, so Width in this block was the width of the panel. Since Delphi XE2 TRect has a Width of its own, and the same line reads that one. Nothing warns about it, and the text is drawn at the wrong place.

Default: ON, warning.

**Wrong**

```pascal
type
  TRect = record
    Left, Top, Right, Bottom: Integer;
    function Width: Integer;
  end;

  TPanel = class
  private
    FWidth: Integer;
  public
    procedure Shift(var ABounds: TRect);
    property Width: Integer read FWidth write FWidth;
  end;

function TRect.Width: Integer;
begin
  Result := Right - Left;
end;

procedure TPanel.Shift(var ABounds: TRect);
begin
  with ABounds do
    Right := Width;
end;
```

**Right**

```pascal
type
  TRect = record
    Left, Top, Right, Bottom: Integer;
    function Width: Integer;
  end;

  TPanel = class
  private
    FWidth: Integer;
  public
    procedure Shift(var ABounds: TRect);
    property Width: Integer read FWidth write FWidth;
  end;

function TRect.Width: Integer;
begin
  Result := Right - Left;
end;

procedure TPanel.Shift(var ABounds: TRect);
begin
  ABounds.Right := Width;
end;
```

## write-to-read-only-open

Write to a file or a registry key that was opened for reading only

The key was opened for reading, so the write raises an exception at run time.

Default: OFF, warning. The code uses `System.Win.Registry, Winapi.Windows`.

**Wrong**

```pascal
procedure Save(const AValue: string);
var
  Reg: TRegistry;
begin
  Reg := TRegistry.Create;
  try
    if Reg.OpenKeyReadOnly('Software\Acme\Editor') then
      Reg.WriteString('Language', AValue);
  finally
    Reg.Free;
  end;
end;
```

**Right**

```pascal
procedure Save(const AValue: string);
var
  Reg: TRegistry;
begin
  Reg := TRegistry.Create;
  try
    if Reg.OpenKey('Software\Acme\Editor', True) then
      Reg.WriteString('Language', AValue);
  finally
    Reg.Free;
  end;
end;
```

## wrong-size-memory-op

Byte count does not match the buffer: SizeOf of the pointer instead of its pointee, Length of a string without the character size, or FillChar over a managed variable (CWE-805).

SizeOf of a pointer gives 4 or 8 bytes, not the size of what it points to.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  THeader = record
    Kind, Size: Integer;
  end;

procedure Clear(AHeader: PByte);
var
  Header: ^THeader;
begin
  Header := Pointer(AHeader);
  FillChar(Header^, SizeOf(Header), 0);
end;
```

**Right**

```pascal
type
  THeader = record
    Kind, Size: Integer;
  end;

procedure Clear(AHeader: PByte);
var
  Header: ^THeader;
begin
  Header := Pointer(AHeader);
  FillChar(Header^, SizeOf(Header^), 0);
end;
```

## xor-used-as-power

`2 xor 8` or `10 xor 3` where a power was meant

In Delphi xor is a bit operation, not a power. 2 xor 8 is 10, not 256.

Default: ON, warning.

**Wrong**

```pascal
function BufferSize: Integer;
begin
  Result := 2 xor 8;
end;
```

**Right**

```pascal
function BufferSize: Integer;
begin
  Result := 1 shl 8;
end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
