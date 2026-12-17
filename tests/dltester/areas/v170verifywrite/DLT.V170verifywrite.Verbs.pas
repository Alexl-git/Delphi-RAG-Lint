unit DLT.V170verifywrite.Verbs;

/// <summary>1.70 LSPV-2: with --verify-edits, rename and lint --fix --apply show the new texts to the real DelphiLSP before
/// they write: a new compile error means that nothing is written.</summary>
/// <remarks>Project: DLT.V170verifyedit.Demo. Its .dproj builds nothing, so writes use the rename test seam and
/// --no-compile-gate: what stops a write here is the check, never a build. Each refusal has a control run without the flag
/// that does write. Category v170verifywrite.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>rename --verify-edits and lint --fix --apply --verify-edits, end to end.</summary>
  [TestFixture]
  [Category('v170verifywrite')]
  TDLV170VerifyWriteTest = class
  strict private
    FFx  : TC4Fx;
    FSeam: string;
    function Rename(const pTo: string; const pExtra: TArray<string>): TC4Res;
    function FixConst(const pExtra: TArray<string>): TC4Res;
    procedure AddClash;
    procedure AddFixerTrap;
    procedure Unchanged(const pRes: TC4Res; const pNames: TArray<string>);
  public
    /// <summary>The project, and the rename test seam.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the project and restores the seam.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A good rename over three units: checked with its dependant, then written.</summary>
    [Test] procedure R1_GoodRename;
    /// <summary>The new name clashes with a unit the index does not know yet: the error and its place, nothing written.</summary>
    [Test] procedure R2_CollidingRename;
    /// <summary>An error that was there before does not stop a good rename.</summary>
    [Test] procedure R3_OldErrorDoesNotBlock;
    /// <summary>The same old error does not hide the clash.</summary>
    [Test] procedure R4_OldErrorAndNewError;
    /// <summary>No settings file: says not verified and writes; --verify-strict writes nothing, exit 2.</summary>
    [Test] procedure R5_NoSettings;
    /// <summary>No answer in time: the same.</summary>
    [Test] procedure R6_Timeout;
    /// <summary>--verify-strict writes an edit that was fully verified.</summary>
    [Test] procedure R7_StrictWritesAVerifiedEdit;
    /// <summary>A run that writes nothing says that nothing was checked.</summary>
    [Test] procedure R8_DryRunSaysNothingWasChecked;
    /// <summary>A parameter rename changes no interface part: only its own unit is checked, and the line says so.</summary>
    [Test] procedure R9_LocalRenameChecksOneUnit;
    /// <summary>A fix that is right in its unit and breaks another one: nothing written, exit 1.</summary>
    [Test] procedure F1_FixBreaksADependant;
    /// <summary>The same with --json: applied is false.</summary>
    [Test] procedure F2_FixRefusedInJson;
    /// <summary>The same fix without that dependant is written.</summary>
    [Test] procedure F3_GoodFix;
    /// <summary>No settings file: the fix is written with a warning; strict refuses.</summary>
    [Test] procedure F4_NoSettings;
    /// <summary>Wrong use: without --fix, and --verify-strict with a fix that has its own gate.</summary>
    [Test] procedure F5_Refusals;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  DLT.V170verifyedit.Demo;

const
  SEAM = 'DRAGLINT_RENAME_TEST_UNGATED';
  GOOD = 'Twofold';
  CLASH = 'Doubled';
  UNIT_FAR = 'DemoFar.pas';
  PROGRAM_FILE = 'Demo.dpr';
  EXIT_ERRORS = 1;
  EXIT_NOT_VERIFIED = 2;
  VERIFY = '--verify-edits';
  STRICT = '--verify-strict';
  SAYS_OK = 'verify-edits: OK for what was checked';
  SAYS_NOT = 'verify-edits: NOT VERIFIED';

procedure TDLV170VerifyWriteTest.Setup;
begin
  FSeam:= GetEnvironmentVariable(SEAM);
  SetEnvironmentVariable(SEAM, '1');
  FFx:= NewDemo('v170-verifywrite');
  FFx.OutOnly:= False;
end;

procedure TDLV170VerifyWriteTest.TearDown;
begin
  FreeAndNil(FFx);
  SetEnvironmentVariable(SEAM, PChar(FSeam));
end;

function TDLV170VerifyWriteTest.Rename(const pTo: string; const pExtra: TArray<string>): TC4Res;
begin
  FFx.Snapshot([UNIT_BASE, UNIT_USER, UNIT_FAR, PROGRAM_FILE]);
  var Args: TArray<string>:= ['rename', '--kind', 'symbol', '--name', 'DemoBase.Twice', '--to', pTo, '--db', FFx.P(DEMO_DB), '--apply', '--no-backup'];
  Result:= FFx.Run(Args + pExtra);
end;

function TDLV170VerifyWriteTest.FixConst(const pExtra: TArray<string>): TC4Res;
begin
  FFx.Snapshot([UNIT_BASE, UNIT_USER]);
  var Args: TArray<string>:= ['lint', FFx.P(UNIT_BASE), '--db', FFx.P(DEMO_DB), '--fix', '--fix-rule', 'missing-const-param', '--no-compile-gate', '--no-backup'];
  Result:= FFx.Run(Args + pExtra);
end;

procedure TDLV170VerifyWriteTest.Unchanged(const pRes: TC4Res; const pNames: TArray<string>);
begin
  for var N in pNames do
    Assert.AreEqual(TEncoding.ASCII.GetString(FFx.Orig(N)), FFx.Text(N), N + ' is not written; ' + pRes.Out);
end;

{ DemoLate joins the project after it was indexed. It has a constant of the new name, and Demo.dpr uses it last. }
procedure TDLV170VerifyWriteTest.AddClash;
begin
  FFx.Put('DemoLate.pas', 'unit DemoLate;' + LF + 'interface' + LF + 'const' + LF + '  Doubled = 1;' + LF + 'implementation' + LF + 'end.' + LF);
  FFx.Put(PROGRAM_FILE, FFx.Text(PROGRAM_FILE).Replace('''DemoFar.pas'';', '''DemoFar.pas'', DemoLate in ''DemoLate.pas'';'));
end;

{ DemoBase gets a routine whose string parameter wants const, DemoUser a procedure variable of exactly the old shape. }
procedure TDLV170VerifyWriteTest.AddFixerTrap;
begin
  FFx.Put(UNIT_BASE, SRC_BASE.Replace('implementation' + LF, 'procedure Show(Text: string);' + LF + 'implementation' + LF + 'procedure Show(Text: string);' + LF +
    'begin' + LF + '  Writeln(Text);' + LF + 'end;' + LF));
  IndexDemo(FFx);
end;

procedure TDLV170VerifyWriteTest.R1_GoodRename;
begin
  var R: TC4Res:= Rename(GOOD, [VERIFY]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains(SAYS_OK), R.Out);
  Assert.IsTrue(R.Out.Contains('3 edited unit(s) and 1 of 1 dependant(s)'), R.Out);
  for var N in [UNIT_BASE, UNIT_USER, PROGRAM_FILE] do Assert.IsTrue(FFx.Text(N).Contains('Twofold(') and not FFx.Text(N).Contains('Twice('), N + '; ' + R.Out);
end;

procedure TDLV170VerifyWriteTest.R2_CollidingRename;
begin
  AddClash;
  var R: TC4Res:= Rename(CLASH, [VERIFY]);
  Assert.AreEqual(EXIT_ERRORS, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('Demo.dpr(7): Error E'), R.Out);
  Assert.IsTrue(R.Out.Contains('refused [verify-edits]'), R.Out);
  Unchanged(R, [UNIT_BASE, UNIT_USER, PROGRAM_FILE]);
  R:= Rename(CLASH, nil);
  Assert.AreEqual(0, R.Code, 'control: without the flag the same rename is written; ' + R.Out);
  Assert.IsTrue(FFx.Text(PROGRAM_FILE).Contains('Doubled('), R.Out);
end;

procedure TDLV170VerifyWriteTest.R3_OldErrorDoesNotBlock;
begin
  FFx.Put(UNIT_USER, FFx.Text(UNIT_USER).Replace('end.', 'function Broken: Integer;' + LF + 'begin' + LF + '  Result:= Nope;' + LF + 'end;' + LF + 'end.'));
  IndexDemo(FFx);
  var R: TC4Res:= Rename(GOOD, [VERIFY]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('there before the edit'), R.Out);
  Assert.IsTrue(FFx.Text(UNIT_USER).Contains('Twofold(3)'), R.Out);
end;

procedure TDLV170VerifyWriteTest.R4_OldErrorAndNewError;
begin
  AddClash;
  FFx.Put(PROGRAM_FILE, FFx.Text(PROGRAM_FILE).Replace('end.', '  Nope;' + LF + 'end.'));
  var R: TC4Res:= Rename(CLASH, [VERIFY]);
  Assert.AreEqual(EXIT_ERRORS, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('Demo.dpr(7): Error E'), R.Out);
  Assert.IsFalse(R.Out.Contains('Demo.dpr(8)'), 'the old error is not called new; ' + R.Out);
  Unchanged(R, [UNIT_BASE, UNIT_USER, PROGRAM_FILE]);
end;

procedure TDLV170VerifyWriteTest.R5_NoSettings;
begin
  TFile.Delete(FFx.P(CFG));
  var R: TC4Res:= Rename(GOOD, [STRICT]);
  Assert.AreEqual(EXIT_NOT_VERIFIED, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains(SAYS_NOT), R.Out);
  Unchanged(R, [UNIT_BASE, UNIT_USER, PROGRAM_FILE]);
  R:= Rename(GOOD, [VERIFY]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains(SAYS_NOT) and R.Out.Contains('Generate LSP Config'), R.Out);
  Assert.IsTrue(FFx.Text(UNIT_BASE).Contains('Twofold('), R.Out);
end;

procedure TDLV170VerifyWriteTest.R6_Timeout;
begin
  var R: TC4Res:= Rename(GOOD, [STRICT, '--timeout-ms', '1']);
  Assert.AreEqual(EXIT_NOT_VERIFIED, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains(SAYS_NOT) and R.Out.Contains('did not answer within 1 ms'), R.Out);
  Unchanged(R, [UNIT_BASE, UNIT_USER, PROGRAM_FILE]);
  R:= Rename(GOOD, [VERIFY, '--timeout-ms', '1']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains(SAYS_NOT), R.Out);
  Assert.IsTrue(FFx.Text(UNIT_BASE).Contains('Twofold('), R.Out);
end;

procedure TDLV170VerifyWriteTest.R7_StrictWritesAVerifiedEdit;
begin
  var R: TC4Res:= Rename(GOOD, [STRICT]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains(SAYS_OK), R.Out);
  Assert.IsTrue(FFx.Text(UNIT_BASE).Contains('Twofold('), R.Out);
end;

procedure TDLV170VerifyWriteTest.R8_DryRunSaysNothingWasChecked;
begin
  var R: TC4Res:= Rename(GOOD, [VERIFY, '--plan']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('nothing was checked'), R.Out);
  Unchanged(R, [UNIT_BASE, UNIT_USER, PROGRAM_FILE]);
end;

procedure TDLV170VerifyWriteTest.R9_LocalRenameChecksOneUnit;
begin
  var R: TC4Res:= FFx.Run(['rename', '--kind', 'param', '--in', FFx.P(UNIT_FAR), '--line', '9', '--col', '3', '--to', 'Keeper', '--db', FFx.P(DEMO_DB), '--apply', '--no-backup', VERIFY]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('no interface part changes'), R.Out);
  Assert.IsTrue(FFx.Text(UNIT_FAR).Contains('Keeper.Item'), R.Out);
end;

procedure TDLV170VerifyWriteTest.F1_FixBreaksADependant;
begin
  AddFixerTrap;
  FFx.Put(UNIT_USER, FFx.Text(UNIT_USER).Replace('end.', 'var' + LF + '  Hook: procedure(Text: string) = Show;' + LF + 'end.'));
  IndexDemo(FFx);
  var R: TC4Res:= FixConst(['--apply', VERIFY]);
  Assert.AreEqual(EXIT_ERRORS, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('DemoUser.pas(16): Error E'), R.Out);
  Assert.IsTrue(R.Out.Contains('REFUSED (verify-edits)'), R.Out);
  Unchanged(R, [UNIT_BASE, UNIT_USER]);
  R:= FixConst(['--apply']);
  Assert.AreEqual(0, R.Code, 'control: without the flag the same fix is written; ' + R.Out);
  Assert.IsTrue(FFx.Text(UNIT_BASE).Contains('const Text'), R.Out);
end;

procedure TDLV170VerifyWriteTest.F2_FixRefusedInJson;
begin
  AddFixerTrap;
  FFx.Put(UNIT_USER, FFx.Text(UNIT_USER).Replace('end.', 'var' + LF + '  Hook: procedure(Text: string) = Show;' + LF + 'end.'));
  IndexDemo(FFx);
  FFx.OutOnly:= True;
  var R: TC4Res:= FixConst(['--apply', '--json', VERIFY]);
  Assert.AreEqual(EXIT_ERRORS, R.Code, R.Out);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.Out.Substring(R.Out.IndexOf('[')));
  try
    Assert.IsTrue(J is TJSONArray, R.Out);
    Assert.AreEqual('false', Str((J as TJSONArray)[0], 'applied'), R.Out);
  finally
    J.Free;
  end;
  Unchanged(R, [UNIT_BASE]);
end;

procedure TDLV170VerifyWriteTest.F3_GoodFix;
begin
  AddFixerTrap;
  var R: TC4Res:= FixConst(['--apply', STRICT]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains(SAYS_OK), R.Out);
  Assert.IsTrue(R.Out.Contains('1 edited unit(s) and 3 of 3 dependant(s)'), R.Out);
  Assert.IsTrue(FFx.Text(UNIT_BASE).Contains('const Text'), R.Out);
end;

procedure TDLV170VerifyWriteTest.F4_NoSettings;
begin
  AddFixerTrap;
  TFile.Delete(FFx.P(CFG));
  var R: TC4Res:= FixConst(['--apply', STRICT]);
  Assert.AreEqual(EXIT_NOT_VERIFIED, R.Code, R.Out);
  Unchanged(R, [UNIT_BASE]);
  R:= FixConst(['--apply', VERIFY]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains(SAYS_NOT), R.Out);
  Assert.IsTrue(FFx.Text(UNIT_BASE).Contains('const Text'), R.Out);
end;

procedure TDLV170VerifyWriteTest.F5_Refusals;
begin
  var R: TC4Res:= FFx.Run(['lint', FFx.P(UNIT_BASE), VERIFY]);
  Assert.AreEqual(EXIT_NOT_VERIFIED, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('needs --fix'), R.Out);
  R:= FFx.Run(['lint', FFx.P(UNIT_BASE), '--db', FFx.P(DEMO_DB), '--fix', '--fix-rule', 'redundant-cast', '--apply', STRICT]);
  Assert.AreEqual(EXIT_NOT_VERIFIED, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('does not check the redundant-cast fix'), R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170VerifyWriteTest);

end.
