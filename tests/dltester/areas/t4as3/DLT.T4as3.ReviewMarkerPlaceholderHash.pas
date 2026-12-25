unit DLT.T4as3.ReviewMarkerPlaceholderHash;

/// <summary>Twin of run_review_marker_placeholder_hash.ps1: review-marker-placeholder-hash reports @0000 / @xxxx hashes on `//` markers (with or without a finding) and in a brace comment, suppresses nothing, is not misreported as stale/unused, and leaves brace prose and a well-formed wrong hash alone (that one stays review-marker-stale).</summary>
/// <remarks>Same 14 checks as the runner; one spawned text-mode `lint &lt;file&gt;` (no DB). Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_review_marker_placeholder_hash.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3ReviewMarkerPlaceholderHashTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PlaceholderHashCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

const
  RULE_PH = 'review-marker-placeholder-hash';
  RULE_STALE = 'review-marker-stale';
  RULE_UNUSED = 'review-marker-unused';
  RULE_CONCAT = 'concat-in-loop';

function LineOfTrim(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Trim = pNeedle then
      Exit(I + 1);
end;

procedure TDLT4as3ReviewMarkerPlaceholderHashTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3rmplaceholder');
  try
    var Src: TArray<string>:= ['unit PlaceholderHash;', '', 'interface', '', 'procedure P;', '', 'implementation', '', 'uses', '  System.SysUtils;', '',
      '{ dl:ok deep-nesting@0000 -- six levels, and they stay for now }', '{ Prose about the syntax: write dl:ok bare-except@7f3a -- rethrown }', 'procedure P;', 'var',
      '  I: Integer;', '  S: string;', 'begin', '  S := '''';', '  for I := 0 to 999 do', '  begin', '    S := S + IntToStr(I); // dl:ok concat-in-loop@0000', '  end;',
      '  for I := 0 to 999 do', '  begin', '    S := S + Trim(S); // dl:ok concat-in-loop@xxxx -- reviewed, bounded', '  end;', '  for I := 0 to 999 do', '  begin',
      '    S := S + UpperCase(S); // dl:ok concat-in-loop@abcd -- reviewed, bounded', '  end;', '  for I := 0 to 999 do', '  begin', '    S := S + IntToHex(I, 2);', '  end;',
      '  Writeln(S); // dl:ok concat-in-loop@0000', 'end;', '', 'end.'];
    Fx.Put('PlaceholderHash.pas', TT4.Ln(Src));
    var LnBrace: Integer:= LineOfTrim(Src, '{ dl:ok deep-nesting@0000 -- six levels, and they stay for now }');
    var LnProse: Integer:= LineOfTrim(Src, '{ Prose about the syntax: write dl:ok bare-except@7f3a -- rethrown }');
    var LnZero: Integer:= LineOfTrim(Src, 'S := S + IntToStr(I); // dl:ok concat-in-loop@0000');
    var LnXxxx: Integer:= LineOfTrim(Src, 'S := S + Trim(S); // dl:ok concat-in-loop@xxxx -- reviewed, bounded');
    var LnWrong: Integer:= LineOfTrim(Src, 'S := S + UpperCase(S); // dl:ok concat-in-loop@abcd -- reviewed, bounded');
    var LnUnmark: Integer:= LineOfTrim(Src, 'S := S + IntToHex(I, 2);');
    var LnNoFind: Integer:= LineOfTrim(Src, 'Writeln(S); // dl:ok concat-in-loop@0000');
    FRec.Add('all fixture lines located', (LnBrace > 0) and (LnProse > 0) and (LnZero > 0) and (LnXxxx > 0) and (LnWrong > 0) and (LnUnmark > 0) and (LnNoFind > 0));  // dl:ok boolean-expression-complexity@05a6 -- REVIEWED 2026-12-06 DTEST4A: one expectation transcribed from the runner check; splitting it would hide which clause failed
    var Out: string:= TT43.LintText(Fx, [Fx.P('PlaceholderHash.pas')]);
    var Concat: TArray<Integer>:= TT43.LinesOfRule(Out, RULE_CONCAT);
    var Ph: TArray<Integer>:= TT43.LinesOfRule(Out, RULE_PH);
    var Stale: TArray<Integer>:= TT43.LinesOfRule(Out, RULE_STALE);
    var Unused: TArray<Integer>:= TT43.LinesOfRule(Out, RULE_UNUSED);
    var Info: string:= 'concat on ' + TT43.Show(Concat) + '; placeholder on ' + TT43.Show(Ph);
    FRec.Add('unmarked statement still fires', TT43.InList(Concat, LnUnmark), Info);
    FRec.Add('@0000 on a // marker with a finding is reported as a placeholder', TT43.InList(Ph, LnZero), Info);
    FRec.Add('  ...and its finding is still reported (a placeholder suppresses nothing)', TT43.InList(Concat, LnZero), Info);
    FRec.Add('  ...and it is NOT misreported as review-marker-stale', not TT43.InList(Stale, LnZero), TT43.FindingLine(Out, RULE_STALE, LnZero));
    FRec.Add('@xxxx (malformed) is reported as a placeholder', TT43.InList(Ph, LnXxxx), Info);
    FRec.Add('  ...and its finding is still reported', TT43.InList(Concat, LnXxxx), Info);
    FRec.Add('@0000 with no finding is reported as a placeholder', TT43.InList(Ph, LnNoFind), Info);
    FRec.Add('  ...and NOT as review-marker-unused', not TT43.InList(Unused, LnNoFind), TT43.FindingLine(Out, RULE_UNUSED, LnNoFind));
    FRec.Add('@0000 in a BRACE comment is reported -- the LintTree.pas shape', TT43.InList(Ph, LnBrace), Info);
    FRec.Add('  ...and the message says why a brace comment never works', TT43.InList(Ph, LnBrace) and TT43.Rx(TT43.FindingLine(Out, RULE_PH, LnBrace), '//'), TT43.FindingLine(Out, RULE_PH, LnBrace));
    FRec.Add('brace-comment PROSE with a realistic hash is not reported', not TT43.InList(Ph, LnProse), Info);
    FRec.Add('a well-formed wrong hash is NOT a placeholder', not TT43.InList(Ph, LnWrong), Info);
    FRec.Add('  ...it stays review-marker-stale', TT43.InList(Stale, LnWrong), TT43.Show(Stale));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3ReviewMarkerPlaceholderHashTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3ReviewMarkerPlaceholderHashTest.T1PlaceholderHashCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PlaceholderHashCheck', ['all fixture lines located', 'unmarked statement still fires', '@0000 on a // marker with a finding is reported as a placeholder',
    '  ...and its finding is still reported (a placeholder suppresses nothing)', '  ...and it is NOT misreported as review-marker-stale', '@xxxx (malformed) is reported as a placeholder',
    '  ...and its finding is still reported', '@0000 with no finding is reported as a placeholder', '  ...and NOT as review-marker-unused',
    '@0000 in a BRACE comment is reported -- the LintTree.pas shape', '  ...and the message says why a brace comment never works',
    'brace-comment PROSE with a realistic hash is not reported', 'a well-formed wrong hash is NOT a placeholder', '  ...it stays review-marker-stale']);
  TDUnitX.RegisterTestFixture(TDLT4as3ReviewMarkerPlaceholderHashTest);

end.
