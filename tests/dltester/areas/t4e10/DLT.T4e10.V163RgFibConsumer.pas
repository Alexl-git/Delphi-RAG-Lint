unit DLT.T4e10.V163RgFibConsumer;

/// <summary>Twin of run_v163_RG_FIB_consumer.ps1: PLAN-163 N1 (lane RG-FIB), the FIB$ registry tables in the field repository. A builds and runs tests\fieldrepo\v163\rg-fib\FibTests.dpr; B text backup round trip of fib8.dlrepo.txt; C `repo gen-fib-consumer` for four tables x const|dfm (identical bytes twice, 7-bit CRLF, check-const current, the probe compiles with dcc32 AND dcc64 and prints probe-expected.txt); D the CLI refusals; E live `repo import-fb` through a private embedded Firebird 4.</summary>
/// <remarks>FIXDCC: the three harness builds (FibTests, probe dcc32, probe dcc64) go through TT4e10.GatedBat into a scratch folder. A missing toolchain is a FAIL in the runner; here every check fails the same way (rsvars missing -> A0 fails, the rest not reached). No Firebird 4 -> E is SKIP (the E checks pass as SKIP). 32 checks -> 32 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_RG_FIB_consumer.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V163RgFibConsumerTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10RgFibCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.FbScratch,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e10.Common;

const
  SRC = 'tests\fieldrepo\v163\rg-fib';
  BUILD_ERR_RX = '\[dcc\w*\] Error|: error | Error: | Fatal: ';
  NS = '-NSSystem;Winapi;System.Win;Data;FireDAC';
  GEN_FILES = 12;
  RUN_TIMEOUT_MS = 300000;
  TABLES: array[0..3] of string = ('DL_FIELDS_INFO', 'FIB$DATASETS_INFO', 'DL_ENUMVALUES', 'dl_error_messages');
  UNITS: array[0..3] of string = ('uFibFieldsInfo', 'uFibDatasetsInfo', 'uFibEnumvalues', 'uFibErrorMessages');
  D_NAMES: array[0..7] of string = ('D1 no --table', 'D2 DL_META (not a FIB$ table)', 'D3 unknown table', 'D4 bad --mode',
    'D5 --unit not an identifier', 'D6 no --output', 'D7 missing output folder', 'D8 dfm with --unit other than the file name');
  E_NAMES: array[0..6] of string = ('E0 the scratch FIB$ database exists', 'E1 repo import-fb exits 0',
    'E2 DL_FIELDS_INFO T1|F1 FIB_VERSION=4', 'E3 DL_FIELDS_INFO T1|F2 (FIB$VERSION NULL) has no FIB_VERSION',
    'E4 DL_DATASETS_INFO 1 FIB_VERSION=6', 'E5 DL_ERROR_MESSAGES INTEG_1 FIB_VERSION=9', 'E6 DL_ENUMVALUES imported (1 row)');

function Ids: TArray<string>;
begin
  Result:= ['A0 FibTests.dpr builds', 'A1 unit tests: SUMMARY present, fail=0, exit 0', 'B1 restore of the schema-8 fixture',
    'B2 backup gives the fixture back byte for byte bar #DLREPO 14, META_VALUE=14 and the empty DL_DATASET_HOMES, DL_FIELD_PROVENANCE and DL_GRID_VIEW_EVENTS trailers',
    'B3 positive control: the fixture carries three FIB_VERSION lines', 'C1 gen-fib-consumer writes 8 units + 4 forms (exit 0 each)',
    'C2 two runs give identical bytes (12 files)', 'C3 every file is 7-bit ASCII with CRLF', 'C4 repo check-const: every consumer is current'];
  for var Dcc: string in ['dcc32', 'dcc64'] do
    Result:= Result + ['C5 ' + Dcc + ': the probe compiles against the 8 generated units', 'C6 ' + Dcc + ': the probe exits 0 (every self-check ok)',
      'C7 ' + Dcc + ': probe output equals probe-expected.txt'];
  for var S: string in D_NAMES do
    Result:= Result + [S + ' -> exit 2'];
  Result:= Result + ['D9 no refused call wrote a file', 'D10 missing repository -> exit 1'];
  for var S: string in E_NAMES do
    Result:= Result + [S];
end;

function RunBin(const pBin, pWork: string; const pArgs: array of string; out pOut: string): Integer;
begin
  var R: TDLProcResult:= TDLProcess.Run(pBin, pArgs, pWork, RUN_TIMEOUT_MS);
  pOut:= R.Both;
  Result:= R.ExitCode;
end;

function BuildedOk(const pB: TDLProcResult): Boolean;
begin
  Result:= C4Rx(pB.StdOut, 'BUILD_EXITCODE=0') and not C4Rx(pB.StdOut, BUILD_ERR_RX);
end;

procedure TDLT4e10V163RgFibConsumerTest.SetupFixture;  // dl:ok cyclomatic-complexity@1792 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10rgfib');
  var Mine: TArray<string>:= Ids;
  var N: Integer:= 0;
  var Saved: string:= GetEnvironmentVariable('FIREBIRD');
  try
    try
      var Bin: string:= TDLPaths.EngineExe;
      var Src: string:= TDLPaths.Repo(SRC);  // dl:ok identifier-case-mismatch@dc37 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it
      var Sql: string:= TDLPaths.Repo('src\sql');
      var Work: string:= Fx.Work;
      if not TT4eDcc.Available then
      begin
        FRec.Add(Mine[0], False, 'rsvars.bat not found (no Delphi toolchain)');
        TT4e10.NotReached(FRec, Mine, 1, 'no toolchain');
        Exit;
      end;
      { A }
      var TDir: string:= TPath.Combine(Work, 'tests');
      TDirectory.CreateDirectory(TPath.Combine(TDir, 'dcu'));
      TFile.Copy(TPath.Combine(Src, 'FibTests.dpr'), TPath.Combine(TDir, 'FibTests.dpr'), True);
      var B: TDLProcResult:= TT4e10.GatedBat(Work, 'bt.bat', ['cd /D "' + TDir + '"', 'dcc64 -B -NUdcu -E. -U"' + Sql + ';' + TDLPaths.Repo('src\core') + '" ' + NS + ' FibTests.dpr']);
      var Built: Boolean:= BuildedOk(B);
      FRec.Add(Mine[N], Built, TT4e10.Tail(B.StdOut, 4));  // dl:ok magic-literal@23a0 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      Inc(N);
      if not Built then
      begin
        TT4e10.NotReached(FRec, Mine, N, 'FibTests.dpr did not build');
        Exit;
      end;
      var T: TDLProcResult:= TDLProcess.Run(TPath.Combine(TDir, 'FibTests.exe'), [], Work, RUN_TIMEOUT_MS);
      var Sum: string:= '';
      for var L: string in TT4e10.Lines(T.Both) do
        if L.StartsWith('SUMMARY ') then
          Sum:= L;
      FRec.Add(Mine[N], (Sum <> '') and (T.ExitCode = 0) and C4Rx(Sum, 'fail=0\b'), Sum);
      Inc(N);
      { B }
      var Fixture: string:= TPath.Combine(Src, 'fib8.dlrepo.txt');
      var Rf: string:= TPath.Combine(Work, 'r8.dlrepo');
      var O: string;
      var C: Integer:= RunBin(Bin, Work, ['repo', 'restore', '--repo', Rf, '--in', Fixture], O);
      FRec.Add(Mine[N], C = 0, O);
      Inc(N);
      var Bk: string:= TPath.Combine(Work, 'r8.txt');
      C:= RunBin(Bin, Work, ['repo', 'backup', '--repo', Rf, '--output', Bk], O);
      var FixText: string:= TFile.ReadAllText(Fixture, TEncoding.UTF8);
      var Expect: string:= FixText.Replace('#DLREPO 8', '#DLREPO 14').Replace('META_VALUE=8', 'META_VALUE=14') + '#end DL_DATASET_HOMES 0'#13#10 + '#end DL_FIELD_PROVENANCE 0'#13#10 + '#end DL_GRID_VIEW_EVENTS 0'#13#10 + '#end DL_DATASET_ORIGINS 0'#13#10 + '#end DL_EVENT_SIDES 0'#13#10'#end DL_DATASET_EVENTS 0'#13#10;
      FRec.Add(Mine[N], (C = 0) and TFile.Exists(Bk) and (TFile.ReadAllText(Bk, TEncoding.UTF8) = Expect) and FixText.StartsWith('#DLREPO 8'), O);
      Inc(N);
      FRec.Add(Mine[N], TRegEx.Matches(FixText, '(?m)^FIB_VERSION=').Count = 3);  // dl:ok magic-literal@5b8f -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      Inc(N);
      { C }
      var Gen: string:= TPath.Combine(Work, 'gen');
      var Gen2: string:= TPath.Combine(Work, 'gen2');
      TDirectory.CreateDirectory(Gen);
      TDirectory.CreateDirectory(Gen2);
      var Files: TList<string>:= TList<string>.Create;
      try
        var GenOk: Boolean:= True;
        for var K: Integer:= 0 to High(TABLES) do
          for var Mode: string in ['const', 'dfm'] do
          begin
            var UnitName: string:= UNITS[K] + (if Mode = 'dfm' then 'Dm' else '');
            for var Dir: string in [Gen, Gen2] do
              if RunBin(Bin, Work, ['repo', 'gen-fib-consumer', '--repo', Rf, '--table', TABLES[K], '--mode', Mode, '--output',
                TPath.Combine(Dir, UnitName + '.pas')], O) <> 0 then
                GenOk:= False;
            Files.Add(UnitName + '.pas');
            if Mode = 'dfm' then
              Files.Add(UnitName + '.dfm');
          end;
        var Present: Integer:= 0;
        for var F: string in Files do
          if TFile.Exists(TPath.Combine(Gen, F)) then
            Inc(Present);
        FRec.Add(Mine[N], GenOk and (Present = GEN_FILES));
        Inc(N);
        var Same: Boolean:= True;
        for var F: string in Files do
          if not (TFile.Exists(TPath.Combine(Gen, F)) and TFile.Exists(TPath.Combine(Gen2, F)) and
            C4SameBytes(TFile.ReadAllBytes(TPath.Combine(Gen, F)), TFile.ReadAllBytes(TPath.Combine(Gen2, F)))) then
            Same:= False;
        FRec.Add(Mine[N], Same);
        Inc(N);
        var Ascii: Boolean:= True;
        for var F: string in Files do
        begin
          var By: TBytes:= TFile.ReadAllBytes(TPath.Combine(Gen, F));
          for var I: Integer:= 0 to High(By) do
            if (By[I] > 126) or ((By[I] = 10) and ((I = 0) or (By[I - 1] <> 13))) then  // dl:ok magic-literal@453f, large-magic-number@453f -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
              Ascii:= False;
        end;
        FRec.Add(Mine[N], Ascii);
        Inc(N);
        var Cur: Boolean:= True;
        for var F: string in Files do
          if F.EndsWith('.pas') and (RunBin(Bin, Work, ['repo', 'check-const', '--repo', Rf, '--unit-file', TPath.Combine(Gen, F)], O) <> 0) then
            Cur:= False;
        FRec.Add(Mine[N], Cur, O);
        Inc(N);
      finally
        Files.Free;
      end;
      var Want: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Src, 'probe-expected.txt'));
      for var Dcc: string in ['dcc32', 'dcc64'] do
      begin
        var PDir: string:= TPath.Combine(Work, 'probe_' + Dcc);
        TDirectory.CreateDirectory(TPath.Combine(PDir, 'dcu'));
        TFile.Copy(TPath.Combine(Src, 'FibConsumerProbe.dpr'), TPath.Combine(PDir, 'FibConsumerProbe.dpr'), True);
        var CB: TDLProcResult:= TT4e10.GatedBat(Work, 'c_' + Dcc + '.bat', ['cd /D "' + PDir + '"', Dcc + ' -B -NUdcu -E. -U"' + Gen + '" -R"' + Gen +
          '" ' + NS + ' FibConsumerProbe.dpr']);
        var Ok: Boolean:= BuildedOk(CB) and TFile.Exists(TPath.Combine(PDir, 'FibConsumerProbe.exe'));
        FRec.Add(Mine[N], Ok, TT4e10.Tail(CB.StdOut, 4));  // dl:ok magic-literal@fcc1 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
        Inc(N);
        if Ok then
        begin
          var PR: TDLProcResult:= TDLProcess.Run(TPath.Combine(PDir, 'FibConsumerProbe.exe'), [], PDir, RUN_TIMEOUT_MS);
          var Got: TArray<string>:= TT4e10.Lines(PR.Both);
          FRec.Add(Mine[N], PR.ExitCode = 0, string.Join(' | ', Got));
          Inc(N);
          var Eq: Boolean:= Length(Got) = Length(Want);
          if Eq then
            for var I: Integer:= 0 to High(Got) do
              if not SameStr(Got[I], Want[I]) then
                Eq:= False;
          FRec.Add(Mine[N], Eq, string.Join(' | ', Got));
          Inc(N);
        end
        else
        begin
          FRec.Add(Mine[N], False, 'not reached: the probe did not compile');
          FRec.Add(Mine[N + 1], False, 'not reached: the probe did not compile');
          Inc(N, 2);
        end;
      end;
      { D }
      var D: string:= TPath.Combine(Work, 'cli');
      TDirectory.CreateDirectory(D);
      var OutPas: string:= TPath.Combine(D, 'uX.pas');
      var Cases: TArray<TArray<string>>:= [['--output', OutPas], ['--table', 'DL_META', '--output', OutPas],
        ['--table', 'NOPE', '--output', OutPas], ['--table', 'DL_ENUMVALUES', '--mode', 'xml', '--output', OutPas],
        ['--table', 'DL_ENUMVALUES', '--unit', '1bad', '--output', OutPas], ['--table', 'DL_ENUMVALUES'],
        ['--table', 'DL_ENUMVALUES', '--output', TPath.Combine(D, 'no\uX.pas')],
        ['--table', 'DL_ENUMVALUES', '--mode', 'dfm', '--unit', 'uOther', '--output', OutPas]];
      for var K: Integer:= 0 to High(Cases) do
      begin
        var GArgs: TArray<string>:= ['repo', 'gen-fib-consumer', '--repo', Rf] + Cases[K];
        C:= RunBin(Bin, Work, GArgs, O);
        FRec.Add(Mine[N], C = 2, 'exit ' + C.ToString + ': ' + O);
        Inc(N);
      end;
      FRec.Add(Mine[N], Length(TDirectory.GetFiles(D)) = 0);
      Inc(N);
      C:= RunBin(Bin, Work, ['repo', 'gen-fib-consumer', '--repo', TPath.Combine(D, 'none.dlrepo'), '--table', 'DL_ENUMVALUES', '--output', OutPas], O);
      FRec.Add(Mine[N], C = 1, 'exit ' + C.ToString + ': ' + O);
      Inc(N);
      { E }
      var Embed: string:= TT4eDcc.FirebirdEmbed(TPath.Combine(Work, 'fb'));
      if Embed = '' then
      begin
        while N <= High(Mine) do
        begin
          FRec.Add(Mine[N], True, 'SKIP E no Firebird 4 on this machine');
          Inc(N);
        end;
        Exit;
      end;
      TT4e10.SetEnv('FIREBIRD', Embed);
      var EngDir: string:= TPath.GetDirectoryName(Bin);
      for var F: string in TDirectory.GetFiles(EngDir) do
        if SameText(TPath.GetExtension(F), '.dll') or SameText(TPath.GetFileName(F), 'drag-lint.exe') then
          TFile.Copy(F, TPath.Combine(TDLFbScratch.EngineDir(Embed), TPath.GetFileName(F)), True);
      var EBin: string:= TPath.Combine(TDLFbScratch.EngineDir(Embed), 'drag-lint.exe');
      var Fdb: string:= TPath.Combine(Work, 'fib.fdb');
      var Cs: string:= TPath.Combine(Work, 'create.sql');
      TFile.WriteAllText(Cs, TFile.ReadAllText(TPath.Combine(Src, 'fib-import.sql')).Replace('$FDB$', Fdb));
      RunBin(TPath.Combine(Embed, 'isql.exe'), Work, ['-q', '-i', Cs], O);
      FRec.Add(Mine[N], TFile.Exists(Fdb));
      Inc(N);
      var Ri: string:= TPath.Combine(Work, 'imp.dlrepo');
      C:= RunBin(EBin, Work, ['repo', 'import-fb', '--repo', Ri, '--connection', 'Database=' + Fdb + ';User_Name=SYSDBA;Password=x'], O);  // dl:ok hardcoded-connection-string@613c -- REVIEWED 2026-12-08 DTEST4E-LINT: fixture text for the engine under test, never opened as a connection
      FRec.Add(Mine[N], C = 0, O);
      Inc(N);
      var Ib: string:= TPath.Combine(Work, 'imp.txt');
      RunBin(EBin, Work, ['repo', 'backup', '--repo', Ri, '--output', Ib], O);
      var Txt: string:= (if TFile.Exists(Ib) then TFile.ReadAllText(Ib, TEncoding.UTF8) else '');
      FRec.Add(Mine[N], TRegEx.IsMatch(Txt, '\[DL_FIELDS_INFO T1\|F1\][^\[]*?FIB_VERSION=4\r?\n', [roSingleLine, roIgnoreCase]));
      Inc(N);
      FRec.Add(Mine[N], TRegEx.IsMatch(Txt, '\[DL_FIELDS_INFO T1\|F2\]((?!FIB_VERSION)[^\[])*#end DL_FIELDS_INFO 2', [roSingleLine, roIgnoreCase]));
      Inc(N);
      FRec.Add(Mine[N], TRegEx.IsMatch(Txt, '\[DL_DATASETS_INFO 1\][^\[]*?FIB_VERSION=6\r?\n', [roSingleLine, roIgnoreCase]));
      Inc(N);
      FRec.Add(Mine[N], TRegEx.IsMatch(Txt, '\[DL_ERROR_MESSAGES INTEG_1\][^\[]*?FIB_VERSION=9\r?\n', [roSingleLine, roIgnoreCase]));
      Inc(N);
      FRec.Add(Mine[N], C4Rx(Txt, '#end DL_ENUMVALUES 1'));
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Mine, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    TT4e10.SetEnv('FIREBIRD', Saved);
    Fx.Free;
  end;
end;

procedure TDLT4e10V163RgFibConsumerTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V163RgFibConsumerTest.TT4e10RgFibCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10RgFibCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V163RgFibConsumerTest);

end.
