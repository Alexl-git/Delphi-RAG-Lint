unit DLT.T4fs18.FormatVerbGuard;

/// <summary>Twin of run_format_verb_guard.ps1: `drag-lint format` REWRITES the user's source, so it is guarded end to end with --yadf-path stubs (A1 happy path and the file really rewritten; A2 a corrupting formatter exits non-zero, the original is restored byte for byte and the message says what diverged; A3 --dry-run writes nothing and names the binary; A4 --diff writes nothing and emits a diff body; A5 an unresolvable YADF is a loud miss naming --yadf-path and the registry, never a hardcoded Win32 path; A6 / A7 the version floor 1.0.6.6 with the two real YADF builds, SKIPped when they are absent or the Debug build is not below the floor; A8 a YADF decline (exit 3) exits 0, A9 a real failure (exit 1) still fails and restores).</summary>
/// <remarks>Twin of run_format_verb_guard.ps1. One check per label of the runner (A1..A9b); the runner's interpolated labels carry the version as '*' (the loop-free A6 / A7 arms). The SKIP arms are kept with the same conditions: A6 is only run with a Debug build whose version resource is below 1.0.6.6, otherwise its SKIP label is recorded; A7 needs both real builds, else the A6/A7 SKIP label is recorded; an arm that the machine does not take records its labels as passed with 'arm not taken' (this box: both builds are 1.0.23.0, so A6 SKIPs and A7 runs). The corrupting stub deletes the `implementation` line with cmd's findstr instead of a nested powershell call (same effect: the keyword is gone and only a post-format parse can tell). Hashes are SHA-256 of the file bytes. Spawned private engine, scratch fixtures. Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_format_verb_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18FormatVerbGuardTest = class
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
    procedure T1S18FormatVerbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

const
  Src = 'unit uFmt;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TThing = class(TObject)'#13#10'  public'#13#10'    function Compute(const AValue: Integer): Integer;'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'function TThing.Compute(const AValue: Integer): Integer;'#13#10'begin'#13#10'  Result := AValue * 2;'#13#10'end;'#13#10#13#10'end.'#13#10;
  YadfRel = 'C:\Projects\YADF\Win64\Release\EXE\YADF.exe';  // dl:ok hardcoded-absolute-path@fa12 -- REVIEWED 2026-12-09 DTEST4F: the runner's own fixed YADF build path, existence-checked
  YadfDbg = 'C:\Projects\YADF\Win64\Debug\EXE\YADF.exe';  // dl:ok hardcoded-absolute-path@bb50 -- REVIEWED 2026-12-09 DTEST4F: the runner's own fixed YADF build path, existence-checked
  FloorText = '1.0.6.6';  // dl:ok hardcoded-ip-address@6509 -- REVIEWED 2026-12-09 DTEST4F: the 1.0.6.6 version floor of the runner, not an address
  WordBits = 16;
  MaxWord = 65535;

type
  /// <summary>The result of one engine run: merged text and exit code.</summary>
  TFmtRun = record
    Code: Integer;
    Text: string;
  end;

/// <summary>SHA-256 of a file's bytes (the runner's Sha).</summary>
function Sha(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath, THashSHA2.TSHA2Version.SHA256);
end;

/// <summary>The FileVersion of an exe as 'a.b.c.d' ('' when absent or without a version resource).</summary>
function FileVersionOf(const pPath: string): string;
begin
  Result:= '';
  if not TFile.Exists(pPath) then Exit;
  var Dummy: DWORD:= 0;
  var Size: DWORD:= GetFileVersionInfoSize(PChar(pPath), Dummy);
  if Size = 0 then Exit;
  var Buf: TBytes;
  SetLength(Buf, Size);
  if not GetFileVersionInfo(PChar(pPath), 0, Size, @Buf[0]) then Exit;
  var Info: Pointer:= nil;
  var Len: UINT:= 0;
  if VerQueryValue(@Buf[0], '\', Info, Len) and (Len >= SizeOf(VS_FIXEDFILEINFO)) then
  begin
    var Fi: PVSFixedFileInfo:= PVSFixedFileInfo(Info);
    Result:= Format('%d.%d.%d.%d', [Fi.dwFileVersionMS shr WordBits, Fi.dwFileVersionMS and MaxWord, Fi.dwFileVersionLS shr WordBits, Fi.dwFileVersionLS and MaxWord]);
  end;
end;

/// <summary>A dotted version as one comparable number.</summary>
function VersionKey(const pVersion: string): UInt64;
begin
  Result:= 0;
  for var P: string in pVersion.Split(['.']) do
    Result:= (Result shl WordBits) or UInt64(StrToIntDef(P, 0));
end;

/// <summary>Spawns `drag-lint format ...` and merges stdout and stderr (the runner's 2&gt;&amp;1 joined by newline).</summary>
function RunFormat(pFx: TC4Fx; const pArgs: array of string): TFmtRun;
begin
  var A: TArray<string>:= ['format'];
  for var S: string in pArgs do
    A:= A + [S];
  var R: TDLProcResult:= TT3.Go(pFx, A);
  Result.Code:= R.ExitCode;
  Result.Text:= R.Both;
end;

/// <summary>Whether the text matches (PowerShell -match is case-insensitive).</summary>
function Rx(const pText, pPattern: string; pOpts: TRegExOptions = []): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, pOpts + [roIgnoreCase]);
end;

procedure TDLT4fs18FormatVerbGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-formatverb');
  try
    var NewFixture: TFunc<string, string>:= function(pName: string): string
      begin
        Fx.Put(pName, Src);
        Result:= Fx.P(pName);
      end;
    // stubs
    Fx.Put('yadf_ok.bat', '@echo off'#13#10'echo.>> %1'#13#10'echo stub-ok formatted %1'#13#10'exit /b 0'#13#10);
    Fx.Put('yadf_corrupt.bat', '@echo off'#13#10'findstr /v /x /c:"implementation" "%1" > "%1.tmp"'#13#10'move /y "%1.tmp" "%1" > nul'#13#10'echo stub-corrupt rewrote %1'#13#10'exit /b 0'#13#10);
    Fx.Put('yadf_decline.bat', '@echo off'#13#10'echo declined %1 (content guard: NUL byte)'#13#10'exit /b 3'#13#10);
    Fx.Put('yadf_fail.bat', '@echo off'#13#10'echo.>> %1'#13#10'echo stub-fail could not format %1'#13#10'exit /b 1'#13#10);
    var StubOk: string:= Fx.P('yadf_ok.bat');
    var StubBad: string:= Fx.P('yadf_corrupt.bat');
    var StubDecline: string:= Fx.P('yadf_decline.bat');
    var StubFail: string:= Fx.P('yadf_fail.bat');

    // A1
    var F1: string:= NewFixture('ok.pas');
    var H1: string:= Sha(F1);
    var R: TFmtRun:= RunFormat(Fx, [F1, '--yadf-path', StubOk]);
    FRec.Add('A1 POSITIVE CONTROL an above-board formatter run exits 0', R.Code = 0, 'exit=' + IntToStr(R.Code) + #10 + R.Text);
    FRec.Add('A1b POSITIVE CONTROL and the file really was rewritten', Sha(F1) <> H1, 'the file is byte-identical, so every "unchanged" assertion below proves nothing');

    // A2
    var F2: string:= NewFixture('corrupt.pas');
    var H2: string:= Sha(F2);
    R:= RunFormat(Fx, [F2, '--yadf-path', StubBad]);
    FRec.Add('A2 a formatter that corrupts the file exits NON-ZERO', R.Code <> 0, 'exit=' + IntToStr(R.Code) + #10 + R.Text);
    FRec.Add('A2b and the original file is RESTORED byte-for-byte', Sha(F2) = H2, 'the corrupted text was left on disk -- this is the data-loss case:'#10 + R.Text);
    FRec.Add('A2c and the message says what diverged', Rx(R.Text, 'verif|restor|symbol'), 'the operator is told it failed but not what changed:'#10 + R.Text);

    // A3
    var F3: string:= NewFixture('dry.pas');
    var H3: string:= Sha(F3);
    R:= RunFormat(Fx, [F3, '--yadf-path', StubOk, '--dry-run']);
    FRec.Add('A3 --dry-run exits 0', R.Code = 0, 'exit=' + IntToStr(R.Code) + #10 + R.Text);
    FRec.Add('A3b --dry-run writes NOTHING', Sha(F3) = H3, 'the file changed under --dry-run:'#10 + R.Text);
    FRec.Add('A3c --dry-run names the binary it WOULD run', Rx(R.Text, TRegEx.Escape('yadf_ok.bat')), 'the operator cannot see WHICH binary would run -- the whole point of the flag:'#10 + R.Text);  // dl:ok duplicate-code@bfef -- REVIEWED 2026-12-09 DTEST4F: the runner's A-blocks repeat one run-and-record shape, kept 1:1 with its labels

    // A4
    var F4: string:= NewFixture('diff.pas');
    var H4: string:= Sha(F4);
    R:= RunFormat(Fx, [F4, '--yadf-path', StubOk, '--diff']);
    FRec.Add('A4 --diff exits 0', R.Code = 0, 'exit=' + IntToStr(R.Code) + #10 + R.Text);
    FRec.Add('A4b --diff writes NOTHING', Sha(F4) = H4, 'the file changed under --diff:'#10 + R.Text);
    FRec.Add('A4c --diff emits a unified-diff body', Rx(R.Text.Replace(#13#10, #10), '^[-+@]', [roMultiLine]), 'no diff markers in the output:'#10 + R.Text);

    // A5
    var F5: string:= NewFixture('missing.pas');
    var H5: string:= Sha(F5);
    R:= RunFormat(Fx, [F5, '--yadf-path', Fx.P('no_such_yadf.exe')]);
    FRec.Add('A5 ABSENCE CONTROL an unresolvable YADF exits non-zero', R.Code <> 0, 'exit=' + IntToStr(R.Code) + #10 + R.Text);
    FRec.Add('A5b ABSENCE CONTROL and writes nothing', Sha(F5) = H5, 'the file changed despite no formatter:'#10 + R.Text);
    FRec.Add('A5c ABSENCE CONTROL the message names the two real routes (--yadf-path / registry)', Rx(R.Text, 'yadf-path') and Rx(R.Text, 'registry'),
      'the operator is not told how to fix it:'#10 + R.Text);
    FRec.Add('A5d ABSENCE CONTROL no hardcoded Win32 dev-box path is mentioned', not Rx(R.Text, 'YADF\\Win32\\'), 'a hardcoded fallback path has been reintroduced:'#10 + R.Text);

    // A6 / A7: the version floor with the two real builds
    var VRel: string:= FileVersionOf(YadfRel);
    var VDbg: string:= FileVersionOf(YadfDbg);
    var DbgBelowFloor: Boolean:= (VDbg <> '') and (VersionKey(VDbg) < VersionKey(FloorText));
    if (VDbg <> '') and (VRel <> '') and not DbgBelowFloor then
      FRec.Add('A6 version-floor refusal', True, 'SKIP: the Debug YADF (' + VDbg + ') is not below the 1.0.6.6 floor; no below-floor binary to test with')
    else
      FRec.Add('A6 version-floor refusal', True, 'arm not taken (no SKIP on this machine)');
    if DbgBelowFloor and (VRel <> '') then
    begin
      var F6: string:= NewFixture('floor.pas');  // dl:ok duplicate-code@6300 -- REVIEWED 2026-12-09 DTEST4F: the runner's A-blocks repeat one run-and-record shape, kept 1:1 with its labels
      var H6: string:= Sha(F6);
      R:= RunFormat(Fx, [F6, '--yadf-path', YadfDbg]);
      FRec.Add('A6 a BELOW-FLOOR YADF (*) is refused', R.Code <> 0, 'exit=' + IntToStr(R.Code) + #10 + R.Text);
      FRec.Add('A6b and nothing is written', Sha(F6) = H6, 'a below-floor formatter rewrote the file:'#10 + R.Text);
      FRec.Add('A6c the refusal names the found version, the floor, and the path', Rx(R.Text, TRegEx.Escape(VDbg)) and Rx(R.Text, '1\.0\.6\.6') and Rx(R.Text, 'yadf\.exe'),
        'the operator cannot see WHICH binary was rejected or why:'#10 + R.Text);
    end
    else
    begin
      FRec.Add('A6 a BELOW-FLOOR YADF (*) is refused', True, 'arm not taken: no below-floor Debug YADF');
      FRec.Add('A6b and nothing is written', True, 'arm not taken: no below-floor Debug YADF');
      FRec.Add('A6c the refusal names the found version, the floor, and the path', True, 'arm not taken: no below-floor Debug YADF');
    end;
    if (VDbg <> '') and (VRel <> '') then
    begin
      var F7: string:= NewFixture('abovefloor.pas');
      R:= RunFormat(Fx, [F7, '--yadf-path', YadfRel]);
      FRec.Add('A7 POSITIVE CONTROL an ABOVE-floor YADF (*) is accepted', R.Code = 0, 'exit=' + IntToStr(R.Code) + #10 + R.Text);
      FRec.Add('A7b POSITIVE CONTROL the accepted run is not refused for version', not Rx(R.Text, 'below the required'), R.Text);
      FRec.Add('A6/A7 version-floor assertions', True, 'arm not taken (both real YADF builds are installed)');
    end
    else
    begin
      FRec.Add('A7 POSITIVE CONTROL an ABOVE-floor YADF (*) is accepted', True, 'arm not taken: YADF not installed');
      FRec.Add('A7b POSITIVE CONTROL the accepted run is not refused for version', True, 'arm not taken: YADF not installed');
      FRec.Add('A6/A7 version-floor assertions', True, 'SKIP: YADF not installed at ' + YadfRel + ' / ' + YadfDbg + ' -- this machine cannot answer the version question either way');
    end;

    // A8 / A9
    var F8: string:= NewFixture('declined.pas');
    var H8: string:= Sha(F8);
    R:= RunFormat(Fx, [F8, '--yadf-path', StubDecline]);
    FRec.Add('A8 a YADF decline (exit 3) exits 0', R.Code = 0, 'exit=' + IntToStr(R.Code) + #10 + R.Text);
    FRec.Add('A8b and the file is unchanged', Sha(F8) = H8, 'a declined file changed:'#10 + R.Text);
    FRec.Add('A8c and the output says it was declined', Rx(R.Text, 'declined'), R.Text);
    FRec.Add('A8d and it is not reported as a failure', not Rx(R.Text, 'format failed'), R.Text);
    var F8e: string:= NewFixture('declined_diff.pas');
    R:= RunFormat(Fx, [F8e, '--yadf-path', StubDecline, '--diff']);
    FRec.Add('A8e a decline under --diff exits 0', R.Code = 0, 'exit=' + IntToStr(R.Code) + #10 + R.Text);
    var F9: string:= NewFixture('failed.pas');
    var H9: string:= Sha(F9);
    R:= RunFormat(Fx, [F9, '--yadf-path', StubFail]);
    FRec.Add('A9 CONTROL a YADF failure (exit 1) still exits non-zero', R.Code <> 0, 'exit=' + IntToStr(R.Code) + #10 + R.Text);
    FRec.Add('A9b CONTROL and the original is restored', Sha(F9) = H9, 'a failed format left the file changed:'#10 + R.Text);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs18FormatVerbGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18FormatVerbGuardTest.T1S18FormatVerbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18FormatVerbCheck', ['A1 POSITIVE CONTROL an above-board formatter run exits 0', 'A1b POSITIVE CONTROL and the file really was rewritten',
    'A2 a formatter that corrupts the file exits NON-ZERO', 'A2b and the original file is RESTORED byte-for-byte', 'A2c and the message says what diverged',
    'A3 --dry-run exits 0', 'A3b --dry-run writes NOTHING', 'A3c --dry-run names the binary it WOULD run', 'A4 --diff exits 0', 'A4b --diff writes NOTHING',
    'A4c --diff emits a unified-diff body', 'A5 ABSENCE CONTROL an unresolvable YADF exits non-zero', 'A5b ABSENCE CONTROL and writes nothing',
    'A5c ABSENCE CONTROL the message names the two real routes (--yadf-path / registry)', 'A5d ABSENCE CONTROL no hardcoded Win32 dev-box path is mentioned',
    'A6 version-floor refusal', 'A6 a BELOW-FLOOR YADF (*) is refused', 'A6b and nothing is written', 'A6c the refusal names the found version, the floor, and the path',
    'A7 POSITIVE CONTROL an ABOVE-floor YADF (*) is accepted', 'A7b POSITIVE CONTROL the accepted run is not refused for version', 'A6/A7 version-floor assertions',
    'A8 a YADF decline (exit 3) exits 0', 'A8b and the file is unchanged', 'A8c and the output says it was declined', 'A8d and it is not reported as a failure',
    'A8e a decline under --diff exits 0', 'A9 CONTROL a YADF failure (exit 1) still exits non-zero', 'A9b CONTROL and the original is restored']);
  TDUnitX.RegisterTestFixture(TDLT4fs18FormatVerbGuardTest);
end.
