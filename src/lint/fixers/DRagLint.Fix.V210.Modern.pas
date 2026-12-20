unit DRagLint.Fix.V210.Modern;

{ Fixer of the 2.1 simplification rules (DRagLint.V210.Modern). It runs the rule again over the file and writes the
  replacement of every hit that a finding names and that the rule marked as proven equal. A hit without a proven
  replacement, or with one that does not cover whole lines when it spans several, returns no edit. Returns TEXT EDITS only;
  the compile gate decides what is written. Idempotent: the rewritten text raises no finding of the same rule.

  Self-registering from the initialization section; nothing uses this unit. }

interface

implementation

uses
  System.SysUtils
  , System.Classes
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Refactor.TextEdit
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.Autofix
  , DRagLint.V151.Api
  , DRagLint.V151.RTLCOLL.Support
  , DRagLint.V210.Modern.Support
  , DRagLint.V210.Modern
  ;

const
  CR = #13;
  LF = #10;

{ True when the lines ALine.. of the file are the lines of AOld between its first and last one. The tree is read from
  preprocessed text: a line that differs from the file holds a branch the compiler skipped. }
function SameInnerLines(ALines: TStrings; ALine: Integer; const AOld: string): Boolean;
begin
  var LOld: TArray<string>:= AOld.Replace(CR, '').Split([LF]);
  for var I: Integer:= 1 to High(LOld) - 1 do
    if LOld[I] <> ALines[ALine - 1 + I] then Exit(False);
  Result:= True;
end;

{ The edit of one hit; False when the span is neither inside one line nor a whole number of lines. }
function EditOf(const APath: string; const AHit: TModernHit; ALines: TStrings; out AEdit: TTextEdit): Boolean;
begin
  var LOld: string:= TEncoding.UTF8.GetString(TAstParseCache.Get(APath).Src, AHit.FromByte, AHit.ToByte - AHit.FromByte);
  var LLast: Integer:= Integer(AHit.ToPoint.Row) + 1;
  AEdit:= Default(TTextEdit);
  AEdit.FilePath:= APath;
  AEdit.Line:= Integer(AHit.FromPoint.Row) + 1;
  AEdit.Col:= TAstParseCache.CharCol(APath, AHit.FromPoint);
  AEdit.EndCol:= TAstParseCache.CharCol(APath, AHit.ToPoint);
  if LLast > ALines.Count then Exit(False);
  if LLast = AEdit.Line then
  begin
    AEdit.Kind:= tekReplaceInLine;
    AEdit.ExpectText:= LOld;
    AEdit.Text:= AHit.NewText;
    Exit(True);
  end;
  var LIndent: string:= Copy(ALines[AEdit.Line - 1], 1, AEdit.Col - 1);
  Result:= (LIndent.Trim = '') and (Copy(ALines[LLast - 1], AEdit.EndCol, MaxInt).Trim = '') and SameInnerLines(ALines, AEdit.Line, LOld);
  if not Result then Exit;
  AEdit.Kind:= tekReplaceLines;
  AEdit.EndLine:= LLast;
  AEdit.ExpectText:= ALines[AEdit.Line - 1];
  AEdit.Text:= LIndent + AHit.NewText;
end;

{ The fixable hit at the place of AFinding; False when there is none. }
function HitAt(const AHits: TArray<TModernHit>; const AFinding: TLintFinding; out AHit: TModernHit): Boolean;
begin
  for var LHit: TModernHit in AHits do
    if LHit.Fixable and (LHit.Finding.StartLine = AFinding.StartLine) and (LHit.Finding.StartCol = AFinding.StartCol) then
    begin
      AHit:= LHit;
      Exit(True);
    end;
  AHit:= Default(TModernHit);
  Result:= False;
end;

{ All edits of one rule in one file, plus one uses insertion when a replacement needs a unit. }
function FixRule(const ARule, APath: string; const AFindings: TArray<TLintFinding>; out AFixed: Integer): TArray<TTextEdit>;
var
  LHit : TModernHit;
  LEdit: TTextEdit;
begin
  Result:= nil;
  AFixed:= 0;
  var LCtx: TV151FileCtx:= Default(TV151FileCtx);
  LCtx.Path:= APath;
  LCtx.Store:= AutofixStore;
  if LCtx.Store <> nil then LCtx.FileId:= LCtx.Store.FindFileIdByPath(APath);
  var LHits: TArray<TModernHit>:= TV210ModernRules.HitsOf(LCtx, ARule);
  if LHits = nil then Exit;
  var LNeeds: string:= '';
  var LLines: TStringList:= TStringList.Create;
  try
    LLines.Text:= ReadSourceText(APath);
    for var LFinding: TLintFinding in AFindings do
      if SameText(LFinding.RuleId, ARule) and SameText(LFinding.FilePath, APath) and HitAt(LHits, LFinding, LHit)
          and EditOf(APath, LHit, LLines, LEdit) then
      begin
        Result:= Result + [LEdit];
        Inc(AFixed);
        if LHit.NeedsUnit <> '' then LNeeds:= LHit.NeedsUnit;
      end;
    if (LNeeds <> '') and EnsureImplUses(APath, LLines, LNeeds, LEdit) then Result:= Result + [LEdit];
  finally
    LLines.Free;
  end;
end;

{ One closure per rule, so each captures its own id. }
procedure RegisterRule(const ARule: string);
begin
  RegisterFileFixer(ARule,
    function(const APath: string; const AFindings: TArray<TLintFinding>; out AFixed: Integer): TArray<TTextEdit>
    begin
      Result:= FixRule(ARule, APath, AFindings, AFixed);
    end);
end;

procedure RegisterAll;
begin
  for var LRule: string in TV210ModernRules.FixableRules do RegisterRule(LRule);
end;

initialization
  RegisterAll;

end.
