# Rule examples: naming

All groups: [Rule examples](Rule-Examples).

## confusable-identifier

Two declarations differ only by underscores

Two names that differ by one underscore are read as the same name. Sooner or later somebody uses the wrong one, and the compiler is content.

Default: OFF, warning.

**Wrong**

```pascal
function PageCount(ARows, ASize: Integer): Integer;
var
  RowCount: Integer;
  Row_Count: Integer;
begin
  RowCount := ARows + ASize - 1;
  Row_Count := ASize;
  Result := RowCount div Row_Count;
end;
```

**Right**

```pascal
function PageCount(ARows, ASize: Integer): Integer;
var
  RoundedRows: Integer;
  RowsPerPage: Integer;
begin
  RoundedRows := ARows + ASize - 1;
  RowsPerPage := ASize;
  Result := RoundedRows div RowsPerPage;
end;
```

## const-casing

Constant name casing

Constants look the same everywhere, so a reader knows at once what kind of name he sees.

Default: OFF, info.

**Wrong**

```pascal
const
  max_rows = 50;

function PageCount(ARows: Integer): Integer;
begin
  Result := (ARows + max_rows - 1) div max_rows;
end;
```

**Right**

```pascal
const
  MaxRows = 50;

function PageCount(ARows: Integer): Integer;
begin
  Result := (ARows + MaxRows - 1) div MaxRows;
end;
```

## ctor-dtor-name

A constructor of a class should be called Create\* and a destructor Destroy; other names break the Delphi convention and hide the ownership contract.

Free calls Destroy and nothing else. A destructor with another name never runs, and the list leaks.

Default: ON, info. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TNameCache = class
  strict private
    FNames: TStringList;
  public
    constructor Create;
    destructor Done;
  end;

constructor TNameCache.Create;
begin
  inherited;
  FNames := TStringList.Create;
end;

destructor TNameCache.Done;
begin
  FNames.Free;
  inherited Destroy;
end;
```

**Right**

```pascal
type
  TNameCache = class
  strict private
    FNames: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
  end;

constructor TNameCache.Create;
begin
  inherited;
  FNames := TStringList.Create;
end;

destructor TNameCache.Destroy;
begin
  FNames.Free;
  inherited;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## field-name-prefix

Field name must carry the configured prefix

In a method a reader sees at the F that a value belongs to the object and lives on. Without it he takes Count for a local variable.

Default: OFF, info.

**Wrong**

```pascal
type
  TCounter = class
  strict private
    Count: Integer;
  public
    procedure Step;
    property Value: Integer read Count;
  end;

procedure TCounter.Step;
begin
  Inc(Count);
end;
```

**Right**

```pascal
type
  TCounter = class
  strict private
    FCount: Integer;
  public
    procedure Step;
    property Value: Integer read FCount;
  end;

procedure TCounter.Step;
begin
  Inc(FCount);
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## hungarian-or-short-identifier

Short or Hungarian-prefixed identifier

A type prefix says what the variable holds, not what it is for, and goes stale when the type changes. Checked with this lint configuration: `{"naming": {"short_identifier_check": true}}`.

Default: OFF, info. The code uses `System.SysUtils`.

**Wrong**

```pascal
function Greeting(const AUser: string): string;
var
  strName: string;
begin
  strName := AUser.Trim;
  Result := 'Hello ' + strName;
end;
```

**Right**

```pascal
function Greeting(const AUser: string): string;
var
  Name: string;
begin
  Name := AUser.Trim;
  Result := 'Hello ' + Name;
end;
```

## identifier-case-mismatch

A name is spelled in a different case from its declaration -- locals and parameters; with an index and the rule named (--rule, --enable) also every other name

Delphi ignores case, readers and searches do not. A name spelled two ways looks like two names.

Default: OFF, info.

**Wrong**

```pascal
function Double(AValue: Integer): Integer;
var
  Total: Integer;
begin
  total := AValue * 2;
  Result := total;
end;
```

**Right**

```pascal
function Double(AValue: Integer): Integer;
var
  Total: Integer;
begin
  Total := AValue * 2;
  Result := Total;
end;
```

## is-prefix-not-boolean

Routine named Is/Has/Can... does not return Boolean -- the name promises a yes/no answer.

A name starting with Is asks a yes or no question. A caller does not expect a number.

Default: OFF, info.

**Wrong**

```pascal
function IsOpen(AHandle: Integer): Integer;
begin
  Result := AHandle;
end;
```

**Right**

```pascal
function IsOpen(AHandle: Integer): Boolean;
begin
  Result := AHandle <> 0;
end;
```

## local-field-prefix

Local variable wears the field/param prefix

By convention F marks a field and A a parameter. A local variable with that prefix makes the reader look for a field that does not exist.

Default: OFF, info.

**Wrong**

```pascal
function Total(const AValues: array of Integer): Integer;
var
  FSum, Value: Integer;
begin
  FSum := 0;
  for Value in AValues do
    Inc(FSum, Value);
  Result := FSum;
end;
```

**Right**

```pascal
function Total(const AValues: array of Integer): Integer;
var
  Sum, Value: Integer;
begin
  Sum := 0;
  for Value in AValues do
    Inc(Sum, Value);
  Result := Sum;
end;
```

**Delphi 5**

for..in came with Delphi 2005; use an index loop before that.

## local-var-casing

Local variable name casing

Delphi names are written in PascalCase. A name in lower case reads like a keyword or like code from another language.

Default: OFF, info.

**Wrong**

```pascal
function Area(AWidth, AHeight: Integer): Integer;
var
  result_value: Integer;
begin
  result_value := AWidth * AHeight;
  Result := result_value;
end;
```

**Right**

```pascal
function Area(AWidth, AHeight: Integer): Integer;
var
  ResultValue: Integer;
begin
  ResultValue := AWidth * AHeight;
  Result := ResultValue;
end;
```

## method-pascalcase

Method/routine name casing

Delphi routine names are written in PascalCase. Another style looks like code from a different library and is harder to search for.

Default: OFF, info.

**Wrong**

```pascal
function calc_total(ANet, ATax: Integer): Integer;
begin
  Result := ANet + ATax;
end;
```

**Right**

```pascal
function CalcTotal(ANet, ATax: Integer): Integer;
begin
  Result := ANet + ATax;
end;
```

## param-name-prefix

Parameter name must carry one of the accepted prefixes (default p, A); a field-prefixed (F) parameter is always reported; Value, Source and Owner are exempt (param\_exempt)

Without a prefix a parameter looks like a local variable or a field, and inside a method a property of the same name is easily hidden.

Default: OFF, info.

**Wrong**

```pascal
function Total(net, tax: Integer): Integer;
begin
  Result := net + tax;
end;
```

**Right**

```pascal
function Total(ANet, ATax: Integer): Integer;
begin
  Result := ANet + ATax;
end;
```

## property-accessor-name

Property accessor is not named F\<Prop> / Get\<Prop> / Set\<Prop> -- the convention makes accessors findable

A getter with the usual name is found at once. Another name makes the reader search for what the property reads.

Default: OFF, info.

**Wrong**

```pascal
type
  TItem = class
  private
    FCaption: string;
    function ReadTheCaption: string;
  public
    constructor Create(const ACaption: string);
    property Caption: string read ReadTheCaption;
  end;

constructor TItem.Create(const ACaption: string);
begin
  inherited Create;
  FCaption := ACaption;
end;

function TItem.ReadTheCaption: string;
begin
  Result := '[' + FCaption + ']';
end;
```

**Right**

```pascal
type
  TItem = class
  private
    FCaption: string;
    function GetCaption: string;
  public
    constructor Create(const ACaption: string);
    property Caption: string read GetCaption;
  end;

constructor TItem.Create(const ACaption: string);
begin
  inherited Create;
  FCaption := ACaption;
end;

function TItem.GetCaption: string;
begin
  Result := '[' + FCaption + ']';
end;
```

## reserved-word-casing

Reserved words must be lowercase

Delphi writes reserved words in lower case. Other spellings make a unit look like two authors wrote it and disturb text searches.

Default: OFF, info.

**Wrong**

```pascal
function IsEven(AValue: Integer): Boolean;
Begin
  Result := AValue mod 2 = 0;
End;
```

**Right**

```pascal
function IsEven(AValue: Integer): Boolean;
begin
  Result := AValue mod 2 = 0;
end;
```

## type-name-prefix

Type name must carry the configured prefix

Delphi types start with T, interfaces with I, exceptions with E. Without the prefix a type reads like a variable. A name that comes from a C header stays as it is: `RM_PROCESS_INFO`, `tagPOINT`, and `jpeg_source_mgr` in a unit that declares `cdecl`, `stdcall` or `external` routines.

Default: OFF, info.

**Wrong**

```pascal
type
  Customer = class
  end;
```

**Right**

```pascal
type
  TCustomer = class
  end;
```

## type-name-suffix

Naming: an attribute class should end in Attribute (it is then written \[Name] in an attribute list); a class or record helper should end in Helper.

An attribute is written without the suffix, as in [Name], so its class name should end in Attribute.

Default: OFF, info.

**Wrong**

```pascal
type
  TTableName = class(TCustomAttribute)
  end;
```

**Right**

```pascal
type
  TableNameAttribute = class(TCustomAttribute)
  end;
```

## unit-name-matches-file

Unit name must equal the file base name

The compiler looks for a unit by its file name. After a copy of the file the name inside must change too.

Default: ON, info.

**Wrong**

```pascal
unit Shop.OldPrices;

interface

function Total(ACount: Integer): Integer;

implementation

function Total(ACount: Integer): Integer;
begin
  Result := ACount * 3;
end;

end.
```

**Right**

```pascal
unit Shop.Prices;

interface

function Total(ACount: Integer): Integer;

implementation

function Total(ACount: Integer): Integer;
begin
  Result := ACount * 3;
end;

end.
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
