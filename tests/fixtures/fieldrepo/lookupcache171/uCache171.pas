unit uCache171;

{ Fixture of tests\dltester\areas\v171lookupcache: lookup fields whose LookupDataSet is a memory table filled in code, one
  table per fill pattern. Never compiled. }

interface

uses
  System.Classes, System.SysUtils, Vcl.Forms, Data.DB, FireDAC.Comp.Client, uCacheData171;

type
  TfrmCache171 = class(TForm)
    tblOrders: TFDTable;
    memCustomersPreloadedForFastLookup: TFDMemTable;
    memStatus: TFDMemTable;
    memUnit: TFDMemTable;
    memCode: TFDMemTable;
    memTax: TFDMemTable;
    memShared: TFDMemTable;
    memMystery: TFDMemTable;
    memBase: TFDMemTable;
    memBaseLoad: TFDMemTable;
    qryCustomers: TFDQuery;
    qryStatus: TFDQuery;
    qryTax: TFDQuery;
    tblPlain: TFDTable;
  private
    function Ask(const pRequest: string): TStream;
    procedure LoadByName(pMem: TFDMemTable; const pTable: string);
    procedure LoadUnits;
  public
    procedure PreloadCaches;
    procedure PreloadStatus;
  end;

implementation

procedure TfrmCache171.PreloadCaches;
begin
  qryCustomers.Open;
  memCustomersPreloadedForFastLookup.CopyDataSet(qryCustomers, [coStructure, coRestart, coAppend]);
  qryTax.Open;
  memTax.Data := qryTax.Data;
  memShared.CloneCursor(memTax, False, True);
  LoadByName(memCode, 'CODES');
  LoadUnits;
  memMystery.Open;
  memMystery.First;
  memBaseLoad.AttachTable(memBase.Table, nil);
  memBaseLoad.CopyDataSet(qryCustomers, []);
end;

procedure TfrmCache171.PreloadStatus;
begin
  qryStatus.SQL.Text := 'SELECT ID, NAME FROM STATUSES';
  qryStatus.Open;
  memStatus.Open;
  while not qryStatus.Eof do
  begin
    memStatus.Append;
    memStatus.FieldByName('ID').AsInteger := qryStatus.FieldByName('ID').AsInteger;
    memStatus.FieldByName('NAME').AsString := qryStatus.FieldByName('NAME').AsString;
    memStatus.Post;
    qryStatus.Next;
  end;
end;

procedure TfrmCache171.LoadByName(pMem: TFDMemTable; const pTable: string);
var
  vStream: TStream;
begin
  vStream := Ask('TABLE=' + pTable + '|WHERE=');
  try
    pMem.LoadFromStream(vStream, sfBinary);
  finally
    vStream.Free;
  end;
end;

procedure TfrmCache171.LoadUnits;
var
  vStream: TStream;
begin
  vStream := Ask('TABLE=UNITS|WHERE=');
  try
    memUnit.LoadFromStream(vStream, sfBinary);
  finally
    vStream.Free;
  end;
end;

function TfrmCache171.Ask(const pRequest: string): TStream;
begin
  Result := TStringStream.Create(pRequest);
end;

end.