unit DLT.V230fpfix23b.RuleFps;

/// <summary>2.3 FPFIX23B: string-equality-comparison skips a `.NodeType` compare and the empty literal but still flags a
/// genuine string `=` string; side-effect-in-short-circuit reports a proven effect (a global write), also when an
/// unbound callee came first (2.3 PURITYWIT23; the gap-only skip is covered by area v230puritywit).</summary>
/// <remarks>Spawned engine; check-ast --db for the first rule, lint-all --enable for the second. Line numbers are found in
/// the fixture text, so a moved line cannot hide a finding. The runs happen once, in the fixture set-up; category v230fpfix23b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The two rule fixes with their positive controls.</summary>
  [TestFixture]
  [Category('v230fpfix23b')]
  TDLTV230fpfix23bRuleFpsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both fixtures once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V230fpfix23bCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  STREQ_SRC =
    'unit SeqFp;'#10#10'interface'#10#10'type'#10'  TNodeLike = record'#10'    NodeType: string;'#10'  end;'#10#10 +
    'const'#10'  N_IDENT = ''identifier'';'#10#10'implementation'#10#10 +
    'procedure Test(const Nd: TNodeLike; const S1, S2: string);'#10'begin'#10 +
    '  if Nd.NodeType = N_IDENT then Exit;'#10 +
    '  if S1 = '''' then Exit;'#10 +
    '  if S1 = S2 then Exit;'#10'end;'#10#10'end.'#10;

  SE_SRC =
    'unit SeFp;'#10#10'interface'#10#10'function GapFirst(const S: string): Boolean;'#10 +
    'function WriteFirst(const S: string): Boolean;'#10'procedure Run(const S: string);'#10#10'implementation'#10#10 +
    'uses System.SysUtils;'#10#10'var'#10'  GCache: string;'#10'  GCount: Integer;'#10#10 +
    'function GapFirst(const S: string): Boolean;'#10'begin'#10'  Result:= LowerCase(S) = ''x'';'#10'  GCache:= S;'#10'end;'#10#10 +
    'function WriteFirst(const S: string): Boolean;'#10'begin'#10'  GCount:= 1;'#10'  Result:= LowerCase(S) = ''x'';'#10'end;'#10#10 +
    'procedure Run(const S: string);'#10'begin'#10 +
    '  if (S <> '''') and GapFirst(S) then Exit;'#10 +
    '  if (S <> '''') and WriteFirst(S) then Exit;'#10'end;'#10#10'end.'#10;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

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

procedure TDLTV230fpfix23bRuleFpsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v230fpfix23b');
  try
    Fx.Put('src\SeqFp.pas', STREQ_SRC);
    Fx.Put('src\SeFp.pas', SE_SRC);
    var Db: string:= Fx.P('fp.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Seq: TArray<string>:= Fx.Text('src\SeqFp.pas').Replace(#13, '').Split([#10]);
    var Store: TC4Res:= Fx.Run(['check-ast', Fx.P('src\SeqFp.pas'), '--db', Db]);
    var Hits: string:= HitLines(Store.Out, 'string-equality-comparison');
    var TagLine: Integer:= LineOf(Seq, 'if Nd.NodeType');
    var EmptyLine: Integer:= LineOf(Seq, 'if S1 = ''''');
    var StrLine: Integer:= LineOf(Seq, 'if S1 = S2');
    FRec.Add('seq_nodetype', not Hits.Contains(',' + IntToStr(TagLine) + ','), 'FP on .NodeType = N_IDENT (line ' + IntToStr(TagLine) + '), hits ' + Hits);
    FRec.Add('seq_empty', not Hits.Contains(',' + IntToStr(EmptyLine) + ','), 'FP on S1 = '''' (line ' + IntToStr(EmptyLine) + '), hits ' + Hits);
    FRec.Add('seq_control', Hits.Contains(',' + IntToStr(StrLine) + ','), 'genuine S1 = S2 (line ' + IntToStr(StrLine) + ') not flagged, hits ' + Hits);
    var Se: TArray<string>:= Fx.Text('src\SeFp.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', 'side-effect-in-short-circuit']);
    var SeHits: string:= HitLines(Lint.Out, 'side-effect-in-short-circuit');
    var GapLine: Integer:= LineOf(Se, 'and GapFirst(S)');
    var WriteLine: Integer:= LineOf(Se, 'and WriteFirst(S)');
    { 2.3 PURITYWIT23: GapFirst really writes GCache after its unbound call; the stored witness now names that write. }
    FRec.Add('se_gapfirst_fires', SeHits.Contains(',' + IntToStr(GapLine) + ','), 'GapFirst (unbound call, then writes GCache, line ' + IntToStr(GapLine) + ') not flagged, hits ' + SeHits);
    FRec.Add('se_proven_fires', SeHits.Contains(',' + IntToStr(WriteLine) + ','), 'WriteFirst (writes GCount) not flagged (line ' + IntToStr(WriteLine) + '), hits ' + SeHits + ' out ' + Copy(Lint.Out, 1, 300));  // dl:ok large-magic-number@f818 -- REVIEWED 2026-12-21 LZ23-3: diagnostic echo length in a test failure message
  finally
    Fx.Free;
  end;
end;

procedure TDLTV230fpfix23bRuleFpsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV230fpfix23bRuleFpsTest.V230fpfix23bCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V230fpfix23bCheck', ['index', 'seq_nodetype', 'seq_empty', 'seq_control', 'se_gapfirst_fires', 'se_proven_fires']);
  TDUnitX.RegisterTestFixture(TDLTV230fpfix23bRuleFpsTest);

end.