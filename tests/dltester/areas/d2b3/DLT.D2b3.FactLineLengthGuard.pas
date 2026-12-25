unit DLT.D2b3.FactLineLengthGuard;

/// <summary>The doc engine never writes a fact line the compiler rejects, and a stored over-long one is drift (run_doc_fact_line_length_guard.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_fact_line_length_guard.ps1 (20 tests, same expectations, arm E2 included: dcc64 compiles the documented fixture). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Arms E1, E2, E4, E3, E3b, E3c and E5 of the fact-line-length guard.</summary>
  [TestFixture]  // dl:ok god-class@651e, high-response@651e -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror; DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('d2b3')]
  TDLD2b3FactLineLengthGuardTest = class
  strict private
    FWork: string;
    FIdxOk: Boolean;
    FE1Code: Integer;
    FE1Entries: Integer;
    FE1Logical: Integer;
    FE1Max: Integer;
    FE1Multi: Boolean;
    FE2Ok: Boolean;
    FE2Detail: string;
    FE4Same: Boolean;
    FE3Max0: Integer;
    FE3Before: Integer;
    FE3After: Integer;
    FE3Entries: Integer;
    FE3Again: Integer;
    FE3bAt: Integer;
    FE3bAtCount: Integer;
    FE3bOver: Integer;
    FE3bOverCount: Integer;
    FE3cMax: Integer;
    FE3cCount: Integer;
    FE3cSame: Boolean;
    FE5Files: Integer;
    FE5Over: TArray<string>;
    /// <summary>Compiles the E.dpr fixture with dcc64 into private bin and dcu folders; sets FE2Ok and FE2Detail.</summary>
    /// <param name="pDpr">Absolute path of the fixture program.</param>
    procedure RunE2(const pDpr: string);
  public
    /// <summary>Runs every arm once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>setup: fixture indexed.</summary>
    [Test] procedure SetupIndexed;
    /// <summary>E1: document --apply ran.</summary>
    [Test] procedure E1DocumentRan;
    /// <summary>E1: POSITIVE CONTROL the folded Called from list holds 200 entries.</summary>
    [Test] procedure E1ControlEntries;
    /// <summary>E1: POSITIVE CONTROL the logical list is longer than 1020 characters.</summary>
    [Test] procedure E1ControlLogicalLength;
    /// <summary>E1: every line of Shared.pas is at most 1000 characters.</summary>
    [Test] procedure E1LinesWithinLimit;
    /// <summary>E1: the list is written over more than one line.</summary>
    [Test] procedure E1WrappedMultiLine;
    /// <summary>E4: a second document --apply is a no-op.</summary>
    /// <summary>E2: the documented fixture compiles (dcc64).</summary>
    [Test] procedure E2FixtureCompiles;
    [Test] procedure E4SecondApplyNoOp;
    /// <summary>E3: setup -- the stored list is ONE line over 1020 characters.</summary>
    [Test] procedure E3SetupOneLongLine;
    /// <summary>E3: lint --rule doc-engine-refresh reports the over-long stored line.</summary>
    [Test] procedure E3LintReports;
    /// <summary>E3: --fix rewrites it so every line is at most 1000.</summary>
    [Test] procedure E3FixShortens;
    /// <summary>E3: the rewritten list still holds 200 entries.</summary>
    [Test] procedure E3FixKeepsEntries;
    /// <summary>E3: a second lint reports 0.</summary>
    [Test] procedure E3SecondLintZero;
    /// <summary>E3b: a stored line of exactly 1000 characters is current.</summary>
    [Test] procedure E3bBoundaryCurrent;
    /// <summary>E3b: a stored line of 1001 characters is drift.</summary>
    [Test] procedure E3bBoundaryDrift;
    /// <summary>E3c: POSITIVE CONTROL a wrapped line lands in 996..1000.</summary>
    [Test] procedure E3cControlWidth;
    /// <summary>E3c: a line within the limit under an unindented one-line type is not drift.</summary>
    [Test] procedure E3cNotDrift;
    /// <summary>E3c: a second document --apply is a no-op.</summary>
    [Test] procedure E3cSecondApplyNoOp;
    /// <summary>E5: POSITIVE CONTROL the tree scan saw the tracked sources.</summary>
    [Test] procedure E5ControlScan;
    /// <summary>E5: no tracked source line is over 1020 characters.</summary>
    [Test] procedure E5NoOverlongLine;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.RegularExpressions,
  DLT.D2b3.Util,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  CFactMax = 1000;
  CDccSafe = 1020;
  CRsVars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@ef69 -- REVIEWED 2026-12-18 TESTCONVAN: the installed Delphi rsvars.bat, as in the old runner's compile arm
  CCompileTimeoutMs = 180000;
  CTailChars = 300;
  CCallers = 200;
  CMinTracked = 100;
  CWrapSlack = 4;
  CSharedUnit = '''
unit Shared;   // dl:shared ProjA, ProjB
interface
procedure Target;
implementation
procedure Target;
begin
end;
end.
''';

function MaxLineLen(const pPath: string): Integer;
begin
  Result:= 0;
  for var L: string in TD1.Lines(TD1.Get(pPath)) do
    if L.Length > Result then Result:= L.Length;
end;

procedure CalledFromRange(const pLines: TArray<string>; out pFirst, pLast: Integer);
begin
  pFirst:= -1;
  pLast:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TD1.M(pLines[I], '<para>Called from:') then
    begin
      pFirst:= I;
      Break;
    end;
  if pFirst < 0 then Exit;
  for var J: Integer:= pFirst to High(pLines) do
    if TD1.M(pLines[J], '</para>') then
    begin
      pLast:= J;
      Exit;
    end;
end;

function CalledFromLogical(const pLines: TArray<string>): string;
begin
  var F, L: Integer;
  CalledFromRange(pLines, F, L);
  Result:= '';
  if L < 0 then Exit;
  Result:= pLines[F];
  for var K: Integer:= F + 1 to L do
    Result:= Result + ' ' + TRegEx.Replace(pLines[K], '^\s*///\s?', '');
end;

function EntryCount(const pLogical: string): Integer;
begin
  Result:= 0;
  var M: TMatch:= TRegEx.Match(pLogical, 'Called from: (.*?)</para>');
  if not M.Success then Exit;
  for var S: string in M.Groups[1].Value.Split([', ']) do
    if S.Trim <> '' then Inc(Result);
end;

function RefreshCount(const pFile, pDb, pWork: string): Integer;
begin
  Result:= -1;
  var Raw: string:= TD1.Spawn(['lint', pFile, '--db', pDb, '--rule', 'doc-engine-refresh', '--project-rules', '--json'], pWork).StdOut;
  var A: Integer:= Raw.IndexOf('[');
  var B: Integer:= Raw.LastIndexOf(']');
  if (A < 0) or (B <= A) then Exit;
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(A, B - A + 1));
  try
    if Arr is not TJSONArray then Exit;
    Result:= 0;
    for var E: TJSONValue in TJSONArray(Arr) do
      if E.GetValue<string>('rule', '') = 'doc-engine-refresh' then Inc(Result);
  finally
    Arr.Free;
  end;
end;

procedure WriteLines(const pPath: string; const pLines: TArray<string>);
begin
  TD1.Put(pPath, string.Join(#10, pLines));
end;

procedure TDLD2b3FactLineLengthGuardTest.RunE2(const pDpr: string);
begin
  TDirectory.CreateDirectory(FWork + '\bin');
  TDirectory.CreateDirectory(FWork + '\dcu');
  var Bat: string:= FWork + '\compile.bat';
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + CRsVars + '"'#13#10'cd /d "' + FWork + '"'#13#10 +
    'dcc64 -Q -E"' + FWork + '\bin" -NU"' + FWork + '\dcu" ' + TPath.GetFileName(pDpr) + #13#10 +
    'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10, TEncoding.ASCII);
  var Out: string:= TDLProcess.Run('cmd.exe', ['/c', Bat], FWork, CCompileTimeoutMs).Both;
  FE2Detail:= '';
  for var L: string in Out.Split([#10]) do
    if TRegEx.IsMatch(L, 'F2069|Error|Fatal') then
      FE2Detail:= FE2Detail + L.Trim + ' | ';
  FE2Ok:= TRegEx.IsMatch(Out, 'BUILD_EXITCODE=0') and (FE2Detail = '');
  if not FE2Ok then FE2Detail:= 'compile: ' + FE2Detail + Out.Substring(Max(0, Out.Length - CTailChars));
end;

procedure TDLD2b3FactLineLengthGuardTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2b3factlen');
  var Db: string:= FWork + '\e.sqlite';
  var Shared: string:= FWork + '\Shared.pas';
  var Dpr: string:= FWork + '\E.dpr';
  TD1.Put(Shared, CSharedUnit);
  var Decls: string:= TD2b3.Rows('procedure C%.3d;'#10, CCallers);
  var Impls: string:= TD2b3.Rows('procedure C%.3d; begin Target; end;'#10, CCallers);
  TD1.Put(FWork + '\Caller.pas', 'unit Caller;'#10#10'interface'#10#10 + Decls + #10'implementation'#10#10'uses Shared;'#10#10 + Impls + #10'end.'#10);
  TD1.Put(Dpr, 'program E;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses Shared in ''Shared.pas'', Caller in ''Caller.pas'';'#10#10'begin'#10'end.'#10);
  // E1
  FIdxOk:= (TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FWork).ExitCode = 0) and TFile.Exists(Db);
  FE1Code:= TD1.Spawn(['document', '--unit', Shared, '--db', Db, '--apply', '--no-backup'], FWork).ExitCode;
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(Shared));
  var Logical: string:= CalledFromLogical(Lines);
  FE1Entries:= EntryCount(Logical);
  FE1Logical:= Logical.Length;
  FE1Max:= MaxLineLen(Shared);
  var F, L: Integer;
  CalledFromRange(Lines, F, L);
  FE1Multi:= (L > F) and (F >= 0);
  // E2: the documented fixture compiles with dcc64 into a private dir
  RunE2(Dpr);
  // E4 (before E3, which rewrites the file)
  TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FWork);
  var H: string:= TD1.Md5(Shared);
  TD1.Spawn(['document', '--unit', Shared, '--db', Db, '--apply', '--no-backup'], FWork);
  FE4Same:= H = TD1.Md5(Shared);
  // E3: the shape 1.20.4 wrote -- the same content, one physical line
  Lines:= TD1.Lines(TD1.Get(Shared));
  CalledFromRange(Lines, F, L);
  if L > F then
  begin
    var Long: TArray<string>:= [];
    for var I: Integer:= 0 to F - 1 do Long:= Long + [Lines[I]];
    Long:= Long + [CalledFromLogical(Lines)];
    for var I: Integer:= L + 1 to High(Lines) do Long:= Long + [Lines[I]];
    WriteLines(Shared, Long);
  end;
  FE3Max0:= MaxLineLen(Shared);
  TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FWork);
  FE3Before:= RefreshCount(Shared, Db, FWork);
  TD1.Spawn(['lint', '--file', Shared, '--db', Db, '--project-rules', '--fix', '--fix-rule', 'doc-engine-refresh', '--apply', '--no-compile-gate', '--no-backup'], FWork);
  FE3After:= MaxLineLen(Shared);
  FE3Entries:= EntryCount(CalledFromLogical(TD1.Lines(TD1.Get(Shared))));
  TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FWork);
  FE3Again:= RefreshCount(Shared, Db, FWork);
  // E3b: line 1 padded to an exact width
  for var Pass: Integer:= 0 to 1 do
  begin
    var Width: Integer:= CFactMax + Pass;
    Lines:= TD1.Lines(TD1.Get(Shared));
    CalledFromRange(Lines, F, L);
    if F < 0 then
      Break;  // no Called-from block (document failed): E3b's fields stay unset and its checks fail
    var L1: string:= TRegEx.Replace(Lines[F], ',\s+', ', ');
    var At: Integer:= L1.IndexOf(', ') + 2;
    Lines[F]:= L1.Substring(0, At) + StringOfChar(' ', Width - L1.Length) + L1.Substring(At);
    WriteLines(Shared, Lines);
    TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FWork);
    if Pass = 0 then
    begin
      FE3bAt:= Lines[F].Length;
      FE3bAtCount:= RefreshCount(Shared, Db, FWork);
    end
    else
    begin
      FE3bOver:= Lines[F].Length;
      FE3bOverCount:= RefreshCount(Shared, Db, FWork);
    end;
  end;
  // E3c: the renderer's indent, not the symbol's column
  var Db3c: string:= FWork + '\e3c.sqlite';
  var Shared3c: string:= FWork + '\S2.pas';
  var Dpr3c: string:= FWork + '\E2.dpr';
  TD1.Put(Shared3c, 'unit S2;   // dl:shared ProjA, ProjB'#10#10'interface'#10#10'type TC = class end;'#10#10'implementation'#10#10'end.'#10);
  Decls:= TD2b3.Rows('procedure Pqqqqqqq%.3d;'#10, CCallers);
  Impls:= TD2b3.Rows('procedure Pqqqqqqq%.3d; var L: TC; begin L:= nil; L.Free; end;'#10, CCallers);
  TD1.Put(FWork + '\Caller2.pas', 'unit Caller2;'#10#10'interface'#10#10 + Decls + #10'implementation'#10#10'uses S2;'#10#10 + Impls + #10'end.'#10);
  TD1.Put(Dpr3c, 'program E2;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses S2 in ''S2.pas'', Caller2 in ''Caller2.pas'';'#10#10'begin'#10'end.'#10);
  TDLEngine.Run(['index', '--project', Dpr3c, '--db', Db3c], FWork);
  TD1.Spawn(['document', '--unit', Shared3c, '--db', Db3c, '--apply', '--no-backup'], FWork);
  FE3cMax:= MaxLineLen(Shared3c);
  TDLEngine.Run(['index', '--project', Dpr3c, '--db', Db3c], FWork);
  FE3cCount:= RefreshCount(Shared3c, Db3c, FWork);
  H:= TD1.Md5(Shared3c);
  TD1.Spawn(['document', '--unit', Shared3c, '--db', Db3c, '--apply', '--no-backup'], FWork);
  FE3cSame:= H = TD1.Md5(Shared3c);
  // E5: tracked sources only. Fixtures long ON PURPOSE are excluded by name.
  var GitExe: string:= 'C:\Program Files\Git\cmd\git.exe';  // dl:ok hardcoded-absolute-path@9783 -- REVIEWED 2026-12-03 DTEST2b: the standard Git for Windows location, used only when git is not on the tester's PATH
  if not TFile.Exists(GitExe) then GitExe:= 'git';
  var G: TDLProcResult:= TDLProcess.Run(GitExe, ['-C', TDLPaths.RepoRoot, 'ls-files', '--', 'src/*.pas', 'src/*.dpr', 'src/*.inc',
    'tests/*.pas', 'tests/*.dpr', 'tests/*.inc']);
  for var Rel: string in TD1.Lines(G.StdOut) do
  begin
    if Rel.Trim = '' then Continue;
    if (Rel = 'tests/autofix/fixtures/line-too-long/doc_lines.pas') or (Rel = 'tests/autofix/fixtures/line-too-long/doc_lines.fixed.pas')
       or (Rel = 'tests/lint-claims/b/uClaimLines.pas') then Continue;
    Inc(FE5Files);
    var I: Integer:= 0;
    for var Ln: string in TD1.Lines(TD1.Get(TDLPaths.Repo(Rel.Replace('/', '\')))) do
    begin
      Inc(I);
      if Ln.Length > CDccSafe then FE5Over:= FE5Over + [Format('%s:%d (%d chars)', [Rel, I, Ln.Length])];
    end;
  end;
end;

procedure TDLD2b3FactLineLengthGuardTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3FactLineLengthGuardTest.SetupIndexed;
begin
  Assert.IsTrue(FIdxOk, 'index failed or db missing');
end;

procedure TDLD2b3FactLineLengthGuardTest.E1DocumentRan;
begin
  Assert.AreEqual(0, FE1Code, 'document exit');
end;

procedure TDLD2b3FactLineLengthGuardTest.E1ControlEntries;
begin
  Assert.AreEqual(CCallers, FE1Entries, 'entries');
end;

procedure TDLD2b3FactLineLengthGuardTest.E1ControlLogicalLength;
begin
  Assert.IsTrue(FE1Logical > CDccSafe, 'chars ' + FE1Logical.ToString);
end;

procedure TDLD2b3FactLineLengthGuardTest.E1LinesWithinLimit;
begin
  Assert.IsTrue(FE1Max <= CFactMax, 'max ' + FE1Max.ToString);
end;

procedure TDLD2b3FactLineLengthGuardTest.E1WrappedMultiLine;
begin
  Assert.IsTrue(FE1Multi, 'list not written over more than one line');
end;

procedure TDLD2b3FactLineLengthGuardTest.E2FixtureCompiles;
begin
  Assert.IsTrue(FE2Ok, FE2Detail);
end;

procedure TDLD2b3FactLineLengthGuardTest.E4SecondApplyNoOp;
begin
  Assert.IsTrue(FE4Same, 'file hash changed on the second apply');
end;

procedure TDLD2b3FactLineLengthGuardTest.E3SetupOneLongLine;
begin
  Assert.IsTrue(FE3Max0 > CDccSafe, 'max ' + FE3Max0.ToString);
end;

procedure TDLD2b3FactLineLengthGuardTest.E3LintReports;
begin
  Assert.IsTrue(FE3Before >= 1, 'findings ' + FE3Before.ToString);
end;

procedure TDLD2b3FactLineLengthGuardTest.E3FixShortens;
begin
  Assert.IsTrue(FE3After <= CFactMax, 'max ' + FE3After.ToString);
end;

procedure TDLD2b3FactLineLengthGuardTest.E3FixKeepsEntries;
begin
  Assert.AreEqual(CCallers, FE3Entries, 'entries');
end;

procedure TDLD2b3FactLineLengthGuardTest.E3SecondLintZero;
begin
  Assert.AreEqual(0, FE3Again, 'findings');
end;

procedure TDLD2b3FactLineLengthGuardTest.E3bBoundaryCurrent;
begin
  Assert.IsTrue((FE3bAt = CFactMax) and (FE3bAtCount = 0), Format('width %d, %d finding(s)', [FE3bAt, FE3bAtCount]));
end;

procedure TDLD2b3FactLineLengthGuardTest.E3bBoundaryDrift;
begin
  Assert.IsTrue((FE3bOver = CFactMax + 1) and (FE3bOverCount = 1), Format('width %d, %d finding(s)', [FE3bOver, FE3bOverCount]));
end;

procedure TDLD2b3FactLineLengthGuardTest.E3cControlWidth;
begin
  Assert.IsTrue(InRange(FE3cMax, CFactMax - CWrapSlack, CFactMax), 'max ' + FE3cMax.ToString);
end;

procedure TDLD2b3FactLineLengthGuardTest.E3cNotDrift;
begin
  Assert.AreEqual(0, FE3cCount, 'findings');
end;

procedure TDLD2b3FactLineLengthGuardTest.E3cSecondApplyNoOp;
begin
  Assert.IsTrue(FE3cSame, 'file hash changed on the second apply');
end;

procedure TDLD2b3FactLineLengthGuardTest.E5ControlScan;
begin
  Assert.IsTrue(FE5Files > CMinTracked, FE5Files.ToString + ' files');
end;

procedure TDLD2b3FactLineLengthGuardTest.E5NoOverlongLine;
begin
  Assert.AreEqual('', string.Join(' | ', FE5Over), 'over-long lines');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3FactLineLengthGuardTest);

end.
