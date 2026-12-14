unit uPbnWriter;

interface

procedure ClearStatus(AQ, ADs: TObject; const sDyn: string);

implementation

uses
  uPbnNames;

procedure ClearStatus(AQ, ADs: TObject; const sDyn: string);
const
  LOCAL_COL = 'PBN_LOCAL_COL';
begin
  AQ.ParamByName(FLD_STATUS).Clear;
  ADs.FieldByName(LOCAL_COL).Clear;
  AQ.ParamByName(sDyn).Clear;
  AQ.ParamByName('PBN_LITERAL').Clear;
  AQ.FindParam(uPbnNames.FLD_STATUS);
end;

end.