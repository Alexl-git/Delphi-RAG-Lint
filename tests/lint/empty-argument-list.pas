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
end;

end.