# Rule examples: structure

All groups: [Rule examples](Rule-Examples).

## case-without-else

A case statement over literal labels (numbers, strings, chars, ranges) with no else branch: an unexpected value is silently ignored. Case statements over enum identifiers are exhaustive-enum-case's domain. Policy rule, expect false positives

A new tax code arrives, and the function returns 0 for it without a word. With an else the first test shows it.

Default: OFF, hint. The code uses `System.SysUtils`.

**Wrong**

```pascal
function TaxPercent(ACode: Char): Integer;
begin
  case ACode of
    'N': Exit(9);
    'R': Exit(5);
  end;
  Result := 0;
end;
```

**Right**

```pascal
type
  ETaxError = class(Exception);

function TaxPercent(ACode: Char): Integer;
begin
  case ACode of
    'N': Result := 9;
    'R': Result := 5;
  else
    raise ETaxError.CreateFmt('Unknown tax code %s', [ACode]);
  end;
end;
```

## consecutive-declaration-section

A var / const / type section, or a visibility section of a class, directly after one of the same kind and keyword (var vs threadvar, const vs resourcestring and private vs strict private never pair; a comment or a directive between keeps them apart). Merge them

The second var says nothing new. A reader stops and looks for the difference between the two lists.

Default: ON, hint.

**Wrong**

```pascal
function Average(AFirst, ASecond: Double): Double;
var
  Sum: Double;
var
  Count: Integer;
begin
  Sum := AFirst + ASecond;
  Count := 2;
  Result := Sum / Count;
end;
```

**Right**

```pascal
function Average(AFirst, ASecond: Double): Double;
var
  Sum: Double;
  Count: Integer;
begin
  Sum := AFirst + ASecond;
  Count := 2;
  Result := Sum / Count;
end;
```

## db-component-on-form

A database access component (connection, query, table, stored procedure) sits on a form instead of a data module

The query lives and dies with this window. The next window needs the same data and gets a copy of the query, and a test of the data needs a window.

Default: OFF, hint.

**Wrong**

```pascal
unit OrderForms;

interface

uses
  System.Classes, Vcl.Forms, FireDAC.Comp.Client;

type
  TOrderForm = class(TForm)
    Orders: TFDQuery;
  public
    procedure OpenOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OpenOrders;
begin
  Orders.Open;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  object Orders: TFDQuery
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
  object Orders: TFDQuery
  end
end
```

## default-parameter

Parameter with a default value

The caller does not see that there is a choice, and a new default changes all old calls without a message. Two routines with clear names have no hidden value.

Default: OFF, hint.

**Wrong**

```pascal
procedure PrintPage(ANumber: Integer; ACopies: Integer = 1);
begin
  Writeln(ANumber, ' x ', ACopies);
end;
```

**Right**

```pascal
procedure PrintCopies(ANumber, ACopies: Integer);
begin
  Writeln(ANumber, ' x ', ACopies);
end;

procedure PrintPage(ANumber: Integer);
begin
  PrintCopies(ANumber, 1);
end;
```

## dfm-default-component-name

A component that code refers to still has the name the designer gave it (Button1, Label7) -- the code does not say what it is

What does Button1 do? The reader has to open the form to find out, and in a form with twelve buttons the wrong one is changed.

Default: ON, hint.

**Wrong**

```pascal
unit EditForms;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TEditForm = class(TForm)
    Button1: TButton;
  public
    procedure LockForm;
  end;

implementation

{$R *.dfm}

procedure TEditForm.LockForm;
begin
  Button1.Enabled := False;
end;

end.
```

```dfm
object EditForm: TEditForm
  object Button1: TButton
    Caption = 'Save'
  end
end
```

**Right**

```pascal
unit EditForms;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TEditForm = class(TForm)
    SaveButton: TButton;
  public
    procedure LockForm;
  end;

implementation

{$R *.dfm}

procedure TEditForm.LockForm;
begin
  SaveButton.Enabled := False;
end;

end.
```

```dfm
object EditForm: TEditForm
  object SaveButton: TButton
    Caption = 'Save'
  end
end
```

## dfm-god-handler

One event handler is wired to many events of a form (a hidden dispatcher) -- split it per event or per control

One routine for everything has to find out first who called it. Each new button makes the chain of ifs longer. A routine for each button is named after what it does. Checked with this lint configuration: `{"thresholds": {"dfm-god-handler": 3}}`.

Default: OFF, hint.

**Wrong**

```dfm
object MainForm: TMainForm
  OnShow = HandleAll
  object SaveButton: TButton
    Caption = 'Save'
    OnClick = HandleAll
  end
  object NameEdit: TEdit
    OnChange = HandleAll
    OnExit = HandleAll
  end
end
```

**Right**

```dfm
object MainForm: TMainForm
  OnShow = LoadCustomer
  object SaveButton: TButton
    Caption = 'Save'
    OnClick = SaveCustomer
  end
  object NameEdit: TEdit
    OnChange = MarkAsChanged
    OnExit = CheckName
  end
end
```

## dfm-input-control-on-form-root

An input control (edit, memo, combo box, list box, check box, radio button, date picker, DevExpress editor) sits directly on a form instead of a panel or group box

When the window grows, or a second group of fields is added, every control has to be moved by itself. On a panel they move together.

Default: OFF, hint.

**Wrong**

```dfm
object CustomerForm: TCustomerForm
  object NameEdit: TDBEdit
    DataField = 'NAME'
    DataSource = CustomerSource
  end
end
```

**Right**

```dfm
object CustomerForm: TCustomerForm
  object InputPanel: TPanel
    Align = alTop
    object NameEdit: TDBEdit
      DataField = 'NAME'
      DataSource = CustomerSource
    end
  end
end
```

## dpr-declares-routine

A routine is declared in the program file; move it to a unit.

No other program and no unit test can use a routine that stands in the program file. In a unit it can be shared and tested, and the program file only starts the program.

Default: ON, hint.

**Wrong**

```pascal
program Totals;

{$APPTYPE CONSOLE}

function WithTax(APrice: Integer): Integer;
begin
  Result := APrice + APrice div 5;
end;

begin
  Writeln(WithTax(5));
end.
```

**Right**

```pascal
unit Taxes;

interface

function WithTax(APrice: Integer): Integer;

implementation

function WithTax(APrice: Integer): Integer;
begin
  Result := APrice + APrice div 5;
end;

end.
```

```pascal
program Totals;

{$APPTYPE CONSOLE}

uses
  Taxes in 'Taxes.pas';

begin
  Writeln(WithTax(5));
end.
```

## duplicate-unit-on-search-path

Two files with the same unit name are on the search path -- the compiler may pick the wrong one

Both folders hold a Shapes.pas, and the first folder wins. Another developer has the folders in another order and compiles another program. Keep one copy of the file.

Default: ON, warning.

**Wrong**

```text
Search path:  Lib;LibOld
Lib\Shapes.pas
LibOld\Shapes.pas
```

**Right**

```text
Search path:  Lib
Lib\Shapes.pas
```

## empty-argument-list

Empty argument list (): Pascal style calls a routine without arguments without parentheses. The fix drops them only for inherited calls and constructor calls; elsewhere a function returning a procedural value can change meaning without them.

Pascal calls a routine without parameters by its name. The brackets come from other languages and say nothing here.

Default: OFF, hint. The code uses `System.Classes`.

**Wrong**

```pascal
procedure ResetNames(ANames: TStrings);
begin
  ANames.Clear();
end;
```

**Right**

```pascal
procedure ResetNames(ANames: TStrings);
begin
  ANames.Clear;
end;
```

## empty-block-comment

Empty block comment ({ } or (\* \*)) -- delete it or write the comment (Sonar S4663).

Somebody wanted to write something and did not. The reader stops and finds nothing.

Default: OFF, hint.

**Wrong**

```pascal
procedure PrintTotal(ATotal: Integer);
begin
  { }
  Writeln('Total: ', ATotal);
end;
```

**Right**

```pascal
procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;
```

## empty-declaration-section

An empty visibility section (no comment after it), an empty class-level var / class var section, or a unit that declares nothing and has no initialization. Delete it

Empty headings are left over from the template of the IDE. The reader looks for something that is not there.

Default: ON, hint.

**Wrong**

```pascal
type
  TCounter = class
  private
  protected
  public
    function Next(AValue: Integer): Integer;
  end;

function TCounter.Next(AValue: Integer): Integer;
begin
  Result := AValue + 1;
end;
```

**Right**

```pascal
type
  TCounter = class
  public
    function Next(AValue: Integer): Integer;
  end;

function TCounter.Next(AValue: Integer): Integer;
begin
  Result := AValue + 1;
end;
```

## explicit-default-property-reference

X.Items\[I] names a default array property explicitly -- X\[I] is the same access

Items is the default property, so the short form does the same and is the one that everybody writes.

Default: ON, hint.

**Wrong**

```pascal
type
  TNames = class
  strict private
    function GetItem(AIndex: Integer): string;
  public
    property Items[AIndex: Integer]: string read GetItem; default;
  end;

function TNames.GetItem(AIndex: Integer): string;
begin
  Result := 'Name' + Char(Ord('0') + AIndex);
end;

function FirstName(ANames: TNames): string;
begin
  Result := ANames.Items[0];
end;
```

**Right**

```pascal
type
  TNames = class
  strict private
    function GetItem(AIndex: Integer): string;
  public
    property Items[AIndex: Integer]: string read GetItem; default;
  end;

function TNames.GetItem(AIndex: Integer): string;
begin
  Result := 'Name' + Char(Ord('0') + AIndex);
end;

function FirstName(ANames: TNames): string;
begin
  Result := ANames[0];
end;
```

## explicit-tobject-inheritance

class(TObject): every class already descends from TObject; write class.

Every class descends from TObject. The word in brackets says nothing, and a reader looks twice whether there is a special ancestor.

Default: ON, hint.

**Wrong**

```pascal
type
  TCounter = class(TObject)
  strict private
    FValue: Integer;
  public
    property Value: Integer read FValue write FValue;
  end;
```

**Right**

```pascal
type
  TCounter = class
  strict private
    FValue: Integer;
  public
    property Value: Integer read FValue write FValue;
  end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
