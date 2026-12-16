unit DLT.V169checkunit.OtherFile;

/// <summary>1.69: check-unit exits 1 when a unit the checked one uses does not compile. The user must be told which unit
/// failed, never that the checked unit is broken.</summary>
/// <remarks>Engine half: the text summary and the JSON rows of a spawned check-unit. Plugin half: CompileStoppedElsewhere and
/// IsOtherFileRow of DragLint.Plugin.CheckUnitAnswer, which the live diagnostics, Add Missing Units and the cursor quick-fix
/// read. Category v169checkunit.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A compile error outside the checked unit.</summary>
  [TestFixture]
  [Category('v169checkunit')]
  TDLV169CheckUnitOtherFileTest = class
  public
    /// <summary>A broken unit two steps away (uGood uses uUsed uses uDeep): exit 1, the error under its own file, and a summary that
    /// says 0 errors in the checked unit and names where the compile stopped; no JSON row blames the checked unit.</summary>
    [Test] procedure EngineNamesTheUnitThatFailed;
    /// <summary>A broken unit the checked one uses directly: dcc also puts F2063 (could not compile used unit) in the checked unit;
    /// that echo must not hide the error itself.</summary>
    [Test] procedure EchoDoesNotHideTheCause;
    /// <summary>Control: an error in the checked unit itself keeps the plain summary.</summary>
    [Test] procedure OwnErrorKeepsThePlainSummary;
    /// <summary>The plugin sentence names the other file, line, code and message, and says the unit was not fully checked.</summary>
    [Test] procedure PluginNamesTheOtherFile;
    /// <summary>File '' (no readable compiler message) is said so; no file is invented.</summary>
    [Test] procedure PluginSaysUnknownPlace;
    /// <summary>Controls: own errors, warnings elsewhere, no rows, no JSON and rows without a file give ''.</summary>
    [Test] procedure PluginStaysSilentOtherwise;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T2c4.Common,
  DLT.T4e.Dcc,
  DLT.T4e10.Common,
  DragLint.Plugin.CheckUnitAnswer;

const
  UNIT_PATH = 'p\uGood.pas';
  USED_BAD = 'unit uUsed;'#13#10'interface'#13#10'var Broken: TNoSuchType;'#13#10'implementation'#13#10'end.'#13#10;
  USED_GOOD = 'unit uUsed;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  GOOD = 'unit uGood;'#13#10'interface'#13#10'uses uUsed;'#13#10'implementation'#13#10'end.'#13#10;
  GOOD_BAD = 'unit uGood;'#13#10'interface'#13#10'uses uUsed;'#13#10'var X: TNoSuchType;'#13#10'implementation'#13#10'end.'#13#10;
  USED_DEEP = 'unit uUsed;'#13#10'interface'#13#10'uses uDeep;'#13#10'implementation'#13#10'end.'#13#10;
  DPR = 'program App;'#13#10'uses uGood in ''uGood.pas'', uUsed in ''uUsed.pas'';'#13#10'begin'#13#10'end.'#13#10;

/// <summary>check-unit of uGood.pas with the given texts; False (and a SKIP) without a compiler.</summary>
function Check(const pGood, pUsed, pFormat: string; out pRes: TC4Res): Boolean;
begin
  pRes:= Default(TC4Res);
  Result:= TT4eDcc.Available;
  if not Result then
  begin
    Assert.Pass('SKIP: no rsvars');
    Exit;
  end;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('v169cu');
  try
    TFile.WriteAllText(Fx.P('uGood.pas'), pGood, TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('uUsed.pas'), USED_GOOD, TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('App.dpr'), DPR, TEncoding.ASCII);
    var Db: string:= Fx.P('App.sqlite');
    Fx.Run(['index', Fx.Work, '--db', Db, '--library-db', 'none']);
    TFile.WriteAllText(Fx.P('uUsed.pas'), pUsed, TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('uDeep.pas'), USED_BAD.Replace('unit uUsed', 'unit uDeep'), TEncoding.ASCII);
    var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- REVIEWED 2026-12-16 v169 INT-ROLL8: the reference IS the held compiler slot
    pRes:= Fx.Run(['check-unit', Fx.P('uGood.pas'), '--project', Fx.P('App.dpr'), '--db', Db, '--platform', 'win64', '--format', pFormat]);
    Held:= nil;
  finally
    Fx.Free;
  end;
end;

function Sentence(const pJson: string): string;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Result:= CompileStoppedElsewhere(V, UNIT_PATH);
  finally
    V.Free;
  end;
end;

procedure TDLV169CheckUnitOtherFileTest.EngineNamesTheUnitThatFailed;
begin
  var R: TC4Res;
  if not Check(GOOD, USED_DEEP, 'text', R) then Exit;
  Assert.AreEqual(1, R.Code, 'a failed compile is never clean; ' + R.Out);
  Assert.IsTrue(R.Out.Contains('uDeep.pas(3): Error E2003'), 'the error under its own file; ' + R.Out);
  Assert.IsTrue(R.Out.Contains('-- 0 error(s), 0 warning(s) in uGood.pas; the compile stopped in uDeep.pas, so uGood.pas was not fully checked'), R.Out);
  if not Check(GOOD, USED_DEEP, 'json', R) then Exit;
  Assert.AreEqual(1, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('uDeep.pas","line":3'), 'the JSON row names the broken unit; ' + R.Out);
  Assert.IsFalse(R.Out.Contains('uGood.pas","line"'), 'no row blames the checked unit; ' + R.Out);
end;

procedure TDLV169CheckUnitOtherFileTest.EchoDoesNotHideTheCause;
begin
  var R: TC4Res;
  if not Check(GOOD, USED_BAD, 'text', R) then Exit;
  Assert.AreEqual(1, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('uGood.pas(3): Error F2063'), 'premise: dcc echoes in the checked unit; ' + R.Out);
  Assert.IsTrue(R.Out.Contains('uUsed.pas(3): Error E2003'), 'the cause under its own file; ' + R.Out);
  Assert.IsTrue(R.Out.Contains(' in uGood.pas; the compile stopped in uUsed.pas, so uGood.pas was not fully checked'), R.Out);
end;

procedure TDLV169CheckUnitOtherFileTest.OwnErrorKeepsThePlainSummary;
begin
  var R: TC4Res;
  if not Check(GOOD_BAD, USED_GOOD, 'text', R) then Exit;
  Assert.AreEqual(1, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains(' error(s), 0 warning(s) in uGood.pas'), R.Out);
  Assert.IsFalse(R.Out.Contains('the compile stopped in'), R.Out);
end;

procedure TDLV169CheckUnitOtherFileTest.PluginNamesTheOtherFile;
begin
  Assert.AreEqual('The compile stopped in another file, uUsed.pas(3): E2003 Undeclared identifier: ''TNoSuchType''. uGood.pas itself was not fully checked.',
    Sentence('[{"file":"p\\uUsed.pas","line":3,"col":0,"severity":"Error","code":"E2003","message":"Undeclared identifier: ''TNoSuchType''"}]'));
end;

procedure TDLV169CheckUnitOtherFileTest.PluginSaysUnknownPlace;
begin
  Assert.AreEqual('The compile failed and the compiler did not say where: DLX0001 exit 1. uGood.pas itself was not fully checked.',
    Sentence('[{"file":"","line":0,"col":0,"severity":"Error","code":"DLX0001","message":"exit 1"}]'));
end;

procedure TDLV169CheckUnitOtherFileTest.PluginStaysSilentOtherwise;
begin
  Assert.AreEqual('', Sentence('[{"file":"q\\UGOOD.pas","line":3,"severity":"Error","code":"E2003","message":"x"}]'), 'own error');
  Assert.AreEqual('', Sentence('[{"file":"p\\uUsed.pas","line":3,"severity":"Warning","code":"W1000","message":"x"}]'), 'a warning stops nothing');
  Assert.AreEqual('', Sentence('[]'), 'clean');
  Assert.AreEqual('', Sentence('[{"line":3,"severity":"Error","code":"E2003","message":"x"}]'), 'no file value');
  Assert.AreEqual('', Sentence('not json'), 'unreadable answer');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169CheckUnitOtherFileTest);

end.