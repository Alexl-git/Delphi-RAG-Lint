unit DLT.T3s11.WholeDbReasonPrune;

/// <summary>Twin of run_whole_db_reason_prune.ps1 (1.31.6 lane E, item 2): the whole-DB share reason does not call a PRUNED file "changed". Nine units, the share limit is 9 div 3 = 3. R1: delete four files and change none -> the reason names 4 removed and 0 written, never "4 changed". R2 (positive control, mixed): rewrite one and delete three -> 1 written, 1 changed, 3 removed. R3 (positive control, rewrites only): the pre-existing wording "rewrote more than one file in three (4 written: 0 new, 4 changed, of 9" is unchanged and does not mention removals.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1 (ids = the runner's Check names). The nine units are made in a scratch folder as the runner's Emit-Unit does; every index call is a SPAWNED engine with stdout and stderr merged as `2&gt;&amp;1`. The 1.1 s sleeps keep the rewritten files' mtimes distinct from the first index, as the runner does. Category t3s11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_whole_db_reason_prune.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s11')]
  TDLT3s11WholeDbReasonPruneTest = class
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
    procedure T1PruneCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.T3s1.Common;

const
  ID_R1A = 'R1a the prune happened (4 files removed)';
  ID_R1B = 'R1b the share reason fired';
  ID_R1C = 'R1c it names 4 removed';
  ID_R1D = 'R1d it does not count them as written/changed';
  ID_R2 = 'R2 1 written: 0 new, 1 changed; 3 removed';
  ID_R3 = 'R3 rewrote more than one file in three (4 written: 0 new, 4 changed';
  MTIME_GAP_MS = 1100;

/// <summary>The runner's Emit-Unit: unit uP&lt;i&gt; with one empty procedure whose body line is pExtra.</summary>
procedure EmitUnit(pFx: TC4Fx; pI: Integer; const pExtra: string);
begin
  var N: string:= IntToStr(pI);
  pFx.Put('src\uP' + N + '.pas', 'unit uP' + N + ';'#13#10'interface'#13#10'procedure P' + N + ';'#13#10'implementation'#13#10'procedure P' + N + ';'#13#10'begin'#13#10 +
    pExtra + #13#10'end;'#13#10'end.'#13#10);
end;

/// <summary>The runner's Reset-Fixture: a fresh src folder of nine units, indexed into pDb.</summary>
procedure ResetFixture(pFx: TC4Fx; const pDb: string);
begin
  if TDirectory.Exists(pFx.P('src')) then
    TDirectory.Delete(pFx.P('src'), True);
  for var I: Integer:= 1 to 9 do  // dl:ok magic-literal@3d39 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    EmitUnit(pFx, I, '');
  TT3.Go(pFx, ['index', pFx.P('src'), '--db', pDb]);
end;

/// <summary>The runner's Get-Why: the lines of an index log holding "whole database because", joined with a blank.</summary>
function WhyOf(const pLog: string): string;
begin
  Result:= '';
  for var L: string in pLog.Replace(#13#10, #10).Split([#10]) do
    if L.Contains('whole database because') then
      Result:= Result + (if Result = '' then '' else ' ') + L;
end;

procedure DeleteUnits(pFx: TC4Fx; pFrom, pTo: Integer);
begin
  for var I: Integer:= pFrom to pTo do
    TFile.Delete(pFx.P('src\uP' + IntToStr(I) + '.pas'));
end;

procedure TDLT3s11WholeDbReasonPruneTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s11prune');
  try
    // R1 -- four files pruned, none written
    var Db1: string:= Fx.P('r1.sqlite');
    ResetFixture(Fx, Db1);
    DeleteUnits(Fx, 6, 9);  // dl:ok magic-literal@dd18 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    var O1: string:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db1]).Both;
    var W1: string:= WhyOf(O1);
    FRec.Add(ID_R1A, C4Rx(O1, 'removed 4 file'), '');
    FRec.Add(ID_R1B, C4Rx(W1, 'more than one file in three'), W1);
    FRec.Add(ID_R1C, C4Rx(W1, '\b4 removed'), W1);
    FRec.Add(ID_R1D, C4Rx(W1, '\b0 written: 0 new, 0 changed') and not C4Rx(W1, '\b4 changed'), W1);

    // R2 -- one file rewritten, three pruned (positive control)
    var Db2: string:= Fx.P('r2.sqlite');
    ResetFixture(Fx, Db2);
    TThread.Sleep(MTIME_GAP_MS);
    EmitUnit(Fx, 1, '  ;');
    DeleteUnits(Fx, 7, 9);  // dl:ok magic-literal@9c06 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    var W2: string:= WhyOf(TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db2]).Both);
    FRec.Add(ID_R2, C4Rx(W2, '\b1 written: 0 new, 1 changed; 3 removed'), W2);

    // R3 -- rewrites only keep the old wording (positive control)
    var Db3: string:= Fx.P('r3.sqlite');
    ResetFixture(Fx, Db3);
    TThread.Sleep(MTIME_GAP_MS);
    for var I: Integer:= 1 to 4 do  // dl:ok magic-literal@152d -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
      EmitUnit(Fx, I, '  ;');
    var W3: string:= WhyOf(TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db3]).Both);
    FRec.Add(ID_R3, C4Rx(W3, 'rewrote more than one file in three \(4 written: 0 new, 4 changed, of 9') and not C4Rx(W3, 'removed'), W3);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s11WholeDbReasonPruneTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s11WholeDbReasonPruneTest.T1PruneCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PruneCheck', [ID_R1A, ID_R1B, ID_R1C, ID_R1D, ID_R2, ID_R3]);
  TDUnitX.RegisterTestFixture(TDLT3s11WholeDbReasonPruneTest);

end.
