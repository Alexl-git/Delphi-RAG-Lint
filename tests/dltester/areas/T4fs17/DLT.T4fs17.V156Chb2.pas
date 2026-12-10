unit DLT.T4fs17.V156Chb2;

/// <summary>Twin of run_v156_CHB2.ps1 (1.56 lane CHB-2): `ask control-flow` (G-44) and `ask sent-not-handled` (G-71) on the chb2 fixtures: the graph of ChbFlow.Work (8 nodes, 9 edges), the positive controls (PC-1 one more `if` raises both counts, PC-2 --cap 4 cuts the graph and the dot label says where, PC-3 an unknown routine is refused, PC-4 a far side that handles cmdTwo too gives NeverHandled 0, PC-5 the red node is cmdTwo), 2 commands sent / 1 handled / 1 never handled, and a missing --counterpart-db is refused by name.</summary>
/// <remarks>Twin of run_v156_CHB2.ps1. 13 checks as the runner (1:1, the -ExpectRed arm of the runner needs the BASE engine and is not part of a green run). The fixtures tests\fixtures\chb2\{flow,proj,far} are copied into a scratch folder and indexed into scratch DBs; every `ask` is spawned against the private engine with its own --out-root. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_v156_CHB2.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17V156Chb2Test = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S17V156Chb2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.DotExe,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs17.H3Common;

const
  ExpNodes = 8;
  ExpEdges = 9;
  ExpVariantNodes = 10;
  ExpVariantEdges = 12;
  IdCfExit = 'control-flow exits 0';
  IdNodes = 'control-flow: 8 nodes';
  IdEdges = 'control-flow: 9 edges';
  IdHidden = 'control-flow: nothing hidden, no cap label';
  IdPc1 = 'PC-1 variant with one more if: 10 nodes, 12 edges';
  IdPc2Nodes = 'PC-2 --cap 4: 4 nodes drawn, the rest counted as hidden';
  IdPc2Dot = 'PC-2 --cap 4: the dot label names the cut';
  IdPc3 = 'PC-3 unknown routine is refused';
  IdSnhExit = 'sent-not-handled exits 0';
  IdSnhCounts = '2 commands sent, 1 handled -> 1 never handled';
  IdPc5 = 'PC-5 the red node is cmdTwo, the green one cmdOne';
  IdNoCounterpart = 'no counterpart db: refused, says what is missing';
  IdPc4 = 'PC-4 far side handles both: NeverHandled=0';

function IndexFixture(pFx: TC4Fx; const pDir, pDb: string): string;
begin
  var Db: string:= TT4fDb.Guard(pDb);
  if TFile.Exists(Db) then
    TFile.Delete(Db);  // dl:ok stat-gated-destructive@2fd0 -- REVIEWED 2026-12-09 DTEST4F: scratch DB inside the twin run root, deleted only to re-index fresh as the runner does
  var R: TDLProcResult:= TT3.Go(pFx, ['index', pDir, '--db', Db]);
  Assert.AreEqual(0, R.ExitCode, 'FATAL: index failed: ' + R.Both);
  Result:= Db;
end;

function EmitterOf(const pOut: string; out pDoc: TJSONValue): TJSONValue;
begin
  pDoc:= TT17H3.MetaOf(pOut);
  Result:= (if pDoc = nil then nil else pDoc.FindValue('emitter'));
end;

procedure TDLT4fs17V156Chb2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Dot: string:= DotExe;
  if Dot = '' then
  begin
    FSkip:= DotSkipReason;
    Exit;
  end;
  SetEnvironmentVariable('DRAGLINT_DOT', PChar(Dot));
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-chb2');
  try
    Fx.CopyFixture('tests\fixtures\chb2\flow', 'flow');
    Fx.CopyFixture('tests\fixtures\chb2\proj', 'proj');
    Fx.CopyFixture('tests\fixtures\chb2\far', 'far');
    var DbFlow: string:= IndexFixture(Fx, Fx.P('flow'), Fx.P('flow.sqlite'));
    var DbProj: string:= IndexFixture(Fx, Fx.P('proj'), Fx.P('proj.sqlite'));
    var DbFar: string:= IndexFixture(Fx, Fx.P('far'), Fx.P('far.sqlite'));
    var Doc: TJSONValue;
    var E: TJSONValue;

    // ---- control-flow ----
    var O1: string:= Fx.P('cf1');
    var R: TDLProcResult:= TT17H3.Ask(Fx, 'control-flow', 'ChbFlow.Work', DbFlow, O1, []);
    FRec.Add(IdCfExit, R.ExitCode = 0, R.Both);
    E:= EmitterOf(O1, Doc);
    try
      FRec.Add(IdNodes, (E <> nil) and (TT17H3.IntOf(E, 'Nodes') = ExpNodes) and (TT17H3.IntOf(E, 'TotalNodes') = ExpNodes), 'emitter=' + (if E = nil then 'no meta' else E.ToJSON));
      FRec.Add(IdEdges, (E <> nil) and (TT17H3.IntOf(E, 'Edges') = ExpEdges) and (TT17H3.IntOf(E, 'TotalEdges') = ExpEdges), 'emitter=' + (if E = nil then 'no meta' else E.ToJSON));
      FRec.Add(IdHidden, (E <> nil) and (TT17H3.IntOf(E, 'HiddenNodes') = 0) and not TT17H3.DotText(O1, '*.dot').ToLower.Contains('stops at'), 'emitter=' + (if E = nil then 'no meta' else E.ToJSON));
    finally
      Doc.Free;
    end;

    // PC-1: one more `if` raises both counts
    var SrcV: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\chb2\flow\ChbFlow.pas'), TEncoding.ASCII);
    SrcV:= SrcV.Replace('  Writeln(pCount);', '  if pCount > 5 then'#13#10'    Inc(pCount);'#13#10'  Writeln(pCount);');
    TDirectory.CreateDirectory(Fx.P('flowv'));
    TFile.WriteAllText(Fx.P('flowv\ChbFlow.pas'), SrcV, TEncoding.ASCII);
    var DbV: string:= IndexFixture(Fx, Fx.P('flowv'), Fx.P('flowv.sqlite'));
    var O2: string:= Fx.P('cf2');
    TT17H3.Ask(Fx, 'control-flow', 'ChbFlow.Work', DbV, O2, []);
    E:= EmitterOf(O2, Doc);
    try
      FRec.Add(IdPc1, (E <> nil) and (TT17H3.IntOf(E, 'Nodes') = ExpVariantNodes) and (TT17H3.IntOf(E, 'Edges') = ExpVariantEdges), 'emitter=' + (if E = nil then 'no meta' else E.ToJSON));
    finally
      Doc.Free;
    end;

    // PC-2: the cap says where it stops
    var O3: string:= Fx.P('cf3');
    TT17H3.Ask(Fx, 'control-flow', 'ChbFlow.Work', DbFlow, O3, ['--cap', '4']);
    E:= EmitterOf(O3, Doc);
    try
      FRec.Add(IdPc2Nodes, (E <> nil) and (TT17H3.IntOf(E, 'Nodes') = 4) and (TT17H3.IntOf(E, 'HiddenNodes') = ExpNodes - 4), 'emitter=' + (if E = nil then 'no meta' else E.ToJSON));  // dl:ok magic-literal@e8f6 -- REVIEWED 2026-12-09 DTEST4F: expected value or protocol literal copied from the runner check it twins
    finally
      Doc.Free;
    end;
    var Dot3: string:= TT17H3.DotText(O3, '*.dot');
    FRec.Add(IdPc2Dot, TRegEx.IsMatch(Dot3, 'stops at 4 of ' + IntToStr(ExpNodes) + ' blocks \(cap 4\)', [roIgnoreCase]), Dot3);

    // PC-3
    R:= TT17H3.Ask(Fx, 'control-flow', 'ChbFlow.NoSuchRoutine', DbFlow, Fx.P('cf4'), []);
    FRec.Add(IdPc3, R.ExitCode <> 0, R.Both);

    // ---- sent-not-handled ----
    var O5: string:= Fx.P('snh1');
    R:= TT17H3.Ask(Fx, 'sent-not-handled', 'project', DbProj, O5, ['--counterpart-db', DbFar]);
    FRec.Add(IdSnhExit, R.ExitCode = 0, R.Both);
    E:= EmitterOf(O5, Doc);
    try
      FRec.Add(IdSnhCounts, (E <> nil) and (TT17H3.IntOf(E, 'Sent') = 2) and (TT17H3.IntOf(E, 'Handled') = 1) and (TT17H3.IntOf(E, 'NeverHandled') = 1), 'emitter=' + (if E = nil then 'no meta' else E.ToJSON));
    finally
      Doc.Free;
    end;
    var Dot5: string:= TT17H3.DotText(O5, '*.dot');
    FRec.Add(IdPc5, TRegEx.IsMatch(Dot5, 'label="cmdTwo[^"]*", fillcolor="#FDE8E8"', [roIgnoreCase]) and TRegEx.IsMatch(Dot5, 'label="cmdOne[^"]*", fillcolor="#E2F1EF"', [roIgnoreCase]), Dot5);

    R:= TT17H3.Ask(Fx, 'sent-not-handled', 'project', DbProj, Fx.P('snh2'), []);
    FRec.Add(IdNoCounterpart, (R.ExitCode <> 0) and TRegEx.IsMatch(R.Both, 'counterpart-db', [roIgnoreCase]), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);

    // PC-4: a far side that handles cmdTwo too
    TDirectory.CreateDirectory(Fx.P('farv'));
    TFile.Copy(Fx.P('far\ChbCmds.pas'), Fx.P('farv\ChbCmds.pas'), True);
    var H: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\chb2\far\ChbHandler.pas'), TEncoding.ASCII).Replace('    cmdOne: Writeln(''one'');', '    cmdOne: Writeln(''one'');'#13#10'    cmdTwo: Writeln(''two'');');
    TFile.WriteAllText(Fx.P('farv\ChbHandler.pas'), H, TEncoding.ASCII);
    var DbFv: string:= IndexFixture(Fx, Fx.P('farv'), Fx.P('farv.sqlite'));
    var O6: string:= Fx.P('snh3');
    TT17H3.Ask(Fx, 'sent-not-handled', 'project', DbProj, O6, ['--counterpart-db', DbFv]);
    E:= EmitterOf(O6, Doc);
    try
      FRec.Add(IdPc4, (E <> nil) and (TT17H3.IntOf(E, 'Sent') = 2) and (TT17H3.IntOf(E, 'NeverHandled') = 0), 'emitter=' + (if E = nil then 'no meta' else E.ToJSON));
    finally
      Doc.Free;
    end;
  finally
    Fx.Free;
    SetEnvironmentVariable('DRAGLINT_DOT', nil);
  end;
end;

procedure TDLT4fs17V156Chb2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17V156Chb2Test.T1S17V156Chb2Check(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17V156Chb2Check', [IdCfExit, IdNodes, IdEdges, IdHidden, IdPc1, IdPc2Nodes, IdPc2Dot, IdPc3, IdSnhExit, IdSnhCounts, IdPc5, IdNoCounterpart, IdPc4]);
  TDUnitX.RegisterTestFixture(TDLT4fs17V156Chb2Test);

end.
