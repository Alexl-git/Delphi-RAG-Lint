unit DLT.T170p.Chb1;

/// <summary>Twin of run_v156_CHB1.ps1 (1.56 lane CHB-1): `ask class-diagram` (G-43) and `ask sequence` (G-45) on the chb1 fixture ChbModel.pas: TOwner has 3 classes, 1 ancestor edge, 2 field-type edges, 0 descendant edges; the sequence message order equals the refs order of TOwner.Run; positive controls PC-1 (a third class-typed field raises the field edges to 3), PC-2 (the order comparer rejects the reversed order), PC-3 (an unknown target is refused).</summary>
/// <remarks>13 checks as the runner (1:1). The runner's -ExpectRed arm needs the BASE engine and is not part of a green run. Both questions need Graphviz dot.exe: without one the twin passes with a SKIP note (the runner is RED on such a machine). The fixture is read from tests\fixtures\chb1 and indexed into scratch DBs. Category T170p.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-18 TESTCONVP: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_v156_CHB1.ps1 twin.</summary>
  [TestFixture]
  [Category('T170p')]
  TDLT170pChb1Test = class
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
    procedure P4Chb1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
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
  IdCdExit = 'class-diagram exits 0';
  IdClasses = 'class-diagram: 3 classes';
  IdAnc = 'class-diagram: 1 ancestor edge';
  IdFld = 'class-diagram: 2 field-type edges';
  IdDesc0 = 'class-diagram: 0 descendant edges';
  IdPc1 = 'PC-1 variant with a third field-type class: FieldEdges=3, Classes=4';
  IdBase = 'class-diagram TBase: 1 descendant edge, 0 field edges';
  IdPc3 = 'PC-3 unknown class is refused';
  IdSqExit = 'sequence exits 0';
  IdOrder = 'sequence: call order equals the refs order';
  IdPc2 = 'PC-2 the order comparer rejects the reversed refs order';
  IdCalls = 'sequence: Calls matches refs count';
  IdSqUnknown = 'sequence: unknown routine refused';
  MinCalls = 3;
  ExpClasses = 3;
  Pc1Fields = 3;
  Pc1Classes = 4;

function IndexFixture(pFx: TC4Fx; const pDir, pDb: string): string;
begin
  var Db: string:= TT4fDb.Guard(pDb);
  if TFile.Exists(Db) then
    TFile.Delete(Db);  // dl:ok stat-gated-destructive@2fd0 -- REVIEWED 2026-12-18 TESTCONVP: scratch DB inside the twin run root, deleted only to re-index fresh as the runner does
  var R: TDLProcResult:= TT3.Go(pFx, ['index', pDir, '--db', Db]);
  Assert.AreEqual(0, R.ExitCode, 'FATAL: index failed: ' + R.Both);
  Result:= Db;
end;

function EmitterOf(const pOut: string; out pDoc: TJSONValue): TJSONValue;
begin
  pDoc:= TT17H3.MetaOf(pOut);
  Result:= (if pDoc = nil then nil else pDoc.FindValue('emitter'));
end;

function EmitterText(pEmitter: TJSONValue): string;
begin
  Result:= (if pEmitter = nil then 'no meta' else pEmitter.ToJSON);
end;

/// <summary>The call names of TOwner.Run in refs order (the runner's SELECT name_text FROM refs ...).</summary>
function RefsOrder(pFx: TC4Fx; const pDb: string): TArray<string>;
begin
  Result:= nil;
  var Txt: string:= TT3.Go(pFx, ['sql', '--db', pDb, '--json', '--query', 'SELECT r.name_text FROM refs r JOIN symbols s ON s.id = r.enclosing_symbol_id WHERE s.name = ''Run'' AND r.kind = ''call'' ORDER BY r.id']).Both;
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    var Rs: TJSONValue:= (if J = nil then nil else J.GetValue<TJSONValue>('rows', nil));
    if Rs is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rs) do
        if (R is TJSONArray) and (TJSONArray(R).Count > 0) then
          Result:= Result + [TJSONArray(R).Items[0].Value];
  finally
    J.Free;
  end;
end;

function SameOrder(const pA, pB: TArray<string>): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and (string.Join('|', pA) = string.Join('|', pB));
end;

procedure TDLT170pChb1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Dot: string:= DotExe;
  if Dot = '' then
  begin
    FSkip:= DotSkipReason;
    Exit;
  end;
  SetEnvironmentVariable('DRAGLINT_DOT', PChar(Dot));
  var Fx: TC4Fx:= TC4Fx.Create('t170p-chb1');
  try
    Fx.CopyFixture('tests\fixtures\chb1', 'chb1');
    var Db: string:= IndexFixture(Fx, Fx.P('chb1'), Fx.P('chb1.sqlite'));
    var Doc: TJSONValue;
    var E: TJSONValue;

    // ---- class-diagram ----
    var O1: string:= Fx.P('cd1');
    var R: TDLProcResult:= TT17H3.Ask(Fx, 'class-diagram', 'TOwner', Db, O1, []);
    FRec.Add(IdCdExit, R.ExitCode = 0, R.Both);
    E:= EmitterOf(O1, Doc);
    try
      FRec.Add(IdClasses, (E <> nil) and (TT17H3.IntOf(E, 'Classes') = ExpClasses), EmitterText(E));
      FRec.Add(IdAnc, (E <> nil) and (TT17H3.IntOf(E, 'AncestorEdges') = 1), EmitterText(E));
      FRec.Add(IdFld, (E <> nil) and (TT17H3.IntOf(E, 'FieldEdges') = 2), EmitterText(E));
      FRec.Add(IdDesc0, (E <> nil) and (TT17H3.IntOf(E, 'DescendantEdges') = 0), EmitterText(E));
    finally
      Doc.Free;
    end;

    // PC-1: a third class-typed field must raise the field-edge count to 3
    var Src: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\chb1\ChbModel.pas'), TEncoding.ASCII);
    Src:= Src.Replace('    FCount: Integer;', '    FCount: Integer;'#13#10'    FPart2: TPart2;').Replace('  TBase = class', '  TPart2 = class'#13#10'  end;'#13#10#13#10'  TBase = class');
    TDirectory.CreateDirectory(Fx.P('fx2'));
    TFile.WriteAllText(Fx.P('fx2\ChbModel.pas'), Src, TEncoding.ASCII);
    var Db2: string:= IndexFixture(Fx, Fx.P('fx2'), Fx.P('chb1b.sqlite'));
    var O2: string:= Fx.P('cd2');
    TT17H3.Ask(Fx, 'class-diagram', 'TOwner', Db2, O2, []);
    E:= EmitterOf(O2, Doc);
    try
      FRec.Add(IdPc1, (E <> nil) and (TT17H3.IntOf(E, 'FieldEdges') = Pc1Fields) and (TT17H3.IntOf(E, 'Classes') = Pc1Classes), EmitterText(E));
    finally
      Doc.Free;
    end;

    // descendants: TBase has the descendant TOwner
    var O3: string:= Fx.P('cd3');
    TT17H3.Ask(Fx, 'class-diagram', 'TBase', Db, O3, []);
    E:= EmitterOf(O3, Doc);
    try
      FRec.Add(IdBase, (E <> nil) and (TT17H3.IntOf(E, 'DescendantEdges') = 1) and (TT17H3.IntOf(E, 'FieldEdges') = 0), EmitterText(E));
    finally
      Doc.Free;
    end;

    // PC-3: unknown target refused
    R:= TT17H3.Ask(Fx, 'class-diagram', 'TNoSuchClass', Db, Fx.P('cd4'), []);
    FRec.Add(IdPc3, R.ExitCode <> 0, R.Both);

    // ---- sequence ----
    var O5: string:= Fx.P('sq1');
    R:= TT17H3.Ask(Fx, 'sequence', 'ChbModel.TOwner.Run', Db, O5, []);
    FRec.Add(IdSqExit, R.ExitCode = 0, R.Both);
    var Expected: TArray<string>:= RefsOrder(Fx, Db);
    var Labels: TArray<string>:= nil;
    for var M: TMatch in TRegEx.Matches(TT17H3.DotText(O5, '*.dot'), 'label="(\d+): ([^"]+)"') do
      Labels:= Labels + [M.Groups[2].Value];
    FRec.Add(IdOrder, SameOrder(Labels, Expected) and (Length(Expected) >= MinCalls), 'dot labels: ' + string.Join(',', Labels) + ' refs: ' + string.Join(',', Expected));
    var Rev: TArray<string>:= nil;
    for var I: Integer:= High(Expected) downto 0 do
      Rev:= Rev + [Expected[I]];
    FRec.Add(IdPc2, not SameOrder(Labels, Rev));
    E:= EmitterOf(O5, Doc);
    try
      FRec.Add(IdCalls, (E <> nil) and (TT17H3.IntOf(E, 'Calls') = Length(Expected)), EmitterText(E));
    finally
      Doc.Free;
    end;
    R:= TT17H3.Ask(Fx, 'sequence', 'ChbModel.TOwner.NoSuchRoutine', Db, Fx.P('sq2'), []);
    FRec.Add(IdSqUnknown, R.ExitCode <> 0, R.Both);
  finally
    Fx.Free;
    SetEnvironmentVariable('DRAGLINT_DOT', nil);
  end;
end;

procedure TDLT170pChb1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170pChb1Test.P4Chb1Check(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('P4Chb1Check', [IdCdExit, IdClasses, IdAnc, IdFld, IdDesc0, IdPc1, IdBase, IdPc3, IdSqExit, IdOrder, IdPc2, IdCalls, IdSqUnknown]);
  TDUnitX.RegisterTestFixture(TDLT170pChb1Test);

end.
