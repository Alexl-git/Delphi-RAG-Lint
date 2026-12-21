unit DLT.T5as4.FindCallersBoundWrites;

/// <summary>Twin of run_find_callers_reports_bound_writes.ps1 (D31): `query find-callers --resolved` reports a BOUND bare write as a site with mode write, lists the dotted write once, keeps the read and enum (R7) modes, and never leaks a raw ref kind as the mode.</summary>
/// <remarks>Fixture uFlag.pas / uUser.pas is written by the twin; the sites are located by their `{ Wn ... }` anchors (TG3.LineOf raises on a non-unique anchor: a broken fixture, not a RED). 27 runner checks -> 27 tests, 1:1 (ids c01..c27: index exit, parse errors, 4 bound-write refs, check 2 listed/mode for W1..W4 (c07..c14) and the two stray checks, check 3 R1 R2, check 4 member-access row / W2 once / no duplicates per name, check 5 E1 E2, check 6). Index is spawned; find-callers and sql are read verbs. Category t5as4.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>run_find_callers_reports_bound_writes.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as4')]
  TDLT5as4FindCallersBoundWritesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the fixture index and evaluates every check once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('index exits 0', 'c01')]
    [TestCase('index reported no parse errors', 'c02')]
    [TestCase('W1 is one write ref of FFlag, BOUND to uFlag.TThing.FFlag', 'c03')]
    [TestCase('W2 is one member-access ref of FFlag, BOUND to uFlag.TThing.FFlag', 'c04')]
    [TestCase('W3 is one write ref of GCount, BOUND to uFlag.GCount', 'c05')]
    [TestCase('W4 is one write ref of GCount, BOUND to uFlag.GCount', 'c06')]
    [TestCase('W1: FFlag lists the site (caller uFlag.TThing.SetIt)', 'c07')]
    [TestCase('W1: mode = write', 'c08')]
    [TestCase('W2: FFlag lists the site (caller uFlag.Reset)', 'c09')]
    [TestCase('W2: mode = write', 'c10')]
    [TestCase('W3: GCount lists the site (caller uFlag.Bump)', 'c11')]
    [TestCase('W3: mode = write', 'c12')]
    [TestCase('W4: GCount lists the site (caller uUser.UseAll)', 'c13')]
    [TestCase('W4: mode = write', 'c14')]
    [TestCase('FFlag: no mode=write row outside the fixture write sites', 'c15')]
    [TestCase('GCount: no mode=write row outside the fixture write sites', 'c16')]
    [TestCase('R1: FFlag lists the dotted read with mode = read', 'c17')]
    [TestCase('R2: FFlag lists the property read with mode = read', 'c18')]
    [TestCase('fixture health: W2 owns a member_accesses row', 'c19')]
    [TestCase('W2 is listed exactly ONCE', 'c20')]
    [TestCase('FFlag: every (file, line) appears once', 'c21')]
    [TestCase('GCount: every (file, line) appears once', 'c22')]
    [TestCase('kTwo: every (file, line) appears once', 'c23')]
    [TestCase('kOne: every (file, line) appears once', 'c24')]
    [TestCase('E1: kTwo bare enum read lists with mode = read', 'c25')]
    [TestCase('E2: kOne qualified enum read lists with mode = read', 'c26')]
    [TestCase('all rows carry mode read|write', 'c27')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Json,
  DLT.Process,
  DLT.WorkDir,
  DLT.CR.G3Util,
  DLT.T5as4.Common;

type
  /// <summary>One fixture site.</summary>
  TSite = record
    FileName: string;
    Line: Integer;
    Kind: string;
    Name: string;
    QName: string;
    Caller: string;
  end;

/// <summary>Make-Site: one site record.</summary>
function MakeSite(const pFile, pPath, pAnchor, pKind, pName, pQName, pCaller: string): TSite;
begin
  Result.FileName:= pFile;
  Result.Line:= TG3.LineOf(pPath, pAnchor);
  Result.Kind:= pKind;
  Result.Name:= pName;
  Result.QName:= pQName;
  Result.Caller:= pCaller;
end;

/// <summary>RowsAt: the rows of pRows at one file and line.</summary>
function RowsAt(const pRows: TArray<TG3Caller>; const pFile: string; pLine: Integer): TArray<TG3Caller>;
begin
  Result:= nil;
  for var R: TG3Caller in pRows do
    if SameText(R.FileName, pFile) and (R.Line = pLine) then
      Result:= Result + [R];
end;

/// <summary>True when no row at the sites of pName carries a mode other than pMode, and at least one row exists.</summary>
function AllMode(const pRows: TArray<TG3Caller>; const pMode: string): Boolean;
begin
  Result:= Length(pRows) >= 1;
  for var R: TG3Caller in pRows do
    if not SameText(R.Mode, pMode) then
      Result:= False;
end;

/// <summary>Dups: the (file:line) keys listed more than once.</summary>
function Dups(const pRows: TArray<TG3Caller>): string;
begin
  Result:= '';
  var Seen: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var R: TG3Caller in pRows do
    begin
      var K: string:= R.FileName + ':' + IntToStr(R.Line);
      var N: Integer;
      Seen.TryGetValue(K, N);  // dl:ok ignored-must-use-result@1ad2 -- REVIEWED 2026-12-07 DTEST5A spawn exit code asserted by later check
      Seen.AddOrSetValue(K, N + 1);
    end;
    for var P: TPair<string, Integer> in Seen do
      if P.Value > 1 then
        Result:= Result + (if Result = '' then '' else ',') + P.Key;
  finally
    Seen.Free;
  end;
end;

/// <summary>Health check of one write site: exactly one ref of that kind and name bound to the site's symbol.</summary>
function Bound(const pDb, pWork: string; const pS: TSite): Boolean;
begin
  var R: TDLSqlResult:= TT4.Sql(pDb, pWork, Format('SELECT s.qualified_name AS qn FROM refs r JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN symbols s ON s.id = r.symbol_id WHERE f.path LIKE ''%%\%s'' AND r.start_line = %d AND r.kind = ''%s'' AND r.name_text = ''%s''',
    [pS.FileName, pS.Line, pS.Kind, pS.Name]));
  Result:= (R.RowCount = 1) and SameText(R.Cell(0, 'qn'), pS.QName);
end;

procedure TDLT5as4FindCallersBoundWritesTest.SetupFixture;  // dl:ok cyclomatic-complexity@c1c2 -- REVIEWED 2026-12-07 DTEST5A 1:1 mirror of one runner scenario
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('t5boundw');
  var Src: string:= TPath.Combine(Work, 'src');
  TDirectory.CreateDirectory(Src);
  var FFlag: string:= TPath.Combine(Src, 'uFlag.pas');
  var FUser: string:= TPath.Combine(Src, 'uUser.pas');
  TDLWorkDir.WriteAsciiCrlf(FFlag, '''
      unit uFlag;
      interface
      type
        TKind = (kOne, kTwo);
        TThing = class
        private
          FFlag: Boolean;
        public
          procedure SetIt;
          function GetSelf: Boolean;
          property Flag: Boolean read FFlag;
        end;
      var
        GCount: Integer;
      procedure Bump;
      procedure Reset(T: TThing);
      function Kinds: Integer;
      implementation
      procedure TThing.SetIt;
      begin
        FFlag := True;                      { W1 FFlag bare write }
      end;
      function TThing.GetSelf: Boolean;
      begin
        Result := Self.FFlag;               { R1 FFlag dotted read }
      end;
      procedure Bump;
      begin
        GCount := 1;                        { W3 GCount bare write }
      end;
      procedure Reset(T: TThing);
      begin
        T.FFlag := False;                   { W2 FFlag DOTTED write, owns a member_accesses row }
      end;
      function Kinds: Integer;
      var
        K: TKind;
      begin
        K := kTwo;                          { E1 enum bare read }
        K := TKind.kOne;                    { E2 enum qualified read }
        Result := Ord(K);
      end;
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(FUser, '''
      unit uUser;
      interface
      uses uFlag;
      procedure UseAll(T: TThing);
      implementation
      procedure UseAll(T: TThing);
      begin
        GCount := 2;                        { W4 GCount bare write, cross-unit }
        if T.Flag then                      { R2 FFlag read through the field-backed property }
          Exit;
      end;
      end.
      ''');
  var Db: string:= TPath.Combine(Work, 'p.sqlite');
  var W1: TSite:= MakeSite('uFlag.pas', FFlag, '{ W1 ', 'write', 'FFlag', 'uFlag.TThing.FFlag', 'uFlag.TThing.SetIt');
  var W2: TSite:= MakeSite('uFlag.pas', FFlag, '{ W2 ', 'member-access', 'FFlag', 'uFlag.TThing.FFlag', 'uFlag.Reset');
  var W3: TSite:= MakeSite('uFlag.pas', FFlag, '{ W3 ', 'write', 'GCount', 'uFlag.GCount', 'uFlag.Bump');
  var W4: TSite:= MakeSite('uUser.pas', FUser, '{ W4 ', 'write', 'GCount', 'uFlag.GCount', 'uUser.UseAll');
  var R1: TSite:= MakeSite('uFlag.pas', FFlag, '{ R1 ', 'read', 'FFlag', 'uFlag.TThing.FFlag', 'uFlag.TThing.GetSelf');
  var R2: TSite:= MakeSite('uUser.pas', FUser, '{ R2 ', 'read', 'FFlag', 'uFlag.TThing.FFlag', 'uUser.UseAll');
  var E1: TSite:= MakeSite('uFlag.pas', FFlag, '{ E1 ', 'read', 'kTwo', 'uFlag.TKind.kTwo', 'uFlag.Kinds');
  var E2: TSite:= MakeSite('uFlag.pas', FFlag, '{ E2 ', 'read', 'kOne', 'uFlag.TKind.kOne', 'uFlag.Kinds');
  var Idx: TDLProcResult:= TT4.Spawn(['index', Src, '--db', Db], Work);
  FRec.Add('c01', Idx.ExitCode = 0, 'exit ' + IntToStr(Idx.ExitCode));
  FRec.Add('c02', not TRegEx.IsMatch(Idx.Both, '(?<!\d)[1-9]\d* errors', [roIgnoreCase]), Idx.Both);
  FRec.Add('c03', Bound(Db, Work, W1), 'W1');
  FRec.Add('c04', Bound(Db, Work, W2), 'W2');
  FRec.Add('c05', Bound(Db, Work, W3), 'W3');
  FRec.Add('c06', Bound(Db, Work, W4), 'W4');
  var FRows: TArray<TG3Caller>:= TG3.FindCallers(Db, Work, 'FFlag');
  var GRows: TArray<TG3Caller>:= TG3.FindCallers(Db, Work, 'GCount');
  var KTwo: TArray<TG3Caller>:= TG3.FindCallers(Db, Work, 'kTwo');
  var KOne: TArray<TG3Caller>:= TG3.FindCallers(Db, Work, 'kOne');
  var WriteSites: array[0..3] of TSite;
  WriteSites[0]:= W1;
  WriteSites[1]:= W2;
  WriteSites[2]:= W3;
  WriteSites[3]:= W4;
  for var I: Integer:= 0 to 3 do  // dl:ok magic-literal@64dd -- REVIEWED 2026-12-07 DTEST5A runner expected count
  begin
    var S: TSite:= WriteSites[I];
    var Rows: TArray<TG3Caller>:= (if S.Name = 'FFlag' then FRows else GRows);
    var At: TArray<TG3Caller>:= RowsAt(Rows, S.FileName, S.Line);
    FRec.Add(Format('c%.2d', [7 + 2 * I]), (Length(At) >= 1) and SameText(At[0].CallerQName, S.Caller) and SameText(At[0].TargetQName, S.QName), S.Caller);  // dl:ok magic-literal@7572 -- REVIEWED 2026-12-07 DTEST5A runner expected count
    FRec.Add(Format('c%.2d', [8 + 2 * I]), AllMode(At, 'write'), S.Caller);  // dl:ok magic-literal@23e7 -- REVIEWED 2026-12-07 DTEST5A: test-id offset and stride mirrored from the runner
  end;
  var StrayF: Integer:= 0;
  for var R: TG3Caller in FRows do
    if SameText(R.Mode, 'write') and not ((SameText(R.FileName, W1.FileName) and (R.Line = W1.Line)) or (SameText(R.FileName, W2.FileName) and (R.Line = W2.Line))) then
      Inc(StrayF);
  FRec.Add('c15', StrayF = 0, 'stray ' + IntToStr(StrayF));
  var StrayG: Integer:= 0;
  for var R: TG3Caller in GRows do
    if SameText(R.Mode, 'write') and not ((SameText(R.FileName, W3.FileName) and (R.Line = W3.Line)) or (SameText(R.FileName, W4.FileName) and (R.Line = W4.Line))) then
      Inc(StrayG);
  FRec.Add('c16', StrayG = 0, 'stray ' + IntToStr(StrayG));
  var At1: TArray<TG3Caller>:= RowsAt(FRows, R1.FileName, R1.Line);
  FRec.Add('c17', (Length(At1) = 1) and SameText(At1[0].CallerQName, R1.Caller) and SameText(At1[0].Mode, 'read'), R1.Caller);
  var At2: TArray<TG3Caller>:= RowsAt(FRows, R2.FileName, R2.Line);
  FRec.Add('c18', (Length(At2) = 1) and SameText(At2[0].CallerQName, R2.Caller) and SameText(At2[0].Mode, 'read'), R2.Caller);
  var Ma: TDLSqlResult:= TT4.Sql(Db, Work, Format('SELECT COUNT(*) AS n FROM member_accesses ma JOIN refs r ON r.id = ma.ref_id JOIN files f ON f.id = r.file_id ' +
    'WHERE f.path LIKE ''%%\%s'' AND r.start_line = %d AND ma.mode = ''write''', [W2.FileName, W2.Line]));
  FRec.Add('c19', (Ma.RowCount = 1) and (Ma.Cell(0, 'n') = '1'), 'member_accesses row of W2');
  FRec.Add('c20', Length(RowsAt(FRows, W2.FileName, W2.Line)) = 1, 'W2 rows');
  FRec.Add('c21', (Length(FRows) > 0) and (Dups(FRows) = ''), 'dups=' + Dups(FRows));
  FRec.Add('c22', (Length(GRows) > 0) and (Dups(GRows) = ''), 'dups=' + Dups(GRows));
  FRec.Add('c23', (Length(KTwo) > 0) and (Dups(KTwo) = ''), 'dups=' + Dups(KTwo));
  FRec.Add('c24', (Length(KOne) > 0) and (Dups(KOne) = ''), 'dups=' + Dups(KOne));
  var AtE1: TArray<TG3Caller>:= RowsAt(KTwo, E1.FileName, E1.Line);
  FRec.Add('c25', (Length(AtE1) = 1) and SameText(AtE1[0].TargetQName, E1.QName) and SameText(AtE1[0].Mode, 'read'), E1.QName);
  var AtE2: TArray<TG3Caller>:= RowsAt(KOne, E2.FileName, E2.Line);
  FRec.Add('c26', (Length(AtE2) = 1) and SameText(AtE2[0].TargetQName, E2.QName) and SameText(AtE2[0].Mode, 'read'), E2.QName);
  var All: TArray<TG3Caller>:= FRows + GRows + KTwo + KOne;
  var Bad: Integer:= 0;
  for var R: TG3Caller in All do
    if not (SameText(R.Mode, 'read') or SameText(R.Mode, 'write')) then
      Inc(Bad);
  FRec.Add('c27', (Length(All) > 0) and (Bad = 0), Format('%d rows, %d bad', [Length(All), Bad]));
end;

procedure TDLT5as4FindCallersBoundWritesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as4FindCallersBoundWritesTest.Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as4FindCallersBoundWritesTest);

end.
