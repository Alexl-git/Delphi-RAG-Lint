unit uStore;

/// <summary>Customers and orders in memory, kept in one text file.</summary>

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.Classes,
  System.Generics.Collections,
  uCustomers,
  uOrders,
  uSettings;

const
  /// <summary>Posted to the notify window after every change of the data.</summary>
  WM_STORE_CHANGED = WM_APP + 1;

type
  /// <summary>Owns all customers and orders.</summary>
  TDataStore = class
  private
    FFileName: string;
    FNotifyWindow: HWND;
    FModified: Boolean;
    FLastSaved: TDateTime;
    FCustomers: TObjectList<TCustomer>;
    FOrders: TObjectList<TOrder>;
    procedure ReadLine(AFields: TStrings);
    procedure ReadCustomer(AFields: TStrings);
    procedure ReadOrder(AFields: TStrings);
    procedure ReadItem(AFields: TStrings);
    procedure WriteCustomers(ALines: TStrings);
    procedure WriteOrders(ALines: TStrings);
    procedure FillSampleData;
  public
    /// <summary>Constructor of an empty store.</summary>
    /// <param name="ASettings">The settings; names the data file.</param>
    constructor Create(ASettings: TSettings);
    /// <summary>Frees customers and orders.</summary>
    destructor Destroy; override;
    /// <summary>Reads the data file, or fills sample data when there is none.</summary>
    procedure Load;
    /// <summary>Writes the data file.</summary>
    procedure Save;
    /// <summary>Marks the data as changed and tells the notify window.</summary>
    procedure Changed;
    /// <summary>Looks a customer up.</summary>
    /// <param name="AId">Customer number.</param>
    /// <returns>The customer, or nil.</returns>
    function FindCustomer(AId: Integer): TCustomer;
    /// <summary>A new customer number.</summary>
    /// <returns>One more than the highest number in use.</returns>
    function NextCustomerId: Integer;
    /// <summary>A new order number.</summary>
    /// <returns>One more than the highest number in use.</returns>
    function NextOrderId: Integer;
    /// <summary>Removes a customer together with his orders.</summary>
    /// <param name="ACustomer">A customer of this store.</param>
    procedure DeleteCustomer(ACustomer: TCustomer);
    /// <summary>Window that gets WM_STORE_CHANGED.</summary>
    property NotifyWindow: HWND read FNotifyWindow write FNotifyWindow;
    /// <summary>True when there are changes that are not saved.</summary>
    property Modified: Boolean read FModified;
    /// <summary>All customers.</summary>
    property Customers: TObjectList<TCustomer> read FCustomers;
    /// <summary>All orders.</summary>
    property Orders: TObjectList<TOrder> read FOrders;
  end;

/// <summary>The folder of the data and settings files.</summary>
/// <returns>The folder of the program.</returns>
function DefaultDataFolder: string;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Math;

const
  Separator: Char = '|';
  TagCustomer = 'C';
  TagOrder = 'O';
  TagItem = 'I';
  FieldsCustomer = 7;
  FieldsOrder = 5;
  FieldsItem = 5;

function DefaultDataFolder: string;
begin
  Result := ExtractFilePath(ParamStr(0));
end;

function JoinFields(const AFields: TArray<string>): string;
begin
  Result := string.Join(Separator, AFields);
end;

constructor TDataStore.Create(ASettings: TSettings);
begin
  inherited Create;
  FFileName := DefaultDataFolder + ASettings.DataFileName;
  FCustomers := TObjectList<TCustomer>.Create(True);
  FOrders := TObjectList<TOrder>.Create(True);
end;

destructor TDataStore.Destroy;
begin
  FOrders.Free;
  FCustomers.Free;
  inherited Destroy;
end;

procedure TDataStore.Load;
var
  Lines, Fields: TStringList;
begin
  if not FileExists(FFileName) then
  begin
    FillSampleData;
    Exit;
  end;
  Lines := TStringList.Create;
  try
    Fields := TStringList.Create;
    try
      Fields.Delimiter := Separator;
      Fields.StrictDelimiter := True;
      Lines.LoadFromFile(FFileName, TEncoding.UTF8);
      for var Line in Lines do
      begin
        Fields.DelimitedText := Line;
        ReadLine(Fields);
      end;
    finally
      Fields.Free;
    end;
  finally
    Lines.Free;
  end;
end;

procedure TDataStore.ReadLine(AFields: TStrings);
begin
  if AFields.Count = 0 then
    Exit;
  if (AFields[0] = TagCustomer) and (AFields.Count = FieldsCustomer) then
    ReadCustomer(AFields)
  else if (AFields[0] = TagOrder) and (AFields.Count = FieldsOrder) then
    ReadOrder(AFields)
  else if (AFields[0] = TagItem) and (AFields.Count = FieldsItem) then
    ReadItem(AFields);
end;

procedure TDataStore.ReadCustomer(AFields: TStrings);
var
  Customer: TCustomer;
  Grade: Integer;
begin
  Customer := TCustomer.Create;
  Customer.Id := StrToIntDef(AFields[1], 0);
  Customer.Name := AFields[2];
  Customer.City := AFields[3];
  Customer.Email := AFields[4];
  Grade := StrToIntDef(AFields[5], 0);
  if InRange(Grade, Ord(Low(TCustomerGrade)), Ord(High(TCustomerGrade))) then
    Customer.Grade := TCustomerGrade(Grade);
  Customer.CreditLimit := StrToCurrDef(AFields[6], 0, TFormatSettings.Invariant);
  FCustomers.Add(Customer);
end;

procedure TDataStore.ReadOrder(AFields: TStrings);
var
  Order: TOrder;
begin
  Order := TOrder.Create;
  Order.Id := StrToIntDef(AFields[1], 0);
  Order.CustomerId := StrToIntDef(AFields[2], 0);
  Order.OrderDate := ISO8601ToDate(AFields[3]);
  Order.Paid := AFields[4] = '1';
  FOrders.Add(Order);
end;

procedure TDataStore.ReadItem(AFields: TStrings);
var
  OrderId: Integer;
begin
  OrderId := StrToIntDef(AFields[1], 0);
  for var Order in FOrders do
    if Order.Id = OrderId then
      Order.AddItem(AFields[2], StrToIntDef(AFields[3], 0), StrToCurrDef(AFields[4], 0, TFormatSettings.Invariant));
end;

procedure TDataStore.Save;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    WriteCustomers(Lines);
    WriteOrders(Lines);
    Lines.SaveToFile(FFileName, TEncoding.UTF8);
    FLastSaved := Now;
    FModified := False;
  finally
    Lines.Free;
  end;
end;

procedure TDataStore.WriteCustomers(ALines: TStrings);
begin
  for var Customer in FCustomers do
    ALines.Add(JoinFields([TagCustomer, IntToStr(Customer.Id), Customer.Name, Customer.City,
      Customer.Email, IntToStr(Ord(Customer.Grade)), CurrToStr(Customer.CreditLimit, TFormatSettings.Invariant)]));
end;

procedure TDataStore.WriteOrders(ALines: TStrings);
begin
  for var Order in FOrders do
  begin
    ALines.Add(JoinFields([TagOrder, IntToStr(Order.Id), IntToStr(Order.CustomerId),
      DateToISO8601(Order.OrderDate), IntToStr(Ord(Order.Paid))]));
    for var Item in Order.Items do
      ALines.Add(JoinFields([TagItem, IntToStr(Order.Id), Item.Product, IntToStr(Item.Quantity),
        CurrToStr(Item.Price, TFormatSettings.Invariant)]));
  end;
end;

procedure TDataStore.Changed;
begin
  FModified := True;
  if FNotifyWindow <> 0 then
    PostMessage(FNotifyWindow, WM_STORE_CHANGED, 0, 0);
end;

function TDataStore.FindCustomer(AId: Integer): TCustomer;
begin
  Result := nil;
  for var Customer in FCustomers do
    if Customer.Id = AId then
      Exit(Customer);;
end;

function TDataStore.NextCustomerId: Integer;
begin
  Result := 1;
  for var Customer in FCustomers do
    if Customer.Id >= Result then
      Result := Customer.Id + 1;
end;

function TDataStore.NextOrderId: Integer;
begin
  Result := 1;
  for var Order in FOrders do
    if Order.Id >= Result then
      Result := Order.Id + 1;
end;

procedure TDataStore.DeleteCustomer(ACustomer: TCustomer);
begin
  for var Index := FOrders.Count - 1 downto 0 do
    if FOrders[Index].CustomerId = ACustomer.Id then
      FOrders.Delete(Index);
  FCustomers.Remove(ACustomer);
  Changed;
end;

procedure TDataStore.FillSampleData;
const
  SampleLines: array[0..9] of string = (
    'C|1|Baker and Sons|Hamburg|orders@baker.example|2|5000',
    'C|2|Nordlicht Studio|Kiel|office@nordlicht.example|1|1500',
    'C|3|Weber Dental|Bremen|praxis@weber.example|0|0',
    'O|1|1|2026-11-03T00:00:00.000Z|1',
    'I|1|Copy paper A4, box|12|24.50',
    'I|1|Toner black|3|89.00',
    'O|2|2|2026-11-18T00:00:00.000Z|0',
    'I|2|Desk lamp|4|39.90',
    'O|3|1|2026-12-07T00:00:00.000Z|0',
    'I|3|Office chair|2|189.00');
var
  Fields: TStringList;
begin
  Fields := TStringList.Create;
  try
    Fields.Delimiter := Separator;
    Fields.StrictDelimiter := True;
    for var Line in SampleLines do
    begin
      Fields.DelimitedText := Line;
      ReadLine(Fields);
    end;
  finally
    Fields.Free;
  end;
end;

end.
