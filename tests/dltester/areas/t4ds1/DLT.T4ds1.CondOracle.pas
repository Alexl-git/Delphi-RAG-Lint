unit DLT.T4ds1.CondOracle;

/// <summary>Twin of run_cond_oracle.ps1 (COND-ORACLE / COPYBIND-167): a hand-written project_copies row makes the call resolver bind a library receiver whose class is copied into the project to the PROJECT copy symbol; without the row the library name stays external; removing the row restores the control, marker for marker.</summary>
/// <remarks>All 21 checks of the runner (1:1). The runner's C# sqlite3 P/Invoke writer is TT4.Exec (the engine's own sqlite3.dll). settings.conditionalCopies is pinned off through a .drag-lint.json in the scratch cwd, as the runner does. Every engine call is a spawned engine. Category t4ds1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cond_oracle.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1')]
  TDLT4ds1CondOracleTest = class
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
    procedure T1CondOracleCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds1.Common;

const
  COPIES_DDL = 'CREATE TABLE IF NOT EXISTS project_copies (file_id INTEGER PRIMARY KEY REFERENCES files(id) ON DELETE CASCADE, ' +
    'library_db TEXT NOT NULL, library_fp TEXT NOT NULL, symbols TEXT NOT NULL, copied_at_unix INTEGER NOT NULL)';
  MARKERS = 11;

type
  TSnap = TDictionary<string, string>;

/// <summary>One marker's answer per marker: 'edge:qname@copy|proj|other (n=k)', 'ext:name (n=k)' or 'none (n=k)'.</summary>
function Snap(pFx: TC4Fx; const pDb: string; pLines: TDictionary<string, Integer>; const pCopyPath: string): TSnap;
begin
  Result:= TSnap.Create;
  var R: TTwinRows:= TT4.Q(pFx, pDb, 'SELECT r.start_line AS ln, r.kind AS kind, r.external_target AS ext, s.qualified_name AS tq, f2.path AS tpath, ce.ref_id AS eid ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges ce ON ce.ref_id = r.id LEFT JOIN symbols s ON s.id = ce.target_symbol_id ' +
    'LEFT JOIN files f2 ON f2.id = s.file_id WHERE lower(f.path) LIKE ''%\projmain.pas'' AND r.kind IN (''call'', ''member-access'')');
  for var M: string in pLines.Keys do
  begin
    var Ln: string:= IntToStr(pLines[M]);
    var Calls: TArray<Integer>:= nil;
    var N: Integer:= 0;
    for var I: Integer:= 0 to R.Count - 1 do
      if R.Cell(I, 'ln') = Ln then
      begin
        if R.Cell(I, 'eid') <> '' then
          Inc(N);
        if R.Cell(I, 'kind') = 'call' then
          Calls:= Calls + [I];
      end;
    var State: string:= 'none';
    if Length(Calls) = 1 then
    begin
      var C: Integer:= Calls[0];
      if R.Cell(C, 'eid') <> '' then
      begin
        var Tp: string:= R.Cell(C, 'tpath').ToLower;
        var Where: string:= (if Tp = pCopyPath then 'copy' else if Tp.EndsWith('\projmain.pas') then 'proj' else 'other');
        State:= 'edge:' + R.Cell(C, 'tq') + '@' + Where;
      end
      else if R.Cell(C, 'ext') <> '' then
        State:= 'ext:' + R.Cell(C, 'ext');
    end
    else
      State:= 'calls=' + IntToStr(Length(Calls));
    Result.Add(M, State + ' (n=' + IntToStr(N) + ')');
  end;
end;

/// <summary>The snapshot as 'O1=..; O2=..' in marker order.</summary>
function SnapText(pS: TSnap): string;
begin
  Result:= '';
  for var I: Integer:= 1 to MARKERS do
    Result:= Result + (if Result = '' then '' else '; ') + 'O' + IntToStr(I) + '=' + pS['O' + IntToStr(I)];  // dl:ok dictionary-get-without-check@f7fb -- REVIEWED 2026-12-06 DTEST4D: the snapshot dictionary is filled for every key it is read with; a missing key must fail the test loudly
end;

procedure TDLT4ds1CondOracleTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1condoracle');
  var Lines: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var C1: TSnap:= nil;
  var C2: TSnap:= nil;
  var X: TSnap:= nil;
  var Z: TSnap:= nil;
  try
    Fx.CopyFixture('tests\fixtures\cond_index', 'cond_index');
    Fx.CopyFixture('tests\fixtures\cond_oracle', 'cond_oracle');
    Fx.Put('.drag-lint.json', '{ "settings": { "conditionalCopies": "off" } }');
    var Fix: string:= Fx.P('cond_oracle');
    var Main: string:= TPath.Combine(Fix, 'ProjMain.pas');
    var Dproj: string:= TPath.Combine(Fix, 'ProjO.dproj');
    var LibDb: string:= Fx.P('lib.sqlite');
    var ProjDb: string:= Fx.P('projO.sqlite');
    var CopyPath: string:= TPath.Combine(Fx.P('cond_index'), 'lib\LibUnit.pas').ToLower;
    var Src: TStringList:= TStringList.Create;
    try
      Src.LoadFromFile(Main, TEncoding.ASCII);
      for var I: Integer:= 0 to Src.Count - 1 do
      begin
        var M: TMatch:= TRegEx.Match(Src[I], '// (O\d+)\b');
        if M.Success then
          Lines.AddOrSetValue(M.Groups[1].Value, I + 1);
      end;
    finally
      Src.Free;
    end;

    var R1: TDLProcResult:= TT3.Go(Fx, ['index', TPath.Combine(Fx.P('cond_index'), 'lib'), '--db', LibDb]);
    var R2: TDLProcResult:= TT3.Go(Fx, ['index', TPath.Combine(Fix, 'lib2'), '--db', LibDb]);
    FRec.Add('I1 private library (cond_index\lib + cond_oracle\lib2) built', (R1.ExitCode = 0) and (R2.ExitCode = 0) and TFile.Exists(LibDb), R1.Both + R2.Both);
    var RP: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb]);
    FRec.Add('I2 ProjO (PROJ_X;PROJ_Q) indexed against the private library', (RP.ExitCode = 0) and TFile.Exists(ProjDb), RP.Both);
    var PF: TTwinRows:= TT4.Q(Fx, ProjDb, 'SELECT lower(path) AS p FROM files');
    var LF: TTwinRows:= TT4.Q(Fx, LibDb, 'SELECT lower(path) AS p FROM files');
    var InProj: Boolean:= False;
    var InLib: Boolean:= False;
    var Lib2InProj: Integer:= 0;
    var Lib2InLib: Integer:= 0;
    for var I: Integer:= 0 to PF.Count - 1 do
    begin
      if PF.Cell(I, 'p') = CopyPath then
        InProj:= True;
      if PF.Cell(I, 'p').Contains('\lib2\') then
        Inc(Lib2InProj);
    end;
    for var I: Integer:= 0 to LF.Count - 1 do
    begin
      if LF.Cell(I, 'p') = CopyPath then
        InLib:= True;
      if LF.Cell(I, 'p').EndsWith('\lib2\libderived.pas') or LF.Cell(I, 'p').EndsWith('\lib2\libmaker.pas') then
        Inc(Lib2InLib);
    end;
    FRec.Add('I3 LibUnit.pas is in BOTH DBs under one path; LibDerived / LibMaker only in the library', InProj and InLib and (Lib2InProj = 0) and (Lib2InLib = 2));
    FRec.Add('I4 the eleven markers O1..O11 are found in ProjMain.pas', Lines.Count = MARKERS, 'found=' + IntToStr(Lines.Count));

    C1:= Snap(Fx, ProjDb, Lines, CopyPath);
    var RR: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--resolve-only']);
    C2:= Snap(Fx, ProjDb, Lines, CopyPath);
    FRec.Add('P1 --resolve-only without a row reproduces the first resolve (the row is the only variable)', (SnapText(C1) = SnapText(C2)) and (RR.ExitCode = 0),
      'first: ' + SnapText(C1) + ' second: ' + SnapText(C2));
    FRec.Add('P2 control: the oracle path is live -- D.Foo answers the LIBRARY name, D.Bar (LibDerived, not shadowed) too',
      (C1['O1'] = 'ext:LibUnit.TLibThing.Foo (n=0)') and (C1['O8'] = 'ext:LibDerived.TLibDerived.Bar (n=0)'), SnapText(C1));  // dl:ok dictionary-get-without-check@9c2d -- REVIEWED 2026-12-06 DTEST4D: the snapshot dictionary is filled for every key it is read with; a missing key must fail the test loudly
    FRec.Add('P3 control: D.XOnly declines (the library build of LibUnit has no XOnly); T.Foo (typed in the project) is local',
      (C1['O2'] = 'none (n=0)') and (C1['O9'] = 'edge:LibUnit.TLibThing.Foo@copy (n=1)'), SnapText(C1));
    FRec.Add('P4 control: a bare Foo in TMine.Run answers the library name, a bare XOnly declines',
      (C1['O11'] = 'ext:LibUnit.TLibThing.Foo (n=0)') and (C1['O10'] = 'none (n=0)'), SnapText(C1));

    var RC: Integer:= TT4.Exec(ProjDb, COPIES_DDL + '; DELETE FROM project_copies; INSERT INTO project_copies (file_id, library_db, library_fp, symbols, copied_at_unix) ' +
      'SELECT id, ''' + LibDb.Replace('''', '''''') + ''', '''', ''proj_x'', 0 FROM files WHERE lower(path) LIKE ''%\libunit.pas''');
    var NRows: Integer:= TT4.Q(Fx, ProjDb, 'SELECT file_id FROM project_copies').Count;
    FRec.Add('I5 project_copies row for LibUnit.pas written by hand', (RC = 0) and (NRows = 1), 'rc=' + IntToStr(RC) + ' rows=' + IntToStr(NRows));
    var RX: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--resolve-only']);
    X:= Snap(Fx, ProjDb, Lines, CopyPath);
    FRec.Add('I6 --resolve-only with the row ran', RX.ExitCode = 0, RX.Both);
    FRec.Add('X1 D.Foo (library class, copied parent) binds to the PROJECT copy symbol: one call edge, no external name',
      X['O1'] = 'edge:LibUnit.TLibThing.Foo@copy (n=1)', 'got ' + X['O1']);  // dl:ok dictionary-get-without-check@c000 -- REVIEWED 2026-12-06 DTEST4D: the snapshot dictionary is filled for every key it is read with; a missing key must fail the test loudly
    FRec.Add('X2 D.XOnly -- declared only by the project build of LibUnit -- binds to the copy (was no-member)',
      X['O2'] = 'edge:LibUnit.TLibThing.XOnly@copy (n=1)', 'got ' + X['O2']);
    FRec.Add('X3 GThing.Foo (library global typed by the copied class) binds to the copy',
      X['O5'] = 'edge:LibUnit.TLibThing.Foo@copy (n=1)', 'got ' + X['O5']);
    FRec.Add('X3b MakeThing.Foo / MakeThing.XOnly (a library ROUTINE typed by the copied class) bind to the copy (COPYBIND-167: was none -- the copy type stopped the oracle)',
      (X['O3'] = 'edge:LibUnit.TLibThing.Foo@copy (n=1)') and (X['O4'] = 'edge:LibUnit.TLibThing.XOnly@copy (n=1)'), 'O3 ' + X['O3'] + ' O4 ' + X['O4']);
    FRec.Add('X4 M.Foo / M.XOnly (project class, library parent, copied grand-parent) bind to the copy',
      (X['O6'] = 'edge:LibUnit.TLibThing.Foo@copy (n=1)') and (X['O7'] = 'edge:LibUnit.TLibThing.XOnly@copy (n=1)'), 'O6 ' + X['O6'] + ' O7 ' + X['O7']);
    FRec.Add('X5 D.Bar (member of the NON-copied library class) still answers the library name',
      X['O8'] = 'ext:LibDerived.TLibDerived.Bar (n=0)', 'got ' + X['O8']);
    FRec.Add('X6 T.Foo (typed in the project) unchanged: one local edge', X['O9'] = 'edge:LibUnit.TLibThing.Foo@copy (n=1)', 'got ' + X['O9']);
    FRec.Add('X10 bare XOnly / Foo inside TMine.Run (inherited from the copy through the library parent) bind to the copy',
      (X['O10'] = 'edge:LibUnit.TLibThing.XOnly@copy (n=1)') and (X['O11'] = 'edge:LibUnit.TLibThing.Foo@copy (n=1)'), 'O10 ' + X['O10'] + ' O11 ' + X['O11']);
    var ShadowExt: Integer:= TT4.Q(Fx, ProjDb, 'SELECT r.id FROM refs r WHERE r.external_target LIKE ''LibUnit.%''').Count;
    FRec.Add('X7 no ref of the project DB names the shadowed library file (external_target LibUnit.*)', ShadowExt = 0, IntToStr(ShadowExt) + ' ref(s)');
    var FooEdges: Integer:= TT4.Q(Fx, ProjDb, 'SELECT ce.ref_id FROM call_edges ce JOIN symbols s ON s.id = ce.target_symbol_id WHERE s.qualified_name = ''LibUnit.TLibThing.Foo'' AND s.kind = ''method''').Count;
    FRec.Add('X8 LibUnit.TLibThing.Foo (the copy) has 6 call edges: O1, O3, O5, O6, O11 through the library + O9 local', FooEdges = 6, IntToStr(FooEdges) + ' edge(s); ' + SnapText(X));  // dl:ok magic-literal@688e -- REVIEWED 2026-12-06 DTEST4D: expected fixture count / exit code / line number copied from the runner check

    var RD: Integer:= TT4.Exec(ProjDb, COPIES_DDL + '; DELETE FROM project_copies');
    var RZ: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--resolve-only']);
    Z:= Snap(Fx, ProjDb, Lines, CopyPath);
    FRec.Add('X9 row removed -> the control again, marker for marker (the row is the switch, not luck)',
      (RD = 0) and (RZ.ExitCode = 0) and (SnapText(Z) = SnapText(C1)), 'control: ' + SnapText(C1) + ' now: ' + SnapText(Z));
  finally
    C1.Free;
    C2.Free;
    X.Free;
    Z.Free;
    Lines.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds1CondOracleTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1CondOracleTest.T1CondOracleCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CondOracleCheck', ['I1 private library (cond_index\lib + cond_oracle\lib2) built', 'I2 ProjO (PROJ_X;PROJ_Q) indexed against the private library',
    'I3 LibUnit.pas is in BOTH DBs under one path; LibDerived / LibMaker only in the library', 'I4 the eleven markers O1..O11 are found in ProjMain.pas',
    'P1 --resolve-only without a row reproduces the first resolve (the row is the only variable)',
    'P2 control: the oracle path is live -- D.Foo answers the LIBRARY name, D.Bar (LibDerived, not shadowed) too',
    'P3 control: D.XOnly declines (the library build of LibUnit has no XOnly); T.Foo (typed in the project) is local',
    'P4 control: a bare Foo in TMine.Run answers the library name, a bare XOnly declines',
    'I5 project_copies row for LibUnit.pas written by hand', 'I6 --resolve-only with the row ran',
    'X1 D.Foo (library class, copied parent) binds to the PROJECT copy symbol: one call edge, no external name',
    'X2 D.XOnly -- declared only by the project build of LibUnit -- binds to the copy (was no-member)',
    'X3 GThing.Foo (library global typed by the copied class) binds to the copy',
    'X3b MakeThing.Foo / MakeThing.XOnly (a library ROUTINE typed by the copied class) bind to the copy (COPYBIND-167: was none -- the copy type stopped the oracle)',
    'X4 M.Foo / M.XOnly (project class, library parent, copied grand-parent) bind to the copy',
    'X5 D.Bar (member of the NON-copied library class) still answers the library name',
    'X6 T.Foo (typed in the project) unchanged: one local edge',
    'X10 bare XOnly / Foo inside TMine.Run (inherited from the copy through the library parent) bind to the copy',
    'X7 no ref of the project DB names the shadowed library file (external_target LibUnit.*)',
    'X8 LibUnit.TLibThing.Foo (the copy) has 6 call edges: O1, O3, O5, O6, O11 through the library + O9 local',
    'X9 row removed -> the control again, marker for marker (the row is the switch, not luck)']);
  TDUnitX.RegisterTestFixture(TDLT4ds1CondOracleTest);

end.
