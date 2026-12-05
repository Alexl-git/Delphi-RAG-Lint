unit FreeThenNilToFreeAndNil;

interface

uses
  System.SysUtils, System.Classes;

type
  THolder = class
  private
    FObj: TObject;
    FOther: TObject;
    FItems: TList;
  public
    procedure Bad;
    procedure Good;
  end;

implementation

procedure THolder.Bad;
var
  L: TStringList;
begin
  FObj.Free;
  FObj := nil;
  L := TStringList.Create;
  L.Free; L := nil;
end;

procedure THolder.Good;
var
  N: Integer;
begin
  N := 0;
  FreeAndNil(FObj);
  FObj.Free;
  FOther := nil;
  FObj.Free;
  Inc(N);
  FObj := nil;
  TObject(FItems[N]).Free;
  FItems[N] := nil;
  FObj.Destroy;
  FObj := nil;
end;

end.