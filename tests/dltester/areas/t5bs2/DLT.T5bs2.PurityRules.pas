unit DLT.T5bs2.PurityRules;

/// <summary>Twin of run_purity_rules.ps1: discarded-effect-free-result (ON by default) and query-name-with-effect (OFF by default) over uRules.pas -- the default gate, --disable, --enable counts, the line-wrap control and the witness-join controls.</summary>
/// <remarks>The runner prints ONE verdict built from 19 named flags; the twin has one test per flag (same names), so the runner's PASS equals all 19 green. The engine is SPAWNED (TT3.Go). Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_purity_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2PurityRulesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per named flag of the runner's verdict.</summary>
    /// <param name="pId">Flag name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PurityRulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Masks,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs2.Common;

const
  cDiscard = 'discarded-effect-free-result';
  cQuery = 'query-name-with-effect';
  cWantQuery = 2;

function FirstLine(const pFile, pPattern: string): Integer;
begin
  Result:= 0;
  var Ls: TArray<string>:= TFile.ReadAllLines(pFile, TEncoding.ASCII);
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], pPattern, [roIgnoreCase]) then
      Exit(I + 1);
end;

function OfRule(const pAll: TArray<TTwinFind>; const pRule: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Rule = pRule then
      Result:= Result + [F];
end;

function CountLike(const pAll: TArray<TTwinFind>; const pMask: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if MatchesMask(F.Msg, pMask) then
      Inc(Result);
end;

function CountAt(const pAll: TArray<TTwinFind>; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if F.Line = pLine then
      Inc(Result);
end;

function MsgOf(const pAll: TArray<TTwinFind>; const pNeedle: string): string;
begin
  Result:= '';
  var N: Integer:= 0;
  for var F: TTwinFind in pAll do
    if MatchesMask(F.Msg, '*' + pNeedle + '*') then
    begin
      Inc(N);
      Result:= F.Msg;
    end;
  if N <> 1 then
    Result:= '';
end;

function StoredFact(pFx: TC4Fx; const pName: string): string;
begin
  var R: TTwinRows:= TT3.Sql(pFx, pFx.Db, 'select f.effect_summary as es, f.effect_witness as ew from symbol_facts f join symbols s on s.id = f.symbol_id where s.name = ''' + pName + '''');
  if R.Count <> 1 then
    Exit('');
  Result:= R.Cell(0, 'es') + ' ~ ' + R.Cell(0, 'ew');
end;

procedure TDLT5bs2PurityRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2purity');
  try
    TT5.CopySrc(Fx, 'tests\lint-project\purity-rules', 'src');
    var Fixture: string:= Fx.P('src\uRules.pas');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var ExprLine: Integer:= FirstLine(Fixture, 'if Twice\(5\)');
    var StmtLine: Integer:= FirstLine(Fixture, '^\s*Twice\(3\);');
    var WrapLine: Integer:= FirstLine(Fixture, '^\s*Twice\(6\);');

    var F0: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Fx.Db]);
    var D0: TArray<TTwinFind>:= OfRule(F0, cDiscard);
    var Off1: Integer:= Length(OfRule(F0, cQuery));
    var F3: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--disable', cDiscard]);
    var Off3: Integer:= Length(OfRule(F3, cDiscard));
    var F: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--enable', cDiscard + ',' + cQuery]);
    var D: TArray<TTwinFind>:= OfRule(F, cDiscard);
    var Q: TArray<TTwinFind>:= OfRule(F, cQuery);
    var DOne: Boolean:= Length(D) = 1;

    FRec.Add('onDiscard', (Length(D0) = 1) and (D0[0].Line = StmtLine), 'd0=' + IntToStr(Length(D0)) + ' stmtLine=' + IntToStr(StmtLine));
    FRec.Add('offQuery', Off1 = 0, IntToStr(Off1));
    FRec.Add('run1Real', Length(F0) > 0, IntToStr(Length(F0)));
    FRec.Add('offDisable', (Off3 = 0) and (Length(F3) > 0), IntToStr(Off3) + ' of ' + IntToStr(Length(F3)));
    FRec.Add('a1', DOne and MatchesMask(D[0].Msg, '*Twice*'), IntToStr(Length(D)));
    FRec.Add('a1b', DOne and (D[0].Line = StmtLine), IntToStr(Length(D)));
    FRec.Add('a2', CountAt(D, ExprLine) = 0, 'exprLine=' + IntToStr(ExprLine));
    FRec.Add('a3', CountLike(D, '*FillOut*') = 0);
    FRec.Add('a7(wrap)', CountAt(D, WrapLine) = 0, 'wrapLine=' + IntToStr(WrapLine));
    FRec.Add('a8(evidence)', DOne and MatchesMask(D[0].Msg, '*effect_free=1*'));
    FRec.Add('a4', (Length(Q) = cWantQuery) and (CountLike(Q, '*GetAndBump*') = 1), IntToStr(Length(Q)));
    FRec.Add('a5', CountLike(Q, '*IsReady*') = 0);
    FRec.Add('a6', CountLike(Q, '*GetCount*') = 0);
    var MPath: string:= StoredFact(Fx, 'GetPath');
    FRec.Add('a9(one-sided)', MatchesMask(MPath, '*touches file system') and not MPath.Contains('|'), MPath);
    var MLog: string:= MsgOf(Q, 'GetLog');
    FRec.Add('a10(joined)', MatchesMask(MLog, '*touches file system; transactions: starts, commits*') and not MLog.Contains('|'), MLog);
    var SFrom: string:= StoredFact(Fx, 'GetFrom');
    FRec.Add('a11(procedure)', SameText(SFrom, 's ~ writes field FCount') and (CountLike(Q, '*GetFrom*') = 0), SFrom);
    var SFind: string:= StoredFact(Fx, 'FindRow');
    FRec.Add('a12(sql read)', MatchesMask(SFind, 'g,* ~ reads SQL T') and (CountLike(Q, '*FindRow*') = 0), SFind);
    FRec.Add('a13(touch)', MatchesMask(MPath, 'g,* ~ touches file system') and (CountLike(Q, '*GetPath*') = 0), MPath);
    var SGap: string:= StoredFact(Fx, 'HasGap');
    FRec.Add('a14(gap witness)', MatchesMask(SGap, 'g,* ~ *(unbound)') and (CountLike(Q, '*HasGap*') = 0), SGap);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2PurityRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2PurityRulesTest.T1PurityRulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PurityRulesCheck', ['onDiscard', 'offQuery', 'run1Real', 'offDisable', 'a1', 'a1b', 'a2', 'a3', 'a7(wrap)', 'a8(evidence)',
    'a4', 'a5', 'a6', 'a9(one-sided)', 'a10(joined)', 'a11(procedure)', 'a12(sql read)', 'a13(touch)', 'a14(gap witness)']);
  TDUnitX.RegisterTestFixture(TDLT5bs2PurityRulesTest);

end.
