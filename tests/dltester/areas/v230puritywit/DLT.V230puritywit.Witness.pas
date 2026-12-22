unit DLT.V230puritywit.Witness;

/// <summary>2.3 PURITYWIT23: the effect summary's stored witness names a PROVEN effect (a global, own-field or
/// parameter write) once one exists, so a routine whose first recorded blocker is a gap (an unbound callee) and which
/// then writes a global is reported by side-effect-in-short-circuit, directly and through a caller; a routine whose
/// only blockers are gaps (or a by-value scalar parameter write) stays silent.</summary>
/// <remarks>Spawned engine; index --deep, then lint-all --library-db none so LowerCase is unbound. Line numbers are
/// found in the fixture text, so a moved line cannot hide a finding. The runs happen once, in the fixture set-up;
/// category v230puritywit.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Witness priority in the purity stage, seen through side-effect-in-short-circuit.</summary>
  [TestFixture]
  [Category('v230puritywit')]
  TDLTV230puritywitWitnessTest = class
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
    procedure V230puritywitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  PW_SRC =
    'unit PwFx;'#10#10'interface'#10#10 +
    'function GapThenGlobal(const S: string): Boolean;'#10 +
    'function GapThenCall(const S: string): Boolean;'#10 +
    'function GapOnly(const S: string): Boolean;'#10 +
    'function GapScalar(const S: string; AIdx: Integer): Boolean;'#10 +
    'procedure Run(const S: string);'#10#10'implementation'#10#10 +
    'uses System.SysUtils;'#10#10'var'#10'  GCache: string;'#10#10 +
    'function GapThenGlobal(const S: string): Boolean;'#10'begin'#10 +
    '  Result:= LowerCase(S) = ''x'';'#10'  GCache:= S;'#10'end;'#10#10 +
    'function GapThenCall(const S: string): Boolean;'#10'begin'#10 +
    '  Result:= LowerCase(S) = ''y'';'#10'  if GapThenGlobal(S) then Result:= True;'#10'end;'#10#10 +
    'function GapOnly(const S: string): Boolean;'#10'begin'#10 +
    '  Result:= LowerCase(S) = ''x'';'#10'end;'#10#10 +
    'function GapScalar(const S: string; AIdx: Integer): Boolean;'#10'begin'#10 +
    '  Result:= LowerCase(S) = ''x'';'#10'  Inc(AIdx);'#10'end;'#10#10 +
    'procedure Run(const S: string);'#10'begin'#10 +
    '  if (S <> '''') and GapThenGlobal(S) then Exit;'#10 +
    '  if (S <> '''') and GapThenCall(S) then Exit;'#10 +
    '  if (S <> '''') and GapOnly(S) then Exit;'#10 +
    '  if (S <> '''') and GapScalar(S, 1) then Exit;'#10'end;'#10#10'end.'#10;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

/// <summary>The finding lines of pRule in pOut, as ',n,m,' (a line number per finding).</summary>
function HitLines(const pOut, pRule: string): string;
begin
  Result:= ',';
  for var L: string in pOut.Split([#10]) do
    if L.Contains(pRule) then
    begin
      var M: TMatch:= TRegEx.Match(L, '\((\d+),\d+\):|:(\d+):\d+\s+\[');  // dl:ok regex-created-in-loop@22ea -- REVIEWED 2026-12-21 LZ23-3: test helper matches a handful of lint-output lines; compiling per line is irrelevant
      if M.Success then
        for var G: Integer:= 1 to M.Groups.Count - 1 do
          Result:= Result + M.Groups[G].Value;  // dl:ok concat-in-loop@ee72 -- REVIEWED 2026-12-21 LZ23-3: test helper over a few lint-output lines; quadratic cost is irrelevant
      Result:= Result + ',';  // dl:ok concat-in-loop@1b94 -- REVIEWED 2026-12-21 LZ23-3: test helper over a few lint-output lines; quadratic cost is irrelevant
    end;
end;

/// <summary>The first output line of pRule that names pCallee, or ''.</summary>
function FindingOf(const pOut, pRule, pCallee: string): string;
begin
  Result:= '';
  for var L: string in pOut.Split([#10]) do
    if L.Contains(pRule) and L.Contains(pCallee + ' is called') then
      Exit(L);
end;

procedure TDLTV230puritywitWitnessTest.SetupFixture;
const
  CRule = 'side-effect-in-short-circuit';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v230puritywit');
  try
    Fx.Put('src\PwFx.pas', PW_SRC);
    var Db: string:= Fx.P('pw.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Src: TArray<string>:= Fx.Text('src\PwFx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CRule]);
    var Hits: string:= HitLines(Lint.Out, CRule);
    var GlobalLine: Integer:= LineOf(Src, 'and GapThenGlobal(S)');
    var CallLine: Integer:= LineOf(Src, 'and GapThenCall(S)');
    var OnlyLine: Integer:= LineOf(Src, 'and GapOnly(S)');
    var ScalarLine: Integer:= LineOf(Src, 'and GapScalar(S, 1)');
    FRec.Add('gap_then_global_fires', Hits.Contains(',' + IntToStr(GlobalLine) + ','),
      'GapThenGlobal (unbound LowerCase, then writes GCache) not flagged (line ' + IntToStr(GlobalLine) + '), hits ' +
      Hits + ' out ' + Copy(Lint.Out, 1, 400));  // dl:ok large-magic-number@33fa -- REVIEWED 2026-12-21 LZ23-3: diagnostic echo length in a test failure message
    var Msg: string:= FindingOf(Lint.Out, CRule, 'GapThenGlobal');
    FRec.Add('gap_then_global_witness', Msg.Contains('GCache') and not Msg.Contains('(unbound'),
      'the finding does not show the global write as its witness: ' + Msg);
    FRec.Add('gap_then_call_fires', Hits.Contains(',' + IntToStr(CallLine) + ','),
      'GapThenCall (unbound LowerCase, then calls GapThenGlobal) not flagged (line ' + IntToStr(CallLine) + '), hits ' +
      Hits);
    FRec.Add('gap_only_silent', not Hits.Contains(',' + IntToStr(OnlyLine) + ','),
      'FP on GapOnly (only an unbound callee, line ' + IntToStr(OnlyLine) + '), hits ' + Hits);
    FRec.Add('gap_scalar_silent', not Hits.Contains(',' + IntToStr(ScalarLine) + ','),
      'FP on GapScalar (unbound callee + by-value scalar Inc, line ' + IntToStr(ScalarLine) + '), hits ' + Hits);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV230puritywitWitnessTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV230puritywitWitnessTest.V230puritywitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V230puritywitCheck', ['index', 'gap_then_global_fires', 'gap_then_global_witness',
    'gap_then_call_fires', 'gap_only_silent', 'gap_scalar_silent']);
  TDUnitX.RegisterTestFixture(TDLTV230puritywitWitnessTest);

end.
