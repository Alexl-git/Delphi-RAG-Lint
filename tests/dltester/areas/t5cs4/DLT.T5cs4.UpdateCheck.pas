unit DLT.T5cs4.UpdateCheck;

/// <summary>Twin of tests\plugin\run_update_check.ps1: everything the About dialog's "Check for updates" decides -- tag normalising, numeric field compare, outcome classification, the components, the YADF tool resolver (UpdateCheckTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.Updates.pas).</summary>
/// <remarks>40 tests: the 39 checks of UpdateCheckTests.dpr (the runner asserts that count too). Q1 builds the program as a child with -$Q+ -$R+ like the runner (the in-process checks run without them). Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_update_check.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4UpdateCheckTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the program's checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs4UpdateCheckCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  DLT.T5cs4.Common,
  System.SysUtils,
  System.Classes,
  DragLint.Plugin.Updates;

const
  CHECKS = 40;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ADetail <> '' then ' (' + ADetail + ')' else ''), ACond);
end;

{ ---- UpdateCheckTests.dpr declarations, verbatim ---- }

procedure TestNormalize;
begin
  Check('1a plain four-field tag survives',
        NormalizeVersionText('1.0.17.0') = '1.0.17.0',  // dl:ok hardcoded-ip-address@4156 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        NormalizeVersionText('1.0.17.0'));  // dl:ok hardcoded-ip-address@b635 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('1b a leading v is stripped',
        NormalizeVersionText('v1.4.0-alpha') = '1.4.0.0',  // dl:ok hardcoded-ip-address@7ac2 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        NormalizeVersionText('v1.4.0-alpha'));
  Check('1c an uppercase V is stripped too',
        NormalizeVersionText('V2.1') = '2.1.0.0',  // dl:ok hardcoded-ip-address@5c4e -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        NormalizeVersionText('V2.1'));
  Check('1d a prerelease suffix is dropped',
        NormalizeVersionText('1.10.1-alpha') = '1.10.1.0',  // dl:ok hardcoded-ip-address@2e4d -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        NormalizeVersionText('1.10.1-alpha'));
  Check('1e build metadata is dropped',
        NormalizeVersionText('1.2.3+build99') = '1.2.3.0',  // dl:ok hardcoded-ip-address@e700 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        NormalizeVersionText('1.2.3+build99'));
  Check('1f missing fields pad with zero, they do not fail',
        NormalizeVersionText('3') = '3.0.0.0',  // dl:ok hardcoded-ip-address@da44 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        NormalizeVersionText('3'));
  { A negative control for the normaliser itself: it must not invent a version
    out of text that has no numbers, or every garbage answer becomes 0.0.0.0
    and compares equal to a genuinely unknown local version. }
  Check('1g non-numeric text does NOT normalise to a version',
        NormalizeVersionText('not-a-release') = '',
        '[' + NormalizeVersionText('not-a-release') + ']');
end;

procedure TestCompare;
begin
  Check('2a equal versions compare equal',
        CompareVersions('1.0.17.0', '1.0.17.0') = 0);  // dl:ok hardcoded-ip-address@d02b -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('2b a higher FIRST field wins regardless of the rest',
        CompareVersions('2.0.0.0', '1.99.99.99') > 0);  // dl:ok hardcoded-ip-address@e8f4 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('2c then the second field',
        CompareVersions('1.5.0.0', '1.4.99.99') > 0);  // dl:ok hardcoded-ip-address@a19e -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('2d then the third',
        CompareVersions('1.0.17.0', '1.0.16.99') > 0);  // dl:ok hardcoded-ip-address@8374 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('2e then the fourth',
        CompareVersions('1.0.0.2', '1.0.0.1') > 0);  // dl:ok hardcoded-ip-address@2293 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

  { THE CASE THAT BREAKS A STRING COMPARE, and the one that is live today. }
  Check('2f 1.10.1 is NEWER than 1.4.0 (string compare says the opposite)',
        CompareVersions('1.10.1.0', '1.4.0.0') > 0,  // dl:ok hardcoded-ip-address@8366 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'got ' + IntToStr(CompareVersions('1.10.1.0', '1.4.0.0')));  // dl:ok hardcoded-ip-address@6983 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('2g and the reverse is negative, not zero',
        CompareVersions('1.4.0.0', '1.10.1.0') < 0);  // dl:ok hardcoded-ip-address@3d25 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

  Check('2h shapes are normalised before comparing',
        CompareVersions('v1.4.0-alpha', '1.4') = 0,
        'a v-prefixed 3-field tag and a bare 2-field one are the same version');
end;

procedure TestIsUpdateAvailable;
var
  Reason: string;
begin
  Check('3a a genuinely newer remote IS an update',
        IsUpdateAvailable('1.0.17.0', '1.0.16.0', Reason));  // dl:ok hardcoded-ip-address@2768 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('3b an equal remote is NOT an update',
        not IsUpdateAvailable('1.0.17.0', '1.0.17.0', Reason));  // dl:ok hardcoded-ip-address@c37b -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

  { LOCAL AHEAD OF REMOTE IS THE LIVE CASE. drag-lint builds 1.10.1-alpha while
    its newest release is v1.4.0-alpha, so this is what the first real click
    will hit. It must not nag, and it must not claim to be "up to date" either
    -- the honest answer is that the local build is ahead. }
  Check('3c a local build AHEAD of the release is NOT an update',
        not IsUpdateAvailable('v1.4.0-alpha', '1.10.1-alpha', Reason));
  Check('3d ... and it says so, rather than "up to date"',
        Pos('ahead', LowerCase(Reason)) > 0,  // dl:ok pos-for-contains@39fa -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        '[' + Reason + ']');

  { A FAILED FETCH MUST NOT RENDER AS "UP TO DATE". That is the one wrong
    answer nobody re-checks. }
  Check('3e an empty remote tag is NOT an update',
        not IsUpdateAvailable('', '1.0.0.0', Reason));  // dl:ok hardcoded-ip-address@218a -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('3f ... and it is reported as UNKNOWN, not as up to date',
        Pos('unknown', LowerCase(Reason)) > 0,  // dl:ok pos-for-contains@a127 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        '[' + Reason + ']');
  Check('3g unparseable remote text is UNKNOWN too',
        (not IsUpdateAvailable('not-a-release', '1.0.0.0', Reason))  // dl:ok hardcoded-ip-address@8114 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        and (Pos('unknown', LowerCase(Reason)) > 0),  // dl:ok pos-for-contains@92f2 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        '[' + Reason + ']');
  Check('3h an unknown LOCAL version is also unknown, not an update',
        (not IsUpdateAvailable('1.0.0.0', '', Reason))  // dl:ok hardcoded-ip-address@1106 -- REVIEWED 2026-12-07 DTEST5C: loopback address of the ported test fixture; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        and (Pos('unknown', LowerCase(Reason)) > 0),  // dl:ok pos-for-contains@92f2 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        '[' + Reason + ']');
end;

procedure TestComponents;
var
  C: TDLComponentInfo;
begin
  Check('4a drag-lint and YADF are both registered',
        Length(DLUpdateComponents) >= 2,
        IntToStr(Length(DLUpdateComponents)));
  for C in DLUpdateComponents do
  begin
    Check('4b ' + C.DisplayName + ' names a repo', C.Repo <> '');
    Check('4c ' + C.DisplayName + ' has a releases URL', Pos('github.com', C.ReleasesUrl) > 0);  // dl:ok pos-for-contains@0c95 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('4d ' + C.DisplayName + ' has a changelog URL', Pos('CHANGELOG', C.ChangelogUrl) > 0);  // dl:ok pos-for-contains@be01 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  end;
end;

procedure TestResolveYadfTool;
const
  BPL32 = 'C:\Projects\YADF\Win32\Debug\EXE\YADFOT.bpl';  // dl:ok hardcoded-absolute-path@26d3 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  R64   = 'C:\Projects\YADF\Win64\Release\EXE\YADF.exe';  // dl:ok hardcoded-absolute-path@0870 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  D64   = 'C:\Projects\YADF\Win64\Debug\EXE\YADF.exe';  // dl:ok hardcoded-absolute-path@3365 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
var
  Files: TStringList;
  Ex   : TPathExists;
  Srch : TPathSearch;
begin
  Files:= TStringList.Create;
  try
    Files.CaseSensitive:= False;
    Ex   := function(const P: string): Boolean begin Result:= Files.IndexOf(P) >= 0; end;
    Srch := function(const F: string): string
            begin
              if Files.IndexOf('D:\tools\' + F) >= 0 then Result:= 'D:\tools\' + F else Result:= '';  // dl:ok hardcoded-absolute-path@1b49, ifthen-to-if-expression@1b49 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
            end;

    Check('5a nothing anywhere -> empty', ResolveYadfTool(BPL32, 'YADF.exe', Ex, Srch) = '');

    Files.Add('C:\Projects\YADF\Win32\Debug\EXE\YADF.exe');  // dl:ok hardcoded-absolute-path@d86b -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('5b beside the BPL wins (release zip layout)',
          ResolveYadfTool(BPL32, 'YADF.exe', Ex, Srch) = 'C:\Projects\YADF\Win32\Debug\EXE\YADF.exe');  // dl:ok hardcoded-absolute-path@eed1 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

    Files.Clear;
    Files.Add(D64);
    Check('5c Win32 BPL dir -> repo Win64 Debug when no Release',
          ResolveYadfTool(BPL32, 'YADF.exe', Ex, Srch) = D64);

    Files.Add(R64);
    Check('5d Release is preferred over Debug',
          ResolveYadfTool(BPL32, 'YADF.exe', Ex, Srch) = R64);
    Check('5e a Win64 BPL dir resolves the same repo layout',
          ResolveYadfTool('C:\Projects\YADF\Win64\Debug\EXE\YADFOT-Win64.bpl', 'YADF.exe', Ex, Srch) <> '');  // dl:ok hardcoded-absolute-path@4ed4 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

    Files.Clear;
    Files.Add('D:\tools\YADF.exe');  // dl:ok hardcoded-absolute-path@eef9 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('5f PATH is the last resort',
          ResolveYadfTool(BPL32, 'YADF.exe', Ex, Srch) = 'D:\tools\YADF.exe');  // dl:ok hardcoded-absolute-path@1771 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('5g a BPL outside the repo layout still falls to PATH',
          ResolveYadfTool('C:\Program Files\YADF\YADFOT-Win32.bpl', 'YADF.exe', Ex, Srch) = 'D:\tools\YADF.exe');  // dl:ok hardcoded-absolute-path@2a97 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

    Files.Clear;
    Files.Add(D64);
    Check('5h the exe name is honoured (YADFSetup not found when only YADF exists)',
          ResolveYadfTool(BPL32, 'YADFSetup.exe', Ex, Srch) = '');
    Check('5i no BPL registered -> PATH only',
          ResolveYadfTool('', 'YADF.exe', Ex, Srch) = '');
  finally
    Files.Free;
  end;
end;

/// <summary>UpdateCheckTests.dpr main block, verbatim apart from the console output.</summary>
procedure RunProgram;

begin
  try
      TestNormalize;
      TestCompare;
      TestIsUpdateAvailable;
      TestComponents;
      TestResolveYadfTool;
  except
    on E: Exception do
      S3Check('unhandled ' + E.ClassName + ': ' + E.Message, False);
  end;
end;

/// <summary>The runner's own build: the program compiled with -$Q+ -$R+ (the BPL's overflow and range checks, which DLTester does not have) must pass 39/0 too.</summary>
procedure RunChecked;
begin
  var Code: Integer;
  var Last: string;
  S4BuildRunChecked('tests\UpdateCheckTests.dpr', 't5cs4update', Code, Last);
  Check('Q1 the program built with -$Q+ -$R+ passes (39 checks)', (Code = 0) and SameText(Last, '39 passed, 0 failed'), 'exit ' + IntToStr(Code) + ', ' + Last);
end;
procedure TDLT5cs4UpdateCheckTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    RunProgram;
    RunChecked;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4UpdateCheckTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4UpdateCheckTest.T5cs4UpdateCheckCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4UpdateCheckCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4UpdateCheckTest);

end.