unit DLT.V250fpfix256.EffectShapes;

/// <summary>2.5 FPFIX25-6: side-effect-in-short-circuit stops reporting a callee that only joins path text (TPath.Combine):
/// the doc fact 'touches' no longer names the file system for a TPath member that works on path text, so the purity
/// summary carries no global write for it. Positive controls stay reported: a TFile.Delete (beside a TPath.Combine) and a
/// TFile.WriteAllText.</summary>
/// <remarks>Spawned engine; index --deep, then lint-all --library-db none with the rule enabled. Fixture
/// tests\fixtures\v250\fpfix256\FxEff.pas (read at run time); line numbers are found in its text by a needle, the rule
/// anchors at the call site. Category v250fpfix256.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The silent shape and two controls of side-effect-in-short-circuit.</summary>
  [TestFixture]
  [Category('v250fpfix256')]
  TDLTV250fpfix256EffectShapesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and runs the rule once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250fpfix256Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  FIXTURE = 'tests\fixtures\v250\fpfix256\FxEff.pas';
  RULE_SESC = 'side-effect-in-short-circuit';
  COUT_HEAD = 900; { characters of the lint output shown in a failure message }

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

/// <summary>The finding lines of pRule in pOut, as ',n,m,'.</summary>
function HitLines(const pOut, pRule: string): string;
begin
  var Rx: TRegEx:= TRegEx.Create(':(\d+):\d+\s+\[');
  var Sb: TStringBuilder:= TStringBuilder.Create(',');
  try
    for var L: string in pOut.Split([#10]) do
      if L.Contains(pRule) then
      begin
        var M: TMatch:= Rx.Match(L);
        if M.Success then Sb.Append(M.Groups[1].Value);
        Sb.Append(',');
      end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

procedure TDLTV250fpfix256EffectShapesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250fpfix256');
  try
    var Text: string:= TFile.ReadAllText(TDLPaths.Repo(FIXTURE));
    Fx.Put('src\FxEff.pas', Text.Replace(#13#10, #10));
    var Db: string:= Fx.P('fx.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Src: TArray<string>:= Fx.Text('src\FxEff.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--rule', RULE_SESC, '--enable', RULE_SESC]);
    var Hits: string:= HitLines(Lint.Out, RULE_SESC);
    { id, call-site needle, expected 1/0, what }
    var Cases: TArray<TArray<string>>:= [
      ['s1_path_text_silent', 'Joined(S)', '0', 'Joined (TPath.Combine only)'],
      ['c1_file_delete_fires', 'Killer(S)', '1', 'Killer (TFile.Delete + TPath.Combine)'],
      ['c2_file_write_fires', 'Wrote(S)', '1', 'Wrote (TFile.WriteAllText)']];
    for var C: TArray<string> in Cases do
    begin
      var Ln: Integer:= LineOf(Src, C[1]);
      var Hit: Boolean:= Hits.Contains(',' + IntToStr(Ln) + ',');
      FRec.Add(C[0], (Ln > 0) and (Hit = SameText(C[2], '1')), C[3] + (if Hit then ' flagged' else ' not flagged') +  // dl:ok string-equality-comparison@f231 -- REVIEWED 2026-12-23 INT25: FALSE POSITIVE: both operands are Boolean, see FP-CANDIDATES
        ' (line ' + IntToStr(Ln) + '), hits ' + Hits + ' out ' + Copy(Lint.Out, 1, COUT_HEAD));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250fpfix256EffectShapesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250fpfix256EffectShapesTest.V250fpfix256Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250fpfix256Check', ['index', 's1_path_text_silent',
    'c1_file_delete_fires', 'c2_file_write_fires']);
  TDUnitX.RegisterTestFixture(TDLTV250fpfix256EffectShapesTest);

end.
