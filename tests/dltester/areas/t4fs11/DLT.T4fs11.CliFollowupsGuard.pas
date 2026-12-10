unit DLT.T4fs11.CliFollowupsGuard;

/// <summary>Twin of run_cli_followups_guard.ps1: the 1.20.4 / 1.20.5 CLI follow-ups, each with positive controls beside the negative assertion: Q the never-built NOTE quotes a section name holding a literal double quote, L the library is found by section KIND (not by a library-* project DB name), M a project registered only in a local .drag-lint.json resolves for a read from another cwd, C compile-check caches into an unregistered project's own _D-RAG DB when it exists, R lint-all --rule takes a comma list and validates every id, N the no-owner NOTE appears once for a folder lint, H the shared guard helper names exit 0xC000007B.</summary>
/// <remarks>Twin of run_cli_followups_guard.ps1, check for check: 16 labels. Fixture only: every case builds its own engine copy (exe, DLLs, rules, plus a drag-lint.json where the runner writes one) under the scratch folder and indexes scratch fixtures; no real DB is read. Case C makes the engine run the Delphi compiler on a tiny console program (as the runner does; its verdict only reads the cache warning). H1/H2 assert the PowerShell helper Get-ExeStartFailureHint of tests\autotest\g8-common.ps1 / exe-hint.ps1: that function is the SUBJECT, so the twin spawns pwsh.exe -NoProfile on it (the PWSH-ALLOW case of the parity gate: unit DLT.T4fs11.CliFollowupsGuard, subject tests\autotest\g8-common.ps1, spawn of pwsh.exe). Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cli_followups_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11CliFollowupsGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CliFollowupsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs11.H2Common;

const
  LabQ0 = 'Q0 precondition: the never-built NOTE is printed for the quoted section';
  LabQ1 = 'Q1 the advice quotes and escapes the literal quote: --only "P\"Q"';
  LabL0 = 'L0 precondition: the project DB is named library* and the real library DB exists';
  LabL1 = 'L1 the library is the Library SECTION (its DB is named in the degrade warning), not the library-* project DB';
  LabL2 = 'L2 control: the project DB is intact and was not reported as the failing library';
  LabM1 = 'M1 the write (index --project) from another cwd built the local section DB';
  LabM2 = 'M2 the read (lint-all --project) from another cwd picks the SAME DB: scans the project (exit 0 or 1 = findings, never 2), no "no index owns"';
  LabC0 = 'C0 precondition: the unregistered project has its own _D-RAG\Tiny.sqlite';
  LabC1 = 'C1 an unregistered project with its own default DB caches (no "no database resolved" warning)';
  LabC2 = 'C2 control: with NO default DB the warning is still printed';
  LabR1 = 'R1 a comma list with an unknown id exits 2';
  LabR2 = 'R2 ... and names the unknown id';
  LabR3 = 'R3 control: a list of known ids is not refused as unknown';
  LabN1 = 'N1 lint <folder> --project over 3 units prints the note exactly once';
  LabH1 = 'H1 0xC000007B is reported as an exe that failed to start';
  LabH2 = 'H2 control: an ordinary exit code gives no hint';
  EmptyUnit = 'unit %s;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  TinyDpr = 'program Tiny;'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'begin'#13#10'  Writeln(''hi'');'#13#10'end.'#13#10;
  PwshTimeoutMs = 60000;

type
  TRunRes = record
    Out: string;
    Code: Integer;
  end;

function RunIn(const pCwd, pExe: string; const pArgs: array of string): TRunRes;
begin
  var R: TDLProcResult:= TDLProcess.Run(pExe, pArgs, pCwd);
  Result.Out:= R.Both;
  Result.Code:= R.ExitCode;
end;

procedure TDLT4fs11CliFollowupsGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-clifollow');
  try
    var Src: string:= TT3.Exe;
    // ---- Q: the section name holds a literal quote
    var Q: string:= Fx.P('q');
    TDirectory.CreateDirectory(Fx.P('q\proj'));
    var QExe: string:= TH2.NewEngine(Src, Fx.P('q\eng'),
      '{"settings":{"defaultPlatform":"Win64","maxJobs":1},"indexes":{"sections":[{"name":"P\"Q","include":["..\\proj\\Foo.dpr"]}]}}');
    Fx.Put('q\proj\Foo.dpr', 'program Foo;'#10'begin'#10'end.'#10);
    var R: TRunRes:= RunIn(Q, QExe, ['resolve-dbs', '--platform', 'win64']);
    var Note: TArray<string>:= nil;
    for var Ln: string in TH2.Lines(R.Out) do
      if TH2.Match(Ln, 'has never been built -- run: ') then
        Note:= Note + [Ln];
    FRec.Add(LabQ0, Length(Note) = 1, R.Out);
    FRec.Add(LabQ1, (Length(Note) = 1) and Note[0].Contains('--only "P\"Q"'), string.Join(' | ', Note));

    // ---- L: the library is found by section KIND
    var LDir: string:= Fx.P('l');
    TDirectory.CreateDirectory(Fx.P('l\proj'));
    TDirectory.CreateDirectory(Fx.P('l\lib'));
    var LExe: string:= TH2.NewEngine(Src, Fx.P('l\eng'),
      '{"settings":{"defaultPlatform":"Win64","maxJobs":1},"indexes":{"sections":[{"name":"P-App","include":["..\\proj\\libraryapp.dpr"]},' +
      '{"name":"Library","db":"library-{platform}.sqlite","source":"registry-libraries","platforms":["Win64"]}]}}');
    Fx.Put('l\proj\libraryapp.dpr', 'program App;'#10'uses uMain in ''uMain.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('l\proj\uMain.pas', Format(EmptyUnit, ['uMain']));
    Fx.Put('l\lib\uLibOnly.pas', Format(EmptyUnit, ['uLibOnly']));
    var LibDb: string:= TT4fDb.Guard(Fx.P('l\eng\library-Win64.sqlite'));
    RunIn(LDir, LExe, ['index', Fx.P('l\lib'), '--db', LibDb]);
    RunIn(LDir, LExe, ['index', '--project', Fx.P('l\proj\libraryapp.dpr')]);
    var OwnDb: string:= Fx.P('l\proj\_D-RAG\libraryapp.sqlite');
    FRec.Add(LabL0, TFile.Exists(OwnDb) and TFile.Exists(LibDb), OwnDb + ' | ' + LibDb);
    Fx.Put('l\eng\library-Win64.sqlite', 'this is not a database'#10);
    R:= RunIn(LDir, LExe, ['lint-project', '--project', Fx.P('l\proj\libraryapp.dpr'), '--quiet']);
    FRec.Add(LabL1, TH2.Match(R.Out, 'warning: library DB \S*library-Win64\.sqlite unreadable') and TH2.Match(R.Out, 'continuing without it'), R.Out);
    FRec.Add(LabL2, not TH2.Match(R.Out, 'libraryapp\.sqlite: '), R.Out);

    // ---- M: a project registered only in a local .drag-lint.json, read from ANOTHER cwd
    var MExe: string:= TH2.NewEngine(Src, Fx.P('m\eng'), '');
    TDirectory.CreateDirectory(Fx.P('m\proj'));
    TDirectory.CreateDirectory(Fx.P('m\other'));
    Fx.Put('m\proj\App.dpr', 'program App;'#10'uses uMain in ''uMain.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('m\proj\uMain.pas', Format(EmptyUnit, ['uMain']));
    Fx.Put('m\proj\.drag-lint.json', '{"indexes":{"sections":[{"name":"Loc","include":["App.dpr"],"db":"loc.sqlite"}]}}');
    R:= RunIn(Fx.P('m\other'), MExe, ['index', '--project', Fx.P('m\proj\App.dpr')]);
    FRec.Add(LabM1, TFile.Exists(Fx.P('m\proj\loc.sqlite')), R.Out);
    R:= RunIn(Fx.P('m\other'), MExe, ['lint-all', '--project', Fx.P('m\proj\App.dpr'), '--quiet']);
    FRec.Add(LabM2, (R.Code <> 2) and TH2.Match(R.Out, 'scanning') and not TH2.Match(R.Out, 'no index owns'), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);

    // ---- C: compile-check caches into an unregistered project's own default DB
    var CExe: string:= TH2.NewEngine(Src, Fx.P('c\eng'), '');
    TDirectory.CreateDirectory(Fx.P('c\neutral'));
    Fx.Put('c\withdb\Tiny.dpr', TinyDpr);
    Fx.Put('c\nodb\Tiny.dpr', TinyDpr);
    RunIn(Fx.P('c\withdb'), CExe, ['index', Fx.P('c\withdb'), '--db', TT4fDb.Guard(Fx.P('c\withdb\_D-RAG\Tiny.sqlite'))]);
    FRec.Add(LabC0, TFile.Exists(Fx.P('c\withdb\_D-RAG\Tiny.sqlite')));
    R:= RunIn(Fx.P('c\neutral'), CExe, ['compile-check', Fx.P('c\withdb\Tiny.dpr'), '--format', 'json']);
    FRec.Add(LabC1, not TH2.Match(R.Out, 'no database resolved for this target'), R.Out);
    R:= RunIn(Fx.P('c\neutral'), CExe, ['compile-check', Fx.P('c\nodb\Tiny.dpr'), '--format', 'json']);
    FRec.Add(LabC2, TH2.Match(R.Out, 'no database resolved for this target'), R.Out);

    // ---- R: --rule takes a comma list since 1.48; every id is validated
    var Absent: string:= TT4fDb.Guard(Fx.P('absent.sqlite'));
    R:= RunIn(Fx.Work, Src, ['lint-all', '--rule', 'magic-literal,no-such-rule-x', '--db', Absent]);
    FRec.Add(LabR1, R.Code = 2, 'exit=' + IntToStr(R.Code));
    FRec.Add(LabR2, TH2.Match(R.Out, 'unknown rule "no-such-rule-x"'), R.Out);
    R:= RunIn(Fx.Work, Src, ['lint-all', '--rule', 'magic-literal,missing-doc', '--db', Absent]);
    FRec.Add(LabR3, not TH2.Match(R.Out, 'unknown rule'), R.Out);

    // ---- N: the no-owner NOTE once per run, also across a folder lint
    Fx.Put('n\proj\App.dproj', '<Project><PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup></Project>'#10);
    Fx.Put('n\proj\App.dpr', 'program App;'#10'begin'#10'end.'#10);
    for var U: string in ['uA', 'uB', 'uC'] do
      Fx.Put('n\proj\' + U + '.pas', Format(EmptyUnit, [U]));
    R:= RunIn(Fx.P('n'), Src, ['lint', Fx.P('n\proj'), '--project', Fx.P('n\proj\App.dproj')]);
    var Cnt: Integer:= TH2.CountLines(R.Out, 'no index owns');
    FRec.Add(LabN1, Cnt = 1, 'count=' + IntToStr(Cnt) + ' (the pre-fix engine printed one per file)');

    // ---- H: the shared guard helper names a loader failure (PowerShell function = the subject)
    var Helper: string:= TDLPaths.Repo('tests\autotest\g8-common.ps1');
    var Cmd: string:= '. ''' + Helper + '''; ''H1='' + (Get-ExeStartFailureHint -1073741701); ''H2=['' + (Get-ExeStartFailureHint 1) + '']''';
    var P: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-NonInteractive', '-Command', Cmd], Fx.Work, PwshTimeoutMs);
    var H1: string:= TH2.PickLines(P.StdOut, '^H1=', '');
    var H2: string:= TH2.PickLines(P.StdOut, '^H2=', '');
    FRec.Add(LabH1, TH2.Match(H1, 'failed to start'), H1 + ' ' + P.Both);
    FRec.Add(LabH2, H2.Trim = 'H2=[]', H2 + ' ' + P.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11CliFollowupsGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11CliFollowupsGuardTest.T1CliFollowupsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CliFollowupsCheck', [LabQ0, LabQ1, LabL0, LabL1, LabL2, LabM1, LabM2, LabC0, LabC1, LabC2, LabR1, LabR2, LabR3, LabN1, LabH1, LabH2]);
  TDUnitX.RegisterTestFixture(TDLT4fs11CliFollowupsGuardTest);

end.
