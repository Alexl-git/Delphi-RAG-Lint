# Rule examples: project wide

All groups: [Rule examples](Rule-Examples).

## ancestor-not-in-project

A form / frame / data module inherits from a class declared in no unit of the project and not in the platform library -- the project compiles only where that unit happens to be on the search path; add the unit to the .dproj / .dpr

The program compiles on your machine, because the unit lies in some folder of your search path. On the next machine, and on the build server, it does not. Add the unit to the project.

Default: ON, error.

**Wrong**

```pascal
unit OrderForms;

interface

uses
  BaseForms;

type
  TOrderForm = class(TBaseForm)
  end;

implementation

end.
```

**Right**

```pascal
unit BaseForms;

interface

uses
  Vcl.Forms;

type
  TBaseForm = class(TForm)
  end;

implementation

end.
```

```pascal
unit OrderForms;

interface

uses
  BaseForms;

type
  TOrderForm = class(TBaseForm)
  end;

implementation

end.
```

## argument-narrows

A call passes a variable, field or function result of a wider numeric type than the by-value parameter (Int64 to Integer): the compiler truncates silently; needs a 1.44 index (ref\_types)

The parameter is an Integer, the value an Int64. The compiler cuts off the upper half without a word: a file of 5 GB arrives as 1 GB.

Default: ON, warning.

**Wrong**

```pascal
procedure ReserveSpace(ABytes: Integer);
begin
  Writeln(ABytes);
end;

procedure PrepareCopy(AFileSize: Int64);
begin
  ReserveSpace(AFileSize);
end;
```

**Right**

```pascal
procedure ReserveSpace(ABytes: Int64);
begin
  Writeln(ABytes);
end;

procedure PrepareCopy(AFileSize: Int64);
begin
  ReserveSpace(AFileSize);
end;
```

## assert-with-side-effect

A routine with a PROVEN effect (writes a field, a global, a parameter or frees storage) is called inside Assert -- release builds compile Assert out, so the effect happens in Debug only

In the version for the customer Assert is switched off, and the call inside it is gone too. The test version counts, the delivered one never does.

Default: OFF, warning.

**Wrong**

```pascal
type
  TJournal = class
  strict private
    FCount: Integer;
  public
    function Add: Boolean;
    procedure AddLine;
    property Count: Integer read FCount;
  end;

function TJournal.Add: Boolean;
begin
  Inc(FCount);
  Result := FCount > 0;
end;

procedure TJournal.AddLine;
begin
  Assert(Add, 'The journal is full');
end;
```

**Right**

```pascal
type
  TJournal = class
  strict private
    FCount: Integer;
  public
    function Add: Boolean;
    procedure AddLine;
    property Count: Integer read FCount;
  end;

function TJournal.Add: Boolean;
begin
  Inc(FCount);
  Result := FCount > 0;
end;

procedure TJournal.AddLine;
var
  Added: Boolean;
begin
  Added := Add;
  Assert(Added, 'The journal is full');
end;
```

## circular-uses

Circular unit dependency (a uses-graph cycle among project units)

Each unit needs the other one, so neither can be used, tested or understood alone. What needs both belongs into a third unit.

Default: ON, warning.

**Wrong**

```pascal
unit Customers;

interface

function CustomerName: string;
procedure PrintCustomer;

implementation

uses
  Orders;

function CustomerName: string;
begin
  Result := 'Anna';
end;

procedure PrintCustomer;
begin
  Writeln(CustomerName, OrderCount);
end;

end.
```

```pascal
unit Orders;

interface

function OrderCount: Integer;
procedure PrintOrders;

implementation

uses
  Customers;

function OrderCount: Integer;
begin
  Result := 3;
end;

procedure PrintOrders;
begin
  Writeln(OrderCount, CustomerName);
end;

end.
```

**Right**

```pascal
unit Customers;

interface

function CustomerName: string;

implementation

function CustomerName: string;
begin
  Result := 'Anna';
end;

end.
```

```pascal
unit Orders;

interface

function OrderCount: Integer;

implementation

function OrderCount: Integer;
begin
  Result := 3;
end;

end.
```

```pascal
unit Reports;

interface

procedure PrintCustomer;
procedure PrintOrders;

implementation

uses
  Customers, Orders;

procedure PrintCustomer;
begin
  Writeln(CustomerName, OrderCount);
end;

procedure PrintOrders;
begin
  Writeln(OrderCount, CustomerName);
end;

end.
```

## cycle-edge-in-include

A uses entry or a declaration that a uses cycle runs through is written in an include file -- drag-lint never edits an include, so `cycles --fix` cannot untangle it; write it in the .pas

Who looks for the cycle reads both uses clauses and finds nothing: half of it stands in an include file. Write used units into the .pas file, and hand the value over, so that the cycle is gone too.

Default: ON, hint.

**Wrong**

```pascal
unit Prices;

interface

function ListPrice: Currency;
function FinalPrice: Currency;

implementation

uses
  {$I PriceUnits.inc}

function ListPrice: Currency;
begin
  Result := 8;
end;

function FinalPrice: Currency;
begin
  Result := ListPrice - Discount;
end;

end.
```

```text
  Discounts;
```

```pascal
unit Discounts;

interface

function Discount: Currency;

implementation

uses
  Prices;

function Discount: Currency;
begin
  Result := ListPrice / 4;
end;

end.
```

**Right**

```pascal
unit Prices;

interface

function ListPrice: Currency;
function FinalPrice: Currency;

implementation

uses
  Discounts;

function ListPrice: Currency;
begin
  Result := 8;
end;

function FinalPrice: Currency;
begin
  Result := ListPrice - DiscountFor(ListPrice);
end;

end.
```

```pascal
unit Discounts;

interface

function DiscountFor(APrice: Currency): Currency;

implementation

function DiscountFor(APrice: Currency): Currency;
begin
  Result := APrice / 4;
end;

end.
```

## cycle-participant-unit

This unit is one of the units of a circular unit dependency -- the per-unit view of circular-uses, pointing at `cycles --plan`

Prices needs Discounts, and Discounts needs Prices. Neither can be tested alone, and a change in one rebuilds both. Hand the value over, and one direction is gone.

Default: ON, info.

**Wrong**

```pascal
unit Prices;

interface

function ListPrice: Currency;
function FinalPrice: Currency;

implementation

uses
  Discounts;

function ListPrice: Currency;
begin
  Result := 8;
end;

function FinalPrice: Currency;
begin
  Result := ListPrice - Discount;
end;

end.
```

```pascal
unit Discounts;

interface

function Discount: Currency;

implementation

uses
  Prices;

function Discount: Currency;
begin
  Result := ListPrice / 4;
end;

end.
```

**Right**

```pascal
unit Prices;

interface

function ListPrice: Currency;
function FinalPrice: Currency;

implementation

uses
  Discounts;

function ListPrice: Currency;
begin
  Result := 8;
end;

function FinalPrice: Currency;
begin
  Result := ListPrice - DiscountFor(ListPrice);
end;

end.
```

```pascal
unit Discounts;

interface

function DiscountFor(APrice: Currency): Currency;

implementation

function DiscountFor(APrice: Currency): Currency;
begin
  Result := APrice / 4;
end;

end.
```

## data-clump

The same group of three or more parameters (name and type) travels together through three or more differently named routines -- the `metrics` repeated-parameter-group section as a rule; one finding per group at its first routine; group them in a record or class. OFF by default since 1.68 (DEFAULTS168; contract-mandated signatures and thin forwarders are not carriers)

Street, town and zip code always travel together. When the country is added, all routines change. A record has a name and grows in one place.

Default: OFF, hint.

**Wrong**

```pascal
procedure PrintLabel(const AStreet, ATown, AZip: string);
begin
  Writeln(AStreet, AZip, ATown);
end;

function IsComplete(const AStreet, ATown, AZip: string): Boolean;
begin
  Result := (AStreet <> '') and (ATown <> '') and (AZip <> '');
end;

function OneLine(const AStreet, ATown, AZip: string): string;
begin
  Result := AStreet + ', ' + AZip + ' ' + ATown;
end;
```

**Right**

```pascal
type
  TAddress = record
    Street, Town, Zip: string;
  end;

procedure PrintLabel(const AAddress: TAddress);
begin
  Writeln(AAddress.Street, AAddress.Zip, AAddress.Town);
end;

function IsComplete(const AAddress: TAddress): Boolean;
begin
  Result := (AAddress.Street <> '') and (AAddress.Town <> '') and (AAddress.Zip <> '');
end;

function OneLine(const AAddress: TAddress): string;
begin
  Result := AAddress.Street + ', ' + AAddress.Zip + ' ' + AAddress.Town;
end;
```

## datamodule-component-unused

A data component of a data module that no code reference names, no .dfm binds and no string literal spells

The query is created with every start and nobody needs it. The next developer finds two similar ones and cannot know which is the real one. Delete it from the data module.

Default: ON, hint.

**Wrong**

```pascal
unit OrderData;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

type
  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
    OrdersOld: TClientDataSet;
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
  object Orders: TClientDataSet
  end
  object OrdersOld: TClientDataSet
  end
end
```

**Right**

```pascal
unit OrderData;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

type
  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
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
  object Orders: TClientDataSet
  end
end
```

## datamodule-form-global

A unit declaring a TDataModule descendant reaches another unit's global form variable -- the data layer now needs that form to exist

The data module works only while this one form exists. A second window, a report or a test program gets an access violation. The caller hands over what is needed.

Default: ON, hint.

**Wrong**

```pascal
program Shop;

uses
  Vcl.Forms,
  CustomerForms in 'CustomerForms.pas',
  CustomerData in 'CustomerData.pas';

begin
  Application.Initialize;
  Application.CreateForm(TCustomerForm, CustomerForm);
  Application.Run;
end.
```

```pascal
unit CustomerForms;

interface

uses
  Vcl.Forms;

type
  TCustomerForm = class(TForm)
  public
    Filter: string;
  end;

var
  CustomerForm: TCustomerForm;

implementation

{$R *.dfm}

end.
```

```dfm
object CustomerForm: TCustomerForm
end
```

```pascal
unit CustomerData;

interface

uses
  System.Classes;

type
  TCustomerModule = class(TDataModule)
  public
    function Condition: string;
  end;

implementation

uses
  CustomerForms;

function TCustomerModule.Condition: string;
begin
  Result := 'NAME LIKE ' + CustomerForm.Filter;
end;

end.
```

**Right**

```pascal
program Shop;

uses
  Vcl.Forms,
  CustomerForms in 'CustomerForms.pas',
  CustomerData in 'CustomerData.pas';

begin
  Application.Initialize;
  Application.CreateForm(TCustomerForm, CustomerForm);
  Application.Run;
end.
```

```pascal
unit CustomerForms;

interface

uses
  Vcl.Forms;

type
  TCustomerForm = class(TForm)
  public
    Filter: string;
  end;

var
  CustomerForm: TCustomerForm;

implementation

{$R *.dfm}

end.
```

```dfm
object CustomerForm: TCustomerForm
end
```

```pascal
unit CustomerData;

interface

uses
  System.Classes;

type
  TCustomerModule = class(TDataModule)
  public
    function Condition(const AFilter: string): string;
  end;

implementation

function TCustomerModule.Condition(const AFilter: string): string;
begin
  Result := 'NAME LIKE ' + AFilter;
end;

end.
```

## datamodule-too-large

A data module above the size limits: more than 25 datasets, more than 300 components or more than 60 units naming it -- one module every screen depends on

One data module for the whole program: every window opens it, every change touches it, and two developers cannot work on it at the same time. Think of 300 datasets behind these lines. One module for each part of the business stays small.

Default: ON, info.

**Wrong**

```pascal
type
  TMainModule = class(TDataModule)
    Customers: TClientDataSet;
    CustomerAddresses: TClientDataSet;
    Orders: TClientDataSet;
    OrderLines: TClientDataSet;
    Employees: TClientDataSet;
    Holidays: TClientDataSet;
  end;
```

**Right**

```pascal
type
  TCustomerModule = class(TDataModule)
    Customers: TClientDataSet;
    CustomerAddresses: TClientDataSet;
  end;

  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
    OrderLines: TClientDataSet;
  end;

  TStaffModule = class(TDataModule)
    Employees: TClientDataSet;
    Holidays: TClientDataSet;
  end;
```

## datamodule-ui-unit-in-uses

A data module's unit lists a UI unit (Forms, Dialogs, controls) or a form unit of the project -- the data layer depends on the user interface

The data module opens a message window. On a server nobody sees it and the service waits for ever. Report the error to the caller; he knows whether there is a user.

Default: ON, warning.

**Wrong**

```pascal
unit OrderData;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient, Vcl.Dialogs;

type
  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
  public
    procedure OpenOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.OpenOrders;
begin
  Orders.Open;
  if Orders.IsEmpty then
    ShowMessage('There are no orders');
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TClientDataSet
  end
end
```

**Right**

```pascal
unit OrderData;

interface

uses
  System.Classes, System.SysUtils, Data.DB, Datasnap.DBClient;

type
  EOrderError = class(Exception);

  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
  public
    procedure OpenOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.OpenOrders;
begin
  Orders.Open;
  if Orders.IsEmpty then
    raise EOrderError.Create('There are no orders');
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TClientDataSet
  end
end
```

## dataset-shared-by-unrelated-forms

A dataset of a data module used by 3 or more forms that do not open one another -- they share one cursor, filter and state

All windows look at one cursor. When the user scrolls in one of them, the record changes in the others too, and a filter set here empties the grid there. Every window gets a dataset of its own.

Default: ON, hint.

**Wrong**

```pascal
unit OrderData;

interface

uses
  System.Classes, Datasnap.DBClient;

type
  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TClientDataSet
  end
end
```

```pascal
unit ListForms;

interface

uses
  Vcl.Forms, Data.DB;

type
  TListForm = class(TForm)
    OrderSource: TDataSource;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object ListForm: TListForm
  object OrderSource: TDataSource
    DataSet = OrderModule.Orders
  end
end
```

```pascal
unit PrintForms;

interface

uses
  Vcl.Forms, Data.DB;

type
  TPrintForm = class(TForm)
    OrderSource: TDataSource;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object PrintForm: TPrintForm
  object OrderSource: TDataSource
    DataSet = OrderModule.Orders
  end
end
```

```pascal
unit SearchForms;

interface

uses
  Vcl.Forms, Data.DB;

type
  TSearchForm = class(TForm)
    OrderSource: TDataSource;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object SearchForm: TSearchForm
  object OrderSource: TDataSource
    DataSet = OrderModule.Orders
  end
end
```

**Right**

```pascal
unit ListForms;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient;

type
  TListForm = class(TForm)
    ListOrders: TClientDataSet;
    OrderSource: TDataSource;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object ListForm: TListForm
  object ListOrders: TClientDataSet
  end
  object OrderSource: TDataSource
    DataSet = ListOrders
  end
end
```

```pascal
unit PrintForms;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient;

type
  TPrintForm = class(TForm)
    PrintOrders: TClientDataSet;
    OrderSource: TDataSource;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object PrintForm: TPrintForm
  object PrintOrders: TClientDataSet
  end
  object OrderSource: TDataSource
    DataSet = PrintOrders
  end
end
```

```pascal
unit SearchForms;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient;

type
  TSearchForm = class(TForm)
    SearchOrders: TClientDataSet;
    OrderSource: TDataSource;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object SearchForm: TSearchForm
  object SearchOrders: TClientDataSet
  end
  object OrderSource: TDataSource
    DataSet = SearchOrders
  end
end
```

## dependent-project-not-recompiled

A dl:shared unit was changed after another project that also compiles it last built -- that project still holds object code for the older text

Client and Server compile the same unit. Only one of them was built after the change, so the two programs lay out the same record differently, and the server reads the numbers in the wrong places.

Default: ON, warning.

**Wrong**

```text
rem Messages.pas was changed; both programs use it
msbuild Client.dproj /t:Build
```

**Right**

```text
rem Messages.pas was changed; both programs use it
msbuild Client.dproj /t:Build
msbuild Server.dproj /t:Build
```

## dfm-event-handler-missing

A .dfm names an event handler that the form class and its ancestors do not declare -- the form fails to load

The method was renamed in the code, but not in the form file. The program compiles, and the user gets "Error reading SaveButton.OnClick" when he opens the window.

Default: ON, warning.

**Wrong**

```pascal
unit EditForms;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TEditForm = class(TForm)
    SaveButton: TButton;
    procedure SaveClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TEditForm.SaveClick(Sender: TObject);
begin
  Close;
end;

end.
```

```dfm
object EditForm: TEditForm
  object SaveButton: TButton
    Caption = 'Save'
    OnClick = SaveButtonClick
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
    procedure SaveClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TEditForm.SaveClick(Sender: TObject);
begin
  Close;
end;

end.
```

```dfm
object EditForm: TEditForm
  object SaveButton: TButton
    Caption = 'Save'
    OnClick = SaveClick
  end
end
```

## dfm-property-not-declared

A .dfm sets a property that the component's class and its ancestors do not declare -- the form fails to load or silently drops the setting

The property was removed from the component, but the form file still sets it. The program compiles, and the window fails with "Property MaxRows does not exist" when it is opened.

Default: ON, warning.

**Wrong**

```pascal
unit ReportForms;

interface

uses
  System.Classes, Vcl.Forms;

type
  TReportPager = class(TComponent)
  strict private
    FRows: Integer;
  published
    property Rows: Integer read FRows write FRows;
  end;

  TReportForm = class(TForm)
    Pager: TReportPager;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object ReportForm: TReportForm
  object Pager: TReportPager
    MaxRows = 50
  end
end
```

**Right**

```pascal
unit ReportForms;

interface

uses
  System.Classes, Vcl.Forms;

type
  TReportPager = class(TComponent)
  strict private
    FRows: Integer;
  published
    property Rows: Integer read FRows write FRows;
  end;

  TReportForm = class(TForm)
    Pager: TReportPager;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object ReportForm: TReportForm
  object Pager: TReportPager
    Rows = 50
  end
end
```

## discarded-effect-free-result

A proven effect-free value-returning routine is called in statement position and its result discarded -- the call does nothing

The function only calculates and gives the answer back; here nobody takes it. The text still has its blanks.

Default: ON, info.

**Wrong**

```pascal
function WithoutStar(const AText: string): string;
begin
  Result := '';
  if AText <> '*' then
    Result := AText;
end;

function CleanName(const AName: string): string;
begin
  Result := AName;
  WithoutStar(Result);
end;
```

**Right**

```pascal
function WithoutStar(const AText: string): string;
begin
  Result := '';
  if AText <> '*' then
    Result := AText;
end;

function CleanName(const AName: string): string;
begin
  Result := WithoutStar(AName);
end;
```

## duplicate-global-decl

The same name is declared at interface unit level in two or more units -- const, var, type, record, class, interface, enum or routine -- so which one compiles depends on uses order; or a project global that ALSO exists in a library unit the declaring file uses (masking an RTL name -- almost always a naming error; no autofix, a refactoring tool knows which one you meant)

Two units have a constant with the same name and another value. A third unit uses both and gets the one that stands last in its uses list. If the values are meant to differ, the names have to say so; if not, keep one declaration.

Default: ON, warning.

**Wrong**

```pascal
unit Invoices;

interface

const
  Days = 7;

procedure PrintPayTime;

implementation

procedure PrintPayTime;
begin
  Writeln(Days, ' days');
end;

end.
```

```pascal
unit Offers;

interface

const
  Days = 5;

procedure PrintOfferTime;

implementation

procedure PrintOfferTime;
begin
  Writeln(Days, ' days');
end;

end.
```

**Right**

```pascal
unit Invoices;

interface

const
  DaysToPay = 7;

procedure PrintPayTime;

implementation

procedure PrintPayTime;
begin
  Writeln(DaysToPay, ' days');
end;

end.
```

```pascal
unit Offers;

interface

const
  DaysValid = 5;

procedure PrintOfferTime;

implementation

procedure PrintOfferTime;
begin
  Writeln(DaysValid, ' days');
end;

end.
```

## effect-free-in-loop-invariant

A PROVEN effect-free call inside a loop whose arguments, and the state it reads, cannot change in that loop -- it can move before the loop

The limit is the same for every line, but the program calculates it again and again. Ask once before the loop.

Default: ON, info. The code uses `System.Classes`.

**Wrong**

```pascal
function LimitFor(ALevel: Integer): Integer;
var
  I: Integer;
begin
  Result := 1;
  for I := 1 to ALevel do
    Result := Result * 2;
end;

function CountLong(const ALengths: array of Integer; ALevel: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := Low(ALengths) to High(ALengths) do
    if ALengths[I] > LimitFor(ALevel) then
      Inc(Result);
end;
```

**Right**

```pascal
function LimitFor(ALevel: Integer): Integer;
var
  I: Integer;
begin
  Result := 1;
  for I := 1 to ALevel do
    Result := Result * 2;
end;

function CountLong(const ALengths: array of Integer; ALevel: Integer): Integer;
var
  Item, Limit: Integer;
begin
  Result := 0;
  Limit := LimitFor(ALevel);
  for Item in ALengths do
    if Item > Limit then
      Inc(Result);
end;
```

## enum-helper-separate-units

Enum helper (record/class helper) is declared in a different unit than its target enum -- consider co-locating

Who uses only the unit with the type does not see the helper, and writes the same texts once more. Keep both in one unit.

Default: ON, warning.

**Wrong**

```pascal
unit OrderStates;

interface

type
  TOrderState = (osOpen, osPaid);

implementation

end.
```

```pascal
unit OrderStateTexts;

interface

uses
  OrderStates;

type
  TOrderStateHelper = record helper for TOrderState
    function Text: string;
  end;

implementation

function TOrderStateHelper.Text: string;
begin
  case Self of
    osOpen: Result := 'open';
    osPaid: Result := 'paid';
  end;
end;

end.
```

**Right**

```pascal
unit OrderStates;

interface

type
  TOrderState = (osOpen, osPaid);

  TOrderStateHelper = record helper for TOrderState
    function Text: string;
  end;

implementation

function TOrderStateHelper.Text: string;
begin
  case Self of
    osOpen: Result := 'open';
    osPaid: Result := 'paid';
  end;
end;

end.
```

**Delphi 5**

Helpers for simple types came with Delphi XE3. In older versions write a function in the unit of the type.

## enum-ord-out-of-domain

A FieldByName of an enumeration column (field repository ENUMTYPE) assigned a number that is no value of the enumeration, or Ord() of another enumeration

The column holds the numbers 0 to 2. The 7 is accepted by the database, and the next program that reads the row makes a value of it that does not exist.

Default: OFF, warning. The code uses `Data.DB`.

**Wrong**

```pascal
type
  TOrderState = (osOpen, osShipped, osPaid);

procedure MarkPaid(AOrders: TDataSet);
begin
  AOrders.Edit;
  AOrders.FieldByName('STATE').AsInteger := 7;
  AOrders.Post;
end;
```

**Right**

```pascal
type
  TOrderState = (osOpen, osShipped, osPaid);

procedure MarkPaid(AOrders: TDataSet);
begin
  AOrders.Edit;
  AOrders.FieldByName('STATE').AsInteger := Ord(osPaid);
  AOrders.Post;
end;
```

## enum-ordinal-persisted

An enum whose ordinal crosses a stream / pipe / dataset / registry boundary (an ordinal cast TEnum(x) or Ord(v) in a routine that also calls a sink from rules\\enum-persist-sinks.txt) has values with implicit ordinals -- inserting or reordering a value silently changes stored data; pin each value (= N)

The file holds the number of the value. Put a new state in the middle, and all old files say something different. Written numbers stay the same.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TOrderState = (osOpen, osShipped, osPaid);

procedure SaveState(AStream: TStream; AState: TOrderState);
var
  Value: Integer;
begin
  Value := Ord(AState);
  AStream.WriteBuffer(Value, SizeOf(Value));
end;
```

**Right**

```pascal
type
  TOrderState = (osOpen = 0, osShipped = 1, osPaid = 2);

procedure SaveState(AStream: TStream; AState: TOrderState);
var
  Value: Integer;
begin
  Value := Ord(AState);
  AStream.WriteBuffer(Value, SizeOf(Value));
end;
```

**Delphi 5**

Values with a number came with Delphi 6. In older versions translate with a case statement: `osPaid: Value := 2`.

## field-written-never-read

A private field (or any field of an implementation-section class) is assigned but nothing reads it -- the value is stored for nobody; equal fields of 5 or more classes are one finding with a count

The value is kept, but nobody ever asks for it. Either the line that should use it was forgotten, or the field is left over.

Default: ON, hint.

**Wrong**

```pascal
type
  TImporter = class
  strict private
    FLastName: string;
  public
    procedure Add(const AName: string);
  end;

procedure TImporter.Add(const AName: string);
begin
  FLastName := AName;
  Writeln(AName);
end;
```

**Right**

```pascal
type
  TImporter = class
  strict private
    FLastName: string;
  public
    procedure Add(const AName: string);
  end;

procedure TImporter.Add(const AName: string);
begin
  if AName <> FLastName then
    Writeln(AName);
  FLastName := AName;
end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
