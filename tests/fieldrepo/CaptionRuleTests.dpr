program CaptionRuleTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.62 lane ORM3-FILL -- console tests for DRagLint.FieldRepo.CaptionRule (the OQ3 caption rule).
  The cases are the caption-merge cases A..I of ORM3-FILL\REPORT-0.md section 5.
  Output: one PASS / FAIL line per check, then "SUMMARY pass=N fail=M". Exit code 0 only when fail=0. }

uses
  System.SysUtils,
  DRagLint.FieldRepo.CaptionRule in '..\..\src\sql\DRagLint.FieldRepo.CaptionRule.pas';

var
  GPass: Integer = 0;
  GFail: Integer = 0;

procedure Check(const pName: string; pCond: Boolean; const pDetail: string = '');
begin
  if pCond then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, ' (', pDetail, ')');
  end;
end;

procedure CheckChoose(const pName, pField, pRepo, pOther, pWant: string; pWantOrigin: TCaptionOrigin);
var
  VOrigin: TCaptionOrigin;
  VGot: string;
begin
  VGot := ChooseCaption(pField, pRepo, pOther, VOrigin);
  Check(pName, (VGot = pWant) and (VOrigin = pWantOrigin),
    Format('got "%s" origin %d, want "%s" origin %d', [VGot, Ord(VOrigin), pWant, Ord(pWantOrigin)]));
end;

function Cand(const pCaption: string; pCount: Integer): TCaptionCandidate;
begin
  Result.Caption := pCaption;
  Result.Count := pCount;
end;

procedure TestDefault;
begin
  Check('default: empty', IsDefaultCaption('NAME', ''));
  Check('default: blanks only', IsDefaultCaption('NAME', '   '));
  Check('default: equals field name', IsDefaultCaption('NAME', 'NAME'));
  Check('not default: another case', not IsDefaultCaption('NAME', 'Name'));
  Check('default: trailing spaces', IsDefaultCaption('NAME', 'NAME  '));
  Check('default: field name with spaces around', IsDefaultCaption(' NAME ', 'NAME'));
  Check('not default: real caption', not IsDefaultCaption('NAME', 'Customer name'));
  Check('not default: underscores vs spaces stay real', not IsDefaultCaption('ORDER_NO', 'ORDER NO'));
end;

procedure TestNormalise;
begin
  Check('normalise: tilde = space', NormaliseCaption('Min~pcs') = 'Min pcs', NormaliseCaption('Min~pcs'));
  Check('normalise: trim + collapse', NormaliseCaption('  Min   pcs ') = 'Min pcs', NormaliseCaption('  Min   pcs '));
  Check('normalise: tilde next to spaces', NormaliseCaption('Min ~ pcs') = 'Min pcs', NormaliseCaption('Min ~ pcs'));
  Check('normalise: plain text unchanged', NormaliseCaption('Order date') = 'Order date');
  Check('normalise: empty', NormaliseCaption('') = '');
end;

procedure TestChoose;
begin
  CheckChoose('A repo empty, other real -> other', 'NAME', '', 'Customer name', 'Customer name', coOther);
  CheckChoose('B repo = field name, other real -> other', 'NAME', 'NAME', 'Customer name', 'Customer name', coOther);
  CheckChoose('B2 repo = field name other case -> repo', 'NAME', 'Name', 'Customer name', 'Name', coRepository);
  CheckChoose('C repo real, other equal -> repo', 'NAME', 'Customer name', 'Customer name', 'Customer name', coRepository);
  CheckChoose('C2 repo real, other equal after tilde -> repo', 'QTY', 'Min pcs', 'Min~pcs', 'Min pcs', coRepository);
  CheckChoose('D repo real, other differs -> repo', 'NAME', 'Customer name', 'Client', 'Customer name', coRepository);
  CheckChoose('D2 repo real kept byte-for-byte', 'NAME', ' Customer  name ', 'Client', ' Customer  name ', coRepository);
  CheckChoose('H repo empty, other = field name -> none', 'NAME', '', 'NAME', '', coNone);
  CheckChoose('H1 repo empty, other = field name in another case -> other', 'NAME', '', 'Name', 'Name', coOther);
  CheckChoose('H2 repo = field name, other = field name -> repo', 'NAME', 'NAME', 'NAME ', 'NAME', coRepository);
  CheckChoose('I repo empty, no other -> none', 'NAME', '', '', '', coNone);
  CheckChoose('I2 repo = field name, no other -> repo', 'NAME', 'Name', '', 'Name', coRepository);
  CheckChoose('other normalised when it wins', 'QTY', '', ' Min~pcs ', 'Min pcs', coOther);
end;

procedure TestBest;
begin
  Check('best: none', BestCaption('NAME', nil) = -1);
  Check('best: only defaults', BestCaption('NAME', [Cand('NAME', 3), Cand(' NAME', 1), Cand('', 2)]) = -1);
  Check('best: one real among defaults', BestCaption('NAME', [Cand('NAME', 3), Cand('Customer', 1)]) = 1);
  Check('F best: highest count wins', BestCaption('TYPEID', [Cand('Type', 1), Cand('Machine type', 4), Cand('Kind', 2)]) = 1);
  Check('F best: tie -> ordinal first', BestCaption('NAME', [Cand('Zeta', 2), Cand('Alpha', 2), Cand('Beta', 2)]) = 1);
  Check('F best: ordinal tie-break is on the normalised text', BestCaption('NAME', [Cand('B x', 1), Cand('A~y', 1)]) = 1);
  Check('F best: order-independent winner', BestCaption('NAME', [Cand('Alpha', 2), Cand('Zeta', 2)]) = 0);
end;

procedure TestVotes;
var
  VTied: Boolean;
begin
  Check('votes: spellings of one caption count together', BestCaption('HOURS', [Cand('Time', 2), Cand('Adj. hrs', 1), Cand('Adj hrs', 2)]) = 2);
  Check('votes: a placeholder never wins', BestCaption('CODE', [Cand('ZZ', 5), Cand('...', 4), Cand('Label12', 3), Cand('Kind', 1)]) = 3);
  Check('votes: only placeholders', BestCaption('CODE', [Cand('ZZ', 5), Cand('...', 4)]) = -1);
  Check('votes: one letter and # are captions', not IsPlaceholderCaption('D') and not IsPlaceholderCaption('#') and not IsPlaceholderCaption('%'));
  Check('votes: a tie goes to the words of the field name', BestCaption('HEATNO', [Cand('Alpha', 2), Cand('Heat number', 2)], VTied) = 1);
  Check('votes: that is a tie', VTied);
  Check('votes: spellings are no tie', (BestCaption('X1', [Cand('Adj hrs', 1), Cand('adj. hrs', 1)], VTied) >= 0) and not VTied);
  Check('votes: more votes beat the field name', BestCaption('HEATNO', [Cand('Melt', 3), Cand('Heat number', 2)], VTied) = 0);
  Check('votes: that is no tie', not VTied);
end;

begin
  try
    TestDefault;
    TestNormalise;
    TestChoose;
    TestBest;
    TestVotes;
  except
    on E: Exception do
    begin
      Inc(GFail);
      Writeln('FAIL unexpected exception ', E.ClassName, ': ', E.Message);
    end;
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
