unit DLT.T210c18.V152Gate2Fixers;

/// <summary>Twin of run_v152_GATE2_fixers.ps1: extract-method and create-enum-helper write through the compile gate BY DEFAULT, not only when --project is typed. The gate builds --project; else the database's own project (dir\_D-RAG\base.sqlite -> dir\base.dproj); else the nearest .dproj / .dpr that names the unit. No project found = REFUSED (no-project), exit 2, nothing written; --no-compile-gate writes unbuilt.</summary>
/// <remarks>ENGDCC: every verb runs through TT4eDcc.GatedRun on TDLPaths.EngineExe (the engine compiles through --rsvars); index on the process route (TT4e9Fx); every case is a scratch copy of tests\fixtures\refactor\narrowparam plus tests\refactor\extractmethod\Basic.pas with its own DB. rsvars.bat missing -> SKIP for every id, as the runner. 11 checks -> 11 tests. Category t210c18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_GATE2_fixers.ps1 twin.</summary>
  [TestFixture]
  [Category('t210c18')]
  TDLT210c18V152Gate2FixersTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V152Gate2FixersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Types,
  System.Math,
  System.StrUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e9.Common;

const
  FX_NP = 'tests\fixtures\refactor\narrowparam';
  BASIC_SRC = 'tests\refactor\extractmethod\Basic.pas';
  C_X1 = 'X1 no --project, dirty project: exit 1, REFUSED (dirty-baseline), nothing written';
  C_X2 = 'X2 no --project, clean project: exit 0, extracted, .BCK backup, note names NarrowParam.dproj';
  C_X3 = 'X3 the fix breaks the build (E2004 in build 2): exit 1, rolled back, the source is byte-identical';
  C_X4 = 'X4 no project builds the unit: exit 2, REFUSED (no-project), nothing written';
  C_X5 = 'X5 control: --no-compile-gate writes unbuilt (exit 0, extracted)';
  C_X6 = 'X6 control: explicit --project, dirty: exit 1, REFUSED (dirty-baseline)';
  C_E1 = 'E1 --db only (the DB''s project), dirty: exit 1, REFUSED (dirty-baseline), nothing written';
  C_E2 = 'E2 no --project, clean: exit 0, helper written, note names NarrowParam.dproj';
  C_E3 = 'E3 the fix breaks the build (E2004 in build 2): exit 1, rolled back, the source is byte-identical';
  C_E5 = 'E5 no project builds the unit: exit 2, REFUSED (no-project), nothing written';
  C_E4 = 'E4 control: --no-compile-gate writes unbuilt (exit 0, helper written)';

type
  /// <summary>New-Fx's result.</summary>
  TGate2Fx = record
    Dir, Db, Proj, Basic: string;
    From: Integer;
  end;

function Ids: TArray<string>;
begin
  Result:= [C_X1, C_X2, C_X3, C_X4, C_X5, C_X6, C_E1, C_E2, C_E3, C_E5, C_E4];
end;

/// <summary>True for a file the runner's Tree-Hash leaves out: build products, logs, indexes and the build output folders.</summary>
function IsBuildProduct(const pFile: string): Boolean;
begin
  var Ext: string:= LowerCase(TPath.GetExtension(pFile));
  Result:= MatchText(Ext, ['.sqlite', '.dcu', '.exe', '.rsm', '.map', '.drc', '.sqlite-wal', '.sqlite-shm', '.res', '.identcache', '.local',
    '.log', '.err', '.out']) or pFile.Contains('\Win64\') or pFile.Contains('\Win32\') or pFile.Contains('\__history\') or
    pFile.Contains('\__recovery\');
end;

/// <summary>Tree-Hash: name|SHA1 of every file outside the build products, ordered by full name.</summary>
function TreeHash(const pDir: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories);
  TArray.Sort<string>(Files);
  Result:= '';
  for var F: string in Files do
    if not IsBuildProduct(F) then
      Result:= Result + TPath.GetFileName(F) + '|' + TT4e9.Sha1(F) + #10;
end;

function NewFx(pFx: TT4e9Fx; const pTag: string; pDirty, pClash, pDragDb: Boolean): TGate2Fx;  // dl:ok parameter-type-too-wide@2c18 -- REVIEWED 2026-12-20 CONV18: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  pFx.CopyFixture(FX_NP, pTag);
  Result.Dir:= pFx.P(pTag);
  Result.Basic:= TPath.Combine(Result.Dir, 'Basic.pas');
  var T: string:= TFile.ReadAllText(TDLPaths.Repo(BASIC_SRC), TEncoding.ASCII).Replace(#13#10, #10).Replace(#10, #13#10);
  var Iface: string:= 'type'#13#10'  TColor = (cRed, cGreen, cBlue);'#13#10;
  if pClash then
    Iface:= Iface + '  TColorHelper = Integer;'#13#10'var'#13#10'  Extracted: Integer;'#13#10;
  T:= T.Replace('procedure P(a: Integer);'#13#10'implementation', Iface + 'procedure P(a: Integer);'#13#10'implementation');
  TFile.WriteAllText(Result.Basic, T, TEncoding.ASCII);
  var Dpr: string:= TPath.Combine(Result.Dir, 'NarrowParam.dpr');
  TFile.WriteAllText(Dpr, TFile.ReadAllText(Dpr).Replace('NpUse in ''NpUse.pas'';', 'NpUse in ''NpUse.pas'','#13#10'  Basic in ''Basic.pas'';'),
    TEncoding.ASCII);
  if pDirty then
  begin
    var Np: string:= TPath.Combine(Result.Dir, 'NpRoot.pas');
    TFile.WriteAllText(Np, 'this is not pascal'#13#10 + TFile.ReadAllText(Np), TEncoding.ASCII);
  end;
  Result.Proj:= TPath.Combine(Result.Dir, 'NarrowParam.dproj');
  if pDragDb then
  begin
    TDirectory.CreateDirectory(TPath.Combine(Result.Dir, '_D-RAG'));
    Result.Db:= TPath.Combine(Result.Dir, '_D-RAG\NarrowParam.sqlite');
  end
  else
    Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  var R: TC4Res:= pFx.IndexProj(Result.Proj, Result.Db, ['--library-db', 'none']);
  if R.Code <> 0 then
    raise ET4e9.CreateFmt('index %s exit %d', [pTag, R.Code]);
  var Lines: TArray<string>:= TT4e9.Lines(T);
  Result.From:= 0;
  for var I: Integer:= 0 to High(Lines) do
    if C4Rx(Lines[I], 't := a \+ 1') then
    begin
      Result.From:= I + 1;
      Break;
    end;
end;

function Em(pFx: TT4e9Fx; const pP: TGate2Fx; const pExtra: array of string): TDLProcResult;  // dl:ok parameter-type-too-wide@3d29 -- REVIEWED 2026-12-20 CONV18: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  var A: TArray<string>:= ['extract-method', '--file', pP.Basic, '--from-line', pP.From.ToString, '--to-line', (pP.From + 1).ToString,
    '--name', 'Extracted', '--apply', '--rsvars', T4E_RSVARS];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= TT4eDcc.GatedRun(TDLPaths.EngineExe, A, pFx.Work);
end;

function Eh(pFx: TT4e9Fx; const pP: TGate2Fx; const pExtra: array of string): TDLProcResult;  // dl:ok parameter-type-too-wide@4e3a -- REVIEWED 2026-12-20 CONV18: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  var A: TArray<string>:= ['create-enum-helper', '--qname', 'Basic.TColor', '--db', pP.Db, '--library-db', 'none', '--apply', '--rsvars',
    T4E_RSVARS];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= TT4eDcc.GatedRun(TDLPaths.EngineExe, A, pFx.Work);
end;

/// <summary>Hide-Project: a .dproj / .dpr that no longer names Basic.pas, so no project builds it.</summary>
procedure HideProject(const pP: TGate2Fx);
begin
  for var F: string in ['NarrowParam.dproj', 'NarrowParam.dpr'] do
    TFile.Move(TPath.Combine(pP.Dir, F), TPath.Combine(pP.Dir, F + '.off'));
end;

function BackupCount(const pDir: string): Integer;
begin
  Result:= Length(TDirectory.GetFiles(pDir, 'Basic.pas.BCK*'));
end;

procedure TDLT210c18V152Gate2FixersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t210c18gate2');
  try
    try
      // X1: no --project, the unit's project does not build -> the gate refuses, nothing written
      var P: TGate2Fx:= NewFx(Fx, 'x1', True, False, False);
      var Before: string:= TreeHash(P.Dir);
      var R: TDLProcResult:= Em(Fx, P, []);
      FRec.Add(C_X1, (R.ExitCode = 1) and C4Rx(R.Both, 'REFUSED \(dirty-baseline\)') and (TreeHash(P.Dir) = Before),
        Format('exit %d %s', [R.ExitCode, R.Both]));
      // X2: no --project, clean project -> gated write kept, the note names the project
      P:= NewFx(Fx, 'x2', False, False, False);
      R:= Em(Fx, P, []);
      FRec.Add(C_X2, (R.ExitCode = 0) and C4Rx(TFile.ReadAllText(P.Basic), 'procedure Extracted') and (BackupCount(P.Dir) >= 1) and
        C4Rx(R.Both, 'compile gate of NarrowParam\.dproj'), Format('exit %d %s', [R.ExitCode, R.Both]));
      // X3: the extracted method's name is already declared -> after-build error -> rolled back
      P:= NewFx(Fx, 'x3', False, True, False);
      Before:= TreeHash(P.Dir);
      R:= Em(Fx, P, []);
      FRec.Add(C_X3, (R.ExitCode = 1) and C4Rx(R.Both, 'E2004') and not C4Rx(TFile.ReadAllText(P.Basic), 'procedure Extracted') and
        (TreeHash(P.Dir) = Before), Format('exit %d %s', [R.ExitCode, R.Both]));
      // X4: no project names the unit -> REFUSED (no-project), exit 2, nothing written
      P:= NewFx(Fx, 'x4', False, False, False);
      HideProject(P);
      Before:= TreeHash(P.Dir);
      R:= Em(Fx, P, []);
      FRec.Add(C_X4, (R.ExitCode = 2) and C4Rx(R.Both, 'REFUSED \(no-project\)') and C4Rx(R.Both, '--no-compile-gate') and
        (TreeHash(P.Dir) = Before), Format('exit %d %s', [R.ExitCode, R.Both]));
      // X5: control -- --no-compile-gate writes unbuilt where X4 refused (a fresh copy)
      P:= NewFx(Fx, 'x5', False, False, False);
      HideProject(P);
      R:= Em(Fx, P, ['--no-compile-gate']);
      FRec.Add(C_X5, (R.ExitCode = 0) and C4Rx(TFile.ReadAllText(P.Basic), 'procedure Extracted'), Format('exit %d %s', [R.ExitCode, R.Both]));
      // X6: control -- an explicit --project is still the gate (dirty -> refused)
      P:= NewFx(Fx, 'x6', True, False, False);
      R:= Em(Fx, P, ['--project', P.Proj]);
      FRec.Add(C_X6, (R.ExitCode = 1) and C4Rx(R.Both, 'REFUSED \(dirty-baseline\)'), Format('exit %d %s', [R.ExitCode, R.Both]));

      // E1: --db at dir\_D-RAG\NarrowParam.sqlite only, dirty project -> gated by the DB's project, refused
      P:= NewFx(Fx, 'e1', True, False, True);
      Before:= TreeHash(P.Dir);
      R:= Eh(Fx, P, []);
      FRec.Add(C_E1, (R.ExitCode = 1) and C4Rx(R.Both, 'REFUSED \(dirty-baseline\)') and (TreeHash(P.Dir) = Before),
        Format('exit %d %s', [R.ExitCode, R.Both]));
      // E2: clean project, DB not under _D-RAG -> the project that names the unit gates it; written
      P:= NewFx(Fx, 'e2', False, False, False);
      Before:= TreeHash(P.Dir);
      R:= Eh(Fx, P, []);
      FRec.Add(C_E2, (R.ExitCode = 0) and (TreeHash(P.Dir) <> Before) and C4Rx(TFile.ReadAllText(P.Basic), 'record helper for TColor') and
        C4Rx(R.Both, 'compile gate of NarrowParam\.dproj'), Format('exit %d %s', [R.ExitCode, R.Both]));
      // E3: TColorHelper already declared -> the helper breaks the build -> rolled back
      P:= NewFx(Fx, 'e3', False, True, False);
      Before:= TreeHash(P.Dir);
      R:= Eh(Fx, P, []);
      FRec.Add(C_E3, (R.ExitCode = 1) and C4Rx(R.Both, 'E2004') and (TreeHash(P.Dir) = Before), Format('exit %d %s', [R.ExitCode, R.Both]));
      // E5: no project names the unit -> REFUSED (no-project), exit 2, nothing written
      P:= NewFx(Fx, 'e5', False, False, False);
      HideProject(P);
      Before:= TreeHash(P.Dir);
      R:= Eh(Fx, P, []);
      FRec.Add(C_E5, (R.ExitCode = 2) and C4Rx(R.Both, 'REFUSED \(no-project\)') and (TreeHash(P.Dir) = Before),
        Format('exit %d %s', [R.ExitCode, R.Both]));
      // E4: control -- --no-compile-gate writes unbuilt where E5 refused (a fresh copy)
      P:= NewFx(Fx, 'e4', False, False, False);
      HideProject(P);
      R:= Eh(Fx, P, ['--no-compile-gate']);
      FRec.Add(C_E4, (R.ExitCode = 0) and C4Rx(TFile.ReadAllText(P.Basic), 'record helper for TColor'), Format('exit %d %s', [R.ExitCode, R.Both]));
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT210c18V152Gate2FixersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210c18V152Gate2FixersTest.T1V152Gate2FixersCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152Gate2FixersCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT210c18V152Gate2FixersTest);

end.
