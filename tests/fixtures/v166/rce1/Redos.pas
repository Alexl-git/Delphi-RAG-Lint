unit Redos;

interface

uses
  System.RegularExpressions;

procedure Scan(const pS: string);

implementation

procedure Scan(const pS: string);
var
  R: TRegEx;
  B: Boolean;
begin
  B := TRegEx.IsMatch(pS, '^(a+)+$');  // FIRE regex-redos-literal
  R := TRegEx.Create('(\w|\w)*x');  // FIRE regex-redos-literal
  B := TRegEx.IsMatch(pS, '^a+$');
  B := TRegEx.IsMatch(pS, '^(?>a+)+$');
  B := TRegEx.IsMatch(pS, '^(ab)+$');
  B := TRegEx.IsMatch(pS, '^(a|b)+$');
  B := TRegEx.IsMatch(pS, pS);
end;

end.
