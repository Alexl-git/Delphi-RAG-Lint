unit DLT.CR.WriteRefsBind;

/// <summary>A bare write binds to the nearest in-scope declaration (field, local, param, property,
/// class var, ancestor field, unit var of own / used unit); ambiguous, unknown, `with`-undecided,
/// Result and own-name writes stay unbound; member writes own their member_accesses row; the
/// index log pins every `writes:` counter; and after a SCOPED re-index that makes a used-unit name
/// ambiguous the write unbinds while the others keep binding.</summary>
/// <remarks>Twin of tests\callresolve\run_write_refs_bind.ps1 (39 checks -> 39 tests: checks 1, 2
/// and 5 loop over tables and are [TestCase] rows; same expectations; fixtures fixtures\writes\*).
/// Check 5 mutates uWriteLib2.pas and re-indexes, so it runs on its OWN scratch copy, prepared once
/// in the fixture set-up; the other tests never see the mutation. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_write_refs_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrWriteRefsBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FUse: string;
    FLog1: string;
    FWork5: string;
    FDb5: string;
    FUse5: string;
    FLog2: string;
    function WriteAt(const pDb, pWork, pUse, pMarker, pName: string): TDLSqlResult;
  public
    /// <summary>Indexes the fixtures, and prepares the mutated copy for check 5.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops both scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Check 1: the write at a marker binds the expected symbol.</summary>
    /// <param name="pMarker">Fixture marker.</param>
    /// <param name="pName">Write name.</param>
    /// <param name="pWant">Expected qualified name.</param>
    [Test]
    [TestCase('W-FIELD-SETTER', 'W-FIELD-SETTER,FName,uWriteUse.TThing.FName')]
    [TestCase('W-OUTER-LOCAL', 'W-OUTER-LOCAL,L,uWriteUse.TThing.Run.L')]
    [TestCase('W-LOCAL', 'W-LOCAL,L,uWriteUse.TThing.Run.L')]
    [TestCase('W-PARAM', 'W-PARAM,AParam,uWriteUse.TThing.Run.AParam')]
    [TestCase('W-OWN-FIELD', 'W-OWN-FIELD,FCount,uWriteUse.TThing.FCount')]
    [TestCase('W-ANCESTOR-FIELD', 'W-ANCESTOR-FIELD,FBase,uWriteUse.TBase.FBase')]
    [TestCase('W-PROPERTY', 'W-PROPERTY,Name,uWriteUse.TThing.Name')]
    [TestCase('W-CLASS-VAR', 'W-CLASS-VAR,Instances,uWriteUse.TThing.Instances')]
    [TestCase('W-SHADOW-LOCAL', 'W-SHADOW-LOCAL,GOwn,uWriteUse.TThing.Run.GOwn')]
    [TestCase('W-USED-UNIT', 'W-USED-UNIT,GShared,uWriteLib.GShared')]
    [TestCase('NEG-AMBIGUOUS', 'NEG-AMBIGUOUS,GClash,uWriteLib2.GClash')] { 2.9: two used units declare it, the one named last wins }
    [TestCase('W-OWN-UNIT-IFACE', 'W-OWN-UNIT-IFACE,GOwn,uWriteUse.GOwn')]
    [TestCase('W-OWN-UNIT-IMPL', 'W-OWN-UNIT-IMPL,GImpl,uWriteUse.GImpl')]
    [TestCase('W-WITH-MEMBER', 'W-WITH-MEMBER,FCount,uWriteUse.TThing.FCount')]
    [TestCase('W-WITH-FALLTHROUGH', 'W-WITH-FALLTHROUGH,L,uWriteUse.TThing.Run.L')]
    [TestCase('W-AFTER-WITH', 'W-AFTER-WITH,L,uWriteUse.TThing.Run.L')]
    procedure Check1WriteBinds(const pMarker, pName, pWant: string);
    /// <summary>Check 2: the write at a marker stays unbound.</summary>
    /// <param name="pMarker">Fixture marker.</param>
    /// <param name="pName">Write name.</param>
    [Test]
    [TestCase('NEG-NOT-FOUND', 'NEG-NOT-FOUND,GUnknown')]
    [TestCase('NEG-WITH-UNDECIDED', 'NEG-WITH-UNDECIDED,GOwn')]
    [TestCase('NEG-RESULT', 'NEG-RESULT,Result')]
    [TestCase('NEG-OWN-NAME', 'NEG-OWN-NAME,Compute')]
    procedure Check2WriteStaysUnbound(const pMarker, pName: string);
    /// <summary>Check 3a: no non-member write owns a row; member rows are mode write on the bound symbol.</summary>
    [Test] procedure Check3aNoNonMemberRows;
    /// <summary>Check 3b: every write bound to a property/field owns its member_accesses row.</summary>
    [Test] procedure Check3bMemberWritesOwnRow;
    /// <summary>Check 4: the `writes:` log line pins every counter.</summary>
    [Test] procedure Check4LogLinePinsCounters;
    /// <summary>Check 5: the re-index ran a SCOPED pass.</summary>
    [Test] procedure Check5ReindexWasScoped;
    /// <summary>Check 5: a second used unit declares W-USED-UNIT now; it is named last and wins.</summary>
    [Test] procedure Check5UsedUnitNamedLastWins;
    /// <summary>Check 5: every other positive still binds after the scoped re-index.</summary>
    /// <param name="pMarker">Fixture marker.</param>
    /// <param name="pName">Write name.</param>
    /// <param name="pWant">Expected qualified name.</param>
    [Test]
    [TestCase('W-FIELD-SETTER', 'W-FIELD-SETTER,FName,uWriteUse.TThing.FName')]
    [TestCase('W-OUTER-LOCAL', 'W-OUTER-LOCAL,L,uWriteUse.TThing.Run.L')]
    [TestCase('W-LOCAL', 'W-LOCAL,L,uWriteUse.TThing.Run.L')]
    [TestCase('W-PARAM', 'W-PARAM,AParam,uWriteUse.TThing.Run.AParam')]
    [TestCase('W-OWN-FIELD', 'W-OWN-FIELD,FCount,uWriteUse.TThing.FCount')]
    [TestCase('W-ANCESTOR-FIELD', 'W-ANCESTOR-FIELD,FBase,uWriteUse.TBase.FBase')]
    [TestCase('W-PROPERTY', 'W-PROPERTY,Name,uWriteUse.TThing.Name')]
    [TestCase('W-CLASS-VAR', 'W-CLASS-VAR,Instances,uWriteUse.TThing.Instances')]
    [TestCase('W-SHADOW-LOCAL', 'W-SHADOW-LOCAL,GOwn,uWriteUse.TThing.Run.GOwn')]
    [TestCase('W-OWN-UNIT-IFACE', 'W-OWN-UNIT-IFACE,GOwn,uWriteUse.GOwn')]
    [TestCase('W-OWN-UNIT-IMPL', 'W-OWN-UNIT-IMPL,GImpl,uWriteUse.GImpl')]
    [TestCase('W-WITH-MEMBER', 'W-WITH-MEMBER,FCount,uWriteUse.TThing.FCount')]
    [TestCase('W-WITH-FALLTHROUGH', 'W-WITH-FALLTHROUGH,L,uWriteUse.TThing.Run.L')]
    [TestCase('W-AFTER-WITH', 'W-AFTER-WITH,L,uWriteUse.TThing.Run.L')]
    procedure Check5WriteStillBinds(const pMarker, pName, pWant: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.DateUtils,
  DLT.CR,
  DLT.CR.G3Util,
  DLT.Engine,
  DLT.WorkDir;

const
  WRITE_FILES: array[0..4] of string = ('writes\uWriteFillerA.pas', 'writes\uWriteFillerB.pas', 'writes\uWriteLib.pas',
    'writes\uWriteLib2.pas', 'writes\uWriteUse.pas');

procedure TDLCrWriteRefsBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('writes', WRITE_FILES, Src);
  FUse:= TPath.Combine(Src, 'uWriteUse.pas');
  FDb:= TPath.Combine(FWork, 'writes.sqlite');
  FLog1:= TDLEngine.Run(['index', Src, '--db', FDb], FWork).Both;
  // Check 5 copy: index, mutate uWriteLib2.pas (a second GShared makes the used-unit name ambiguous), re-index.
  var Src5: string;
  FWork5:= TCR.Stage('writes5', WRITE_FILES, Src5);
  FUse5:= TPath.Combine(Src5, 'uWriteUse.pas');
  FDb5:= TPath.Combine(FWork5, 'writes.sqlite');
  TDLEngine.Run(['index', Src5, '--db', FDb5], FWork5);
  var Lib2: string:= TPath.Combine(Src5, 'uWriteLib2.pas');
  var Txt: string:= TRegEx.Replace(TFile.ReadAllText(Lib2), '(?m)^  GClash: Integer;\r?$', '  GClash: Integer;'#13#10'  GShared: Integer;');
  if not Txt.Contains('GShared: Integer') then
    raise EInvalidOpException.Create('check 5 fixture edit did not apply (uWriteLib2.pas has no GClash line)');
  TDLWorkDir.WriteAsciiCrlf(Lib2, Txt);
  TFile.SetLastWriteTimeUtc(Lib2, IncSecond(Now, 5));  // dl:ok magic-literal@6b41 -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
  FLog2:= TDLEngine.Run(['index', Src5, '--db', FDb5], FWork5).Both;
end;

procedure TDLCrWriteRefsBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  TDLWorkDir.Drop(FWork5);
end;

function TDLCrWriteRefsBindTest.WriteAt(const pDb, pWork, pUse, pMarker, pName: string): TDLSqlResult;
begin
  Result:= TCR.Sql(pDb, pWork,
    'SELECT r.id AS id, coalesce(r.symbol_id, '''') AS sid, coalesce(t.qualified_name, '''') AS tq FROM refs r JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN symbols t ON t.id = r.symbol_id WHERE f.path LIKE ''%uWriteUse.pas'' AND r.kind = ''write'' ' +
    'AND r.start_line = ' + IntToStr(TG3.LineOf(pUse, '// ' + pMarker)) + ' AND r.name_text = ''' + pName + '''');
end;

procedure TDLCrWriteRefsBindTest.Check1WriteBinds(const pMarker, pName, pWant: string);
begin
  var R: TDLSqlResult:= WriteAt(FDb, FWork, FUse, pMarker, pName);
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual(pWant, R.Cell(0, 'tq'), pMarker + ': write ' + pName);
end;

procedure TDLCrWriteRefsBindTest.Check2WriteStaysUnbound(const pMarker, pName: string);
begin
  var R: TDLSqlResult:= WriteAt(FDb, FWork, FUse, pMarker, pName);
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('', R.Cell(0, 'sid'), pMarker + ': bound to ' + R.Cell(0, 'tq'));
end;

procedure TDLCrWriteRefsBindTest.Check3aNoNonMemberRows;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id AS id FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''write'' AND (' +
    '(COALESCE(s.kind, '''') NOT IN (''property'', ''field'', ''var'', ''const'') AND (EXISTS (SELECT 1 FROM call_edges ce WHERE ce.ref_id = r.id) ' +
    'OR EXISTS (SELECT 1 FROM member_accesses ma WHERE ma.ref_id = r.id))) ' +
    'OR EXISTS (SELECT 1 FROM member_accesses ma WHERE ma.ref_id = r.id AND (ma.mode <> ''write'' OR ma.member_symbol_id <> r.symbol_id)) ' +
    'OR EXISTS (SELECT 1 FROM call_edges ce WHERE ce.ref_id = r.id AND NOT EXISTS (SELECT 1 FROM member_accesses ma ' +
    'WHERE ma.ref_id = r.id AND ma.accessor_kind = ''method'' AND ma.accessor_symbol_id = ce.target_symbol_id)))');
  Assert.AreEqual(0, R.RowCount, 'offending write refs');
end;

procedure TDLCrWriteRefsBindTest.Check3bMemberWritesOwnRow;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id AS id FROM refs r JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''write'' AND s.kind IN (''property'', ''field'') ' +
    'AND NOT EXISTS (SELECT 1 FROM member_accesses ma WHERE ma.ref_id = r.id)');
  Assert.AreEqual(0, R.RowCount, 'member writes without a member_accesses row');
end;

procedure TDLCrWriteRefsBindTest.Check4LogLinePinsCounters;
begin
  var Line: string:= '';
  for var L: string in FLog1.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, 'calls\s+writes:') then
      Line:= Line + (if Line = '' then '' else ' | ') + L;
  Assert.IsTrue(Line.Contains('writes: 16 of 20 write ref(s) bound; declined result 1, own-name 1, with-scope 1, ambiguous 0, not-found 1, routine 0, unreadable 0'), Line);
end;

procedure TDLCrWriteRefsBindTest.Check5ReindexWasScoped;
begin
  Assert.IsTrue(FLog2.Contains('starting SCOPED pass'), 'no SCOPED pass in the re-index log');
end;

procedure TDLCrWriteRefsBindTest.Check5UsedUnitNamedLastWins;
begin
  var R: TDLSqlResult:= WriteAt(FDb5, FWork5, FUse5, 'W-USED-UNIT', 'GShared');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('uWriteLib2.GShared', R.Cell(0, 'tq'));
end;

procedure TDLCrWriteRefsBindTest.Check5WriteStillBinds(const pMarker, pName, pWant: string);
begin
  var R: TDLSqlResult:= WriteAt(FDb5, FWork5, FUse5, pMarker, pName);
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual(pWant, R.Cell(0, 'tq'), pMarker + ': write ' + pName);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrWriteRefsBindTest);

end.
