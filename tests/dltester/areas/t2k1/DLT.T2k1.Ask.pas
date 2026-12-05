unit DLT.T2k1.Ask;

/// <summary>Twins of run_v156_G47.ps1 (`ask architecture-delta` over the tests\fixtures\g47 before / after indexes, with its positive controls) and run_v156_FIXRC.ps1 (indirect_edges after an INCREMENTAL index equal those of a FULL index of the same sources).</summary>
/// <remarks>Same expectations as the runners; the -ExpectRed base-engine mode of G47 has no twin (PARTIAL). The engine runs in-process, one call at a time; scratch folders come from TC4Fx. Category t2k1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_G47.ps1 twin (PARTIAL: no -ExpectRed mode).</summary>
  [TestFixture]
  [Category('t2k1')]
  TDLT2k1G47Test = class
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
    procedure K1G47Check(const pId: string);
  end;

  /// <summary>run_v156_FIXRC.ps1 twin.</summary>
  [TestFixture]
  [Category('t2k1')]
  TDLT2k1FixrcTest = class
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
    procedure K1FixrcCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.TwinKit;

const
  EdgeSql = 'SELECT e.kind, COALESCE(c.qualified_name, ''''), t.qualified_name, e.via_text, COALESCE(bf.path, ''''), '
    + 'e.bind_line, e.bind_col, e.confidence, COALESCE(r.kind, ''''), COALESCE(r.name_text, ''''), '
    + 'COALESCE(r.start_line, 0), COALESCE(r.start_col, 0) FROM indirect_edges e '
    + 'JOIN symbols t ON t.id = e.target_symbol_id LEFT JOIN symbols c ON c.id = e.caller_symbol_id '
    + 'LEFT JOIN refs r ON r.id = e.ref_id LEFT JOIN files bf ON bf.id = e.bind_file_id ORDER BY e.id';
  EdgeLimit = '10000';
  EdgeFileCol = 4;

/// <summary>One architecture-delta run: the engine result.</summary>
function Delta(pFx: TC4Fx; const pDb, pBefore, pOut: string; const pMore: array of string): TDLRunResult;
begin
  var A: TArray<string>:= ['ask', 'architecture-delta', '--target', 'project', '--db', pDb, '--plain', '--out-root', pOut];
  if pBefore <> '' then
    A:= A + ['--counterpart-db', pBefore];
  for var S: string in pMore do
    A:= A + [S];
  Result:= TTwinKit.Eng(pFx, A);
end;

/// <summary>The "emitter" object of the meta.json an out-root holds; nil when none. The caller frees the result.</summary>
function EmitterOf(const pOut: string): TJSONValue;
begin
  Result:= nil;
  if not TDirectory.Exists(pOut) then
    Exit;
  var Files: TArray<string>:= TDirectory.GetFiles(pOut, 'meta.json', TSearchOption.soAllDirectories);
  if Length(Files) = 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Files[High(Files)]));
  try
    var E: TJSONValue:= (if J = nil then nil else J.FindValue('emitter'));
    if E <> nil then
      Result:= TJSONObject.ParseJSONValue(E.ToJSON);
  finally
    J.Free;
  end;
end;

/// <summary>The text of the .dot file an out-root holds; empty when none.</summary>
function DotText(const pOut: string): string;
begin
  Result:= '';
  if not TDirectory.Exists(pOut) then
    Exit;
  var Files: TArray<string>:= TDirectory.GetFiles(pOut, '*.dot', TSearchOption.soAllDirectories);
  if Length(Files) > 0 then
    Result:= TFile.ReadAllText(Files[High(Files)]);
end;

/// <summary>Integer member of an emitter object; -1 when the emitter or the member is missing.</summary>
function EInt(pE: TJSONValue; const pKey: string): Integer;
begin
  Result:= -1;
  if (pE <> nil) and (pE.FindValue(pKey) <> nil) then
    Result:= C4Int(pE, pKey);
end;

/// <summary>Whether an emitter holds exactly the wanted integer members, given as key/value pairs.</summary>
function EmitterIs(pE: TJSONValue; const pPairs: array of const): Boolean;
begin
  Result:= pE <> nil;
  var K: Integer:= 0;
  while Result and (K < High(pPairs)) do
  begin
    Result:= EInt(pE, string(pPairs[K].VUnicodeString)) = pPairs[K + 1].VInteger;
    Inc(K, 2);
  end;
end;

procedure TDLT2k1G47Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2kg47');
  try
    Fx.CopyFixture('tests\fixtures\g47', 'fx');
    var DbBefore: string:= Fx.P('before.sqlite');
    var DbAfter: string:= Fx.P('after.sqlite');
    TTwinKit.Eng(Fx, ['index', Fx.P('fx\before'), '--db', DbBefore]);
    TTwinKit.Eng(Fx, ['index', Fx.P('fx\after'), '--db', DbAfter]);
    var O1: string:= Fx.P('d1');
    var R: TDLRunResult:= Delta(Fx, DbAfter, DbBefore, O1, []);
    FRec.Add('exit0', R.ExitCode = 0, R.Both);
    var E: TJSONValue:= EmitterOf(O1);
    try
      FRec.Add('units', EmitterIs(E, ['UnitsAdded', 1, 'UnitsRemoved', 1]), 'units +1 (F) -1 (E) wanted');
      FRec.Add('edges', EmitterIs(E, ['EdgesAdded', 2, 'EdgesRemoved', 2, 'EdgesUnchanged', 2]), 'edges +2 -2 =2 wanted');
      FRec.Add('cycles', EmitterIs(E, ['CyclesIntroduced', 1, 'CyclesResolved', 0]), 'cycles introduced 1 resolved 0 wanted');
    finally
      E.Free;
    end;
    var Dot: string:= DotText(O1);
    FRec.Add('PC-3 added', C4Rx(Dot, '#2F9E44.{0,40}penwidth=3'), 'the added edge is not green');
    FRec.Add('PC-3 removed', C4Rx(Dot, 'color="#E03131", style=dashed'), 'the removed edge is not red dashed');
    FRec.Add('PC-3 unchanged', C4Rx(Dot, 'color="#9AA3B2", style=solid'), 'an unchanged edge is not grey');
    FRec.Add('PC-3 cycle', C4Rx(Dot, 'label="UnitA", color="#C92A2A".*penwidth=3'), 'the cycle member is not outlined thick red');
    FRec.Add('PC-3 fills', C4Rx(Dot, 'label="UnitF"[^;]*#E6F6E9') and C4Rx(Dot, 'label="UnitE"[^;]*#FDE8E8'), 'unit F green fill / unit E red fill missing');
    var O2: string:= Fx.P('d2');
    Delta(Fx, DbBefore, DbAfter, O2, []);
    E:= EmitterOf(O2);
    try
      FRec.Add('PC-1 swapped', EmitterIs(E, ['UnitsAdded', 1, 'UnitsRemoved', 1, 'EdgesAdded', 2, 'CyclesIntroduced', 0, 'CyclesResolved', 1]), 'swapping the sides must turn the cycle into a resolved one');
    finally
      E.Free;
    end;
    var Cc: string:= Fx.Text('fx\after\UnitC.pas').Replace('uses'#13#10'  UnitA;', 'uses'#13#10'  System.SysUtils;');
    Fx.Put('afterv\UnitC.pas', Cc);
    for var F: string in TDirectory.GetFiles(Fx.P('fx\after'), '*.pas') do
      if not SameText(ExtractFileName(F), 'UnitC.pas') then
        TFile.Copy(F, Fx.P('afterv\' + ExtractFileName(F)), True);
    var DbV: string:= Fx.P('afterv.sqlite');
    TTwinKit.Eng(Fx, ['index', Fx.P('afterv'), '--db', DbV]);
    var O3: string:= Fx.P('d3');
    Delta(Fx, DbV, DbBefore, O3, []);
    E:= EmitterOf(O3);
    try
      FRec.Add('PC-2 no closing edge', EmitterIs(E, ['CyclesIntroduced', 0, 'EdgesAdded', 1]), '0 cycles introduced and 1 edge added (F->A) wanted');
    finally
      E.Free;
    end;
    var O4: string:= Fx.P('d4');
    Delta(Fx, DbAfter, DbBefore, O4, ['--cap', '2']);
    E:= EmitterOf(O4);
    try
      FRec.Add('PC-4 cap', EmitterIs(E, ['Shown', 2]) and (EInt(E, 'Hidden') >= 1) and C4Rx(DotText(O4), 'not shown \(cap 2\)'), '--cap 2 must draw 2 units, hide the rest and say so');
    finally
      E.Free;
    end;
    R:= Delta(Fx, DbAfter, '', Fx.P('d5'), []);
    FRec.Add('PC-4 refused', (R.ExitCode <> 0) and C4Rx(R.Both, 'counterpart-db'), 'no counterpart db must be refused, exit ' + IntToStr(R.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2k1G47Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2k1G47Test.K1G47Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>Every indirect edge of a DB as one "a|b|..." line in table order (file column reduced to its name); empty when the query failed.</summary>
function EdgeLines(pFx: TC4Fx; const pDb: string): TArray<string>;
begin
  Result:= nil;
  var Rows: TTwinRows:= TTwinKit.Sql(pFx, pDb, EdgeSql, EdgeLimit);
  for var I: Integer:= 0 to Rows.Count - 1 do
  begin
    var Line: string:= '';
    for var C: Integer:= 0 to High(Rows.Rows[I]) do
      Line:= Line + (if C = 0 then '' else '|') + (if C = EdgeFileCol then ExtractFileName(Rows.Rows[I][C]) else Rows.Rows[I][C]);
    Result:= Result + [Line];
  end;
end;

/// <summary>Whether two edge lists are equal, case-sensitive, in order, and not empty.</summary>
function SameRows(const pA, pB: TArray<string>): Boolean;
begin
  Result:= False;
  if (Length(pA) <> Length(pB)) or (Length(pA) = 0) then
    Exit;
  for var I: Integer:= 0 to High(pB) do
    if not SameStr(pA[I], pB[I]) then
      Exit;
  Result:= True;
end;

/// <summary>Inserts one comment line at the top of a unit: every line of it moves down by one.</summary>
procedure ShiftUnit(const pPath: string);
begin
  TFile.WriteAllBytes(pPath, TEncoding.ASCII.GetBytes('{ fixrc: one line more }'#13#10) + TFile.ReadAllBytes(pPath));
end;

/// <summary>The edge lines of a fresh DB indexed from a copy of the incremental tree as it stands now.</summary>
function FullEdges(pFx: TC4Fx; const pInc, pTag: string): TArray<string>;
begin
  var Dir: string:= pFx.P('full-' + pTag);
  TDirectory.Copy(pInc, Dir);
  var Db: string:= pFx.P('full-' + pTag + '.sqlite');
  Result:= nil;
  if TTwinKit.Eng(pFx, ['index', Dir, '--db', Db]).ExitCode = 0 then
    Result:= EdgeLines(pFx, Db);
end;

/// <summary>Shifts one unit of the incremental tree by a line, re-indexes it incrementally and indexes a full copy: the incremental rows, the full rows and the exit code.</summary>
procedure ShiftIndex(pFx: TC4Fx; const pInc, pDb, pUnit, pTag: string; out pRc: Integer; out pEdges, pFull: TArray<string>);  // dl:ok too-many-parameters@b260 -- REVIEWED 2026-12-03 DTEST2k: private test helper; the out parameters return the three row lists the caller compares, a record would only add a type
begin
  ShiftUnit(TPath.Combine(pInc, pUnit));
  pRc:= TTwinKit.Eng(pFx, ['index', pInc, '--db', pDb]).ExitCode;
  pEdges:= EdgeLines(pFx, pDb);
  pFull:= FullEdges(pFx, pInc, pTag);
end;

procedure TDLT2k1FixrcTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2kfixrc');
  try
    Fx.CopyFixture('tests\fixtures\v156-extc2', 'inc');
    var Inc: string:= Fx.P('inc');
    var Db: string:= Fx.P('inc.sqlite');
    var Rc0: Integer:= TTwinKit.Eng(Fx, ['index', Inc, '--db', Db]).ExitCode;
    var E0: TArray<string>:= EdgeLines(Fx, Db);
    FRec.Add('V1', (Rc0 = 0) and (Length(E0) > 0), 'the fixture was not indexed or indirect_edges is empty (rc ' + IntToStr(Rc0) + ', rows ' + IntToStr(Length(E0)) + ')');
    var Rc1: Integer;
    var E1, F1: TArray<string>;
    ShiftIndex(Fx, Inc, Db, 'uIndA.pas', '1', Rc1, E1, F1);
    FRec.Add('PC', (Length(E0) > 0) and (Length(E1) = Length(E0)) and not SameRows(E0, E1), 'the edit must move rows: same count, different rows (' + IntToStr(Length(E0)) + ' -> ' + IntToStr(Length(E1)) + ')');
    FRec.Add('I1', (Rc1 = 0) and SameRows(E1, F1), 'incremental index of one shifted unit must equal the full index (inc ' + IntToStr(Length(E1)) + ', full ' + IntToStr(Length(F1)) + ')');
    var Rc2: Integer;
    var E2, F2: TArray<string>;
    ShiftIndex(Fx, Inc, Db, 'uIndForm.pas', '2', Rc2, E2, F2);
    FRec.Add('I2', (Rc2 = 0) and SameRows(E2, F2) and not SameRows(E1, E2), 'a second shifted unit: incremental must equal full (inc ' + IntToStr(Length(E2)) + ', full ' + IntToStr(Length(F2)) + ')');
    var Rc3: Integer:= TTwinKit.Eng(Fx, ['index', Inc, '--db', Db]).ExitCode;
    var E3: TArray<string>:= EdgeLines(Fx, Db);
    FRec.Add('I3', (Rc3 = 0) and SameRows(E2, E3), 'an index run with nothing changed must keep the rows (' + IntToStr(Length(E3)) + ')');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2k1FixrcTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2k1FixrcTest.K1FixrcCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('K1G47Check', ['exit0', 'units', 'edges', 'cycles', 'PC-3 added', 'PC-3 removed', 'PC-3 unchanged', 'PC-3 cycle', 'PC-3 fills', 'PC-1 swapped', 'PC-2 no closing edge', 'PC-4 cap', 'PC-4 refused']);
  TC4Registry.Add('K1FixrcCheck', ['V1', 'PC', 'I1', 'I2', 'I3']);
  TDUnitX.RegisterTestFixture(TDLT2k1G47Test);
  TDUnitX.RegisterTestFixture(TDLT2k1FixrcTest);

end.
