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

Default: OFF, hint.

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

Default: OFF, hint.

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

When the window grows, or a second group of fields is added, every control has to be moved by itself. On a panel they move together. The rule is a question of style and off by default.

Default: OFF, hint.

**Wrong**

```pascal
unit CustomerForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TCustomerForm = class(TForm)
    NameEdit: TEdit;
  public
    function CustomerName: string;
  end;

implementation

{$R *.dfm}

function TCustomerForm.CustomerName: string;
begin
  Result := NameEdit.Text;
end;

end.
```

```dfm
object CustomerForm: TCustomerForm
  object NameEdit: TEdit
    Left = 8
    Top = 8
  end
end
```

**Right**

```pascal
unit CustomerForms;

interface

uses
  Vcl.ExtCtrls, Vcl.Forms, Vcl.StdCtrls;

type
  TCustomerForm = class(TForm)
    InputPanel: TPanel;
    NameEdit: TEdit;
  public
    function CustomerName: string;
  end;

implementation

{$R *.dfm}

function TCustomerForm.CustomerName: string;
begin
  Result := NameEdit.Text;
end;

end.
```

```dfm
object CustomerForm: TCustomerForm
  object InputPanel: TPanel
    Align = alTop
    object NameEdit: TEdit
      Left = 8
      Top = 8
    end
  end
end
```

## dpr-declares-routine

A routine is declared in the program file; move it to a unit.

No other program and no unit test can use a routine that stands in the program file. In a unit it can be shared and tested, and the program file only starts the program. A console program is not reported: a small tool is its routines.

Default: OFF, hint.

**Wrong**

```pascal
program Totals;

uses
  System.SysUtils, Vcl.Dialogs;

function WithTax(APrice: Integer): Integer;
begin
  Result := APrice + APrice div 5;
end;

begin
  ShowMessage(IntToStr(WithTax(5)));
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

uses
  System.SysUtils, Vcl.Dialogs,
  Taxes in 'Taxes.pas';

begin
  ShowMessage(IntToStr(WithTax(5)));
end.
```

## duplicate-unit-on-search-path

Two files with the same unit name are on the search path -- the compiler may pick the wrong one

Both folders hold a Shapes.pas, and the first folder wins. Another developer has the folders in another order and compiles another program. Keep one copy of the file.

Default: OFF, warning.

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

Default: OFF, hint.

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

Default: OFF, hint.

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

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## explicit-tobject-inheritance

class(TObject): every class already descends from TObject; write class.

Every class descends from TObject. The word in brackets says nothing, and a reader looks twice whether there is a special ancestor.

Default: OFF, hint.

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

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## foreign-form-control-access

Code reaches a control of another unit's form through its global variable (Form2.Edit1) -- the units are coupled to the form layout

The caller depends on the layout of the other form. Renaming or replacing the control breaks code in another unit.

Default: ON, hint.

**Wrong**

```pascal
program Demo;

uses
  Vcl.Forms,
  Options in 'Options.pas' {FormOptions},
  Caller in 'Caller.pas';

begin
  Application.CreateForm(TFormOptions, FormOptions);
  Show;
  Application.Run;
end.
```

```pascal
unit Caller;

interface

procedure Show;

implementation

uses
  Options;

procedure Show;
begin
  FormOptions.edtName.Text := 'Ann';
  FormOptions.Show;
end;

end.
```

```pascal
unit Options;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFormOptions = class(TForm)
    edtName: TEdit;
  public
    procedure SetUserName(const AName: string);
  end;

var
  FormOptions: TFormOptions;

implementation

{$R *.dfm}

procedure TFormOptions.SetUserName(const AName: string);
begin
  edtName.Text := AName;
end;

end.
```

```dfm
object FormOptions: TFormOptions
  ClientHeight = 100
  ClientWidth = 200
  object edtName: TEdit
  end
end
```

**Right**

```pascal
program Demo;

uses
  Vcl.Forms,
  Options in 'Options.pas' {FormOptions},
  Caller in 'Caller.pas';

begin
  Application.CreateForm(TFormOptions, FormOptions);
  Show;
  Application.Run;
end.
```

```pascal
unit Caller;

interface

procedure Show;

implementation

uses
  Options;

procedure Show;
begin
  FormOptions.SetUserName('Ann');
  FormOptions.Show;
end;

end.
```

```pascal
unit Options;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFormOptions = class(TForm)
    edtName: TEdit;
  public
    procedure SetUserName(const AName: string);
  end;

var
  FormOptions: TFormOptions;

implementation

{$R *.dfm}

procedure TFormOptions.SetUserName(const AName: string);
begin
  edtName.Text := AName;
end;

end.
```

```dfm
object FormOptions: TFormOptions
  ClientHeight = 100
  ClientWidth = 200
  object edtName: TEdit
  end
end
```

## function-body-omits-result-type

The head of a function body leaves the result type out: it stands in the declaration only

The compiler accepts the short head. The reader of the body has to go up to the declaration to learn what comes back, and a search for `: Currency` does not find this function.

Default: OFF, hint.

**Wrong**

```pascal
type
  TInvoice = class
  private
    FNet: Currency;
  public
    function Total(ARate: Integer): Currency;
    property Net: Currency read FNet write FNet;
  end;

function TInvoice.Total;
begin
  Result := FNet + FNet * ARate / 100;
end;
```

**Right**

```pascal
type
  TInvoice = class
  private
    FNet: Currency;
  public
    function Total(ARate: Integer): Currency;
    property Net: Currency read FNet write FNet;
  end;

function TInvoice.Total(ARate: Integer): Currency;
begin
  Result := FNet + FNet * ARate / 100;
end;
```

## goto-statement

goto statement is generally considered harmful

A jump leaves the reader to search for the label and to work out which statements were skipped. Loops and Exit say the same directly.

Default: OFF, warning.

**Wrong**

```pascal
function FirstNegative(const AValues: array of Integer): Integer;
label
  Found;
var
  I: Integer;
begin
  for I := 0 to High(AValues) do
    if AValues[I] < 0 then
      goto Found;
  Exit(-1);
Found:
  Result := I;
end;
```

**Right**

```pascal
function FirstNegative(const AValues: array of Integer): Integer;
var
  I: Integer;
begin
  for I := 0 to High(AValues) do
    if AValues[I] < 0 then
      Exit(I);
  Result := -1;
end;
```

**Delphi 5**

Exit with a value came with Delphi 2009. In older versions write `Result := ...; Exit;`.

## grouped-declaration

Several names are declared in one declaration (A, B: T); declare each name on its own line.

One line per name keeps changes small in version control and leaves room for a comment on each.

Default: OFF, hint.

**Wrong**

```pascal
procedure Swap(var ALeft, ARight: Integer);
var
  First, Second: Integer;
begin
  First := ALeft;
  Second := ARight;
  ALeft := Second;
  ARight := First;
end;
```

**Right**

```pascal
procedure Swap(var ALeft: Integer;
  var ARight: Integer);
var
  First: Integer;
  Second: Integer;
begin
  First := ALeft;
  Second := ARight;
  ALeft := Second;
  ARight := First;
end;
```

## implicit-package-import

Package unit uses a project unit that is not in contains or a required package (W1033)

The compiler takes a unit that the package does not list into it silently. Two packages that do the same cannot be loaded together.

Default: ON, warning.

**Wrong**

```pascal
package Ex_implicit_package_import;

requires
  rtl;

contains
  Invoices in 'Invoices.pas';

end.
```

```pascal
unit Invoices;

interface

implementation

uses
  Totals;

end.
```

```pascal
unit Totals;

interface

implementation

end.
```

**Right**

```pascal
package Ex_implicit_package_import;

requires
  rtl;

contains
  Invoices in 'Invoices.pas',
  Totals in 'Totals.pas';

end.
```

```pascal
unit Invoices;

interface

implementation

uses
  Totals;

end.
```

```pascal
unit Totals;

interface

implementation

end.
```

## inline-declaration-explicit-type

Inline declaration without a written type (var X := ..., for var I := ..., for var S in ..., const C = ...): the type is inferred from the initializer -- write it (var X: Integer := 5) where the code style asks for explicit types.

The reader has to look up what the function returns to know the type, and a change there silently changes this code.

Default: OFF, hint.

**Wrong**

```pascal
procedure Show(const AText: string);
begin
  var Count := Length(AText);
  Writeln(Count);
end;
```

**Right**

```pascal
procedure Show(const AText: string);
begin
  var Count: Integer := Length(AText);
  Writeln(Count);
end;
```

**Delphi 5**

Inline declarations came with Delphi 10.3; declare the variable in the var block.

## interface-without-guid

Interface declared without a GUID -- Supports / QueryInterface / 'as' cannot ask for it; add \['{...}'] (Ctrl+Shift+G in the IDE).

Supports and the as operator need the GUID. Without it they cannot ask an object for this interface.

Default: ON, hint.

**Wrong**

```pascal
type
  IPrintable = interface
    procedure Print;
  end;
```

**Right**

```pascal
type
  IPrintable = interface
    ['{3F7A1B62-8C4D-4E29-B5A0-91D6C2E8F043}']
    procedure Print;
  end;
```

## line-too-long

Line longer than 1020 characters -- dcc64 compiles it only at some file offsets (F2069)

Beyond 1023 characters the compiler stops with F2069, depending on where in the file the line happens to be. The same code then compiles one day and not the next.

Default: ON, warning.

**Wrong**

```text
  SQL := 'SELECT id, name, street, city, country, phone, mail ... (more than 1020 characters on one line)';
```

**Right**

```text
  SQL := 'SELECT id, name, street, city, country, phone, mail' +
    ' FROM customers' +
    ' WHERE active = 1';
```

## local-hides-unit-level-name

Local variable or parameter hides a variable, a constant or a function without parameters of the unit or of a used unit

The local Margin hides the constant. The author meant the constant of the unit in the last line; the compiler takes the local one, and the text stands in the wrong place.

Default: OFF, hint.

**Wrong**

```pascal
unit PageLayout;

interface

const
  Margin = 20;

function TextWidth(APageWidth: Integer; AWide: Boolean): Integer;

implementation

function TextWidth(APageWidth: Integer; AWide: Boolean): Integer;
var
  Margin: Integer;
begin
  Margin := if AWide then 5 else 10;
  Result := APageWidth - 2 * Margin;
end;

end.
```

**Right**

```pascal
unit PageLayout;

interface

const
  Margin = 20;

function TextWidth(APageWidth: Integer; AWide: Boolean): Integer;

implementation

function TextWidth(APageWidth: Integer; AWide: Boolean): Integer;
var
  Indent: Integer;
begin
  Indent := if AWide then 5 else 10;
  Result := APageWidth - 2 * (Margin + Indent);
end;

end.
```

**Delphi 5**

The if expression came with Delphi 13. Before it, write `if AWide then Indent := 5 else Indent := 10;`.

## local-shadows-field

Local variable or parameter has the same name as a field of the class -- it hides the field and invites mistakes

Inside the method the name means the local variable. The field keeps its old value, and the assignment looks as if it had set it.

Default: OFF, info.

**Wrong**

```pascal
type
  TAccount = class
  private
    Balance: Integer;
  public
    procedure Add(AAmount: Integer);
  end;

procedure TAccount.Add(AAmount: Integer);
var
  Balance: Integer;
begin
  Balance := AAmount;
  Writeln(Balance);
end;
```

**Right**

```pascal
type
  TAccount = class
  private
    FBalance: Integer;
  public
    procedure Add(AAmount: Integer);
  end;

procedure TAccount.Add(AAmount: Integer);
begin
  Inc(FBalance, AAmount);
  Writeln(FBalance);
end;
```

## method-order

Method bodies are not in the order of the class declaration

Bodies in another order than the declarations make every search a scroll through the unit.

Default: OFF, hint.

**Wrong**

```pascal
type
  TDoor = class
  public
    procedure Open;
    procedure Close;
  end;

procedure TDoor.Close;
begin
  Writeln('close');
end;

procedure TDoor.Open;
begin
  Writeln('open');
end;
```

**Right**

```pascal
type
  TDoor = class
  public
    procedure Open;
    procedure Close;
  end;

procedure TDoor.Open;
begin
  Writeln('open');
end;

procedure TDoor.Close;
begin
  Writeln('close');
end;
```

## mixed-case-hex

Hex literal mixes upper- and lower-case digits -- pick one case so the value reads consistently.

Mixed case makes a long hex value harder to compare with a documentation or another constant.

Default: ON, hint.

**Wrong**

```pascal
const
  COLOR_MASK = $00fFAa00;
```

**Right**

```pascal
const
  COLOR_MASK = $00FFAA00;
```

## multiple-statements-per-line

Two or more statements share one source line

The second statement is easy to miss, and the debugger cannot stop on it alone.

Default: OFF, hint.

**Wrong**

```pascal
procedure Reset(var ACount, ASum: Integer);
begin
  ACount := 0; ASum := 0;
end;
```

**Right**

```pascal
procedure Reset(var ACount, ASum: Integer);
begin
  ACount := 0;
  ASum := 0;
end;
```

## nested-with

Nested with statement (scope highly ambiguous)

Two with blocks make it impossible to see which object a name belongs to. A new property in either class silently changes the meaning.

Default: ON, warning.

**Wrong**

```pascal
type
  TSize = class
  public
    Width: Integer;
  end;
  TBox = class
  public
    Size: TSize;
    Count: Integer;
  end;

procedure Reset(ABox: TBox);
begin
  with ABox do
    with Size do
    begin
      Width := 0;
      Count := 0;
    end;
end;
```

**Right**

```pascal
type
  TSize = class
  public
    Width: Integer;
  end;
  TBox = class
  public
    Size: TSize;
    Count: Integer;
  end;

procedure Reset(ABox: TBox);
begin
  ABox.Size.Width := 0;
  ABox.Count := 0;
end;
```

## own-class-member-count

A class has more than 60 members

A sample of a rule of your own (a query on the index). A class with this many members does several jobs, and every change to one of them can break the others. Set the number your team wants in the query.

Default: OFF, info.

**Wrong**

```pascal
type
  TOrderManager = class
  private
    FConnection: TOrderConnection;
    FPrinter: TOrderPrinter;
  public
    procedure Load;
    procedure Save;
    procedure Print;
    procedure SendMail;
    procedure CalculateTax;
    // ... more than sixty fields, methods and properties
  end;
```

**Right**

```pascal
type
  TOrderStore = class
  public
    procedure Load;
    procedure Save;
  end;

  TOrderReport = class
  public
    procedure Print;
    procedure SendMail;
  end;
```

## own-form-uses-data-layer

A form unit uses a unit of the data layer

A sample of a rule of your own (a query on the index). A form that talks to the unit `Data\OrderQueries.pas` itself can not be tested without a database, and a change of the tables reaches the screens. Put the folder of your data layer into the query.

Default: OFF, warning.

**Wrong**

```pascal
unit OrderForm;

interface

uses
  Vcl.Forms, OrderQueries;

type
  TOrderForm = class(TForm)
    procedure FormShow(ASender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.FormShow(ASender: TObject);
begin
  Caption := OrderQueries.OpenOrderCount.ToString;
end;

end.
```

**Right**

```pascal
unit OrderForm;

interface

uses
  Vcl.Forms, OrderService;

type
  TOrderForm = class(TForm)
    procedure FormShow(ASender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.FormShow(ASender: TObject);
begin
  Caption := OrderService.OpenOrderCount.ToString;
end;

end.
```

## own-query-outside-datamodule

A query component lies on a form, not on a data module

A sample of a rule of your own (a query on the index). A query on a form lives as long as the form, and the next form gets a copy of it; a change of the table then has to be made in every copy. Add your own dataset classes to the query.

Default: OFF, info.

**Wrong**

```pascal
unit OrderEntry;

interface

uses
  Vcl.Forms, FireDAC.Comp.Client;

type
  TOrderForm = class(TForm)
    OrderQuery: TFDQuery;
    procedure ShowOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderForm.ShowOrders;
begin
  OrderQuery.Open;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  object OrderQuery: TFDQuery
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
  TOrderData = class(TDataModule)
    OrderQuery: TFDQuery;
    procedure ShowOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderData.ShowOrders;
begin
  OrderQuery.Open;
end;

end.
```

```dfm
object OrderDataModule: TOrderData
  object OrderQuery: TFDQuery
  end
end
```

## own-sql-names-table

SQL text in the code names a table of the list

A sample of a rule of your own (a query on the index). Only the server may read the table `AUDIT_LOG`; a program that asks for it stops with an access error at the customer, not on the machine of the developer. List your own tables in the query.

Default: OFF, warning.

**Wrong**

```pascal
function LastChangeQuery: string;
begin
  Result := 'SELECT MAX(CHANGED_AT) FROM AUDIT_LOG';
end;
```

**Right**

```pascal
function LastChangeQuery: string;
begin
  Result := 'SELECT CHANGED_AT FROM LAST_CHANGE';
end;
```

## public-field

Public field on a class breaks encapsulation -- a read-only property already fronts it; keep the field private behind that property.

Every caller can change the field, and the property that fronts it protects nothing.

Default: OFF, info.

**Wrong**

```pascal
type
  TAccount = class
  public
    FBalance: Integer;
    property Balance: Integer read FBalance;
  end;
```

**Right**

```pascal
type
  TAccount = class
  private
    FBalance: Integer;
  public
    procedure Deposit(AAmount: Integer);
    property Balance: Integer read FBalance;
  end;

procedure TAccount.Deposit(AAmount: Integer);
begin
  Inc(FBalance, AAmount);
end;
```

## sql-select-star

SELECT \* returns whatever columns the table has today -- name the columns you need.

SELECT * returns whatever the table has today. A new or renamed column changes what the program receives.

Default: OFF, info. The code uses `FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB`.

**Wrong**

```pascal
procedure OpenCustomers(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT * FROM CUSTOMER';
  AQuery.Open;
end;
```

**Right**

```pascal
procedure OpenCustomers(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT ID, NAME, CITY FROM CUSTOMER';
  AQuery.Open;
end;
```

## superfluous-semicolon

A ';' that forms an empty statement: after another ';', after a statement that already ends in ';', or right after begin / try / repeat / except / finally / else / initialization. The empty body of if / for / while / with is left to empty-conditional / empty-loop-body

A second semicolon is an empty statement. It is usually the rest of a line that was removed.

Default: ON, hint.

**Wrong**

```pascal
procedure Reset(var ACount, ATotal: Integer);
begin
  ACount := 0;;
  ATotal := 0;
end;
```

**Right**

```pascal
procedure Reset(var ACount, ATotal: Integer);
begin
  ACount := 0;
  ATotal := 0;
end;
```

## tab-character

A source line holds a TAB character: one finding per line, at the first TAB. tab\_width (thresholds."tab-character.tab-width", default 8) sets the stops the fix expands to

A TAB is shown with a different width in every editor, and the indentation then looks wrong.

Default: OFF, hint.

**Wrong**

```pascal
procedure Reset(var ACount: Integer);
begin
	ACount := 0;
end;
```

**Right**

```pascal
procedure Reset(var ACount: Integer);
begin
  ACount := 0;
end;
```

## trailing-whitespace

A source line ends in a space or a TAB. The content lines of a '''multi-line string are data and are not reported

Blanks at the end of a line are invisible and show up as changes in every comparison of two versions.

Default: OFF, hint.

**Wrong**

```pascal
procedure Reset(var ACount: Integer);
begin   
  ACount := 0;
end;
```

**Right**

```pascal
procedure Reset(var ACount: Integer);
begin
  ACount := 0;
end;
```

## type-alias-not-distinct

A plain alias of a named integer or string type (TPlanID = TSystID): the two are interchangeable, so ids of two kinds mix. Write = type X for a distinct type

A plain alias is the same type. A plan number can be passed where a system number is meant, without any message.

Default: OFF, hint.

**Wrong**

```pascal
type
  TSystemId = Int64;
  TPlanId = TSystemId;
```

**Right**

```pascal
type
  TSystemId = Int64;
  TPlanId = type TSystemId;
```

## unit-missing-from-uses

An identifier no declaration in scope explains but that a unit the file does not use declares in its interface -- names the unit and the uses clause to add it to (interface when the name is used there, else implementation; cycle-checked)

The compiler only says "Undeclared identifier: 'Total'". The rule also names the unit that declares it.

Default: ON, warning.

**Wrong**

```pascal
unit Shop.Orders;

interface

procedure PrintOrder(ACount: Integer);

implementation

procedure PrintOrder(ACount: Integer);
begin
  Writeln(Total(ACount));
end;

end.
```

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

**Right**

```pascal
unit Shop.Orders;

interface

procedure PrintOrder(ACount: Integer);

implementation

uses
  Shop.Prices;

procedure PrintOrder(ACount: Integer);
begin
  Writeln(Total(ACount));
end;

end.
```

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

## uses-not-alphabetical

A unit's uses clause not in alphabetical order inside one group (a comment, a directive or a blank line starts a new group, and so does a change of namespace root: Winapi / System / Vcl / own units are never compared; programs, libraries and packages are not checked; silent when the index shows two units it would swap declare one name or a helper for one type). Reported only in a unit whose same-group pairs are already at least threshold % in order (a slip in a sorted unit); threshold 0 reports every unsorted group. Style policy, OFF by default; the fix is risky (the last unit wins a name clash, and the order is the initialization order) and manual-only

In a sorted list you see at once whether a unit is there, and two people who add a unit rarely change the same line. A question of style: the rule is off by default and speaks only where most of the list is sorted already. Checked with this lint configuration: `{"thresholds": {"uses-not-alphabetical": 50}}`.

Default: OFF, hint.

**Wrong**

```pascal
unit Shop.Report;

interface

function ReportText: string;

implementation

uses
  Shop.Customers,
  Shop.Prices,
  Shop.Orders;

function ReportText: string;
begin
  Result := CustomerText + OrderText + PriceText;
end;

end.
```

```pascal
unit Shop.Customers;

interface

function CustomerText: string;

implementation

function CustomerText: string;
begin
  Result := 'customer ';
end;

end.
```

```pascal
unit Shop.Orders;

interface

function OrderText: string;

implementation

function OrderText: string;
begin
  Result := 'order ';
end;

end.
```

```pascal
unit Shop.Prices;

interface

function PriceText: string;

implementation

function PriceText: string;
begin
  Result := 'price';
end;

end.
```

**Right**

```pascal
unit Shop.Report;

interface

function ReportText: string;

implementation

uses
  Shop.Customers,
  Shop.Orders,
  Shop.Prices;

function ReportText: string;
begin
  Result := CustomerText + OrderText + PriceText;
end;

end.
```

```pascal
unit Shop.Customers;

interface

function CustomerText: string;

implementation

function CustomerText: string;
begin
  Result := 'customer ';
end;

end.
```

```pascal
unit Shop.Orders;

interface

function OrderText: string;

implementation

function OrderText: string;
begin
  Result := 'order ';
end;

end.
```

```pascal
unit Shop.Prices;

interface

function PriceText: string;

implementation

function PriceText: string;
begin
  Result := 'price';
end;

end.
```

## with-multiple-items

'with A, B do' lists multiple objects -- name resolution is highly ambiguous; use explicit qualified access.

With two targets nobody can tell which object a name belongs to, and a new field in one class silently changes the meaning.

Default: OFF, warning.

**Wrong**

```pascal
type
  TSize = class
    Width: Integer;
  end;

  TColor = class
    Value: Integer;
  end;

procedure Init(ASize: TSize; AColor: TColor);
begin
  with ASize, AColor do
  begin
    Width := 10;
    Value := 1;
  end;
end;
```

**Right**

```pascal
type
  TSize = class
    Width: Integer;
  end;

  TColor = class
    Value: Integer;
  end;

procedure Init(ASize: TSize; AColor: TColor);
begin
  ASize.Width := 10;
  AColor.Value := 1;
end;
```

## with-statement

'with' statement makes symbol scope ambiguous

In a with block a name can come from the target or from outside, and the reader cannot see which.

Default: OFF, info.

**Wrong**

```pascal
type
  TBox = class
    Width: Integer;
    Height: Integer;
  end;

procedure Init(ABox: TBox);
begin
  with ABox do
  begin
    Width := 10;
    Height := 20;
  end;
end;
```

**Right**

```pascal
type
  TBox = class
    Width: Integer;
    Height: Integer;
  end;

procedure Init(ABox: TBox);
begin
  ABox.Width := 10;
  ABox.Height := 20;
end;
```

## write-only-property

Property has a write accessor but no read accessor

A value that can be set but not read surprises the caller, who cannot check or copy it.

Default: OFF, hint.

**Wrong**

```pascal
type
  TItem = class
  private
    FName: string;
  public
    property Name: string write FName;
  end;
```

**Right**

```pascal
type
  TItem = class
  private
    FName: string;
  public
    property Name: string read FName write FName;
  end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
