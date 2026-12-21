unit Origins;

{ 2.2 LSPSORIG: schema rules on memory tables a pipe fills. A member memory table whose one fill is LoadFromStream in a
  routine whose request names one table (TABLE=AMOUNTS) gets a DL_DATASET_ORIGINS row from repo read-origins; with that
  row the schema rules read its fields as columns of AMOUNTS. A line that must report ends with
  "FIRE schema-precision-loss"; every other line is a negative case. }

interface

uses
  System.Classes, Data.DB, FireDAC.Stan.Intf, FireDAC.Comp.Client;

type
  TAmountsModel = class
  private
    FMT: TFDMemTable;
    FMTNone: TFDMemTable;
    FMTTwo: TFDMemTable;
    procedure Ask(const pRequest: string; pTo: TStream);
  public
    procedure LoadAmounts;
    procedure LoadNone;
    procedure LoadTwoA;
    procedure LoadTwoB;
    procedure Reads;
  end;

implementation

procedure TAmountsModel.Ask(const pRequest: string; pTo: TStream);
begin
  pTo.Size := 0;
end;

{ one fill, one table: linked }
procedure TAmountsModel.LoadAmounts;
var
  MS: TMemoryStream;
begin
  MS := TMemoryStream.Create;
  try
    Ask('TABLE=AMOUNTS|WHERE=', MS);
    MS.Position := 0;
    FMT.LoadFromStream(MS, sfBinary);
  finally
    MS.Free;
  end;
end;

{ the request names no table: not linked }
procedure TAmountsModel.LoadNone;
var
  MS: TMemoryStream;
begin
  MS := TMemoryStream.Create;
  try
    Ask('ALL|WHERE=', MS);
    MS.Position := 0;
    FMTNone.LoadFromStream(MS, sfBinary);
  finally
    MS.Free;
  end;
end;

{ two fills from two tables: not linked }
procedure TAmountsModel.LoadTwoA;
var
  MS: TMemoryStream;
begin
  MS := TMemoryStream.Create;
  try
    Ask('TABLE=AMOUNTS|', MS);
    MS.Position := 0;
    FMTTwo.LoadFromStream(MS, sfBinary);
  finally
    MS.Free;
  end;
end;

procedure TAmountsModel.LoadTwoB;
var
  MS: TMemoryStream;
begin
  MS := TMemoryStream.Create;
  try
    Ask('TABLE=OTHERS|', MS);
    MS.Position := 0;
    FMTTwo.LoadFromStream(MS, sfBinary);
  finally
    MS.Free;
  end;
end;

procedure TAmountsModel.Reads;
var
  I: Integer;
  L: Int64;
begin
  I := FMT.FieldByName('ID').AsInteger; // FIRE schema-precision-loss
  I := FMT.FieldByName('PRICE').AsInteger; // FIRE schema-precision-loss
  L := FMT.FieldByName('ID').AsLargeInt;
  I := FMT.FieldByName('QTY').AsInteger;
  FMT.FieldByName('ID').AsInteger := I;
  I := FMTNone.FieldByName('ID').AsInteger;
  I := FMTTwo.FieldByName('ID').AsInteger;
  if L = I then
    Exit;
end;

end.
