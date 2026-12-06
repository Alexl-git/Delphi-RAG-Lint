unit DLT.T4as1.LintallProgressPhases;

/// <summary>Twin of run_lintall_progress_phases.ps1: lint-all progress (stderr "lint-all: ... NN% ...") is emitted, the per-file scan never reports 100%, the post-scan phases report and name themselves, the percent sequence never goes backwards, and 100% only appears as the final percent.</summary>
/// <remarks>Same 7 checks as the runner. The engine is SPAWNED; stdout and stderr are merged (the runner's 2&gt;&amp;1) and the lines parsed for the digit run before '%' (the IDE plugin's contract). The final 100% check is recorded only when percents exist, as the runner does. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lintall_progress_phases.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1LintallProgressPhasesTest = class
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
    procedure T1ProgressPhasesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4as1.Common;

const
  MaxScanPct = 95;
  FullPct = 100;

procedure TDLT4as1LintallProgressPhasesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1progress');
  try
    for var N: Integer:= 1 to 4 do  // dl:ok magic-literal@56ed -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
      Fx.Put('uProg' + IntToStr(N) + '.pas', TT4.Ln(['unit uProg' + IntToStr(N) + ';', 'interface', 'type', '  TThing' + IntToStr(N) + ' = class', '  public', '    procedure Go;',
        '  end;', 'implementation', 'procedure TThing' + IntToStr(N) + '.Go;', 'begin', 'end;', 'end.']));
    var Db: string:= Fx.P('prog.sqlite');
    TT4.Go(Fx, ['index', Fx.Work, '--db', Db, '--rebuild']);
    FRec.Add('fixture indexed', TFile.Exists(Db), Db);
    var Raw: string:= TT4.Go(Fx, ['lint-all', '--db', Db]).Both;
    var Prog: TArray<string>:= nil;
    var Tail: TArray<string>:= nil;
    var Pcts: TArray<Integer>:= nil;
    var Scan: TArray<Integer>:= nil;
    var Ls: TStringList:= TStringList.Create;
    try
      Ls.Text:= Raw;
      for var S: string in Ls do
        if S.StartsWith('lint-all:') and TRegEx.IsMatch(S, '\d+%') then
        begin
          var P: Integer:= StrToInt(TRegEx.Match(S, '(\d+)%').Groups[1].Value);
          Prog:= Prog + [S];
          Pcts:= Pcts + [P];
          if TRegEx.IsMatch(S, '^lint-all: \[\d+/\d+\]') then
            Scan:= Scan + [P]
          else
            Tail:= Tail + [S];
        end;
    finally
      Ls.Free;
    end;
    FRec.Add('CONTROL progress lines are emitted at all', Length(Prog) >= 1, 'no lint-all: NN% lines -- the rest of this guard would pass vacuously');
    var MaxScan: Integer:= -1;
    for var P: Integer in Scan do
      if P > MaxScan then
        MaxScan:= P;
    FRec.Add('the per-file scan never reports 100%', (Length(Scan) >= 1) and (MaxScan <= MaxScanPct), 'scan max = ' + IntToStr(MaxScan));
    FRec.Add('at least one POST-SCAN phase reports progress', Length(Tail) >= 1, 'the silent tail is the defect');
    var Named: Integer:= 0;
    for var S: string in Tail do
      if TRegEx.IsMatch(S, '%\s+\S') then
        Inc(Named);
    FRec.Add('a post-scan phase names itself (not just a number)', Named >= 1);
    var Mono: Boolean:= True;
    for var I: Integer:= 1 to High(Pcts) do
      if Pcts[I] < Pcts[I - 1] then
        Mono:= False;
    FRec.Add('the percent sequence never goes backwards', Mono);
    if Length(Pcts) >= 1 then
    begin
      var First: Integer:= -1;
      for var I: Integer:= 0 to High(Pcts) do
        if Pcts[I] = FullPct then
        begin
          First:= I;
          Break;
        end;
      FRec.Add('100% appears only as the FINAL percent (or not at all)', (First < 0) or (First = High(Pcts)), '100% at index ' + IntToStr(First) + ' of ' + IntToStr(Length(Pcts)));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1LintallProgressPhasesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1LintallProgressPhasesTest.T1ProgressPhasesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ProgressPhasesCheck', ['fixture indexed', 'CONTROL progress lines are emitted at all', 'the per-file scan never reports 100%', 'at least one POST-SCAN phase reports progress',
    'a post-scan phase names itself (not just a number)', 'the percent sequence never goes backwards', '100% appears only as the FINAL percent (or not at all)']);
  TDUnitX.RegisterTestFixture(TDLT4as1LintallProgressPhasesTest);

end.
