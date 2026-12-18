unit DLT.T170a.LibraryFresh;

/// <summary>Twin of run_library_fresh.ps1: `index --all --fresh` (1.68 LIBFRESH) rebuilds every platform library from scratch into
/// &lt;db&gt;.fresh, one child engine per platform, swapped in only on success. A small fake library (two made-up platforms over six generated units,
/// private DBs, a private engine copy with its own drag-lint.json): dry run, RAM fallback, a held live DB refused, parallel run and swap, sequential
/// run with --no-keep, a killed child (old DB untouched, part-built file kept, a re-run resumes it), --fresh-into outside one library section.</summary>
/// <remarks>All 36 checks of the runner, one test case per check (the ids are the runner's messages). No real library DB is read or written: the scratch
/// folder holds the engine copy, the units and the DBs. The killed child is found by the pid the parent prints on its `started pid=` line (the runner
/// finds it through its command line). The scratch folder is dropped when the fixture ends. Category t170a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_library_fresh.ps1 twin.</summary>
  [TestFixture]
  [Category('t170a')]
  TDLT170aLibraryFreshTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LibraryFreshCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Math,
  System.StrUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170a.Common;

const
  NUnits = 6;
  ProgramName = 'drag-lint.exe';
  KillWaitMs = 60000;

function IsMatch(const pText, pPattern: string): Boolean;
begin
  Result:= S8Match(pText, pPattern);
end;

function Esc(const pText: string): string;
begin
  Result:= TRegEx.Escape(pText);
end;

procedure TDLT170aLibraryFreshTest.SetupFixture;  // dl:ok cyclomatic-complexity@dd82 -- REVIEWED 2026-12-18 INT2: the twin keeps the runner's numbered scenario sequence in one routine so each FRec row maps 1:1 to one PS check; splitting it would scatter shared fixture state
var
  Root, Eng, Outd, Lib, Exe, LiveA, LiveB, OldA, OldB: string;

  function Run(const pArgs: array of string): TDLProcResult;
  begin
    Result:= TDLProcess.Run(Exe, pArgs, Root, 600000);  // dl:ok large-magic-number@9422, magic-literal@9422 -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
  end;

  function NoTrace: Boolean;
  begin
    Result:= (Length(TDirectory.GetFiles(Outd, '*.fresh*')) = 0) and (Length(TDirectory.GetFiles(Outd, '*.before-fresh*')) = 0);
  end;

  function Same(const pPath, pHash: string): Boolean;
  begin
    Result:= TL170.Hash(pPath) = pHash;
  end;

begin
  FRec:= TS8Rec.Create('T1LibraryFreshCheck');
  Root:= TDLWorkDir.New('libfresh');
  var SavedMb: string:= GetEnvironmentVariable('DRAGLINT_FRESH_MB_PER_JOB');
  var SavedDelay: string:= GetEnvironmentVariable('DRAGLINT_TEST_INDEX_FILE_DELAY_MS');
  try
    Eng:= TPath.Combine(Root, 'eng');
    Outd:= TPath.Combine(Root, 'out');
    Lib:= TPath.Combine(Root, 'lib');
    TDirectory.CreateDirectory(Eng);
    TDirectory.CreateDirectory(Outd);
    TDirectory.CreateDirectory(Lib);
    var SrcExe: string:= TT3.Exe;
    var SrcDir: string:= ExtractFileDir(SrcExe);
    TFile.Copy(SrcExe, TPath.Combine(Eng, ProgramName), True);
    for var F: string in TDirectory.GetFiles(SrcDir, '*.dll') do
      TFile.Copy(F, TPath.Combine(Eng, ExtractFileName(F)), True);
    if TDirectory.Exists(TPath.Combine(SrcDir, 'rules')) then
      TDirectory.Copy(TPath.Combine(SrcDir, 'rules'), TPath.Combine(Eng, 'rules'));
    Exe:= TPath.Combine(Eng, ProgramName);
    for var I: Integer:= 1 to NUnits do
      TL170.WriteAscii(TPath.Combine(Lib, 'FreshU' + IntToStr(I) + '.pas'),
        Format('unit FreshU%0:d;'#10#10'interface'#10#10'type'#10'  TFresh%0:d = class'#10'  public'#10'    function Value: Integer;'#10'  end;'#10#10 +
          'function MakeFresh%0:d(A: Integer): Integer;'#10#10'implementation'#10#10'function TFresh%0:d.Value: Integer;'#10'begin'#10'  Result:= %0:d;'#10'end;'#10#10 +
          'function MakeFresh%0:d(A: Integer): Integer;'#10'begin'#10'  Result:= A + %0:d;'#10'end;'#10#10'end.'#10, [I]));
    TL170.WriteAscii(TPath.Combine(Eng, 'drag-lint.json'),
      '{'#10'  "settings": { "defaultPlatform": "FakeA", "maxJobs": 1 },'#10'  "indexes": { "outDir": "' + Outd.Replace('\', '/') + '", "sections": ['#10 +
      '    { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["FakeA","FakeB"], "include": ["' +
      Lib.Replace('\', '/') + '"] }'#10'  ] }'#10'}'#10);
    LiveA:= TPath.Combine(Outd, 'library-FakeA.sqlite');
    LiveB:= TPath.Combine(Outd, 'library-FakeB.sqlite');
    // the RAM preflight reads the machine: pin a 1 MB budget per child so 'parallel' does not depend on free RAM (case 2 overrides it)
    SetEnvironmentVariable('DRAGLINT_FRESH_MB_PER_JOB', '1');

    // the OLD libraries, built in place the ordinary way
    var R: TDLProcResult:= Run(['index', '--all', '--jobs', '1']);
    FRec.Add('fixture: old libraries built', TFile.Exists(LiveA) and TFile.Exists(LiveB), R.Both);
    OldA:= TL170.Hash(LiveA);
    OldB:= TL170.Hash(LiveB);

    // 1. DRY RUN
    R:= Run(['index', '--all', '--fresh', '--dry-run']);
    var T: string:= R.Both;
    FRec.Add('dry run: exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + T);
    FRec.Add('dry run: plans both platforms in parallel', IsMatch(T, 'fresh library rebuild: 2 platform libraries, in parallel \(dry run'), T);
    FRec.Add('dry run: names live, new and old paths', IsMatch(T, Esc(LiveA + '.fresh')) and IsMatch(T, Esc(LiveB + '.before-fresh')), T);
    FRec.Add('dry run: preflight verdicts (held, disk, RAM)', IsMatch(T, 'preflight held \[Library FakeA\]: free') and IsMatch(T, 'preflight disk') and IsMatch(T, 'preflight RAM'), T);
    FRec.Add('dry run: verdict would run', IsMatch(T, 'verdict: would run'), T);
    FRec.Add('dry run: writes nothing', NoTrace and Same(LiveA, OldA) and Same(LiveB, OldB));

    // 2. RAM fallback (dry run)
    SetEnvironmentVariable('DRAGLINT_FRESH_MB_PER_JOB', '99999999');
    try
      T:= Run(['index', '--all', '--fresh', '--dry-run']).Both;
    finally
      SetEnvironmentVariable('DRAGLINT_FRESH_MB_PER_JOB', '1');
    end;
    FRec.Add('RAM: too little for two -> one at a time, with a WARNING', IsMatch(T, '1 at a time') and IsMatch(T, 'WARNING: not enough free RAM'), T);

    // 3. LOCK refusal
    var Held: TFileStream:= TFileStream.Create(LiveA, fmOpenRead or fmShareDenyNone);
    try
      R:= Run(['index', '--all', '--fresh', '--dry-run']);
      FRec.Add('lock (dry run): would REFUSE, exit 2', (R.ExitCode = 2) and IsMatch(R.Both, 'would REFUSE'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
      R:= Run(['index', '--all', '--fresh']);
      FRec.Add('lock: exit 2', R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));
      FRec.Add('lock: names ide-release and stop-now', IsMatch(R.Both, 'ide-release') and IsMatch(R.Both, 'stop-now') and IsMatch(R.Both, 'HELD'), R.Both);
    finally
      Held.Free;
    end;
    FRec.Add('lock: nothing written, old DBs intact', NoTrace and Same(LiveA, OldA) and Same(LiveB, OldB));

    // 4. PARALLEL + swap on success
    SetEnvironmentVariable('DRAGLINT_TEST_INDEX_FILE_DELAY_MS', '400');
    try
      R:= Run(['index', '--all', '--fresh', '--progress-sec', '1']);
    finally
      SetEnvironmentVariable('DRAGLINT_TEST_INDEX_FILE_DELAY_MS', nil);
    end;
    T:= R.Both;
    FRec.Add('parallel: exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + T);
    var SA: Integer:= TL170.LineIdx(T, 'fresh \[Library FakeA\] started pid=');
    var SB: Integer:= TL170.LineIdx(T, 'fresh \[Library FakeB\] started pid=');
    var F1: Integer:= TL170.LineIdx(T, 'fresh \[Library Fake[AB]\] finished in');
    FRec.Add('parallel: both children started before either finished', (SA >= 0) and (SB >= 0) and (F1 > Max(SA, SB)), T);
    FRec.Add('parallel: a progress line per platform (files done / total)',
      IsMatch(T, 'fresh \[Library FakeA\] running .*: \d+/\d+ files') and IsMatch(T, 'fresh \[Library FakeB\] running .*: \d+/\d+ files'), T);
    FRec.Add('parallel: summary OK for both',
      IsMatch(T, 'OK\s+\[Library FakeA\] swapped in; old library kept') and IsMatch(T, 'OK\s+\[Library FakeB\] swapped in; old library kept'), T);
    FRec.Add('swap: old bytes kept as .before-fresh', Same(LiveA + '.before-fresh', OldA) and Same(LiveB + '.before-fresh', OldB));
    FRec.Add('swap: live is the new build (different bytes)',
      TFile.Exists(LiveA) and (TL170.Hash(LiveA) <> OldA) and TFile.Exists(LiveB) and (TL170.Hash(LiveB) <> OldB));
    FRec.Add('swap: no .fresh DB left', not TFile.Exists(LiveA + '.fresh') and not TFile.Exists(LiveB + '.fresh'));
    var Q: TDLProcResult:= Run(['sql', '--db', LiveA, '--query', 'select count(*) from files', '--json']);
    var N: Integer:= -1;
    try
      var QT: string:= Q.Both;
      var J: TJSONObject:= TJSONObject.ParseJSONValue(QT.Substring(QT.IndexOf('{'))) as TJSONObject;
      try
        N:= StrToIntDef(((J.GetValue('rows') as TJSONArray).Items[0] as TJSONArray).Items[0].Value, -1);
      finally
        J.Free;
      end;
    except
      on Exception do
        N:= -1;
    end;
    FRec.Add('swap: the new library indexes all ' + IntToStr(NUnits) + ' units', N = NUnits, 'files=' + IntToStr(N) + ' ' + Q.Both);

    // 5. SEQUENTIAL + --no-keep
    SetEnvironmentVariable('DRAGLINT_TEST_INDEX_FILE_DELAY_MS', '200');
    try
      R:= Run(['index', '--all', '--fresh', '--sequential', '--no-keep']);
    finally
      SetEnvironmentVariable('DRAGLINT_TEST_INDEX_FILE_DELAY_MS', nil);
    end;
    T:= R.Both;
    FRec.Add('sequential: exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + T);
    F1:= TL170.LineIdx(T, 'finished in');
    var S2: Integer:= TL170.LineIdx(T, 'fresh \[Library FakeB\] started pid=');
    FRec.Add('sequential: the second starts after the first finished', (F1 >= 0) and (S2 > F1), T);
    FRec.Add('sequential: says one at a time', IsMatch(T, '1 at a time'), T);
    FRec.Add('--no-keep: no .before-fresh left', Length(TDirectory.GetFiles(Outd, '*.before-fresh*')) = 0, string.Join(', ', TDirectory.GetFiles(Outd)));

    // 6. FAILURE: kill the child; the old DB stays live and untouched
    var BeforeA: string:= TL170.Hash(LiveA);
    SetEnvironmentVariable('DRAGLINT_TEST_INDEX_FILE_DELAY_MS', '1500');
    var LogOut: string:= TPath.Combine(Root, 'kill.out');
    var P: TL170Child;
    try
      P:= TL170.Start(Exe, ['index', '--all', '--fresh', '--platform', 'FakeA', '--progress-sec', '1'], Root, LogOut, LogOut + '.err');
    finally
      SetEnvironmentVariable('DRAGLINT_TEST_INDEX_FILE_DELAY_MS', nil);
    end;
    try
      var ChildPid: Cardinal:= 0;
      var Deadline: TDateTime:= Now + 60 / 86400;  // dl:ok large-magic-number@caa5, magic-literal@caa5 -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
      while (ChildPid = 0) and (Now < Deadline) and not P.WaitFor(500) do  // dl:ok large-magic-number@ef45, magic-literal@ef45 -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
      begin
        var M: TMatch:= TRegEx.Match(P.Text, 'fresh \[Library FakeA\] started pid=(\d+)');
        // mid-build = the new DB exists and THIS run's log already has a per-file line
        if M.Success and TFile.Exists(LiveA + '.fresh') and ContainsText(TL170.ReadShared(LiveA + '.fresh.log'), ' symbols, ') then
          ChildPid:= Cardinal(StrToIntDef(M.Groups[1].Value, 0));
      end;
      FRec.Add('failure: the child was found mid-build', ChildPid <> 0);
      if ChildPid <> 0 then
        TL170.Kill(ChildPid);
      if not P.WaitFor(KillWaitMs) then
        P.Close;
      T:= P.Text;
      FRec.Add('failure: exit 1', P.ExitCode = 1, 'exit=' + IntToStr(P.ExitCode) + ' ' + T);
    finally
      P.Close;
    end;
    FRec.Add('failure: summary says FAILED, old library untouched', IsMatch(T, 'FAILED\s+\[Library FakeA\]') and IsMatch(T, 'old library untouched'), T);
    FRec.Add('failure: old DB byte-identical and live', Same(LiveA, BeforeA));
    var Names: string:= '';
    for var F: string in TDirectory.GetFiles(Outd) do
      Names:= Names + ExtractFileName(F) + '=' + IntToStr(TFile.GetSize(F)) + ', ';
    FRec.Add('failure: part-built .fresh kept for resume', TFile.Exists(LiveA + '.fresh'), Names);
    R:= Run(['index', '--all', '--fresh', '--platform', 'FakeA']);
    FRec.Add('resume: re-run exit 0 and swaps', (R.ExitCode = 0) and IsMatch(R.Both, 'OK\s+\[Library FakeA\] swapped in'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
    FRec.Add('resume: the part-built file was resumed, not restarted', IsMatch(R.Both, 'part-built: resumed per file'), R.Both);
    var Begins: Integer:= 0;
    for var L: string in TL170.ReadShared(LiveA + '.fresh.log').Split([#10]) do
      if IsMatch(L, '=== Library \[FakeA\] BEGIN') then
        Inc(Begins);
    FRec.Add('log: a new build starts its log empty (one BEGIN line), a resume appends (two)', Begins = 2);
    FRec.Add('resume: old kept, no .fresh left', Same(LiveA + '.before-fresh', BeforeA) and not TFile.Exists(LiveA + '.fresh'));

    // 7. --fresh-into needs one library section
    R:= Run(['index', '--all', '--fresh-into', TPath.Combine(Outd, 'x.sqlite')]);
    FRec.Add('--fresh-into with two sections: exit 2', (R.ExitCode = 2) and IsMatch(R.Both, 'needs exactly one library section'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
  finally
    SetEnvironmentVariable('DRAGLINT_FRESH_MB_PER_JOB', (if SavedMb = '' then nil else PChar(SavedMb)));
    SetEnvironmentVariable('DRAGLINT_TEST_INDEX_FILE_DELAY_MS', (if SavedDelay = '' then nil else PChar(SavedDelay)));
    TDLWorkDir.Drop(Root);
  end;
end;

procedure TDLT170aLibraryFreshTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170aLibraryFreshTest.T1LibraryFreshCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LibraryFreshCheck', ['fixture: old libraries built', 'dry run: exit 0', 'dry run: plans both platforms in parallel',
    'dry run: names live, new and old paths', 'dry run: preflight verdicts (held, disk, RAM)', 'dry run: verdict would run', 'dry run: writes nothing',
    'RAM: too little for two -> one at a time, with a WARNING', 'lock (dry run): would REFUSE, exit 2', 'lock: exit 2', 'lock: names ide-release and stop-now',
    'lock: nothing written, old DBs intact', 'parallel: exit 0', 'parallel: both children started before either finished',
    'parallel: a progress line per platform (files done / total)', 'parallel: summary OK for both', 'swap: old bytes kept as .before-fresh',
    'swap: live is the new build (different bytes)', 'swap: no .fresh DB left', 'swap: the new library indexes all 6 units', 'sequential: exit 0',
    'sequential: the second starts after the first finished', 'sequential: says one at a time', '--no-keep: no .before-fresh left',
    'failure: the child was found mid-build', 'failure: exit 1', 'failure: summary says FAILED, old library untouched',
    'failure: old DB byte-identical and live', 'failure: part-built .fresh kept for resume', 'resume: re-run exit 0 and swaps',
    'resume: the part-built file was resumed, not restarted', 'log: a new build starts its log empty (one BEGIN line), a resume appends (two)',
    'resume: old kept, no .fresh left', '--fresh-into with two sections: exit 2']);
  TDUnitX.RegisterTestFixture(TDLT170aLibraryFreshTest);

end.
