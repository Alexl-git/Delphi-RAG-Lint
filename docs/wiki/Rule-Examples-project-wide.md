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

{$R *.dfm}

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
end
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

{$R *.dfm}

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
end
```

## argument-narrows

A call passes a variable, field or function result of a wider integer type than the by-value parameter (Int64 to Integer): the compiler truncates silently; needs a 1.44 index (ref\_types)

The parameter is an Integer, the value an Int64. The compiler cuts off the upper half without a word: a file of 5 GB arrives as 1 GB.

Default: OFF, warning.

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

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## circular-uses

Circular unit dependency (a uses-graph cycle among project units)

Each unit needs the other one, so neither can be used, tested or understood alone. What needs both belongs into a third unit.

Default: OFF, warning.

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

Default: OFF, info.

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

The same group of three or more parameters (name and type) travels together through three or more differently named routines -- the `metrics` repeated-parameter-group section as a rule; one finding per group at its first routine; group them in a record or class. OFF by default since 1.68 (contract-mandated signatures and thin forwarders are not carriers)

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
  CustomerForms in 'CustomerForms.pas' {CustomerForm},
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
  CustomerForms in 'CustomerForms.pas' {CustomerForm},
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

One data module for the whole program: every window opens it, every change touches it, and two developers cannot work on it at the same time. One module for each part of the business stays small. The default limit is 25 datasets; the example sets it to 3. Checked with this lint configuration: `{"thresholds": {"datamodule-too-large": 3}}`.

Default: ON, info.

**Wrong**

```pascal
unit Main.Data;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

type
  TMainModule = class(TDataModule)
    Customers: TClientDataSet;
    Orders: TClientDataSet;
    Employees: TClientDataSet;
    Holidays: TClientDataSet;
  public
    procedure OpenAll;
  end;

implementation

{$R *.dfm}

procedure TMainModule.OpenAll;
begin
  Customers.Open;
  Orders.Open;
  Employees.Open;
  Holidays.Open;
end;

end.
```

```dfm
object MainModule: TMainModule
  object Customers: TClientDataSet
  end
  object Orders: TClientDataSet
  end
  object Employees: TClientDataSet
  end
  object Holidays: TClientDataSet
  end
end
```

**Right**

```pascal
unit Sales.Data;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

type
  TSalesModule = class(TDataModule)
    Customers: TClientDataSet;
    Orders: TClientDataSet;
  public
    procedure OpenAll;
  end;

implementation

{$R *.dfm}

procedure TSalesModule.OpenAll;
begin
  Customers.Open;
  Orders.Open;
end;

end.
```

```dfm
object SalesModule: TSalesModule
  object Customers: TClientDataSet
  end
  object Orders: TClientDataSet
  end
end
```

```pascal
unit Staff.Data;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

type
  TStaffModule = class(TDataModule)
    Employees: TClientDataSet;
    Holidays: TClientDataSet;
  public
    procedure OpenAll;
  end;

implementation

{$R *.dfm}

procedure TStaffModule.OpenAll;
begin
  Employees.Open;
  Holidays.Open;
end;

end.
```

```dfm
object StaffModule: TStaffModule
  object Employees: TClientDataSet
  end
  object Holidays: TClientDataSet
  end
end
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

var
  OrderModule: TOrderModule;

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

uses
  OrderData;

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

uses
  OrderData;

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

uses
  OrderData;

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

## dfm-class-not-component

A .dfm object names a class that is no component or that does not exist -- the form fails to load

TOrderList was a component once, and the form file still creates it. A form file can create components only, so the program compiles, and the window does not open.

Default: OFF, warning.

**Wrong**

```pascal
unit OrderForms;

interface

uses
  System.Classes, Vcl.Forms;

type
  TOrderList = class(TPersistent)
  private
    FTitle: string;
  published
    property Title: string read FTitle write FTitle;
  end;

  TOrderForm = class(TForm)
    OrderList: TOrderList;
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.FormCreate(Sender: TObject);
begin
  Caption:= OrderList.Title;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  ClientHeight = 300
  ClientWidth = 400
  OnCreate = FormCreate
  object OrderList: TOrderList
    Title = 'Open orders'
  end
end
```

**Right**

```pascal
unit OrderForms;

interface

uses
  System.Classes, Vcl.Forms;

type
  TOrderList = class(TComponent)
  private
    FTitle: string;
  published
    property Title: string read FTitle write FTitle;
  end;

  TOrderForm = class(TForm)
    OrderList: TOrderList;
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.FormCreate(Sender: TObject);
begin
  Caption:= OrderList.Title;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  ClientHeight = 300
  ClientWidth = 400
  OnCreate = FormCreate
  object OrderList: TOrderList
    Title = 'Open orders'
  end
end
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
  Vcl.Forms, Vcl.StdCtrls;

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
  Vcl.Forms, Vcl.StdCtrls;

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

## dfm-invalid-property-value

A .dfm gives an enumeration, Boolean or set property a value that the property's type does not have -- the form fails to load

The form file was changed by hand, and Align got a value that TAlign does not have. The compiler does not check form files. The window fails with "Invalid property value" when it is opened.

Default: OFF, warning.

**Wrong**

```pascal
unit SearchForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TSearchForm = class(TForm)
    TitleLabel: TLabel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object SearchForm: TSearchForm
  ClientHeight = 300
  ClientWidth = 400
  object TitleLabel: TLabel
    Caption = 'Search'
    Align = alUpper
  end
end
```

**Right**

```pascal
unit SearchForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TSearchForm = class(TForm)
    TitleLabel: TLabel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object SearchForm: TSearchForm
  ClientHeight = 300
  ClientWidth = 400
  object TitleLabel: TLabel
    Caption = 'Search'
    Align = alTop
  end
end
```

## dfm-property-not-declared

A .dfm sets a property that the component's class and its ancestors do not declare, or declare without publishing it -- the form fails to load or silently drops the setting

Somebody made a label of the edit field, in the code and in the form file, and left one line of the edit field behind. The program compiles, and the window fails with "Property MaxLength does not exist" when it is opened.

Default: ON, warning.

**Wrong**

```pascal
unit CustomerForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TCustomerForm = class(TForm)
    NameLabel: TLabel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object CustomerForm: TCustomerForm
  object NameLabel: TLabel
    Caption = 'Name'
    MaxLength = 30
  end
end
```

**Right**

```pascal
unit CustomerForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TCustomerForm = class(TForm)
    NameLabel: TLabel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object CustomerForm: TCustomerForm
  object NameLabel: TLabel
    Caption = 'Name'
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

Default: OFF, warning.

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

**Delphi 5**

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.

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

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderState = (osOpen = 0, osShipped = 1, osPaid = 2);

  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure MarkPaid;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.MarkPaid;
begin
  Orders.Edit;
  Orders.FieldByName('STATE').AsInteger := 7;
  Orders.Post;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, ISENUM=1, ENUMTYPE=TOrderState
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=1, NAME=osOpen, ESTRING=Open, EVALUE=0
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=2, NAME=osShipped, ESTRING=Shipped, EVALUE=1
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=3, NAME=osPaid, ESTRING=Paid, EVALUE=2
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderState = (osOpen = 0, osShipped = 1, osPaid = 2);

  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure MarkPaid;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.MarkPaid;
begin
  Orders.Edit;
  Orders.FieldByName('STATE').AsInteger := Ord(osPaid);
  Orders.Post;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, ISENUM=1, ENUMTYPE=TOrderState
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=1, NAME=osOpen, ESTRING=Open, EVALUE=0
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=2, NAME=osShipped, ESTRING=Shipped, EVALUE=1
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=3, NAME=osPaid, ESTRING=Paid, EVALUE=2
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

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## finalization-after-dependency

A finalization section reaches a global that a unit finalized earlier in the computed order tears down in its own finalization -- the read sees a freed object

This unit is finalized after the report unit. Its call then reads a list that has already been freed.

Default: ON, warning.

**Wrong**

```pascal
program Demo;

uses
  Report in 'Report.pas',
  Registry in 'Registry.pas';

begin
end.
```

```pascal
unit Report;

interface

procedure Footer;

implementation

uses
  System.Classes, Registry;

var
  Lines: TStringList;

procedure Footer;
begin
  Writeln(Lines.Count);
end;

initialization
  Lines := TStringList.Create;
  Register;

finalization
  Lines.Free;

end.
```

```pascal
unit Registry;

interface

procedure Register;

implementation

uses
  Report;

procedure Register;
begin
  Writeln('registered');
end;

initialization

finalization
  Footer;

end.
```

**Right**

```pascal
program Demo;

uses
  Report in 'Report.pas',
  Registry in 'Registry.pas';

begin
end.
```

```pascal
unit Report;

interface

procedure Footer;

implementation

uses
  System.Classes, Registry;

var
  Lines: TStringList;

procedure Footer;
begin
  Writeln(Lines.Count);
end;

initialization
  Lines := TStringList.Create;
  Register;

finalization
  Lines.Free;

end.
```

```pascal
unit Registry;

interface

procedure Register;

implementation

procedure Register;
begin
  Writeln('registered');
end;

initialization

finalization
  Writeln('closed');

end.
```

## form-mark-without-form-file

Program, package or .dproj marks a unit as the unit of a form, but there is no form file beside it

The project says that the unit has a form, and there is no form file. Either the form was removed and the mark stayed, or the form file is missing from the source control.

Default: ON, hint.

**Wrong**

```pascal
program Demo;

uses
  Vcl.Forms,
  Orders in 'Orders.pas' {OrderForm};

begin
  ExitCode := OrderCount;
end.
```

```pascal
unit Orders;

interface

function OrderCount: Integer;

implementation

function OrderCount: Integer;
begin
  Result := 0;
end;

end.
```

**Right**

```pascal
program Demo;

uses
  Vcl.Forms,
  Orders in 'Orders.pas';

begin
  ExitCode := OrderCount;
end.
```

```pascal
unit Orders;

interface

function OrderCount: Integer;

implementation

function OrderCount: Integer;
begin
  Result := 0;
end;

end.
```

**Delphi 5**

Delphi 5 has no .dproj: only the comment in the .dpr counts. Write the units without their scope: Forms.

## form-no-ui-path

A form of the program that no menu / click path from the main form reaches (forms-csv walker: unresolved). A form named in a class registry, factory or TFormClass array, looked up by name, declared in popupForms or shown from the .dpr is a possible caller and not reported; a form only a timer / action opens is not this rule. lint-all only

No menu or button opens the form. It is created at every start and no user can ever see it.

Default: OFF, warning.

**Wrong**

```pascal
program Demo;

uses
  Vcl.Forms,
  Main in 'Main.pas' {FormMain},
  About in 'About.pas' {AboutForm};

begin
  Application.CreateForm(TFormMain, FormMain);
  Application.CreateForm(TAboutForm, AboutForm);
  Application.Run;
end.
```

```pascal
unit Main;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFormMain = class(TForm)
    btnAbout: TButton;
    procedure btnAboutClick(Sender: TObject);
  end;

var
  FormMain: TFormMain;

implementation

{$R *.dfm}

uses
  About;

procedure TFormMain.btnAboutClick(Sender: TObject);
begin
  AboutForm.Prepare;
  Caption := 'About';
end;

end.
```

```dfm
object FormMain: TFormMain
  object btnAbout: TButton
    OnClick = btnAboutClick
  end
end
```

```pascal
unit About;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TAboutForm = class(TForm)
  public
    procedure Prepare;
  end;

var
  AboutForm: TAboutForm;

implementation

{$R *.dfm}

procedure TAboutForm.Prepare;
begin
  Tag := 1;
end;

end.
```

```dfm
object AboutForm: TAboutForm
end
```

**Right**

```pascal
program Demo;

uses
  Vcl.Forms,
  Main in 'Main.pas' {FormMain},
  About in 'About.pas' {AboutForm};

begin
  Application.CreateForm(TFormMain, FormMain);
  Application.CreateForm(TAboutForm, AboutForm);
  Application.Run;
end.
```

```pascal
unit Main;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFormMain = class(TForm)
    btnAbout: TButton;
    procedure btnAboutClick(Sender: TObject);
  end;

var
  FormMain: TFormMain;

implementation

{$R *.dfm}

uses
  About;

procedure TFormMain.btnAboutClick(Sender: TObject);
begin
  AboutForm.Prepare;
  AboutForm.ShowModal;
end;

end.
```

```dfm
object FormMain: TFormMain
  object btnAbout: TButton
    OnClick = btnAboutClick
  end
end
```

```pascal
unit About;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TAboutForm = class(TForm)
  public
    procedure Prepare;
  end;

var
  AboutForm: TAboutForm;

implementation

{$R *.dfm}

procedure TAboutForm.Prepare;
begin
  Tag := 1;
end;

end.
```

```dfm
object AboutForm: TAboutForm
end
```

## form-unit-not-marked

Program lists the unit of a form, frame or data module without the name of the form ({OrderForm}) or, in the .dproj, without its Form element

The project lists the unit of a form as a plain unit. The program still compiles and runs, but the project no longer says that the unit has a form.

Default: ON, hint.

**Wrong**

```pascal
program Demo;

uses
  Vcl.Forms,
  Orders in 'Orders.pas';

begin
  Application.CreateForm(TOrderForm, OrderForm);
  Application.Run;
end.
```

```pascal
unit Orders;

interface

uses
  Vcl.Forms;

type
  TOrderForm = class(TForm)
  end;

var
  OrderForm: TOrderForm;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderForm: TOrderForm
end
```

```text
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Demo.dpr</MainSource>
  </PropertyGroup>
  <ItemGroup>
    <DCCReference Include="Orders.pas"/>
  </ItemGroup>
</Project>
```

**Right**

```pascal
program Demo;

uses
  Vcl.Forms,
  Orders in 'Orders.pas' {OrderForm};

begin
  Application.CreateForm(TOrderForm, OrderForm);
  Application.Run;
end.
```

```pascal
unit Orders;

interface

uses
  Vcl.Forms;

type
  TOrderForm = class(TForm)
  end;

var
  OrderForm: TOrderForm;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderForm: TOrderForm
end
```

```text
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Demo.dpr</MainSource>
  </PropertyGroup>
  <ItemGroup>
    <DCCReference Include="Orders.pas">
      <Form>OrderForm</Form>
    </DCCReference>
  </ItemGroup>
</Project>
```

**Delphi 5**

Delphi 5 has no .dproj: only the comment in the .dpr counts. Write the units without their scope: Forms.

## global-only-uses-edge

A global variable is the ONLY link from one unit to another -- relocating it (or injecting it, when it is interface-typed) deletes the uses edge

One global variable is all that ties the two units together. Passing the value in removes the dependency, and the routine can be tested alone.

Default: OFF, info.

**Wrong**

```pascal
unit Settings;

interface

var
  RetryLimit: Integer = 3;

implementation

end.
```

```pascal
unit Sender;

interface

function MayRetry(AAttempt: Integer): Boolean;

implementation

uses
  Settings;

function MayRetry(AAttempt: Integer): Boolean;
begin
  Result := AAttempt < RetryLimit;
end;

end.
```

**Right**

```pascal
unit Sender;

interface

function MayRetry(AAttempt, ARetryLimit: Integer): Boolean;

implementation

function MayRetry(AAttempt, ARetryLimit: Integer): Boolean;
begin
  Result := AAttempt < ARetryLimit;
end;

end.
```

## global-set-in-initialization-never-freed

A unit's initialization sets its own global to a new object and no source that names the variable frees it -- it lives to process exit and shows in every leak report

The object lives until the process ends and shows up in every leak report. Real leaks are then hard to find among the expected ones.

Default: ON, hint.

**Wrong**

```pascal
unit NameCache;

interface

type
  TCache = class
  end;

var
  Cache: TCache;

implementation

initialization
  Cache := TCache.Create;
end.
```

**Right**

```pascal
unit NameCache;

interface

type
  TCache = class
  end;

var
  Cache: TCache;

implementation

initialization
  Cache := TCache.Create;

finalization
  Cache.Free;
end.
```

## god-class

Class has too many members/responsibilities

A class that stores, calculates, prints and sends does too much. Every change touches it, and no part of it can be used or tested alone.

Default: ON, info.

**Wrong**

```pascal
type
  TInvoiceManager = class
  protected
    FNumber: Integer;
    FCustomerId: Integer;
    FCustomerName: string;
    FStreet: string;
    FCity: string;
    FTaxNumber: string;
    FNet: Currency;
    FTax: Currency;
    FTotal: Currency;
    FDiscount: Currency;
    FPrinterName: string;
    FLeftMargin: Integer;
    FMailServer: string;
    FMailUser: string;
    FExportFolder: string;
    FLogFile: string;
  public
    procedure LoadInvoice;
    procedure SaveInvoice;
    procedure DeleteInvoice;
    procedure FindInvoice;
    procedure NextNumber;
    procedure CalculateNet;
    procedure CalculateTax;
    procedure CalculateTotal;
    procedure ApplyDiscount;
    procedure RoundAmount;
    procedure ValidateCustomer;
    procedure ValidateAddress;
    procedure ValidateTaxNumber;
    procedure PrintInvoice;
    procedure PrintReminder;
    procedure PrintLabel;
    procedure SendByMail;
    procedure SendReminder;
    procedure ExportToCsv;
    procedure ExportToXml;
    procedure WriteLog;
  end;
```

**Right**

```pascal
type
  TInvoiceCalculator = class
  protected
    FNet: Currency;
    FTax: Currency;
  public
    procedure CalculateTax;
    procedure CalculateTotal;
  end;

  TInvoiceStore = class
  protected
    FNumber: Integer;
  public
    procedure LoadInvoice;
    procedure SaveInvoice;
  end;

  TInvoiceSender = class
  protected
    FMailServer: string;
  public
    procedure SendByMail;
  end;
```

## heavy-initialization

An initialization section reaches the file system, the registry, the network, a database or a dialog -- it can fail or block before the application has an exception handler or a window

Initialization runs before the program has a window or a handler. A failure there ends the start without a readable message.

Default: ON, hint. The code uses `System.IOUtils`.

**Wrong**

```pascal
unit LogSetup;

interface

implementation

uses
  System.IOUtils;

initialization
  TDirectory.CreateDirectory('logs');
end.
```

**Right**

```pascal
unit LogSetup;

interface

procedure PrepareLog;

implementation

uses
  System.IOUtils;

procedure PrepareLog;
begin
  TDirectory.CreateDirectory('logs');
end;

end.
```

## ifdef-undefined-symbol

IFDEF/IFNDEF/defined() tests a symbol no build of the project defines -- dead branch, usually a typo

No build defines this symbol, so the branch is never compiled. Usually the name is mistyped.

Default: OFF, warning.

**Wrong**

```pascal
unit Startup;

interface

procedure Start;

implementation

procedure Start;
begin
  {$IFDEF AUDTI}
  Writeln('audit on');
  {$ENDIF}
end;

end.
```

```text
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Example.dpr</MainSource>
    <DCC_Define>AUDIT</DCC_Define>
  </PropertyGroup>
  <ItemGroup>
    <DelphiCompile Include="Example.dpr"><MainSource>MainSource</MainSource></DelphiCompile>
    <DCCReference Include="Startup.pas"/>
  </ItemGroup>
</Project>
```

**Right**

```pascal
unit Startup;

interface

procedure Start;

implementation

procedure Start;
begin
  {$IFDEF AUDIT}
  Writeln('audit on');
  {$ENDIF}
end;

end.
```

```text
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Example.dpr</MainSource>
    <DCC_Define>AUDIT</DCC_Define>
  </PropertyGroup>
  <ItemGroup>
    <DelphiCompile Include="Example.dpr"><MainSource>MainSource</MainSource></DelphiCompile>
    <DCCReference Include="Startup.pas"/>
  </ItemGroup>
</Project>
```

## init-order-hazard

An initialization section reaches a global that a unit initializing later in the computed order sets in its own initialization -- works by accident in one uses order, reads an unset variable in another

The two units use each other, and the value is set by the one that starts later. The log reads an empty folder.

Default: ON, warning.

**Wrong**

```pascal
program Demo;

uses
  Settings in 'Settings.pas',
  Log in 'Log.pas';

begin
  Touch;
end.
```

```pascal
unit Settings;

interface

function Folder: string;

implementation

uses
  Log;

var
  Path: string;

function Folder: string;
begin
  Touch;
  Result := Path;
end;

initialization
  Path := 'data';

end.
```

```pascal
unit Log;

interface

procedure Touch;

implementation

uses
  Settings;

procedure Touch;
begin
  Writeln('log');
end;

initialization
  Writeln(Folder);

end.
```

**Right**

```pascal
program Demo;

uses
  Settings in 'Settings.pas',
  Log in 'Log.pas';

begin
  Touch;
end.
```

```pascal
unit Settings;

interface

function Folder: string;

implementation

var
  Path: string;

function Folder: string;
begin
  Result := Path;
end;

initialization
  Path := 'data';

end.
```

```pascal
unit Log;

interface

procedure Touch;

implementation

uses
  Settings;

procedure Touch;
begin
  Writeln('log');
end;

initialization
  Writeln(Folder);

end.
```

## interface-holder-of-non-refcounted

An interface variable is assigned a TComponent-like object: \_AddRef does nothing, so the holder keeps nothing alive and dangles once the owner frees the object; needs a 1.44 index (ref\_types)

A component is not reference counted. The interface does not keep it alive and points to freed memory after the owner is gone.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  INamed = interface
    ['{2C8E5A10-7B34-4D9F-A1C6-5E02B9D4F7A8}']
  end;
  TWidget = class(TComponent, INamed)
  end;

procedure Run;
var
  Owner: TComponent;
  Named: INamed;
begin
  Owner := TComponent.Create(nil);
  try
    Named := TWidget.Create(Owner);
  finally
    Owner.Free;
  end;
  Writeln(Assigned(Named));
end;
```

**Right**

```pascal
type
  INamed = interface
    ['{2C8E5A10-7B34-4D9F-A1C6-5E02B9D4F7A8}']
  end;
  TWidget = class(TComponent, INamed)
  end;

procedure Run;
var
  Owner: TComponent;
  Widget: TWidget;
begin
  Owner := TComponent.Create(nil);
  try
    Widget := TWidget.Create(Owner);
    Writeln(Widget.ComponentCount);
  finally
    Owner.Free;
  end;
end;
```

## interface-name-used-only-here

Routine or constant of the interface section that only the implementation of its own unit uses. Needs every program that compiles the unit in the index; silent for packages and libraries

Everybody who uses the unit sees RoundedUp and may start to call it. As long as only this unit needs it, it belongs in the implementation section: then it can change without a look at other units.

Default: OFF, hint.

**Wrong**

```pascal
unit Pages;

interface

function PageCount(ALines, ALinesPerPage: Integer): Integer;
function RoundedUp(AValue, AStep: Integer): Integer;

implementation

function RoundedUp(AValue, AStep: Integer): Integer;
begin
  Result := (AValue + AStep - 1) div AStep;
end;

function PageCount(ALines, ALinesPerPage: Integer): Integer;
begin
  Result := RoundedUp(ALines, ALinesPerPage);
end;

end.
```

```pascal
program PageDemo;

{$APPTYPE CONSOLE}

uses
  Pages in 'Pages.pas';

begin
  Writeln(PageCount(100, 60));
end.
```

**Right**

```pascal
unit Pages;

interface

function PageCount(ALines, ALinesPerPage: Integer): Integer;

implementation

function RoundedUp(AValue, AStep: Integer): Integer;
begin
  Result := (AValue + AStep - 1) div AStep;
end;

function PageCount(ALines, ALinesPerPage: Integer): Integer;
begin
  Result := RoundedUp(ALines, ALinesPerPage);
end;

end.
```

```pascal
program PageDemo;

{$APPTYPE CONSOLE}

uses
  Pages in 'Pages.pas';

begin
  Writeln(PageCount(100, 60));
end.
```

## interface-reference-cycle

Interface reference cycle (ARC leak)

Parent and child hold each other. Neither reference count reaches zero, so both stay in memory.

Default: ON, warning.

**Wrong**

```pascal
type
  IChild = interface;

  IParent = interface
    ['{9A1F3C22-4E7B-4D10-8B55-0C6E2A9D7F31}']
    procedure Add(const AChild: IChild);
  end;

  IChild = interface
    ['{6D0B8E47-1A2C-4F95-9E03-7B4C5D8A2E16}']
  end;

  TParent = class(TInterfacedObject, IParent)
  private
    FChild: IChild;
  public
    procedure Add(const AChild: IChild);
  end;

  TChild = class(TInterfacedObject, IChild)
  private
    FParent: IParent;
  public
    constructor Create(const AParent: IParent);
  end;

procedure TParent.Add(const AChild: IChild);
begin
  FChild := AChild;
end;

constructor TChild.Create(const AParent: IParent);
begin
  inherited Create;
  FParent := AParent;
end;
```

**Right**

```pascal
type
  IChild = interface;

  IParent = interface
    ['{9A1F3C22-4E7B-4D10-8B55-0C6E2A9D7F31}']
    procedure Add(const AChild: IChild);
  end;

  IChild = interface
    ['{6D0B8E47-1A2C-4F95-9E03-7B4C5D8A2E16}']
  end;

  TParent = class(TInterfacedObject, IParent)
  private
    FChild: IChild;
  public
    procedure Add(const AChild: IChild);
  end;

  TChild = class(TInterfacedObject, IChild)
  private
    [weak]
    FParent: IParent;
  public
    constructor Create(const AParent: IParent);
  end;

procedure TParent.Add(const AChild: IChild);
begin
  FChild := AChild;
end;

constructor TChild.Create(const AParent: IParent);
begin
  inherited Create;
  FParent := AParent;
end;
```

## is-always-true

x is T where the static type of x already descends from T: the test only asks whether x is nil; needs a 1.44 index (ref\_types)

Every circle is a shape, so the test only asks whether the reference is nil. Probably another class was meant.

Default: OFF, warning.

**Wrong**

```pascal
type
  TShape = class
  end;
  TCircle = class(TShape)
  end;

function IsShape(ACircle: TCircle): Boolean;
begin
  Result := ACircle is TShape;
end;
```

**Right**

```pascal
type
  TShape = class
  end;
  TCircle = class(TShape)
  end;

function IsShape(ACircle: TCircle): Boolean;
begin
  Result := Assigned(ACircle);
end;
```

## is-never-true

x is T that no object can answer yes to: two classes where neither descends from the other, or a sealed class against an interface it does not implement; the branch is dead. Proof only: both ancestries followed to the end; needs a 1.44 index (ref\_types), and a 1.46 parse for sealed

The two classes are unrelated, so no object is both. The branch behind the test never runs.

Default: OFF, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  IPrintable = interface
    ['{7D2A9C41-3E58-4B0A-9F16-8C5D1E2B4A70}']
    procedure Print;
  end;
  TInvoice = class sealed
  end;

function CanPrint(AInvoice: TInvoice): Boolean;
begin
  Result := AInvoice is IPrintable;
end;
```

**Right**

```pascal
type
  IPrintable = interface
    ['{7D2A9C41-3E58-4B0A-9F16-8C5D1E2B4A70}']
    procedure Print;
  end;
  TInvoice = class sealed(TInterfacedObject, IPrintable)
    procedure Print;
  end;

procedure TInvoice.Print;
begin
  Writeln('invoice');
end;

function CanPrint(AInvoice: TObject): Boolean;
begin
  Result := Supports(AInvoice, IPrintable);
end;
```

## layering-violation

Unit dependency crosses an architectural layer

A lower layer that uses a form can no longer be built, tested or reused without the user interface. The rule needs a file that names the layers and says which may use which: `drag-lint-layers.json` in the folder of the run, or `--layers <file>`. The wiki page lint-project shows it. Without that file the rule is silent.

Default: ON, warning.

**Wrong**

```text
unit OrderStore;        // data layer
uses
  OrderForm;            // user interface layer
```

**Right**

```text
unit OrderStore;        // data layer
type
  TOrderChanged = procedure(AOrderId: Integer) of object;
// The form assigns the event; the data layer does not know the form.
```

## lookup-source-filtered

A lookup field (a field-repository row with a DESTTABLE) takes its values from a dataset that may not hold every row of the table -- it has parameters, a master link, Filtered = True, a WHERE or a filter set in code, or the code proof is in doubt. DL never picks such a holder itself; the owner names it (the field's LookupDataSet or LOOKUP\_DATASET) and accepts the warning with a dl:ok lookup-source-filtered review on the field declaration (repo lookup-source prints the marker). OFF by default; needs the project index and a field repository (fieldRepository setting)

A lookup field reads its choices from a dataset that shows only a part of the table. Stored values outside that part appear empty.

Default: OFF, warning.

**Wrong**

```sql
SELECT ID, NAME FROM CUSTOMERS WHERE REGION = :REGION
```

**Right**

```sql
SELECT ID, NAME FROM CUSTOMERS
```

## member-could-be-private

Public member is only referenced inside its own unit; it could be private

A public member is a promise to other units. Nobody else uses this one, but everybody has to assume that somebody does.

Default: OFF, hint.

**Wrong**

```pascal
type
  TCounter = class
  public
    procedure Check;
    procedure Run;
  end;

procedure TCounter.Check;
begin
  Writeln('check');
end;

procedure TCounter.Run;
begin
  Check;
end;
```

**Right**

```pascal
type
  TCounter = class
  private
    procedure Check;
  public
    procedure Run;
  end;

procedure TCounter.Check;
begin
  Writeln('check');
end;

procedure TCounter.Run;
begin
  Check;
end;
```

## nullable-read-as-value

A nullable column read through AsInteger / AsFloat / AsDateTime / AsBoolean with no IsNull check in the routine: NULL reads as 0, False or 1899-12-30 (field repository)

A NULL in the column is read as 0. A missing value and a real zero can no longer be told apart.

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    function Discount: Double;
  end;

implementation

{$R *.dfm}

function TOrderModule.Discount: Double;
begin
  Result := Orders.FieldByName('DISCOUNT').AsFloat;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=DISCOUNT, FIELD_KIND=1, FIELD_TYPE=27
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    function Discount(ADefault: Double): Double;
  end;

implementation

{$R *.dfm}

function TOrderModule.Discount(ADefault: Double): Double;
begin
  Result := if Orders.FieldByName('DISCOUNT').IsNull then ADefault else Orders.FieldByName('DISCOUNT').AsFloat;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=DISCOUNT, FIELD_KIND=1, FIELD_TYPE=27
```

## opaque-to-analysis

A routine whose calls that do not provably leave the project are predominantly unresolvable -- impact analysis, call trees and dead-code detection are blind inside it. A fact about the limits of the index, not a defect; needs the library index

When the target of most calls cannot be found, impact analysis and search for dead code are blind for this routine.

Default: OFF, info.

**Wrong**

```text
procedure Run(const AObject: Variant);
begin
  AObject.Prepare;
  AObject.Execute;
  AObject.Finish;
end;
```

**Right**

```text
procedure Run(const AJob: IJob);
begin
  AJob.Prepare;
  AJob.Execute;
  AJob.Finish;
end;
```

## override-changes-default-param

An override, or the implementation of an interface method, declares another default value for a parameter -- the value a call passes then depends on the type of the variable

The default comes from the declared type of the variable, not from the object. The same method then gets another value depending on how it is called.

Default: OFF, warning.

**Wrong**

```pascal
type
  TBase = class
  public
    procedure Print(ACopies: Integer = 1); virtual;
  end;
  TLabel = class(TBase)
  public
    procedure Print(ACopies: Integer = 2); override;
  end;

procedure TBase.Print(ACopies: Integer);
begin
  Writeln(ACopies);
end;

procedure TLabel.Print(ACopies: Integer);
begin
  Writeln('label ', ACopies);
end;
```

**Right**

```pascal
type
  TBase = class
  public
    procedure Print(ACopies: Integer = 1); virtual;
  end;
  TLabel = class(TBase)
  public
    procedure Print(ACopies: Integer = 1); override;
  end;

procedure TBase.Print(ACopies: Integer);
begin
  Writeln(ACopies);
end;

procedure TLabel.Print(ACopies: Integer);
begin
  Writeln('label ', ACopies);
end;
```

## param-type-mismatch

A ParamByName accessor of another kind than the column the SQL binds the parameter to, or one that truncates the value it is given

The column is a date and the parameter gets text. The text is converted with the date format of the server or the driver, so 03/04 becomes another day, or the statement fails. The rule needs a field repository with the columns of the database.

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Shipping;

interface

uses
  FireDAC.Stan.Param, FireDAC.Comp.Client;

procedure SetShipped(AConnection: TFDConnection; AOrderId: Integer; const ADay: string);

implementation

procedure SetShipped(AConnection: TFDConnection; AOrderId: Integer; const ADay: string);
var
  Query: TFDQuery;
begin
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := AConnection;
    Query.SQL.Text := 'UPDATE ORDERS SET SHIPPED = :SHIPPED WHERE ID = :ID';
    Query.ParamByName('SHIPPED').AsString := ADay;
    Query.ParamByName('ID').AsInteger := AOrderId;
    Query.ExecSQL;
  finally
    Query.Free;
  end;
end;

end.
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIPPED, FIELD_KIND=1, FIELD_TYPE=12
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=8
```

**Right**

```pascal
unit Orders.Shipping;

interface

uses
  FireDAC.Stan.Param, FireDAC.Comp.Client;

procedure SetShipped(AConnection: TFDConnection; AOrderId: Integer; ADay: TDate);

implementation

procedure SetShipped(AConnection: TFDConnection; AOrderId: Integer; ADay: TDate);
var
  Query: TFDQuery;
begin
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := AConnection;
    Query.SQL.Text := 'UPDATE ORDERS SET SHIPPED = :SHIPPED WHERE ID = :ID';
    Query.ParamByName('SHIPPED').AsDate := ADay;
    Query.ParamByName('ID').AsInteger := AOrderId;
    Query.ExecSQL;
  finally
    Query.Free;
  end;
end;

end.
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIPPED, FIELD_KIND=1, FIELD_TYPE=12
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=8
```

## parameter-type-too-wide

A class-typed parameter whose routine uses only members an ancestor of the declared type already declares, proved by the narrow-param plan (not virtual, overloaded, published or an interface method; every use is a member read or call or a nil test): it could be declared as that ancestor, so callers are not tied to the wider type. Reports exactly the fixes of narrow-param --all --plan; the refusals are not findings. Skips library code, overrides, interface methods, published / form-bound handlers and routines taken as a method pointer. ON since 1.52, with an autofix through the compile gate; one dl:ok on the routine line reviews it

The routine asks for more than it uses. Callers with another kind of list cannot use it.

Default: OFF, warning.

**Wrong**

```pascal
type
  TStore = class
  private
    FCount: Integer;
  public
    constructor Create(ACount: Integer);
    property Count: Integer read FCount;
  end;
  TNamedStore = class(TStore)
  private
    FName: string;
  public
    property Name: string read FName write FName;
  end;

constructor TStore.Create(ACount: Integer);
begin
  inherited Create;
  FCount := ACount;
end;

function Size(AStore: TNamedStore): Integer;
begin
  Result := AStore.Count;
end;
```

**Right**

```pascal
type
  TStore = class
  private
    FCount: Integer;
  public
    constructor Create(ACount: Integer);
    property Count: Integer read FCount;
  end;

constructor TStore.Create(ACount: Integer);
begin
  inherited Create;
  FCount := ACount;
end;

function Size(AStore: TStore): Integer;
begin
  Result := AStore.Count;
end;
```

## platform-divergent-define

A conditional symbol tested by IFDEF/IFNDEF/defined() is defined for one platform (Win32/Win64) of a config and not the other -- the two builds compile different code

A symbol defined for one platform only makes the two builds compile different code. The difference shows on the platform nobody tests.

Default: ON, warning.

**Wrong**

```pascal
unit Startup;

interface

procedure Start;

implementation

procedure Start;
begin
  {$IFDEF AUDIT}
  Writeln('audit on');
  {$ENDIF}
end;

end.
```

```text
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Example.dpr</MainSource>
    <Base>True</Base>
  </PropertyGroup>
  <PropertyGroup Condition="('$(Platform)'=='Win32' and '$(Base)'=='true') or '$(Base_Win32)'!=''">
    <Base_Win32>true</Base_Win32>
    <Base>true</Base>
  </PropertyGroup>
  <PropertyGroup Condition="('$(Platform)'=='Win64' and '$(Base)'=='true') or '$(Base_Win64)'!=''">
    <Base_Win64>true</Base_Win64>
    <Base>true</Base>
  </PropertyGroup>
  <PropertyGroup Condition="'$(Base_Win32)'!=''">
    <DCC_Define>AUDIT;$(DCC_Define)</DCC_Define>
  </PropertyGroup>
  <ProjectExtensions><BorlandProject><Platforms><Platform value="Win32">True</Platform><Platform value="Win64">True</Platform></Platforms></BorlandProject></ProjectExtensions>
  <ItemGroup>
    <DelphiCompile Include="Example.dpr"><MainSource>MainSource</MainSource></DelphiCompile>
    <DCCReference Include="Startup.pas"/>
  </ItemGroup>
</Project>
```

**Right**

```pascal
unit Startup;

interface

procedure Start;

implementation

procedure Start;
begin
  {$IFDEF AUDIT}
  Writeln('audit on');
  {$ENDIF}
end;

end.
```

```text
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Example.dpr</MainSource>
    <DCC_Define>AUDIT;$(DCC_Define)</DCC_Define>
  </PropertyGroup>
  <ProjectExtensions><BorlandProject><Platforms><Platform value="Win32">True</Platform><Platform value="Win64">True</Platform></Platforms></BorlandProject></ProjectExtensions>
  <ItemGroup>
    <DelphiCompile Include="Example.dpr"><MainSource>MainSource</MainSource></DelphiCompile>
    <DCCReference Include="Startup.pas"/>
  </ItemGroup>
</Project>
```

## property-getter-with-effect

A property's read accessor is a method with a PROVEN self-field or global write (lazy initialisers and memos exempt) -- reading a property should not change state

Reading a property changes the object. A debugger watch or a second read gives another result.

Default: OFF, info.

**Wrong**

```pascal
type
  TTicket = class
  private
    FNumber: Integer;
    function GetNumber: Integer;
  public
    property Number: Integer read GetNumber;
  end;

function TTicket.GetNumber: Integer;
begin
  Inc(FNumber);
  Result := FNumber;
end;
```

**Right**

```pascal
type
  TTicket = class
  private
    FNumber: Integer;
  public
    function TakeNumber: Integer;
    property Number: Integer read FNumber;
  end;

function TTicket.TakeNumber: Integer;
begin
  Inc(FNumber);
  Result := FNumber;
end;
```

## query-name-with-effect

A Get\*/Is\*/Has\*/Find\*/Can\*/Should\* function has a PROVEN escaping effect (writes a field, global state or frees storage) -- a question that also changes something

A name that starts with Is promises a question. Calling it twice should not change anything.

Default: OFF, info.

**Wrong**

```pascal
type
  TDoor = class
  private
    FChecks: Integer;
    FOpen: Boolean;
  public
    procedure Open;
    procedure Reset;
    function IsOpen: Boolean;
  end;

procedure TDoor.Open;
begin
  FOpen := True;
end;

procedure TDoor.Reset;
begin
  FOpen := False;
  FChecks := 0;
end;

function TDoor.IsOpen: Boolean;
begin
  Inc(FChecks);
  Result := FOpen;
end;
```

**Right**

```pascal
type
  TDoor = class
  private
    FOpen: Boolean;
  public
    procedure Open;
    procedure Reset;
    function IsOpen: Boolean;
  end;

procedure TDoor.Open;
begin
  FOpen := True;
end;

procedure TDoor.Reset;
begin
  FOpen := False;
end;

function TDoor.IsOpen: Boolean;
begin
  Result := FOpen;
end;
```

## quit-from-thread

Thread code (Execute of a TThread descendant, a lambda passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future, TParallel.For) calls PostQuitMessage, Application.Terminate, Halt or ExitProcess outside Synchronize/Queue: the call ends the process or posts WM\_QUIT from the wrong thread; a quit reached over a called routine is not followed; a thread class nothing constructs is labelled (class never constructed) and reported as a hint; needs a 1.44 index (ref\_types) and the library index

PostQuitMessage ends the message loop of the calling thread only. Called in a task, the application keeps running.

Default: OFF, warning. The code uses `System.SysUtils, System.Classes, System.Threading, Winapi.Windows`.

**Wrong**

```pascal
procedure StopLater(const AOnError: TProc<string>);
begin
  TTask.Run(
    procedure
    begin
      try
        PostQuitMessage(0);
      except
        on E: Exception do
          AOnError(E.Message);
      end;
    end);
end;
```

**Right**

```pascal
procedure StopLater(const AOnError: TProc<string>);
begin
  TTask.Run(
    procedure
    begin
      try
        TThread.Queue(nil,
          procedure
          begin
            PostQuitMessage(0);
          end);
      except
        on E: Exception do
          AOnError(E.Message);
      end;
    end);
end;
```

**Delphi 5**

In older versions write a class that descends from TThread and put the work into its Execute. TThread.Queue is not there; the thread calls Synchronize with a method that has no parameters. Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.

## read-never-assigned

A field or global variable is read but nothing in the project assigns or creates it -- every read sees 0 / nil / empty. Writes through a hard cast T(X).F, an out / var argument, SetLength / Inc, a property write accessor, with, @, an initialiser, absolute or an initialization section count; published, default-section (DFM-streamed) and record fields and typed constants are never reported

A field that is read but never assigned always holds 0, nil or an empty string. The code compiles and runs, and the setting it stands for has no effect.

Default: ON, warning.

**Wrong**

```pascal
type
  TRetry = class
  private
    FMaxTries: Integer;
  public
    function MayRetry(ATries: Integer): Boolean;
  end;

function TRetry.MayRetry(ATries: Integer): Boolean;
begin
  Result := ATries < FMaxTries;
end;
```

**Right**

```pascal
type
  TRetry = class
  private
    FMaxTries: Integer;
  public
    constructor Create(AMaxTries: Integer);
    function MayRetry(ATries: Integer): Boolean;
  end;

constructor TRetry.Create(AMaxTries: Integer);
begin
  inherited Create;
  FMaxTries := AMaxTries;
end;

function TRetry.MayRetry(ATries: Integer): Boolean;
begin
  Result := ATries < FMaxTries;
end;
```

## repeated-string-literal

The same string literal of 9 or more characters is typed at 5 or more sites

A text typed in many places is changed in some of them and forgotten in others. One constant has one place to change.

Default: OFF, hint.

**Wrong**

```pascal
procedure Report;
begin
  Writeln('customer.name');
  Writeln('customer.name');
  Writeln('customer.name');
  Writeln('customer.name');
  Writeln('customer.name');
end;
```

**Right**

```pascal
procedure Report;
const
  NAME_FIELD = 'customer.name';
begin
  Writeln(NAME_FIELD);
  Writeln(NAME_FIELD);
  Writeln(NAME_FIELD);
  Writeln(NAME_FIELD);
  Writeln(NAME_FIELD);
end;
```

## repo-caption-drift

A DisplayLabel or grid column Caption that differs from the field repository

The same column has one name in the repository and another one in this form. The user takes them for two different things.

Default: ON, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCODE: TStringField
      FieldName = 'CODE'
      DisplayLabel = 'Number'
      Size = 10
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10, DISPLAY_LABEL=Order code
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCODE: TStringField
      FieldName = 'CODE'
      DisplayLabel = 'Order code'
      Size = 10
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10, DISPLAY_LABEL=Order code
```

## repo-grid-column-unknown-field

A live grid column bound to a field the field repository does not have for its table

The column is bound to a field that the table does not have. It stays empty, without any message.

Default: ON, warning.

**Wrong**

```dfm
object OrderForm: TOrderForm
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object Grid: TcxGrid
    object View: TcxGridDBTableView
      DataController.DataSource = OrderSource
      object ViewCODE: TcxGridDBColumn
        DataBinding.FieldName = 'KODE'
      end
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1
```

**Right**

```dfm
object OrderForm: TOrderForm
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object Grid: TcxGrid
    object View: TcxGridDBTableView
      DataController.DataSource = OrderSource
      object ViewCODE: TcxGridDBColumn
        DataBinding.FieldName = 'CODE'
      end
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1
```

## repo-persistent-field-unknown

A persistent data field the field repository does not have for its table

The form has a field that the table does not have. Opening the query fails with "Field not found".

Default: OFF, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersKODE: TStringField
      FieldName = 'KODE'
      Size = 10
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCODE: TStringField
      FieldName = 'CODE'
      Size = 10
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10
```

## repo-required-not-honoured

A NOT NULL repository column whose persistent field does not say Required = True

The column must have a value. Without Required the user hears of it only from the database, after he filled in everything.

Default: OFF, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCODE: TStringField
      FieldName = 'CODE'
      Size = 10
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10, NULL_FLAG=1
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCODE: TStringField
      FieldName = 'CODE'
      Required = True
      Size = 10
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10, NULL_FLAG=1
```

## repo-size-drift

A TStringField.Size or grid column MaxLength that differs from the repository CHAR\_LENGTH

The column holds 40 characters, the form still says 20. Opening the query can fail with a size mismatch, or the user cannot enter a text that the column would hold.

Default: ON, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersNOTE: TStringField
      FieldName = 'NOTE'
      Size = 20
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=NOTE, FIELD_KIND=1, CHAR_LENGTH=40
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersNOTE: TStringField
      FieldName = 'NOTE'
      Size = 40
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=NOTE, FIELD_KIND=1, CHAR_LENGTH=40
```

## repo-update-table-drift

An UpdateTableName that differs from the table the field repository recorded for the dataset

The grid shows orders, but the query writes its changes into another table.

Default: OFF, warning.

**Wrong**

```dfm
object OrderForm: TOrderForm
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'OFFERS'
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object Grid: TcxGrid
    object View: TcxGridDBTableView
      DataController.DataSource = OrderSource
      object ViewCODE: TcxGridDBColumn
        DataBinding.FieldName = 'CODE'
      end
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1
DL_FIELDS_INFO: TABLE_NAME=OFFERS, FIELD_NAME=CODE, FIELD_KIND=1
DL_GRID_COLUMNS: FORM_NAME=OrderForm, VIEW_NAME=View, COLUMN_NAME=ViewCODE, TABLE_NAME=ORDERS, FIELD_NAME=CODE, COLUMN_INDEX=0
DL_DATASETS_INFO: DS_ID=1, UPDATE_TABLE_NAME=ORDERS, KEY_FIELD=CODE
```

**Right**

```dfm
object OrderForm: TOrderForm
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object Grid: TcxGrid
    object View: TcxGridDBTableView
      DataController.DataSource = OrderSource
      object ViewCODE: TcxGridDBColumn
        DataBinding.FieldName = 'CODE'
      end
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1
DL_FIELDS_INFO: TABLE_NAME=OFFERS, FIELD_NAME=CODE, FIELD_KIND=1
DL_GRID_COLUMNS: FORM_NAME=OrderForm, VIEW_NAME=View, COLUMN_NAME=ViewCODE, TABLE_NAME=ORDERS, FIELD_NAME=CODE, COLUMN_INDEX=0
DL_DATASETS_INFO: DS_ID=1, UPDATE_TABLE_NAME=ORDERS, KEY_FIELD=CODE
```

## reset-misses-field

A parameterless Clear / Reset / Initialize sets most fields of its class to fixed values but leaves one out that other code changes -- the old value survives the reset

The object is used again after Reset. It still holds the error count of the last run.

Default: OFF, warning.

**Wrong**

```pascal
type
  TRunStatistics = class
  strict private
    FFiles: Integer;
    FBytes: Int64;
    FWarnings: Integer;
    FErrors: Integer;
  public
    procedure AddFile(ASize: Int64);
    procedure AddProblem(AIsError: Boolean);
    procedure Reset;
  end;

procedure TRunStatistics.AddFile(ASize: Int64);
begin
  FFiles := FFiles + 1;
  FBytes := FBytes + ASize;
end;

procedure TRunStatistics.AddProblem(AIsError: Boolean);
begin
  if AIsError then
    FErrors := FErrors + 1
  else
    FWarnings := FWarnings + 1;
  Writeln(FFiles, ' ', FBytes, ' ', FWarnings, ' ', FErrors);
end;

procedure TRunStatistics.Reset;
begin
  FFiles := 0;
  FBytes := 0;
  FWarnings := 0;
end;

procedure StartNextRun(AStatistics: TRunStatistics);
begin
  AStatistics.Reset;
end;
```

**Right**

```pascal
type
  TRunStatistics = class
  strict private
    FFiles: Integer;
    FBytes: Int64;
    FWarnings: Integer;
    FErrors: Integer;
  public
    procedure AddFile(ASize: Int64);
    procedure AddProblem(AIsError: Boolean);
    procedure Reset;
  end;

procedure TRunStatistics.AddFile(ASize: Int64);
begin
  FFiles := FFiles + 1;
  FBytes := FBytes + ASize;
end;

procedure TRunStatistics.AddProblem(AIsError: Boolean);
begin
  if AIsError then
    FErrors := FErrors + 1
  else
    FWarnings := FWarnings + 1;
  Writeln(FFiles, ' ', FBytes, ' ', FWarnings, ' ', FErrors);
end;

procedure TRunStatistics.Reset;
begin
  FFiles := 0;
  FBytes := 0;
  FWarnings := 0;
  FErrors := 0;
end;

procedure StartNextRun(AStatistics: TRunStatistics);
begin
  AStatistics.Reset;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## rtti-unavailable

A declaration loses classic or extended RTTI: an enum whose explicit ordinals are not contiguous from 0 (no type info, E2134) and a published property of such a type; a published property of a record type (TWriter skips it; info when DefineProperties streams it); $RTTI EXPLICIT without vcPublic / vcPublished, $M- / $TYPEINFO OFF over a published class, $WEAKLINKRTTI ON in a unit declaring components; a published section on a class without TPersistent ancestry or $M+. The message starts with the sub-kind

An enumeration with its own numbers that leave gaps has no type information. A published property of that type cannot be streamed or shown in the Object Inspector.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TPriority = (prLow = 1, prHigh = 10);

  TTask = class(TPersistent)
  private
    FPriority: TPriority;
  published
    property Priority: TPriority read FPriority write FPriority;
  end;
```

**Right**

```pascal
type
  TPriority = (prLow, prHigh);

  TTask = class(TPersistent)
  private
    FPriority: TPriority;
  published
    property Priority: TPriority read FPriority write FPriority;
  end;
```

## schema-length-bound

Copy(x, i, N) assigned to a resolved column target, or .Size / .MaxLength := N on a resolved field, where N exceeds the column's char length in the field repository; or a DFM TStringField / TWideStringField whose Size (default 20) differs from it

The code cuts the text at 80 characters, but the column holds 40. A longer text still ends in a database error.

Default: ON, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure SetNote(const AText: string);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.SetNote(const AText: string);
begin
  Orders.FieldByName('NOTE').AsString := Copy(AText, 1, 80);
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=NOTE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=40
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure SetNote(const AText: string);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.SetNote(const AText: string);
begin
  Orders.FieldByName('NOTE').AsString := Copy(AText, 1, 40);
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=NOTE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=40
```

## schema-maxlen-drift

A \<TABLE>\_\<FIELD>\_MAXLEN constant differs from the column's char length in the field repository, or a string literal longer than the char length is assigned to a resolved column target (link-orm field / property, DFM persistent field, FieldByName on a dataset whose table the .dfm names)

Somebody made the column shorter, the constant stayed. Every check with it lets texts through that the database refuses.

Default: ON, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

const
  ORDERS_NOTE_MAXLEN = 80;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure SetNote(const AText: string);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.SetNote(const AText: string);
begin
  Orders.FieldByName('NOTE').AsString := Copy(AText, 1, ORDERS_NOTE_MAXLEN);
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=NOTE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=40
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

const
  ORDERS_NOTE_MAXLEN = 40;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure SetNote(const AText: string);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.SetNote(const AText: string);
begin
  Orders.FieldByName('NOTE').AsString := Copy(AText, 1, ORDERS_NOTE_MAXLEN);
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=NOTE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=40
```

## schema-precision-loss

A field read that loses digits of the column: AsInteger on BIGINT or NUMERIC, AsFloat on DECFLOAT(34) (field repository)

The column is a BIGINT. AsInteger keeps only 32 bits, so a large number comes back as another number.

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    function SerialOf: Int64;
  end;

implementation

{$R *.dfm}

function TOrderModule.SerialOf: Int64;
begin
  Result := Orders.FieldByName('SERIAL').AsInteger;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SERIAL, FIELD_KIND=1, FIELD_TYPE=16
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    function SerialOf: Int64;
  end;

implementation

{$R *.dfm}

function TOrderModule.SerialOf: Int64;
begin
  Result := Orders.FieldByName('SERIAL').AsLargeInt;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SERIAL, FIELD_KIND=1, FIELD_TYPE=16
```

## schema-required-not-set

An INSERT that leaves out a NOT NULL column without default, trigger or sequence (field repository)

The column CODE must have a value and has no default. This insert fails every time.

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure Add(AID: Integer);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.Add(AID: Integer);
begin
  Orders.SQL.Text := 'insert into ORDERS (ID) values (:ID)';
  Orders.ParamByName('ID').AsInteger := AID;
  Orders.ExecSQL;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=8, NULL_FLAG=1
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=10, NULL_FLAG=1
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure Add(AID: Integer; const ACode: string);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.Add(AID: Integer; const ACode: string);
begin
  Orders.SQL.Text := 'insert into ORDERS (ID, CODE) values (:ID, :CODE)';
  Orders.ParamByName('ID').AsInteger := AID;
  Orders.ParamByName('CODE').AsString := ACode;
  Orders.ExecSQL;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=8, NULL_FLAG=1
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=10, NULL_FLAG=1
```

## schema-type-mismatch

A field accessor or persistent field class that clashes with the column type in the field repository

The column holds text. AsInteger converts it, and raises an exception at the first order code with a letter in it.

Default: ON, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    function CodeOf: Integer;
  end;

implementation

{$R *.dfm}

function TOrderModule.CodeOf: Integer;
begin
  Result := Orders.FieldByName('CODE').AsInteger;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=10
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    function CodeOf: string;
  end;

implementation

{$R *.dfm}

function TOrderModule.CodeOf: string;
begin
  Result := Orders.FieldByName('CODE').AsString;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=10
```

## schema-unknown-column

A field, select item or INSERT column that the table does not have in the field repository

The table has no column of this name. FieldByName raises an exception, but only when a user gets to this place.

Default: ON, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    function NoteOf: string;
  end;

implementation

{$R *.dfm}

function TOrderModule.NoteOf: string;
begin
  Result := Orders.FieldByName('NOTES').AsString;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=NOTE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=40
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    function NoteOf: string;
  end;

implementation

{$R *.dfm}

function TOrderModule.NoteOf: string;
begin
  Result := Orders.FieldByName('NOTE').AsString;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=NOTE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=40
```

## sent-not-handled

A protocol command (enum value) the project sends through a transport unit (Pipes.\* / uPipe\* / uBroadcast\*) that the counterpart index never handles; lint-all with --counterpart-db \<index> only

The client sends a command that the server does not know. The server ignores it or closes the connection, and the order is not deleted.

Default: ON, warning.

**Wrong**

```pascal
unit Shop.Client;

interface

uses
  Pipes.Commands;

procedure DeleteOrder(AID: Integer);

implementation

procedure DeleteOrder(AID: Integer);
begin
  SendCommand(scDelete, AID);
end;

end.
```

```pascal
unit Pipes.Commands;

interface

type
  TShopCommand = (scLoad, scDelete);

procedure SendCommand(ACommand: TShopCommand; AID: Integer);
procedure HandleCommand(ACommand: TShopCommand; AID: Integer);

implementation

procedure SendCommand(ACommand: TShopCommand; AID: Integer);
begin
  Writeln(Ord(ACommand), ' ', AID);
end;

procedure HandleCommand(ACommand: TShopCommand; AID: Integer);
begin
  if ACommand = scLoad then
    Writeln('load ', AID);
end;

end.
```

**Right**

```pascal
unit Shop.Client;

interface

uses
  Pipes.Commands;

procedure DeleteOrder(AID: Integer);

implementation

procedure DeleteOrder(AID: Integer);
begin
  SendCommand(scDelete, AID);
end;

end.
```

```pascal
unit Pipes.Commands;

interface

type
  TShopCommand = (scLoad, scDelete);

procedure SendCommand(ACommand: TShopCommand; AID: Integer);
procedure HandleCommand(ACommand: TShopCommand; AID: Integer);

implementation

procedure SendCommand(ACommand: TShopCommand; AID: Integer);
begin
  Writeln(Ord(ACommand), ' ', AID);
end;

procedure HandleCommand(ACommand: TShopCommand; AID: Integer);
begin
  case ACommand of
    scLoad: Writeln('load ', AID);
    scDelete: Writeln('delete ', AID);
  end;
end;

end.
```

## side-effect-in-short-circuit

A routine with a PROVEN effect is called in the right operand of a Boolean and/or -- short-circuit evaluation skips it whenever the left operand decides the result

The second call is skipped when the first one already decides the result, so its effect happens only sometimes.

Default: OFF, info.

**Wrong**

```pascal
type
  TForm = class
  private
    FSaved: Integer;
  public
    function Save: Boolean;
    function SaveBoth(AFirst: Boolean): Boolean;
  end;

function TForm.Save: Boolean;
begin
  Inc(FSaved);
  Result := True;
end;

function TForm.SaveBoth(AFirst: Boolean): Boolean;
begin
  Result := AFirst or Save;
end;
```

**Right**

```pascal
type
  TForm = class
  private
    FSaved: Integer;
  public
    function Save: Boolean;
    function SaveBoth(AFirst: Boolean): Boolean;
  end;

function TForm.Save: Boolean;
begin
  Inc(FSaved);
  Result := True;
end;

function TForm.SaveBoth(AFirst: Boolean): Boolean;
var
  Saved: Boolean;
begin
  Saved := Save;
  Result := AFirst or Saved;
end;
```

## speculative-generality

An interface with exactly one implementor, or a class with exactly one direct descendant, counted inside this index -- the `metrics` single-heir section as a rule; one finding per base type; a heir outside the index is not seen. OFF by default

An interface with one implementor adds a layer to read through without a second choice behind it.

Default: OFF, hint.

**Wrong**

```pascal
type
  IPrinter = interface
    ['{5C1D8B9E-3A47-4F2D-9B60-7E8A1C4D2F53}']
    procedure Print;
  end;

  TPrinter = class(TInterfacedObject, IPrinter)
    procedure Print;
  end;

procedure TPrinter.Print;
begin
  Writeln('page');
end;
```

**Right**

```pascal
type
  TPrinter = class
    procedure Print;
  end;

procedure TPrinter.Print;
begin
  Writeln('page');
end;
```

## ui-access-in-thread-transitive

A TThread.Execute reaches, through resolved calls not marshalled by Synchronize/Queue, a routine that touches the UI -- the call path is printed

Only the main thread may touch a window. Here the thread does it through another method, so it does not show where the thread is written.

Default: ON, warning. The code uses `System.Classes, System.IOUtils, System.SysUtils, Vcl.Forms`.

**Wrong**

```pascal
type
  TCountThread = class(TThread)
  strict private
    FForm: TForm;
    procedure ShowDone;
  protected
    procedure Execute; override;
  public
    constructor Create(AForm: TForm);
  end;

procedure LogError(const AText: string);
begin
  TFile.AppendAllText(ChangeFileExt(ParamStr(0), '.log'), AText + sLineBreak, TEncoding.UTF8);
end;

constructor TCountThread.Create(AForm: TForm);
begin
  inherited Create(False);
  FForm := AForm;
end;

procedure TCountThread.ShowDone;
begin
  FForm.Caption := 'done';
end;

procedure TCountThread.Execute;
begin
  try
    Sleep(1000);
    ShowDone;
  except
    on E: Exception do
      LogError(E.Message);
  end;
end;
```

**Right**

```pascal
type
  TCountThread = class(TThread)
  strict private
    FForm: TForm;
    procedure ShowDone;
  protected
    procedure Execute; override;
  public
    constructor Create(AForm: TForm);
  end;

procedure LogError(const AText: string);
begin
  TFile.AppendAllText(ChangeFileExt(ParamStr(0), '.log'), AText + sLineBreak, TEncoding.UTF8);
end;

constructor TCountThread.Create(AForm: TForm);
begin
  inherited Create(False);
  FForm := AForm;
end;

procedure TCountThread.ShowDone;
begin
  FForm.Caption := 'done';
end;

procedure TCountThread.Execute;
begin
  try
    Sleep(1000);
    Synchronize(ShowDone);
  except
    on E: Exception do
      LogError(E.Message);
  end;
end;
```

**Delphi 5**

TFile and TPath came with Delphi 2010. Read and write the text with a TStringList, and join a folder and a name with `IncludeTrailingBackslash(Folder) + Name`. TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows. `strict private` came with Delphi 2005. In older versions write `private`.

## ui-access-in-thread-typed

Thread code (Execute of any TThread descendant, a lambda or routine passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future, TParallel.For) reads, writes or calls a member of a receiver whose static type descends from TControl, TCustomForm, TFmxObject, or is TApplication/TScreen, directly or over resolved calls, outside Synchronize/Queue; needs a 1.44 index (ref\_types) and the library index; a thread class nothing constructs is labelled (class never constructed) and reported as a hint

The task runs in another thread, and only the main thread may touch a form. It works most of the time, and then a window hangs or stays half painted.

Default: ON, warning. The code uses `Winapi.Windows, System.Classes, System.SysUtils, Vcl.Forms`.

**Wrong**

```pascal
type
  TStatusForm = class(TForm)
  public
    procedure ShowState(const AText: string);
  end;

procedure TStatusForm.ShowState(const AText: string);
begin
  Caption := AText;
end;

procedure Log(const AText: string);
begin
  OutputDebugString(PChar(AText));
end;

procedure StartImport(AForm: TStatusForm);
begin
  TThread.CreateAnonymousThread(
    procedure
    begin
      try
        AForm.ShowState('done');
      except
        on E: Exception do
          Log(E.Message);
      end;
    end).Start;
end;
```

**Right**

```pascal
type
  TStatusForm = class(TForm)
  public
    procedure ShowState(const AText: string);
  end;

procedure TStatusForm.ShowState(const AText: string);
begin
  Caption := AText;
end;

procedure Log(const AText: string);
begin
  OutputDebugString(PChar(AText));
end;

procedure StartImport(AForm: TStatusForm);
begin
  TThread.CreateAnonymousThread(
    procedure
    begin
      try
        TThread.Queue(nil,
          procedure
          begin
            AForm.ShowState('done');
          end);
      except
        on E: Exception do
          Log(E.Message);
      end;
    end).Start;
end;
```

**Delphi 5**

In older versions write a class that descends from TThread and put the work into its Execute. TThread.Queue is not there; the thread calls Synchronize with a method that has no parameters. Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.

## unit-not-in-dpr

Unit in the compile closure (library / third-party roots excluded) but not listed in the .dpr / .dproj

The compiler finds the unit through the search path, and the project manager does not show it. On another computer it finds another copy, or none.

Default: ON, warning.

**Wrong**

```pascal
program Shop;

{$APPTYPE CONSOLE}

uses
  Shop.Orders in 'Shop.Orders.pas';

begin
  PrintOrder(2);
end.
```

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

**Right**

```pascal
program Shop;

{$APPTYPE CONSOLE}

uses
  Shop.Prices in 'Shop.Prices.pas',
  Shop.Orders in 'Shop.Orders.pas';

begin
  PrintOrder(2);
end.
```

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

## unit-not-in-library

Third-party unit the project compiles via its search path is neither a project member nor in the library

The project compiles only where this search path exists. A unit from another folder belongs to the project, or its folder belongs to the library path of the IDE.

Default: ON, warning.

**Wrong**

```pascal
program Shop;

{$APPTYPE CONSOLE}

uses
  Tools.Barcode;  { found only through the search path of this one project }

begin
  Writeln(BarcodeText(12));
end.
```

```pascal
unit Tools.Barcode;

interface

function BarcodeText(ANumber: Integer): string;

implementation

uses
  System.SysUtils;

function BarcodeText(ANumber: Integer): string;
begin
  Result := '*' + ANumber.ToString + '*';
end;

end.
```

**Right**

```pascal
program Shop;

{$APPTYPE CONSOLE}

uses
  Tools.Barcode in 'Tools.Barcode.pas';

begin
  Writeln(BarcodeText(12));
end.
```

```pascal
unit Tools.Barcode;

interface

function BarcodeText(ANumber: Integer): string;

implementation

uses
  System.SysUtils;

function BarcodeText(ANumber: Integer): string;
begin
  Result := '*' + ANumber.ToString + '*';
end;

end.
```

**Delphi 5**

ToString of a number came with Delphi XE3. In older versions use IntToStr.

## unit-used-by-no-unit

Unit is listed only by the program file and nothing reaches it (no uses, no reference, no self-registration)

The unit is only in the project file. Nobody calls it, but everybody still reads and repairs it.

Default: ON, warning.

**Wrong**

```pascal
program Shop;

{$APPTYPE CONSOLE}

uses
  Shop.OldPrices in 'Shop.OldPrices.pas',
  Shop.Prices in 'Shop.Prices.pas',
  Shop.Orders in 'Shop.Orders.pas';

begin
  PrintOrder(2);
end.
```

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

```pascal
unit Shop.OldPrices;

interface

function OldTotal(ACount: Integer): Integer;

implementation

function OldTotal(ACount: Integer): Integer;
begin
  Result := ACount * 2;
end;

end.
```

**Right**

```pascal
program Shop;

{$APPTYPE CONSOLE}

uses
  Shop.Prices in 'Shop.Prices.pas',
  Shop.Orders in 'Shop.Orders.pas';

begin
  PrintOrder(2);
end.
```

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

## unused-enum-value

An enum value nothing in the project names, in an enum type with no implicit use (Low/High, Succ/Pred, casts, Ord, RTTI, a streamed property) -- one finding per value, the decision per type. A filler value named for its own ordinal (Dummy0 at 0) is exempt; one dl:ok on the TYPE line reviews every value

A value that nothing names is left over from a feature, or a case for it is missing.

Default: ON, hint.

**Wrong**

```pascal
type
  TState = (stIdle, stBusy, stPaused);

function IsActive(AState: TState): Boolean;
begin
  Result := (AState = stBusy) and (AState <> stIdle);
end;
```

**Right**

```pascal
type
  TState = (stIdle, stBusy);

function IsActive(AState: TState): Boolean;
begin
  Result := (AState = stBusy) and (AState <> stIdle);
end;
```

## unused-global

A unit-level const, var or type, or an implementation-only free function / procedure (1.51), that no ref names. By default only the implementation section is judged (2.18): its names are unit-private, so the check is exact; the setting sections = all adds interface-section const/var/type that need no ref in ANY file. Name-keyed and conservative; ON by default; an interface symbol of a unit other projects list (dl:shared header or a manifest project whose index holds the unit) is reported only when none of them names it, and not at all when one of their indexes is missing or stale, or when a project with no index found in the repository lists the unit (1.68 NOISE-2)

A constant or variable that nothing uses is left over from a change and makes the reader look for its use.

Default: ON, hint.

**Wrong**

```pascal
unit Prices;

interface

function Gross(ANet: Currency): Currency;

implementation

const
  TAX_RATE = 0.2;
  OLD_RATE = 0.18;

function Gross(ANet: Currency): Currency;
begin
  Result := ANet * (1 + TAX_RATE);
end;

end.
```

**Right**

```pascal
unit Prices;

interface

function Gross(ANet: Currency): Currency;

implementation

const
  TAX_RATE = 0.2;

function Gross(ANet: Currency): Currency;
begin
  Result := ANet * (1 + TAX_RATE);
end;

end.
```

## unused-private-member

Private member is never referenced

A private member that nothing uses cannot be used from outside either. It is dead code.

Default: ON, warning.

**Wrong**

```pascal
type
  TCounter = class
  private
    FCount: Integer;
    FLegacy: Integer;
  public
    procedure Add;
    property Count: Integer read FCount;
  end;

procedure TCounter.Add;
begin
  Inc(FCount);
end;
```

**Right**

```pascal
type
  TCounter = class
  private
    FCount: Integer;
  public
    procedure Add;
    property Count: Integer read FCount;
  end;

procedure TCounter.Add;
begin
  Inc(FCount);
end;
```

## unused-public-symbol

Public symbol is never referenced

Nobody calls HalfTotal. A public routine looks as if other units need it, so nobody dares to change it. Only routines of the unit are reported, not methods of a class: a method can be reached with no call in the source (an event handler named in a form file, an override called through its ancestor, a published method found by RTTI), so that nobody calls it proves nothing.

Default: OFF, info.

**Wrong**

```pascal
program Shop;

{$APPTYPE CONSOLE}

uses
  Shop.Prices in 'Shop.Prices.pas';

begin
  Writeln(Total(2));
end.
```

```pascal
unit Shop.Prices;

interface

function Total(ACount: Integer): Integer;
function HalfTotal(ACount: Integer): Integer;

implementation

function Total(ACount: Integer): Integer;
begin
  Result := ACount * 4;
end;

function HalfTotal(ACount: Integer): Integer;
begin
  Result := ACount * 2;
end;

end.
```

**Right**

```pascal
program Shop;

{$APPTYPE CONSOLE}

uses
  Shop.Prices in 'Shop.Prices.pas';

begin
  Writeln(Total(2));
end.
```

```pascal
unit Shop.Prices;

interface

function Total(ACount: Integer): Integer;

implementation

function Total(ACount: Integer): Integer;
begin
  Result := ACount * 4;
end;

end.
```

## unused-unit-in-uses

Unit in uses is never referenced

Nothing of Shop.Prices is used here. The entry costs compile time, and it tells the reader about a dependency that does not exist.

Default: ON, warning.

**Wrong**

```pascal
unit Shop.Orders;

interface

procedure PrintOrder(ACount: Integer);

implementation

uses
  Shop.Prices;

procedure PrintOrder(ACount: Integer);
begin
  Writeln(ACount);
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

procedure PrintOrder(ACount: Integer);
begin
  Writeln(ACount);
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

## upcast-then-downcast

TLeaf(TBase(x)) or (x as TBase) as TLeaf where x already is a TBase: the inner cast adds nothing and the outer one is unchecked narrowing; needs a 1.44 index (ref\_types)

The inner cast adds nothing, and the outer one is an unchecked narrowing that hides the real type of the variable.

Default: ON, warning.

**Wrong**

```pascal
type
  TShape = class
  end;

  TCircle = class(TShape)
    Radius: Double;
  end;

function RadiusOf(ACircle: TCircle): Double;
begin
  Result := TCircle(TShape(ACircle)).Radius;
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

function RadiusOf(ACircle: TCircle): Double;
begin
  Result := ACircle.Radius;
end;
```

## used-unit-not-resolvable

Used unit resolves to no known unit (project/library/alias)

The unit was renamed or its folder is not in the project. The compiler stops here, and until then every search in this unit misses something.

Default: ON, warning.

**Wrong**

```pascal
unit Shop.Orders;

interface

procedure PrintOrder(ACount: Integer);

implementation

uses
  Shop.PriceList;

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

## uses-global-census

How many of a used unit's globals and consts this unit actually draws, against how many that unit declares -- acknowledge a travels-together pair with // dl:unit \<unit> accepted

The unit takes in a long list of constants for only one of them. The one value belongs where it is used.

Default: OFF, info.

**Wrong**

```pascal
unit Shop.Orders;

interface

function Total(ACount: Integer): Integer;

implementation

uses
  Shop.Rates;

function Total(ACount: Integer): Integer;
begin
  Result := ACount * RATE_3;
end;

end.
```

```pascal
unit Shop.Rates;

interface

const
  RATE_1 = 1;
  RATE_2 = 2;
  RATE_3 = 3;
  RATE_4 = 4;
  RATE_5 = 5;
  RATE_6 = 6;
  RATE_7 = 7;
  RATE_8 = 8;
  RATE_9 = 9;
  RATE_10 = 10;

implementation

end.
```

**Right**

```pascal
unit Shop.Orders;

interface

function Total(ACount: Integer): Integer;

implementation

const
  ORDER_RATE = 3;

function Total(ACount: Integer): Integer;
begin
  Result := ACount * ORDER_RATE;
end;

end.
```

## uses-movable-to-implementation

Interface uses entry is needed only by the implementation section -- move it to cut coupling and compile time

Only the implementation needs Shop.Prices. In the interface it makes every unit that uses Shop.Orders wait for it, and it is one step towards a circular reference.

Default: ON, hint.

**Wrong**

```pascal
unit Shop.Orders;

interface

uses
  Shop.Prices;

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

## virtual-never-overridden

Virtual method with no override anywhere in the project -- the virtual dispatch buys nothing

A virtual method that nothing overrides costs an indirect call and tells the reader to look for overrides.

Default: OFF, hint.

**Wrong**

```pascal
type
  TPrinter = class
  public
    procedure Print; virtual;
  end;

procedure TPrinter.Print;
begin
  Writeln('page');
end;
```

**Right**

```pascal
type
  TPrinter = class
  public
    procedure Print;
  end;

procedure TPrinter.Print;
begin
  Writeln('page');
end;
```

## with-on-temporary

with TFoo.Create do where the body never frees the object and no owner takes it: the only name it had is gone, so it leaks; needs a 1.44 index (ref\_types)

The object has no name apart from the with block, so nothing can free it and it leaks.

Default: ON, warning.

**Wrong**

```pascal
type
  TPrinter = class
  private
    FCopies: Integer;
  public
    procedure Print;
    property Copies: Integer read FCopies write FCopies;
  end;

procedure TPrinter.Print;
begin
  Writeln(Copies);
end;

procedure PrintTwice;
begin
  with TPrinter.Create do
  begin
    Copies := 2;
    Print;
  end;
end;
```

**Right**

```pascal
type
  TPrinter = class
  private
    FCopies: Integer;
  public
    procedure Print;
    property Copies: Integer read FCopies write FCopies;
  end;

procedure TPrinter.Print;
begin
  Writeln(Copies);
end;

procedure PrintTwice;
var
  Printer: TPrinter;
begin
  Printer := TPrinter.Create;
  try
    Printer.Copies := 2;
    Printer.Print;
  finally
    Printer.Free;
  end;
end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
