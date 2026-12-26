unit uSelfAssign;

interface

uses
  System.Classes;

type
  TGrid = class(TComponent)
  private
    FRows: Integer;
    FWidth: Integer;
    procedure SetRows(pRows: Integer);
  public
    procedure Changed(pCode: Integer);
    function Kept: Integer;
    property Rows: Integer read FRows write SetRows;
  end;

implementation

procedure TGrid.SetRows(pRows: Integer);
begin
  FRows:= pRows;
end;

procedure TGrid.Changed(pCode: Integer);
var
  Kind: Integer;
begin
  Rows:= Rows;
  Tag:= Tag;
  Kind:= 1;
  Kind:= Kind; // HIT
  pCode:= pCode; // HIT
  FWidth:= FWidth; // HIT
end;

function TGrid.Kept: Integer;
begin
  Result:= FRows;
  if FWidth > 0 then Result:= Result; // HIT
end;

end.