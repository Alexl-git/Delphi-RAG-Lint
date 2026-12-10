unit DLT.T5as5.RepoDescribe;

/// <summary>Twin of sdk\pascal\tests\run_repodescribe_selftest.ps1 (FR3-SDK): the fr3 text backups restore to .dlrepo with the
/// engine, RepoDescribeParity builds with dcc32 and dcc64, its --selftest (with the 18 goldens) exits 0, and the live parity step
/// (6 cases x schemas 4/6/7 through the SDK console and `repo describe --json`, "repo" blanked, byte-compared; one RED control; the
/// FR-BUGS B1 CR LF PROPERTIES case) holds on both builds.</summary>
/// <remarks>Run as the full form: -Fixtures tests\fixtures\fr3 -Golden tests\fixtures\fr3\expected -Engine and -CliEngine = the lane
/// engine. The runner has no Check lines; its verdicts are the 9 tests (restore, and per platform: build, selftest exit 0, parity
/// 18/18 + RED control, CR LF parity). COMPILES (S5 redesign 1): one gated dcc per platform (T5S5.Dcc) into a TDLWorkDir folder.
/// Text compares follow PowerShell's Out-String (lines split on LF, CR dropped, CR LF joined), so line ends are normalised before
/// the byte compare. Category t5as5.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.T2c4.Common;

type
  /// <summary>run_repodescribe_selftest.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5RepoDescribeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Restores, builds both platforms (gated) and runs every step once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per verdict of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure RepoDescribeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T5as5.Common;

const
  NS = '"-NSSystem;Winapi;System.Win;Data;FireDAC;Vcl"';
  TAIL = 1500;
  LATIN1 = 28591;
  CASES = 6;

/// <summary>The runner's $blank over an Out-String capture.</summary>
function Blank(const pRaw: string): string;
begin
  var S: string:= pRaw.Replace(#13#10, #10).Replace(#13, '').TrimRight([#13, #10]);
  Result:= TRegEx.Replace(S, '"repo":"(?:[^"\\]|\\.)*"', '"repo":""');
end;

function CaseArgs(const pRepo: string; pCase: Integer): TArray<string>;
begin
  Result:= ['--repo', pRepo, '--table', 'FOLDERS'];
  case pCase of
    1: Result:= Result + ['--form', 'FoldersForm', '--view', 'gridFolders'];  // dl:ok case-magic-numbers@e8e0 -- REVIEWED 2026-12-07 DTEST5A: case index = the runner case order (plain, overlay, overlay-other, nooverlay, kinds-all, kinds-table)
    2: Result:= Result + ['--form', 'FoldersForm', '--view', 'gridOther'];  // dl:ok case-magic-numbers@f3e5 -- REVIEWED 2026-12-07 DTEST5A: case index = the runner case order (plain, overlay, overlay-other, nooverlay, kinds-all, kinds-table)
    3: Result:= Result + ['--form', 'NoForm', '--view', 'noView'];  // dl:ok case-magic-numbers@8709 -- REVIEWED 2026-12-07 DTEST5A: case index = the runner case order (plain, overlay, overlay-other, nooverlay, kinds-all, kinds-table)
    4: Result:= Result + ['--kinds', 'data,calc,lookup,unbound,aggregate'];  // dl:ok case-magic-numbers@c3e9 -- REVIEWED 2026-12-07 DTEST5A: case index = the runner case order (plain, overlay, overlay-other, nooverlay, kinds-all, kinds-table)
    5: Result:= ['--repo', pRepo, '--table', 'KINDS'];  // dl:ok case-magic-numbers@ae8d -- REVIEWED 2026-12-07 DTEST5A: case index = the runner case order (plain, overlay, overlay-other, nooverlay, kinds-all, kinds-table)
  end;
end;

procedure TDLT5as5RepoDescribeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('t5as5repodesc');
  try
    var Fixtures: string:= TDLPaths.Repo('tests\fixtures\fr3');
    var Fx: string:= TPath.Combine(Work, 'fx');
    TDirectory.CreateDirectory(Fx);
    var RestoreOk: Boolean:= True;
    for var N: string in ['4', '6', '7'] do
      if T5S5.Eng(['repo', 'restore', '--in', TPath.Combine(Fixtures, 'fr3-s' + N + '.txt'), '--repo', TPath.Combine(Fx, 'fr3-s' + N + '.dlrepo'),
        '--format', 'text'], Work).ExitCode <> 0 then
        RestoreOk:= False;
    FRec.Add('repo restore s4 s6 s7 exit 0', RestoreOk);
    if not RestoreOk then
      Exit;
    for var Plat: string in ['Win32', 'Win64'] do
    begin
      var Dcc: string:= (if Plat = 'Win32' then 'dcc32' else 'dcc64');
      var Out: string:= TPath.Combine(Work, Plat);
      var Bld: TDLProcResult:= T5S5.Dcc(TDLPaths.Repo('sdk\pascal\tests'), 'RepoDescribeParity.dpr', Dcc, Out, NS);
      var Ok: Boolean:= Bld.Both.Contains('BUILD_EXITCODE=0');
      FRec.Add(Plat + ' build', Ok, Copy(Bld.Both, Length(Bld.Both) - TAIL, TAIL));
      if not Ok then
        Continue;
      var Sdk: string:= TPath.Combine(Out, 'bin\RepoDescribeParity.exe');
      var St: TDLProcResult:= TDLProcess.Run(Sdk, ['--selftest', '--fixtures', Fx, '--golden', TPath.Combine(Fixtures, 'expected')], Out);
      FRec.Add(Plat + ' selftest exit 0', St.ExitCode = 0, Format('exit=%d %s', [St.ExitCode, Copy(St.Both, 1, TAIL)]));
      { live parity }
      var Same: Integer:= 0;
      var Diffs: string:= '';
      var SdkOut: TDictionary<string, string>:= TDictionary<string, string>.Create;
      try
        for var N: string in ['4', '6', '7'] do
          for var C: Integer:= 0 to CASES - 1 do
          begin
            var A: TArray<string>:= CaseArgs(TPath.Combine(Fx, 'fr3-s' + N + '.dlrepo'), C);
            var CliArgs: TArray<string>:= ['repo', 'describe'];
            CliArgs:= CliArgs + A + ['--json'];
            var Cli: string:= Blank(T5S5.Eng(CliArgs, Out).StdOut);
            var S: string:= Blank(TDLProcess.Run(Sdk, A, Out).StdOut);
            SdkOut.AddOrSetValue(N + '-' + IntToStr(C), S);
            if Cli = S then
              Inc(Same)
            else
              Diffs:= Diffs + Format(' s%s-case%d', [N, C]);  // dl:ok concat-in-loop@ee00 -- REVIEWED 2026-12-07 DTEST5A: a handful of short strings for a failure detail; not a hot path
          end;
        var Red: Boolean:= SdkOut['7-0'] <> SdkOut['7-1'];
        FRec.Add(Plat + ' parity 18 equal and the RED control differs', (Same = 18) and Red,  // dl:ok large-magic-number@5b54, magic-literal@5b54 -- REVIEWED 2026-12-07 DTEST5A: literal copied from the runner check so the twin reads 1:1 with its runner; REVIEWED 2026-12-07 DTEST5A: literal copied from the runner check (byte offsets, counts, protocol values) so the twin reads 1:1 with its runner
          Format('%d equal of 18; differ:%s; RED control differs=%s', [Same, Diffs, BoolToStr(Red, True)]));
      finally
        SdkOut.Free;
      end;
      { FR-BUGS B1 }
      var L1: TEncoding:= TEncoding.GetEncoding(LATIN1);
      try
        var CrlfTxt: string:= TPath.Combine(Work, 'fr3-s7-crlf.txt');
        TFile.WriteAllText(CrlfTxt, TFile.ReadAllText(TPath.Combine(Fixtures, 'fr3-s7.txt'), L1).Replace(' |MinValue=0'#13#10,
          ' |MinValue=0\r'#13#10), L1);
        var CrlfRepo: string:= TPath.Combine(Fx, 'crlf-' + Plat + '.dlrepo'); { the runner deletes and reuses crlf.dlrepo; a fresh name per platform is the same state }
        T5S5.Eng(['repo', 'restore', '--in', CrlfTxt, '--repo', CrlfRepo, '--format', 'text'], Work);
        var Ca: TArray<string>:= ['--repo', CrlfRepo, '--table', 'FOLDERS', '--form', 'FoldersForm', '--view', 'gridFolders'];
        var CcArgs: TArray<string>:= ['repo', 'describe'];
        CcArgs:= CcArgs + Ca + ['--json'];
        var CliC: string:= Blank(T5S5.Eng(CcArgs, Out).StdOut);
        var SdkC: string:= Blank(TDLProcess.Run(Sdk, Ca, Out).StdOut);
        FRec.Add(Plat + ' CRLF parity (PROPERTIES with CR LF stored): equal, LF', (CliC = SdkC) and CliC.Contains('MinValue=0\nMaxValue=999') and
          not CliC.Contains('\r'), 'cli=' + Copy(CliC, 1, TAIL));
      finally
        L1.Free;
      end;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT5as5RepoDescribeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as5RepoDescribeTest.RepoDescribeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('RepoDescribeCheck', ['repo restore s4 s6 s7 exit 0',
    'Win32 build', 'Win32 selftest exit 0', 'Win32 parity 18 equal and the RED control differs', 'Win32 CRLF parity (PROPERTIES with CR LF stored): equal, LF',
    'Win64 build', 'Win64 selftest exit 0', 'Win64 parity 18 equal and the RED control differs', 'Win64 CRLF parity (PROPERTIES with CR LF stored): equal, LF']);
  TDUnitX.RegisterTestFixture(TDLT5as5RepoDescribeTest);

end.
