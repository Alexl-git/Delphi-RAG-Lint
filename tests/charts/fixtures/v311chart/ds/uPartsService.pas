unit uPartsService;

interface

uses
  FireDAC.Comp.Client;

type
  TDataService_PARTS_SERVER = class
  private
    FQuery: TFDQuery;
  public
    constructor Create(pConnection: TFDConnection);
    destructor Destroy; override;
    procedure LoadParts;
    procedure SaveParts(pId: Integer; const pName: string);
  end;

implementation

constructor TDataService_PARTS_SERVER.Create(pConnection: TFDConnection);
begin
  FQuery:= TFDQuery.Create(nil);
  FQuery.Connection:= pConnection;
end;

destructor TDataService_PARTS_SERVER.Destroy;
begin
  FQuery.Free;
  inherited;
end;

procedure TDataService_PARTS_SERVER.LoadParts;
begin
  FQuery.SQL.Text:= 'SELECT ID, PART_NAME FROM PARTS';
  FQuery.Open;
end;

procedure TDataService_PARTS_SERVER.SaveParts(pId: Integer; const pName: string);
begin
  FQuery.SQL.Text:= 'UPDATE PARTS SET PART_NAME = :PART_NAME WHERE ID = :ID';
  FQuery.ParamByName('PART_NAME').AsString:= pName;
  FQuery.ParamByName('ID').AsInteger:= pId;
  FQuery.ExecSQL;
end;

end.
