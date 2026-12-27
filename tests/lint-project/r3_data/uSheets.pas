unit uSheets;

interface

type
  TDataSet = class
    Active: Boolean;
    procedure Open;
    procedure Close;
  end;
  TOrderQuery = class(TDataSet)
  end;
  TPriceList = class(TDataSet)
  end;
  TKeepMemTable = class(TDataSet)
  end;
  TSheet = class
  private
    FActive: Boolean;
  public
    procedure Open(const AFileName: string);
    property Active: Boolean read FActive write FActive;
  end;
  TSheetForm = class(TSheet)
  end;
  THost = class
  private
    FData: TDataSet;
    function GetData: TDataSet;
    function GetNewData: TDataSet;
  public
    procedure ShowForm(const AFileName: string);
    procedure ShowSheet;
    procedure ShowUnknown;
    procedure ShowUnknownQuery;
    procedure ShowPrices;
    procedure ShowKept;
    procedure ShowMine;
    procedure ShowMade;
    procedure Restore(AWas: Boolean);
    procedure RestoreLate(AWas: Boolean);
  end;

implementation

uses
  uElsewhere;

procedure TDataSet.Open;
begin
  Active:= True;
end;

procedure TDataSet.Close;
begin
  Active:= False;
end;

procedure TSheet.Open(const AFileName: string);
begin
  FActive:= AFileName <> '';
end;

function THost.GetData: TDataSet;
begin
  Result:= FData;
end;

function THost.GetNewData: TDataSet;
begin
  Result:= TDataSet.Create;
end;

procedure THost.ShowForm(const AFileName: string);
var
  Child: TSheetForm;
begin
  Child:= TSheetForm.Create;
  Child.Open(AFileName); // OK dataset-open-without-close
end;

procedure THost.ShowSheet;
var
  Sheet: TSheet;
begin
  Sheet:= TSheet.Create;
  Sheet.Active:= True; // OK dataset-open-without-close
end;

procedure THost.ShowUnknown;
var
  Page: TForeignPage;
begin
  Page:= TForeignPage.Create;
  Page.Active:= True; // HIT dataset-open-without-close
end;

procedure THost.ShowUnknownQuery;
var
  Orders: TForeignQuery;
begin
  Orders:= TForeignQuery.Create;
  Orders.Open; // HIT dataset-open-without-close
end;

procedure THost.ShowPrices;
var
  Prices: TPriceList;
begin
  Prices:= TPriceList.Create;
  Prices.Open; // HIT dataset-open-without-close
end;

procedure THost.ShowKept;
var
  Kept: TKeepMemTable;
begin
  Kept:= TKeepMemTable.Create;
  Kept.Open; // OK dataset-open-without-close
end;

procedure THost.ShowMine;
var
  Data: TDataSet;
begin
  Data:= GetData;
  Data.Open; // OK dataset-open-without-close
end;

procedure THost.ShowMade;
var
  Data: TDataSet;
begin
  Data:= GetNewData;
  Data.Open; // HIT dataset-open-without-close
end;

procedure THost.Restore(AWas: Boolean);
var
  Orders: TOrderQuery;
begin
  Orders:= TOrderQuery(FData);
  try
    Orders.Active:= True; // OK dataset-open-without-close
  finally
    if Orders.Active <> AWas then Orders.Active:= AWas;
  end;
end;

procedure THost.RestoreLate(AWas: Boolean);
var
  Orders: TOrderQuery;
begin
  Orders:= TOrderQuery(FData);
  Orders.Active:= True; // HIT dataset-open-without-close
  Orders.Active:= AWas;
end;

end.
