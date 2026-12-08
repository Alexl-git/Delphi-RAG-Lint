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
  B := TRegEx.IsMatch(pS, '^a{3}b$');  // INT-166: a plain repeat count is silent; it used to raise in RceRegexIsRedos and skip the unit
  { FP-F4 (1.67): a repeated group whose iterations cannot be split two ways is linear -- near-misses, silent }
  B := TRegEx.IsMatch(pS, '^[A-Za-z_]\w*(\.[A-Za-z_]\w*)*$');
  B := TRegEx.IsMatch(pS, '^(\s*(\[[^\]]*\]|\.\w+|\^))*\s*:=');
  B := TRegEx.IsMatch(pS, '((?:\[[^\]\[]*\]\s*)+)(?:class\s+)?(?:procedure|function)\s+(\w+)');
  B := TRegEx.IsMatch(pS, '^(\s|\{[^}]*\})*:=');
  B := TRegEx.IsMatch(pS, '^\s*(\w+\s*;\s*)*begin\s+Result');
  B := TRegEx.IsMatch(pS, '(?<![\w.])(?:[A-Za-z_]\w*\s*\.\s*)*SetFocus\s*(?:;|\bend\b)');
  B := TRegEx.IsMatch(pS, '^(a+b)+$');
  B := TRegEx.IsMatch(pS, '^(;\w+\w)+$');
  { FP-F4 positive controls: the inner repetition can also take the text that starts or ends an iteration }
  B := TRegEx.IsMatch(pS, '^(\w+\s?)*$');  // FIRE regex-redos-literal
  B := TRegEx.IsMatch(pS, '^([a-zA-Z0-9]+\.?)+@');  // FIRE regex-redos-literal
  B := TRegEx.IsMatch(pS, '^((a+)a)+$');  // FIRE regex-redos-literal
  B := TRegEx.IsMatch(pS, '(.*a)+x');  // FIRE regex-redos-literal
  B := TRegEx.IsMatch(pS, '^((ab)*)+$');  // FIRE regex-redos-literal
  B := TRegEx.IsMatch(pS, '^(x\w+\w)+$');  // FIRE regex-redos-literal
end;

end.
