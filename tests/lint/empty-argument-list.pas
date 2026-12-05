unit EmptyArgumentList;

interface

uses
  System.Classes, System.SysUtils;

type
  TPlain = class
  private
    FOnDone: TProc;
  public
    constructor Create;
    procedure Run;
  end;

implementation

procedure DoWork;
begin
end;

function GetObj: TObject;
begin
  Result := nil;
end;

constructor TPlain.Create;
begin
  inherited Create();
end;

procedure TPlain.Run;
var
  L: TStringList;
  P: TProc;
  O: TObject;
begin
  L := TStringList.Create();
  DoWork();
  L.Clear();
  O := GetObj();
  P := procedure begin end;
  P();
  FOnDone();
  DoWork;
  L.Add('x');
  inherited Create;
  L.Free;
  O.Free;
  if Assigned(GHook) then GHook();
  if Assigned(GObj.Hook) then GObj.Hook();
  Run2(function(const pMake: TFunc<Integer>): Integer begin Result := pMake(); end);
  var EndRow: TProc;
  EndRow := procedure begin end;
  if O = nil then EndRow();
end;

end.