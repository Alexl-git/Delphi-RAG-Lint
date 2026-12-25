unit DLT.T4e3.Constgen;

/// <summary>Twin of run_fieldrepo_constgen.ps1 : ConstGenTests.exe (built gated) plus the registry generator on three restored repositories (gen-const, gen-const --datamodule compiled with dcc32 AND dcc64 in a probe whose dump must equal the backup), the CLI exits and repo check-const; 63 checks -> 63 tests.</summary>
/// <remarks>Port of run_fieldrepo_constgen.ps1 (DTEST4E slice 3): every compile goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a check after a fatal red step ("exit" in the runner) is red with "not reached". The engine is the lane's private copy (TDLPaths.EngineExe), always on scratch files. The runner has no SKIP policy of its own besides A1 (any SKIP line in the unit test output is red): the twin mirrors it (zero SKIP lines). A missing toolchain, engine or test exe is red, never a skip (B0, B0b, A0b). When a probe does not compile its dump checks are red "not reached" (the runner records nothing there but has already failed at the compile check). A red data module step (B*.2d) skips the rest of that case like the runner's "continue". Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_constgen.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3ConstgenTest = class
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
    procedure T4e3ConstgenCheck(const pId: string);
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
  CHECKS: array[0..62] of string = (
    'A0 the test runner builds (build script present, BUILD_EXITCODE=0, no error)',
    'A0b the test exe exists',
    'A1 unit tests: SUMMARY present, fail=0, exit 0, no SKIP',
    'B0 engine exe present',
    'B0b Delphi toolchain present (rsvars.bat)',
    'B1.1 golden v1: restore into a temp repository',
    'B1.2 golden v1: gen-const writes the constant unit',
    'B1.2d golden v1: gen-const --datamodule writes the unit and the form',
    'B1.3 golden v1: two runs give identical bytes (unit, module, form)',
    'B1.4 golden v1: backup of the same repository',
    'B1.5 golden v1 dcc32: the probe compiles against the generated units',
    'B1.6 golden v1 dcc32: the probe ran (open, read only, same mark)',
    'B1.7 golden v1 dcc32: pre-filled table dump equals the backup of the four tables',
    'B1.5 golden v1 dcc64: the probe compiles against the generated units',
    'B1.6 golden v1 dcc64: the probe ran (open, read only, same mark)',
    'B1.7 golden v1 dcc64: pre-filled table dump equals the backup of the four tables',
    'B2.1 edge v1: restore into a temp repository',
    'B2.2 edge v1: gen-const writes the constant unit',
    'B2.2d edge v1: gen-const --datamodule writes the unit and the form',
    'B2.3 edge v1: two runs give identical bytes (unit, module, form)',
    'B2.4 edge v1: backup of the same repository',
    'B2.5 edge v1 dcc32: the probe compiles against the generated units',
    'B2.6 edge v1 dcc32: the probe ran (open, read only, same mark)',
    'B2.7 edge v1 dcc32: pre-filled table dump equals the backup of the four tables',
    'B2.5 edge v1 dcc64: the probe compiles against the generated units',
    'B2.6 edge v1 dcc64: the probe ran (open, read only, same mark)',
    'B2.7 edge v1 dcc64: pre-filled table dump equals the backup of the four tables',
    'B3.1 golden v2: restore into a temp repository',
    'B3.2 golden v2: gen-const writes the constant unit',
    'B3.2d golden v2: gen-const --datamodule writes the unit and the form',
    'B3.3 golden v2: two runs give identical bytes (unit, module, form)',
    'B3.4 golden v2: backup of the same repository',
    'B3.5 golden v2 dcc32: the probe compiles against the generated units',
    'B3.6 golden v2 dcc32: the probe ran (open, read only, same mark)',
    'B3.7 golden v2 dcc32: pre-filled table dump equals the backup of the four tables',
    'B3.5 golden v2 dcc64: the probe compiles against the generated units',
    'B3.6 golden v2 dcc64: the probe ran (open, read only, same mark)',
    'B3.7 golden v2 dcc64: pre-filled table dump equals the backup of the four tables',
    'C1 unknown --table exits 2',
    'C2 DL_META in --table exits 2',
    'C3 DL_GENERATORS in --table exits 2',
    'C4 --unit not an identifier exits 2',
    'C5 no --output exits 2',
    'C6 missing output folder exits 2',
    'C7 no refused call wrote a file',
    'C8 --dry-run exits 0, prints counts, writes nothing',
    'C9 --table subset (case-insensitive, comma list) emits only those tables',
    'C10 --datamodule not an identifier exits 2',
    'C11 --datamodule with --unit other than the file name exits 2',
    'C12 no refused data module call wrote a file',
    'D1 current: both units exit 0',
    'D2 negative: a change in a table that is not generated stays 0',
    'D3 positive: one changed row = 1, names DL_FIELDS_INFO only (uFieldRegistry.pas)',
    'D3 positive: one changed row = 1, names DL_FIELDS_INFO only (uRegistryDm.pas)',
    'D4 regenerated: current again',
    'D5 an edited form = 1 and is named',
    'D6 missing unit file = 2',
    'D7 missing repository = 2',
    'D8 a file without a mark = 2',
    'D9 a repository that cannot be read = 2',
    'D10 neither --repo nor --project = 2',
    'D11 no --unit-file = 2',
    'D12 the check writes nothing (every file beside the unit and the repositories unchanged)');

const  // dl:ok consecutive-declaration-section@f75c -- REVIEWED 2026-12-08 DTEST4E-LINT: test unit: const/type blocks grouped per runner scenario
  ERR_RX = '\[dcc\w*\] Error|: error ';
  GEN4: array[0..3] of string = ('DL_FIELDS_INFO', 'DL_DATASETS_INFO', 'DL_ENUMVALUES', 'DL_ERROR_MESSAGES');

var
  GWork: string;
  GFix: string;
  GOut: string;

function Gen(const pArgs: array of string): TDLProcResult;
begin
  Result:= TT4e3.Eng(pArgs, GWork);
end;

function SameBytes(const pA, pB: string): Boolean;
begin
  var A: TBytes:= TFile.ReadAllBytes(pA);
  var B: TBytes:= TFile.ReadAllBytes(pB);
  Result:= (Length(A) = Length(B)) and ((Length(A) = 0) or CompareMem(@A[0], @B[0], Length(A)));
end;

procedure Fill(pSeq: TT4e3Seq; pCount: Integer; const pWhy: string);
begin
  for var I: Integer:= 1 to pCount do
    pSeq.Add(False, 'not reached: ' + pWhy);
end;

function GetSections(const pLines: TArray<string>): TArray<string>;
begin
  Result:= [];
  var Cur: TArray<string>:= [];
  for var L: string in pLines do
  begin
    Cur:= Cur + [L];
    var M: TMatch:= TRegEx.Match(L, '^#end (\S+) \d+$');
    if M.Success then
    begin
      for var G: string in GEN4 do
        if G = M.Groups[1].Value then
          Result:= Result + Cur;
      Cur:= [];
    end;
  end;
end;

function DumpLines(const pText: string): TArray<string>;
begin
  Result:= TT4e3.Lines(pText);
  while (Length(Result) > 0) and (Result[High(Result)] = '') do
    SetLength(Result, Length(Result) - 1);
end;

function SameLines(const pA, pB: TArray<string>): Boolean;
begin
  Result:= Length(pA) = Length(pB);
  if Result then
    for var I: Integer:= 0 to High(pA) do  // dl:ok index-possibly-out-of-range@c993 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it
      if pA[I] <> pB[I] then
        Exit(False);
end;

procedure ProbeCompile(pSeq: TT4e3Seq; pBits: Integer; const pName, pDir, pBackup: string; pVersion: Integer; pK: Integer);
begin
  var Dcc: string:= 'dcc' + IntToStr(pBits);
  var ProbeDir: string:= TPath.Combine(pDir, 'probe_' + Dcc);
  TDirectory.CreateDirectory(ProbeDir);
  TFile.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\constgen\ConstProbe.dpr'), TPath.Combine(ProbeDir, 'ConstProbe.dpr'), True);
  var Sql: string:= TDLPaths.Repo('src\sql') + ';' + TDLPaths.Repo('src\core');
  var C: TDLProcResult:= TT4e3.Dcc(pBits, ProbeDir, 'ConstProbe.dpr',
    '-U"' + Sql + '";"' + pDir + '" -R"' + pDir + '" -NSSystem;Winapi;System.Win;Data;FireDAC');
  var Exe: string:= TPath.Combine(ProbeDir, 'ConstProbe.exe');
  var Built: Boolean:= TT4eDcc.BuildOk(C.Both, ['BUILD_EXITCODE=0'], ERR_RX) and TFile.Exists(Exe);
  pSeq.Add(Built, 'case ' + pName + ' ' + Dcc + ': ' + Copy(C.Both, Length(C.Both) - 1500, 1500));  // dl:ok magic-literal@a394, large-magic-number@a394 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  if not Built then
  begin
    Fill(pSeq, 2, 'the probe did not compile (the runner records no B' + IntToStr(pK) + '.6 / B' + IntToStr(pK) + '.7 then)');
    Exit;
  end;
  var R: TDLProcResult:= TT4e3.RunExe(Exe, [IntToStr(pVersion)], pDir);
  var Got: TArray<string>:= DumpLines(R.StdOut);
  var LastL: string:= '';
  if Length(Got) > 0 then
    LastL:= Got[High(Got)];
  pSeq.Add(R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + LastL);
  var Want: TArray<string>:= GetSections(TFile.ReadAllLines(pBackup));
  pSeq.Add(SameLines(Want, Got), Format('want %d got %d', [Length(Want), Length(Got)]));
end;

procedure DoCase(pSeq: TT4e3Seq; pK: Integer; const pName, pFile: string; pVersion: Integer);
begin
  var D: string:= TPath.Combine(GWork, 'case' + IntToStr(pK));
  TDirectory.CreateDirectory(D);
  var RepoFile: string:= TPath.Combine(D, 'r.dlrepo');
  var UnitFile: string:= TPath.Combine(D, 'uFieldRegistry.pas');
  var DmFile: string:= TPath.Combine(D, 'uRegistryDm.pas');
  var Bk: string:= TPath.Combine(D, 'bk.txt');
  var R: TDLProcResult:= Gen(['repo', 'restore', '--repo', RepoFile, '--in', TPath.Combine(GFix, pFile)]);
  pSeq.Add(R.ExitCode = 0, R.StdOut);
  R:= Gen(['repo', 'gen-const', '--repo', RepoFile, '--unit', 'uFieldRegistry', '--output', UnitFile]);
  pSeq.Add((R.ExitCode = 0) and TFile.Exists(UnitFile), R.StdOut);
  R:= Gen(['repo', 'gen-const', '--repo', RepoFile, '--datamodule', 'dmRegistry', '--output', DmFile]);
  var DmOk: Boolean:= (R.ExitCode = 0) and TFile.Exists(DmFile) and TFile.Exists(TPath.Combine(D, 'uRegistryDm.dfm'));
  pSeq.Add(DmOk, R.StdOut);
  if not DmOk then
  begin
    Fill(pSeq, 8, 'the data module step failed (the runner continues with the next case)');
    Exit;
  end;
  var D2: string:= TPath.Combine(D, 'again');
  TDirectory.CreateDirectory(D2);
  Gen(['repo', 'gen-const', '--repo', RepoFile, '--unit', 'uFieldRegistry', '--output', TPath.Combine(D2, 'uFieldRegistry.pas')]);
  Gen(['repo', 'gen-const', '--repo', RepoFile, '--datamodule', 'dmRegistry', '--output', TPath.Combine(D2, 'uRegistryDm.pas')]);
  var Same: Boolean:= True;
  for var F: string in ['uFieldRegistry.pas', 'uRegistryDm.pas', 'uRegistryDm.dfm'] do
    if not SameBytes(TPath.Combine(D, F), TPath.Combine(D2, F)) then
      Same:= False;
  pSeq.Add(Same);
  R:= Gen(['repo', 'backup', '--repo', RepoFile, '--output', Bk]);
  pSeq.Add(R.ExitCode = 0, R.StdOut);
  ProbeCompile(pSeq, 32, pName, D, Bk, pVersion, pK); // dl:ok magic-literal@10ec -- REVIEWED 2026-12-08 DTEST4E-LINT: the runner's dcc32 / dcc64 pair
  ProbeCompile(pSeq, 64, pName, D, Bk, pVersion, pK); // dl:ok magic-literal@5edf -- REVIEWED 2026-12-08 DTEST4E-LINT: the runner's dcc32 / dcc64 pair
end;

function CheckConst(const pUnit, pRepo: string): Integer;
begin
  var R: TDLProcResult:= Gen(['repo', 'check-const', '--repo', pRepo, '--unit-file', pUnit]);
  GOut:= R.StdOut;
  Result:= R.ExitCode;
end;

function DirHash(const pDir: string): string;
begin
  var Names: TArray<string>:= TDirectory.GetFiles(pDir);
  TArray.Sort<string>(Names);
  Result:= '';
  for var N: string in Names do
    Result:= Result + TPath.GetFileName(N) + ' ' + TT4e3.HashOf(N) + ';';
end;

procedure SectionC(pSeq: TT4e3Seq);
begin
  var D: string:= TPath.Combine(GWork, 'cli');
  TDirectory.CreateDirectory(D);
  var Rf: string:= TPath.Combine(D, 'r.dlrepo');
  Gen(['repo', 'restore', '--repo', Rf, '--in', TPath.Combine(GFix, 'golden.dlrepo.txt')]);
  var O: string:= TPath.Combine(D, 'o.pas');
  pSeq.Add(Gen(['repo', 'gen-const', '--repo', Rf, '--table', 'NOPE', '--output', O]).ExitCode = 2);
  pSeq.Add(Gen(['repo', 'gen-const', '--repo', Rf, '--table', 'DL_META', '--output', O]).ExitCode = 2);
  pSeq.Add(Gen(['repo', 'gen-const', '--repo', Rf, '--table', 'DL_GENERATORS', '--output', O]).ExitCode = 2);
  pSeq.Add(Gen(['repo', 'gen-const', '--repo', Rf, '--unit', '1bad', '--output', O]).ExitCode = 2);
  pSeq.Add(Gen(['repo', 'gen-const', '--repo', Rf]).ExitCode = 2);
  pSeq.Add(Gen(['repo', 'gen-const', '--repo', Rf, '--output', TPath.Combine(D, 'nofolder\o.pas')]).ExitCode = 2);
  pSeq.Add(not TFile.Exists(O));
  var R: TDLProcResult:= Gen(['repo', 'gen-const', '--repo', Rf, '--dry-run', '--output', O]);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'DL_FIELDS_INFO: 6 rows') and not TFile.Exists(O), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdOut);
  R:= Gen(['repo', 'gen-const', '--repo', Rf, '--table', 'dl_enumvalues,DL_ERROR_MESSAGES', '--output', O]);
  var Txt: string:= '';
  if TFile.Exists(O) then
    Txt:= TFile.ReadAllText(O);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(Txt, 'TDL_ENUMVALUESRow') and not TT4e3.Rx(Txt, 'TDL_FIELDS_INFORow'));
  pSeq.Add(Gen(['repo', 'gen-const', '--repo', Rf, '--datamodule', '1bad', '--output', TPath.Combine(D, 'dm.pas')]).ExitCode = 2);
  pSeq.Add(Gen(['repo', 'gen-const', '--repo', Rf, '--datamodule', 'dmReg', '--unit', 'other', '--output', TPath.Combine(D, 'dm.pas')]).ExitCode = 2);
  pSeq.Add(not TFile.Exists(TPath.Combine(D, 'dm.pas')));
end;

function NewVariant(const pDir, pText, pName, pFrom, pTo: string): string;
begin
  var I: Integer:= 0;
  if pFrom <> '' then
  begin
    I:= Pos(pFrom, pText);
    if I = 0 then
      raise Exception.Create('variant ' + pName + ' : the fixture has no ' + pFrom);  // dl:ok raise-bare-exception@2ece -- REVIEWED 2026-12-08 DTEST4E-LINT: test setup failure: a plain Exception with the message is the intended verdict, no caller handles a subclass
    Dec(I);
  end;
  var F: string:= TPath.Combine(pDir, pName + '.txt');
  TT4e3.WriteUtf8(F, Copy(pText, 1, I) + pTo + Copy(pText, I + Length(pFrom) + 1, MaxInt));
  Result:= TPath.Combine(pDir, pName + '.dlrepo');
  if Gen(['repo', 'restore', '--repo', Result, '--in', F]).ExitCode <> 0 then
    raise Exception.Create('variant ' + pName + ' : restore failed');  // dl:ok raise-bare-exception@7f9a -- REVIEWED 2026-12-08 DTEST4E-LINT: test setup failure: a plain Exception with the message is the intended verdict, no caller handles a subclass
end;

procedure SectionD(pSeq: TT4e3Seq);
begin
  var D: string:= TPath.Combine(GWork, 'stale');
  TDirectory.CreateDirectory(D);
  var Rf: string:= TPath.Combine(D, 'r.dlrepo');
  var GoldenV2: string:= TPath.Combine(GFix, 'golden_v2.txt');
  Gen(['repo', 'restore', '--repo', Rf, '--in', GoldenV2]);
  var Cu: string:= TPath.Combine(D, 'uFieldRegistry.pas');
  var Du: string:= TPath.Combine(D, 'uRegistryDm.pas');
  Gen(['repo', 'gen-const', '--repo', Rf, '--output', Cu]);
  Gen(['repo', 'gen-const', '--repo', Rf, '--datamodule', 'dmRegistry', '--output', Du]);
  var X1: Integer:= CheckConst(Cu, Rf);
  var X2: Integer:= CheckConst(Du, Rf);
  pSeq.Add((X1 = 0) and (X2 = 0), GOut);
  var Txt: string:= TFile.ReadAllText(GoldenV2, TEncoding.UTF8);
  var Exc: string:= TRegEx.Match(Txt, '(?s)\[DL_EXCEPTIONS .*?#end DL_EXCEPTIONS 1').Value;
  var SameRepo: string:= NewVariant(D, Txt, 'same', Exc, '#end DL_EXCEPTIONS 0');
  X1:= CheckConst(Cu, SameRepo);
  X2:= CheckConst(Du, SameRepo);
  pSeq.Add((X1 = 0) and (X2 = 0), GOut);
  var Chg: string:= NewVariant(D, Txt, 'changed', 'DISPLAY_LABEL=City', 'DISPLAY_LABEL=Town');
  for var U: string in [Cu, Du] do
  begin
    var X: Integer:= CheckConst(U, Chg);
    pSeq.Add((X = 1) and TT4e3.Rx(GOut, 'DL_FIELDS_INFO:') and not TT4e3.Rx(GOut, 'DL_DATASETS_INFO|DL_ENUMVALUES|DL_ERROR_MESSAGES'),
      'exit ' + IntToStr(X) + ' ' + GOut);
  end;
  Gen(['repo', 'gen-const', '--repo', Chg, '--datamodule', 'dmRegistry', '--output', Du]);
  pSeq.Add(CheckConst(Du, Chg) = 0, GOut);
  TFile.AppendAllText(TPath.Combine(D, 'uRegistryDm.dfm'), #13#10);
  var X: Integer:= CheckConst(Du, Chg);
  pSeq.Add((X = 1) and TT4e3.Rx(GOut, 'uRegistryDm\.dfm'), 'exit ' + IntToStr(X) + ' ' + GOut);
  X:= CheckConst(TPath.Combine(D, 'nope.pas'), Rf);
  pSeq.Add(X = 2, 'exit ' + IntToStr(X));
  X:= CheckConst(Cu, TPath.Combine(D, 'nope.dlrepo'));
  pSeq.Add(X = 2, 'exit ' + IntToStr(X));
  X:= CheckConst(GoldenV2, Rf);
  pSeq.Add(X = 2, 'exit ' + IntToStr(X));
  X:= CheckConst(Cu, GoldenV2);
  pSeq.Add(X = 2, 'exit ' + IntToStr(X));
  X:= Gen(['repo', 'check-const', '--unit-file', Cu]).ExitCode;
  pSeq.Add(X = 2, 'exit ' + IntToStr(X));
  X:= Gen(['repo', 'check-const', '--repo', Rf]).ExitCode;
  pSeq.Add(X = 2, 'exit ' + IntToStr(X));
  var Before: string:= DirHash(D);
  CheckConst(Cu, Rf);
  CheckConst(Cu, Chg);
  pSeq.Add(Before = DirHash(D));
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GWork:= pWork;
  GFix:= TDLPaths.Repo('tests\fixtures\fieldrepo');
  var Bin: string:= TDLPaths.Repo('tests\fieldrepo\ConstGenTests.exe');
  if not TT4e3.Build(pSeq, 'build\_build_fieldrepo_constgen_tests_local.bat', [], ERR_RX, Bin) then
    Exit;
  if not TT4e3.ExeThere(pSeq, Bin) then
    Exit;
  var R: TDLProcResult:= TT4e3.RunExe(Bin, [], pWork);
  var Sum: string:= TT4e3.LastLine(R.StdOut, '^SUMMARY ');
  pSeq.Add((Sum <> '') and (R.ExitCode = 0) and TT4e3.Rx(Sum, 'fail=0\b') and (TT4e3.CountLines(R.StdOut, '^SKIP') = 0), Sum);
  if not pSeq.Add((TDLPaths.EngineExe <> '') and TFile.Exists(TDLPaths.EngineExe), 'engine exe not found', True) then
    Exit;
  if not pSeq.Add(TT4eDcc.Available, 'rsvars.bat not found (no Delphi toolchain)', True) then
    Exit;
  DoCase(pSeq, 1, 'golden v1', 'golden.dlrepo.txt', 1);
  DoCase(pSeq, 2, 'edge v1', 'edge.dlrepo.txt', 1);
  DoCase(pSeq, 3, 'golden v2', 'golden_v2.txt', 2);
  SectionC(pSeq);
  SectionD(pSeq);
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3constgen');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3ConstgenTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3ConstgenTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3ConstgenTest.T4e3ConstgenCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3ConstgenCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3ConstgenTest);

end.