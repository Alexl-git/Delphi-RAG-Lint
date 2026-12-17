unit uSecret;

{ The writer of the false chain: a console password stored in a TLibText that never leaves this unit. }

interface

procedure StoreSecret;

implementation

uses
  LibText;

procedure StoreSecret;
var
  S: string;
  T: TLibText;
begin
  ReadLn(S);
  T:= TLibText.Create(S);
  T.Free;
end;

end.
