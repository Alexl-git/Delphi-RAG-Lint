unit XrfArgs;

interface

procedure Run;

implementation

uses
  XrfStr;

const
  KeySep = '=';
  KeyTyped: string = '=';
  KeyLong = '==';

procedure Run;
var
  T: TXrfText;
  S: string;
  L: TArray<string>;
begin
  var Names: TArray<string>:= nil;
  T:= TXrfText.Create;
  S:= 'k';
  T.IndexOf(KeySep);
  T.IndexOf(KeyTyped);
  T.IndexOf(KeyLong);
  T.IndexOf(S);
  T.IndexOf('x');
  TXrfText.Join(',', Names);
  TXrfText.Join(',', L);
  T.Free;
end;

end.
