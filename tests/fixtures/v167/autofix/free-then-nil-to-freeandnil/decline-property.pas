unit RcfUnit;

interface

uses
  System.SysUtils;

type
  THolder = class
  private
    FObj: TObject;
  public
    property Obj: TObject read FObj write FObj;
    procedure Reset;
  end;

procedure RunAll;

implementation

procedure THolder.Reset;
begin
  Obj.Free;
  Obj := nil;
end;

procedure RunAll;
var
  H: THolder;
begin
  H := THolder.Create;
  H.Reset;
  H.Free;
end;

end.