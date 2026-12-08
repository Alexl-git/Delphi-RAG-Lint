unit DLT.T4e3.V166Ormt2D;

/// <summary>Twin of run_v166_ORMT2_D.ps1 : OrmGenTests.exe --emit-fixture, then repo upgrade-orm-headers --fix-callers on a hand unit (argument errors A1-A3, dry run B1/D1-D6, stale index S1, uncompilable control C1, apply P1-P6 with the applied program built by dcc64 (gated) and run, non-ASCII refusal N1/N2); 24 checks -> 24 tests.</summary>
/// <remarks>Port of run_v166_ORMT2_D.ps1 (DTEST4E slice 3): every compile goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a check after a fatal red step ("exit" in the runner) is red with "not reached". The engine is the lane's private copy (TDLPaths.EngineExe), always on scratch files. The two dcc64 compiles of the runner (C1 control, P4 apply) go through TT4eDcc.Dcc64. The runner's default engine is third_party\dll-win64; the twin uses the lane's private engine only. A red build of OrmGenTests stops the runner ("exit 1"). Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_ORMT2_D.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3V166Ormt2DTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3V166Ormt2DCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  System.Generics.Collections,
  DLT.T4e3.Common;

const
  CHECKS: array[0..23] of string = (
    'OrmGenTests builds (gated dcc)',
    'the engine exists',
    'F0 fixture emitted',
    'F1 the index sees the typed AssignI calls of the hand unit (T14)',
    'A1 --fix-callers without --db: exit 1, names --db, nothing written',
    'A2 --fix-callers on another sub-verb (update-orm): exit 1, names upgrade-orm-headers',
    'A3 --fix-callers with a --db that does not exist: exit 1',
    'B1 without --fix-callers the hand unit is not planned; its five lines with an AssignI call are listed',
    'D1 dry run exit 0, the hand unit is planned as changed',
    'D2 dry run diff: the three FIX calls become Assign',
    'D3 dry run names each rewritten call with its receiver type',
    'D4 dry run: the three KEEP calls are still listed as staying, the FIX ones are not',
    'D5 dry run writes nothing',
    'D6 --json: the hand unit carries caller_fixes (3)',
    'S1 stale index (a line inserted): the hand unit is not planned as changed, each site is listed as stale',
    'C1 CONTROL: upgrade without --fix-callers -> the hand unit no longer compiles (AssignI undeclared)',
    'P1 apply exit 0, the hand unit written with a backup',
    'P2 apply: exactly the three FIX calls rewritten, every other byte kept (KEEP calls and TOtherCopier.AssignI intact)',
    'P3 apply: the pair converted (uORMFIX declares the overloaded Assign; uPLAINFIX keeps AssignI)',
    'P4 the applied code compiles',
    'P5 the applied program runs: all five hand checks pass (HAND 5)',
    'P6 a second --fix-callers --apply (same, now older index) changes nothing and lists no stale site',
    'N1 dry run: exit 0, the non-ASCII hand unit is REFUSED (above 127) and not planned',
    'N2 --apply: exit 1 (a refused unit fails the apply), the hand unit byte for byte (umlauts kept, no ?), no backup of it');

const  // dl:ok consecutive-declaration-section@f75c -- REVIEWED 2026-12-08 DTEST4E-LINT: test unit: const/type blocks grouped per runner scenario
  HAND_LINES: array[0..67] of string = (
    'unit uFixCallersHand;',
    '',
    '{ ORMT2-D fixture: hand code calling AssignI. FIX = must be rewritten by --fix-callers, KEEP = must stay. }',
    '',
    'interface',
    '',
    'function RunHandCalls: Integer;',
    '',
    'implementation',
    '',
    'uses',
    '  iORMFIX,',
    '  uORMFIX,',
    '  iPLAINFIX,',
    '  uPLAINFIX;',
    '',
    'type',
    '  TOtherCopier = class',
    '  public',
    '    Copied: Integer;',
    '    procedure AssignI(const pValue: ImcORMFIX);',
    '  end;',
    '',
    'procedure TOtherCopier.AssignI(const pValue: ImcORMFIX);',
    'begin',
    '  if pValue <> nil then',
    '    Inc(Copied);',
    'end;',
    '',
    'function RunHandCalls: Integer;',
    'var',
    '  vSrc, vDst: TmcORMFIX;',
    '  vSrcI, vDstI: ImcORMFIX;',
    '  vOther: TOtherCopier;',
    '  vPlain: TmcPLAINFIX;',
    '  vPlainI: ImcPLAINFIX;',
    'begin',
    '  Result := 0;',
    '  vSrc := TmcORMFIX.Create(nil);',
    '  vSrcI := vSrc;',
    '  vDst := TmcORMFIX.Create(nil);',
    '  vDstI := vDst;',
    '  vPlain := TmcPLAINFIX.Create(nil);',
    '  vPlainI := vPlain;',
    '  vOther := TOtherCopier.Create;',
    '  try',
    '    vSrc.ID := 6;',
    '    vDst.AssignI(vSrcI);',
    '    if vDst.ID = 6 then Inc(Result);',
    '    vDst.ID := 0;',
    '    vDstI.AssignI(vSrcI);',
    '    if vDst.ID = 6 then Inc(Result);',
    '    vDst.ID := 0;',
    '    if vDst.ID = 0 then vDst.AssignI(vSrcI) else vOther.AssignI(vSrcI);',
    '    if vDst.ID = 6 then Inc(Result);',
    '    vOther.AssignI(vSrcI);',
    '    if vOther.Copied = 1 then Inc(Result);',
    '    vPlain.AssignI(vPlainI);',
    '    Inc(Result);',
    '  finally',
    '    vOther.Free;',
    '    vPlainI := nil;',
    '    vDstI := nil;',
    '    vSrcI := nil;',
    '  end;',
    'end;',
    '',
    'end.');
  PROG_LINES: array[0..10] of string = (
    'program FixCallersRun;',
    '',
    '{$APPTYPE CONSOLE}',
    '',
    'uses',
    '  System.SysUtils,',
    '  uFixCallersHand;',
    '',
    'begin',
    '  Writeln(''HAND '', RunHandCalls);',
    'end.');

var
  GWork: string;
  GFx: string;
  GStubs: string;

type
  TCompiled = record
    Ok: Boolean;
    Log: string;
    Exe: string;
  end;

function Join(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + #13#10;
end;

function RunE(const pArgs: array of string): TDLProcResult;
begin
  Result:= TT4e3.Eng(pArgs, GWork);
end;

function Cat(const pBase: TArray<string>; const pMore: array of string): TArray<string>;
begin
  Result:= pBase;
  for var S: string in pMore do
    Result:= Result + [S];
end;

function DirHash(const pDir: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir);
  TArray.Sort<string>(Files);
  Result:= '';
  for var F: string in Files do
    Result:= Result + TPath.GetFileName(F) + '=' + TT4e3.HashOf(F) + ';';
end;

function NewCodeDir(const pName: string): string;
begin
  Result:= TPath.Combine(GWork, pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in TDirectory.GetFiles(TPath.Combine(GFx, 'legacy')) do
    TFile.Copy(F, TPath.Combine(Result, TPath.GetFileName(F)), True);
  TFile.WriteAllText(TPath.Combine(Result, 'uFixCallersHand.pas'), Join(HAND_LINES), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Result, 'FixCallersRun.dpr'), Join(PROG_LINES), TEncoding.ASCII);
end;

function Compile(const pDir: string): TCompiled;
begin
  var R: TDLProcResult:= TT4eDcc.Dcc64(pDir, 'FixCallersRun.dpr', '-U"' + GStubs + ';' + pDir + '" -NSSystem;Winapi;System.Win;Data;Vcl');
  Result.Ok:= R.Both.Contains('BUILD_EXITCODE=0');
  Result.Log:= R.Both;
  Result.Exe:= TPath.Combine(pDir, 'bin\FixCallersRun.exe');
end;

function Errs(const pLog: string): string;
begin
  Result:= '';
  for var L: string in TT4e3.Lines(pLog) do
    if TT4e3.Rx(L, 'Error|Fatal') then
      Result:= Result + L + ' | ';
end;

procedure Part2(pSeq: TT4e3Seq);  // dl:ok cyclomatic-complexity@0048 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  var E: TDLProcResult:= TT4e3.RunExe(TDLPaths.Repo('tests\fieldrepo\OrmGenTests.exe'), ['--emit-fixture', GFx], GWork);
  pSeq.Add(E.ExitCode = 0, E.StdOut);
  var RepoFile: string:= TPath.Combine(GFx, 'fixture.dlrepo');
  var Code: string:= NewCodeDir('code');
  var Hand: string:= TPath.Combine(Code, 'uFixCallersHand.pas');
  var HandText: string:= TFile.ReadAllText(Hand);
  var Db: string:= TPath.Combine(GWork, 'code.sqlite');
  RunE(['index', '--project', TPath.Combine(Code, 'FixCallersRun.dpr'), '--db', Db]);
  var Fc: TDLProcResult:= RunE(['query', 'find-callers', '--name', 'AssignI', '--receiver-type', '*', '--db', Db]);
  pSeq.Add(TRegEx.Matches(Fc.StdOut, '(?m)uFixCallersHand\.pas:\d+:\d+').Count >= 5, Fc.StdOut); // dl:ok magic-literal@7210 -- REVIEWED 2026-12-08 DTEST4E-LINT: the runner's own floor of 5 typed AssignI sites
  var Base: TArray<string>:= ['repo', 'upgrade-orm-headers', '--repo', RepoFile, '--code-dir', Code, '--table', 'ORMFIX'];
  var R: TDLProcResult:= RunE(Cat(Base, ['--fix-callers']));
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, '--fix-callers') and TT4e3.Rx(R.StdOut, '--db') and (TFile.ReadAllText(Hand) = HandText), R.StdOut);
  R:= RunE(['repo', 'update-orm', '--repo', RepoFile, '--code-dir', Code, '--table', 'ORMFIX', '--fix-callers', '--db', Db]);
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, 'upgrade-orm-headers'), R.StdOut);
  R:= RunE(Cat(Base, ['--fix-callers', '--db', TPath.Combine(GWork, 'missing.sqlite')]));
  pSeq.Add(R.ExitCode = 1, R.StdOut);
  var Before: string:= DirHash(Code);
  R:= RunE(Base);
  pSeq.Add((R.ExitCode = 0) and not TT4e3.Rx(R.StdOut, '(?m)^changed .*uFixCallersHand')
    and (TRegEx.Matches(R.StdOut, 'uFixCallersHand\.pas\(\d+\): a call of AssignI stays').Count = 5), R.StdOut); // dl:ok magic-literal@0565 -- REVIEWED 2026-12-08 DTEST4E-LINT: five listed call lines, as the runner asserts
  R:= RunE(Cat(Base, ['--fix-callers', '--db', Db]));
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '(?m)^changed .*uFixCallersHand\.pas'), R.StdOut);
  pSeq.Add(TT4e3.Rx(R.StdOut, '(?m)^\+\s*vDst\.Assign\(vSrcI\);') and TT4e3.Rx(R.StdOut, '(?m)^\+\s*vDstI\.Assign\(vSrcI\);')
    and TT4e3.Rx(R.StdOut, '(?m)^\+\s*if vDst\.ID = 0 then vDst\.Assign\(vSrcI\) else vOther\.AssignI\(vSrcI\);'), R.StdOut);
  pSeq.Add(TRegEx.Matches(R.StdOut, '(?m)^\s+caller \d+:\d+ AssignI -> Assign \((TmcORMFIX|ImcORMFIX)\)', [roIgnoreCase]).Count = 3, R.StdOut);  // dl:ok magic-literal@0566 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  pSeq.Add(TRegEx.Matches(R.StdOut, 'uFixCallersHand\.pas\(\d+\): a call of AssignI stays').Count = 3, R.StdOut);  // dl:ok magic-literal@dec5 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  pSeq.Add(DirHash(Code) = Before, 'the dry run changed the code folder');
  R:= RunE(Cat(Base, ['--fix-callers', '--db', Db, '--json']));
  var Jo: TJSONObject:= TT4e3.JsonObj(R.StdOut);
  try
    var Cnt: Integer:= 0;
    var Fixes: Integer:= -1;
    if (Jo <> nil) and (Jo.FindValue('units') is TJSONArray) then
      for var U: TJSONValue in TJSONArray(Jo.FindValue('units')) do
        if TT4e3.Rx(TJSONObject(U).GetValue<string>('file', ''), 'uFixCallersHand') then
        begin
          Inc(Cnt);
          var CF: TJSONValue:= TJSONObject(U).FindValue('caller_fixes');
          if CF is TJSONArray then
            Fixes:= TJSONArray(CF).Count;
        end;
    pSeq.Add((R.ExitCode = 0) and (Cnt = 1) and (Fixes = 3), R.StdOut);  // dl:ok magic-literal@102c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  finally
    Jo.Free;
  end;
  // stale index: the file moved under the index -> nothing rewritten, listed
  TFile.WriteAllText(Hand, #13#10 + HandText, TEncoding.ASCII);
  R:= RunE(Cat(Base, ['--fix-callers', '--db', Db]));
  pSeq.Add((R.ExitCode = 0) and not TT4e3.Rx(R.StdOut, '(?m)^changed .*uFixCallersHand')
    and (TRegEx.Matches(R.StdOut, '(?m)^skipped .*uFixCallersHand\.pas\(\d+\): .*stale', [roIgnoreCase]).Count = 3), R.StdOut);  // dl:ok magic-literal@3e86 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  TFile.WriteAllText(Hand, HandText, TEncoding.ASCII);
  // control: the upgrade WITHOUT --fix-callers leaves code that does not compile
  var Ctl: string:= NewCodeDir('control');
  R:= RunE(['repo', 'upgrade-orm-headers', '--repo', RepoFile, '--code-dir', Ctl, '--table', 'ORMFIX', '--apply', '--no-backup']);
  var C: TCompiled:= Compile(Ctl);
  pSeq.Add((R.ExitCode = 0) and not C.Ok and TT4e3.Rx(C.Log, 'uFixCallersHand\.pas\(\d+\).*AssignI'), Errs(C.Log));
  // apply
  R:= RunE(Cat(Base, ['--fix-callers', '--db', Db, '--apply']));
  var After: string:= TFile.ReadAllText(Hand);
  pSeq.Add((R.ExitCode = 0) and (After <> HandText) and TFile.Exists(Hand + '.BCK1'), R.StdOut);
  var Expect: string:= HandText;
  Expect:= Expect.Replace('    vDst.AssignI(vSrcI);'#13#10, '    vDst.Assign(vSrcI);'#13#10);
  Expect:= Expect.Replace('    vDstI.AssignI(vSrcI);'#13#10, '    vDstI.Assign(vSrcI);'#13#10);
  Expect:= Expect.Replace('    if vDst.ID = 0 then vDst.AssignI(vSrcI) else vOther.AssignI(vSrcI);'#13#10, '    if vDst.ID = 0 then vDst.Assign(vSrcI) else vOther.AssignI(vSrcI);'#13#10);
  pSeq.Add(After = Expect, After);
  pSeq.Add(TT4e3.Rx(TFile.ReadAllText(TPath.Combine(Code, 'uORMFIX.PAS')), 'procedure Assign\(const Value: ImcORMFIX\); reintroduce; overload;')
    and TT4e3.Rx(TFile.ReadAllText(TPath.Combine(Code, 'uPLAINFIX.PAS')), 'procedure AssignI\(const Value: ImcPLAINFIX\)'), '');
  C:= Compile(Code);
  pSeq.Add(C.Ok, Errs(C.Log));
  if C.Ok and TFile.Exists(C.Exe) then
  begin
    var Ro: string:= TT4e3.RunExe(C.Exe, [], GWork).StdOut;
    pSeq.Add(TT4e3.Rx(Ro, '(?m)^HAND 5\s*$'), Ro);
  end
  else
    pSeq.Add(False, 'not built');
  var H2: string:= DirHash(Code);
  R:= RunE(Cat(Base, ['--fix-callers', '--db', Db, '--apply']));
  pSeq.Add((R.ExitCode = 0) and (DirHash(Code) = H2) and TT4e3.Rx(R.StdOut, '0 written') and not TT4e3.Rx(R.StdOut, '(?m)^skipped .*stale'), R.StdOut);
  // REVFIX-166: a hand unit with a byte above 127 is REFUSED, never written back with '?'
  var Na: string:= NewCodeDir('nonascii');
  var NaHand: string:= TPath.Combine(Na, 'uFixCallersHand.pas');
  var Umlaut: string:= 'Gr'#$F6#$DF'e -- caf'#$E9;
  var Latin1: TEncoding:= TEncoding.GetEncoding(28591);  // dl:ok magic-literal@378d, large-magic-number@378d -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  try
    TFile.WriteAllText(NaHand, TFile.ReadAllText(NaHand).Replace('{ ORMT2-D fixture:', '{ ' + Umlaut + ' -- ORMT2-D fixture:'), Latin1);
    var NaBefore: string:= TT4e3.HashOf(NaHand);
    var NaDb: string:= TPath.Combine(GWork, 'nonascii.sqlite');
    RunE(['index', '--project', TPath.Combine(Na, 'FixCallersRun.dpr'), '--db', NaDb]);
    var NaBase: TArray<string>:= ['repo', 'upgrade-orm-headers', '--repo', RepoFile, '--code-dir', Na, '--table', 'ORMFIX', '--fix-callers', '--db', NaDb];
    R:= RunE(NaBase);
    pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '(?m)^skipped .*uFixCallersHand\.pas: REFUSED, .*above 127')
      and not TT4e3.Rx(R.StdOut, '(?m)^changed .*uFixCallersHand'), R.StdOut);
    R:= RunE(Cat(NaBase, ['--apply']));
    pSeq.Add((R.ExitCode = 1) and (TT4e3.HashOf(NaHand) = NaBefore) and TFile.ReadAllText(NaHand, Latin1).Contains(Umlaut)
      and not TFile.Exists(NaHand + '.BCK1'), R.StdOut);
  finally
    Latin1.Free;
  end;
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GWork:= pWork;
  GStubs:= TDLPaths.Repo('tests\fieldrepo\ormgen');
  GFx:= TPath.Combine(pWork, 'fx');
  if not TT4e3.Build(pSeq, 'build\_build_fieldrepo_ormgen_tests_local.bat', [], '', TDLPaths.Repo('tests\fieldrepo\OrmGenTests.exe')) then
    Exit;
  if not pSeq.Add(TDLPaths.EngineExe <> '', 'engine not found', True) then
    Exit;
  Part2(pSeq);
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3v166ormt2d');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3V166Ormt2DTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3V166Ormt2DTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3V166Ormt2DTest.T4e3V166Ormt2DCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3V166Ormt2DCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3V166Ormt2DTest);

end.