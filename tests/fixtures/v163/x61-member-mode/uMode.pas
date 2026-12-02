unit uMode;

interface

uses
  FireDAC.Comp.Client;

type
  TLocal = class(TObject)
  public
    Filtered: Boolean;
    Count: Integer;
  end;

procedure TakeVar(var B: Boolean);
procedure UseModes(Q: TFDQuery; P: TLocal);

implementation

procedure TakeVar(var B: Boolean);
begin
end;

procedure UseModes(Q: TFDQuery; P: TLocal);
var
  b: Boolean;
begin
  if Q.Filtered then
    b := True;
  Q.Filtered := True;
  with Q do
    Filtered := False;
  Inc(Q.Tag);
  TakeVar(Q.Filtered);
  if P.Filtered then
    b := False;
  P.Filtered := True;
  Inc(P.Count);
  TakeVar(P.Filtered);
end;

end.
