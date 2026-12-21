unit DLT.T220psf22f.CliB16RuleListNarrows;

/// <summary>Twin of run_v1511_CLI_b16_rule_list_narrows.ps1: `lint-all --rule a,b` reports the union of the two single-id runs, runs no slower than twice the slower single-id run, derives no --shared-db peer and does not claim "none detected" for circular-uses.</summary>
/// <remarks>The runner SKIPped (exit 0) unless a YADF index copy sat in a lane folder, so it guarded nothing on a clean machine. The twin indexes the lint fixtures dictionary-get-without-check.pas and threadvar-managed.pas into a scratch DB itself (both rules fire there, so the union is not empty). One test per Check of the runner (same ids). The scenario runs once in SetupFixture. Category t220psf22f.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_CLI_b16_rule_list_narrows.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psf22f')]
  TDLT220psf22fCliB16RuleListNarrowsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CliB16Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  RULE_A = 'dictionary-get-without-check';
  RULE_B = 'threadvar-managed';

type
  TRun = record
    Secs: Double;
    Keys: TArray<string>;
  end;

function LintAll(pFx: TC4Fx; const pDb, pRule: string): TRun;
begin
  var SW: TStopwatch:= TStopwatch.StartNew;
  var Found: TArray<TTwinFind>:= TT3.Finds(pFx, ['lint-all', '--db', pDb, '--rule', pRule]);
  SW.Stop;
  Result.Secs:= SW.Elapsed.TotalSeconds;
  Result.Keys:= nil;
  for var F: TTwinFind in Found do
    Result.Keys:= Result.Keys + [F.Rule + ':' + F.FileName + ':' + IntToStr(F.Line)];
  TArray.Sort<string>(Result.Keys, TStringComparer.Ordinal);
end;

function Union(const pA, pB: TArray<string>): TArray<string>;
begin
  var All: TArray<string>:= pA + pB;
  TArray.Sort<string>(All, TStringComparer.Ordinal);
  Result:= nil;
  for var S: string in All do
    if (Length(Result) = 0) or (Result[High(Result)] <> S) then
      Result:= Result + [S];
end;

procedure TDLT220psf22fCliB16RuleListNarrowsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t220psf22fb16');
  try
    TDirectory.CreateDirectory(Fx.P('src'));
    TFile.Copy(TDLPaths.Repo('tests\lint\dictionary-get-without-check.pas'), Fx.P('src\dictionary-get-without-check.pas'), True);
    TFile.Copy(TDLPaths.Repo('tests\lint\threadvar-managed.pas'), Fx.P('src\threadvar-managed.pas'), True);
    var Db: string:= Fx.P('b16.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);

    var A: TRun:= LintAll(Fx, Db, RULE_A);
    var B: TRun:= LintAll(Fx, Db, RULE_B);
    var L: TRun:= LintAll(Fx, Db, RULE_A + ',' + RULE_B);
    var U: TArray<string>:= Union(A.Keys, B.Keys);
    FRec.Add('list findings == union of the two single-id runs', string.Join('|', L.Keys) = string.Join('|', U), 'list=' + string.Join('|', L.Keys) + ' union=' + string.Join('|', U));
    FRec.Add('control: the union is not empty (the check can fail)', (Length(A.Keys) > 0) and (Length(B.Keys) > 0), IntToStr(Length(U)));
    var Slow: Double:= A.Secs;
    if B.Secs > Slow then
      Slow:= B.Secs;
    FRec.Add('list run < 2 x the slower single-id run', L.Secs < 2 * Slow, FormatFloat('0.0', L.Secs) + ' s vs ' + FormatFloat('0.0', 2 * Slow) + ' s');
    var Txt: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--rule', RULE_A + ',' + RULE_B]).Both;
    FRec.Add('list run derived no --shared-db peer (no whole lint-all of a sibling -- possibly REAL -- DB)', not TRegEx.IsMatch(Txt, 'shared-db: running'));
    FRec.Add('text report: circular-uses is NOT REPORTED, not "none detected"', not TRegEx.IsMatch(Txt, 'none detected across'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT220psf22fCliB16RuleListNarrowsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psf22fCliB16RuleListNarrowsTest.T1CliB16Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CliB16Check', ['list findings == union of the two single-id runs', 'control: the union is not empty (the check can fail)', 'list run < 2 x the slower single-id run', 'list run derived no --shared-db peer (no whole lint-all of a sibling -- possibly REAL -- DB)', 'text report: circular-uses is NOT REPORTED, not "none detected"']);
  TDUnitX.RegisterTestFixture(TDLT220psf22fCliB16RuleListNarrowsTest);

end.
