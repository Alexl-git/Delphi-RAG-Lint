unit DRagLint.Fix.V165.RCD;

{ Wave v165 lane RC-D -- the autofix of setfocus-in-formcreate (PLAN-RULES-166 RC-D.2).

  Replaces the finding line `<Ident>.SetFocus;` with `ActiveControl := <Ident>;` (same indent): the form focuses the
  control itself when it is first shown, which is what the OnCreate author meant. DECLINED, with no edit, when the line
  is anything else (a bare `SetFocus;`, a longer chain `Self.Edit1.SetFocus;`, a guarded form; a trailing // comment is kept),
  when the receiver is Self, or when the unit has no `T... = class(TForm)` / `class(T...Form)` header (a data module has
  no ActiveControl; the fixer cannot see the index, so it reads the class header from the lines). Registered RISKY.

  Self-registering from the initialization section; nothing uses this unit. }

interface

implementation

uses
  System.SysUtils
  , System.Classes
  , System.RegularExpressions, DRagLint.Core.DelphiName
  , System.Math
  , DRagLint.Core.Model
  , DRagLint.Refactor.TextEdit
  , DRagLint.Lint.Autofix
  ;

const
  RULE_ID = 'setfocus-in-formcreate';
  RX_CALL = '^(\s*)((\w+)\.SetFocus\s*;)\s*(?://.*)?$';
  RX_FORM_CLASS = '\bT\w+\s*=\s*class\s*\(\s*(TForm|T\w*Form)\s*\)';

function UnitHasFormClass(ALines: TStringList): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to ALines.Count - 1 do
    if TNameRegEx.IsMatch(ALines[I], RX_FORM_CLASS, [roIgnoreCase]) then Exit(True);
end;

function FixSetFocusInFormCreate(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
begin
  Result:= nil;
  if not InRange(AFinding.StartLine, 1, ALines.Count) then Exit;
  var LMatch: TMatch:= TNameRegEx.Match(ALines[AFinding.StartLine - 1], RX_CALL, [roIgnoreCase]);
  if (not LMatch.Success) or SameText(LMatch.Groups[3].Value, 'Self') or not UnitHasFormClass(ALines) then Exit;
  var LOld: string:= LMatch.Groups[2].Value;
  var E: TTextEdit:= Default(TTextEdit);
  E.FilePath  := AFinding.FilePath;
  E.Kind      := tekReplaceInLine;
  E.Line      := AFinding.StartLine;
  E.Col       := Length(LMatch.Groups[1].Value) + 1;
  E.EndCol    := E.Col + Length(LOld);
  E.ExpectText:= LOld;
  E.Text      := 'ActiveControl := ' + LMatch.Groups[3].Value + ';';
  Result:= [E];
end;

initialization
  RegisterFixer(RULE_ID, FixSetFocusInFormCreate, True);

end.
