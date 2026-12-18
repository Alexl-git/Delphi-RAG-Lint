unit uShareFill;

{ The writer: a console password stored into uGlobA.GShared. }

interface

procedure FillShared;

implementation

uses
  LibText, uGlobA;

procedure FillShared;
var
  S: string;
begin
  ReadLn(S);
  GShared:= TLibText.Create(S);
end;

end.