unit RcfUnit;

interface

uses
  System.SysUtils, System.Classes;

type
  THolder = class
  private
    FObj: TObject;
  public
    procedure Reset;
  end;

procedure RunAll;

implementation

procedure THolder.Reset;
begin
  FObj.Free;
  FObj := nil;
end;

procedure RunAll;
var
  H: THolder;
  L: TStringList;
begin
  H := THolder.Create;
  L := TStringList.Create;
  L.Add('x');
  L.Free; L := nil;
  H.Reset;
  H.Free;
  if L = nil then H := nil;
  if H = nil then Exit;
end;

end.