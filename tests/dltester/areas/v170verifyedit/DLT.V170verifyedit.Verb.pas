unit DLT.V170verifyedit.Verb;

/// <summary>1.70 LSPV-4: `verify-edit` asks the real DelphiLSP for the compile errors of an edited unit and of the units
/// that depend on it, and never says ok for something it did not check.</summary>
/// <remarks>Each test runs the verb, which starts and stops Studio 37.0 bin64\DelphiLSP.exe, on a private project:
/// Demo.dpr and DemoUser use DemoBase; DemoFar uses only DemoUser but calls a method of a DemoBase class (an indirect
/// dependant, which only the index knows). Category v170verifyedit.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The verb, end to end.</summary>
  [TestFixture]
  [Category('v170verifyedit')]
  TDLV170VerifyEditTest = class
  strict private
    FFx: TC4Fx;
    class function Base(const pOld, pNew: string): string; static;
    function Verify(const pUnit: string; const pExtra: TArray<string>): TC4Res;
    function Session(const pSteps: TArray<string>; const pBefore: TArray<string>): TArray<string>;
  public
    /// <summary>The project, its settings file and its index.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes them.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A clean edit: ok, exit 0, the unit and all three dependants checked.</summary>
    [Test] procedure V1_CleanEdit;
    /// <summary>An error in the edited unit: errors, exit 1, its place; the dependants are named as not checked.</summary>
    [Test] procedure V2_ErrorInTheEditedUnit;
    /// <summary>A changed signature: the edited unit is clean, the errors are in the two units that call it.</summary>
    [Test] procedure V3_ErrorOnlyInDependants;
    /// <summary>A changed method used by a unit that does not use the edited one: found through the index.</summary>
    [Test] procedure V4_ErrorInAnIndirectDependant;
    /// <summary>No index: the direct dependants are checked, the answer is incomplete (exit 3), not ok.</summary>
    [Test] procedure V5_NoIndexIsIncomplete;
    /// <summary>No settings file: not checked, exit 2, the reason and what writes the file.</summary>
    [Test] procedure V6_NoSettingsFile;
    /// <summary>DelphiLSP does not answer in time: not checked, exit 2.</summary>
    [Test] procedure V7_Timeout;
    /// <summary>More dependants than the limit: incomplete, exit 3, the rest named.</summary>
    [Test] procedure V8_MoreDependantsThanTheLimit;
    /// <summary>--buffer: the text of another file is checked as the unit, also by the dependants; the unit is not written.</summary>
    [Test] procedure V9_BufferBeforeTheWrite;
    /// <summary>A dependant the .dproj lists and an old settings file does not: checked all the same.</summary>
    [Test] procedure V10_SettingsOlderThanTheProject;
    /// <summary>--stdin: one DelphiLSP for several requests; the second and third answer follow the file on disk.</summary>
    [Test] procedure W1_WarmSession;
    /// <summary>--stdin: a unit changed on disk between two requests is seen although no request names it.</summary>
    [Test] procedure W2_WarmSessionSeesOtherChangedUnits;
    /// <summary>A server that ends at once: not checked, exit 2.</summary>
    [Test] procedure X1_ServerDies;
    /// <summary>The text output: the error line in compiler form, the verdict and what the check does not cover.</summary>
    [Test] procedure X2_TextOutput;
    /// <summary>OK names what was checked and counts the calls of other units that the index could not resolve.</summary>
    [Test] procedure Y1_OkSaysWhatWasNotChecked;
    /// <summary>No such call: OK says that there is none; without an index the number is unknown, not 0.</summary>
    [Test] procedure Y2_NoneAndUnknownAreDifferent;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  DLT.T4f.Common,
  DLT.V170verifyedit.Demo,
  DLT.Paths;

const
  ANSWER_MS = 90000;
  EXIT_INCOMPLETE = 3;
  TWICE_OLD = 'Twice(X: Integer)';
  TWICE_NEW = 'Twice(X, Y: Integer)';
  VAL_OLD = 'Val(X: Integer)';
  VAL_NEW = 'Val(X, Y: Integer)';
  BODY_OLD = 'X * 2';

procedure TDLV170VerifyEditTest.Setup;
begin
  FFx:= NewDemo('v170-verifyedit');
end;

procedure TDLV170VerifyEditTest.TearDown;
begin
  FreeAndNil(FFx);
end;

{ DemoBase with every pOld replaced; the replacement must hit. }
class function TDLV170VerifyEditTest.Base(const pOld, pNew: string): string;
begin
  Result:= SRC_BASE.Replace(pOld, pNew);
  Assert.IsTrue(Result <> SRC_BASE, 'premise: the edit changes the unit');
end;

function TDLV170VerifyEditTest.Verify(const pUnit: string; const pExtra: TArray<string>): TC4Res;
begin
  var Args: TArray<string>:= ['verify-edit', FFx.P(pUnit), '--json'];
  Result:= FFx.Run(Args + pExtra);
end;

procedure TDLV170VerifyEditTest.V1_CleanEdit;
begin
  FFx.Put(UNIT_BASE, Base(BODY_OLD, 'X + X'));
  var R: TC4Res:= Verify(UNIT_BASE, nil);
  Assert.AreEqual('ok', Str(R.J, 'verdict'), R.Out);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('', Errors(R.J), R.Out);
  Assert.AreEqual('', Names(R.J, 'notChecked'), R.Out);
  var Done: string:= Names(R.J, 'checked');
  for var N in [UNIT_BASE, 'DemoUser.pas', 'DemoFar.pas', 'Demo.dpr'] do Assert.IsTrue(Done.Contains(N), N + ' is checked; ' + R.Out);
end;

procedure TDLV170VerifyEditTest.V2_ErrorInTheEditedUnit;
begin
  FFx.Put(UNIT_BASE, Base(BODY_OLD, 'Xx * 2'));
  var R: TC4Res:= Verify(UNIT_BASE, nil);
  Assert.AreEqual('errors', Str(R.J, 'verdict'), R.Out);
  Assert.AreEqual(1, R.Code, R.Out);
  Assert.AreEqual('DemoBase.pas(15) E2003;', Errors(R.J), R.Out);
  Assert.IsTrue(Names(R.J, 'notChecked').Contains('DemoUser.pas'), 'the dependants are said to be unchecked; ' + R.Out);
end;

procedure TDLV170VerifyEditTest.V3_ErrorOnlyInDependants;
begin
  FFx.Put(UNIT_BASE, Base(TWICE_OLD, TWICE_NEW));
  var R: TC4Res:= Verify(UNIT_BASE, nil);
  Assert.AreEqual('errors', Str(R.J, 'verdict'), R.Out);
  Assert.AreEqual(1, R.Code, R.Out);
  Assert.IsTrue(Errors(R.J).Contains('DemoUser.pas(13) E2035;'), R.Out);
  Assert.IsTrue(Errors(R.J).Contains('Demo.dpr(7) E2035;'), R.Out);
  Assert.IsFalse(Errors(R.J).Contains(UNIT_BASE), 'the edited unit itself is clean; ' + R.Out);
end;

procedure TDLV170VerifyEditTest.V4_ErrorInAnIndirectDependant;
begin
  FFx.Put(UNIT_BASE, Base(VAL_OLD, VAL_NEW));
  var R: TC4Res:= Verify(UNIT_BASE, nil);
  Assert.AreEqual(1, R.Code, R.Out);
  Assert.AreEqual('DemoFar.pas(12) E2035;', Errors(R.J), R.Out);
end;

procedure TDLV170VerifyEditTest.V5_NoIndexIsIncomplete;
begin
  TFile.Delete(FFx.P(DEMO_DB));
  FFx.Put(UNIT_BASE, Base(VAL_OLD, VAL_NEW));
  var R: TC4Res:= Verify(UNIT_BASE, nil);
  Assert.AreEqual('incomplete', Str(R.J, 'verdict'), R.Out);
  Assert.AreEqual(EXIT_INCOMPLETE, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('no index'), R.Out);
  Assert.IsTrue(Names(R.J, 'checked').Contains('DemoUser.pas'), 'the direct users need no index; ' + R.Out);
end;

procedure TDLV170VerifyEditTest.V6_NoSettingsFile;
begin
  TFile.Delete(FFx.P(CFG));
  var R: TC4Res:= Verify(UNIT_BASE, nil);
  Assert.AreEqual('not-checked', Str(R.J, 'verdict'), R.Out);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('.delphilsp.json') and R.Out.Contains('Generate LSP Config'), R.Out);
  Assert.AreEqual('', Names(R.J, 'checked'), R.Out);
end;

procedure TDLV170VerifyEditTest.V7_Timeout;
begin
  var R: TC4Res:= Verify(UNIT_BASE, ['--timeout-ms', '1']);
  Assert.AreEqual('not-checked', Str(R.J, 'verdict'), R.Out);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('did not answer within 1 ms'), R.Out);
  Assert.AreEqual('', Names(R.J, 'checked'), R.Out);
end;

procedure TDLV170VerifyEditTest.V8_MoreDependantsThanTheLimit;
begin
  var R: TC4Res:= Verify(UNIT_BASE, ['--max-dependants', '1']);
  Assert.AreEqual('incomplete', Str(R.J, 'verdict'), R.Out);
  Assert.AreEqual(EXIT_INCOMPLETE, R.Code, R.Out);
  Assert.AreEqual<Integer>(2, Length(Names(R.J, 'notChecked').Split([' '], TStringSplitOptions.ExcludeEmpty)), R.Out);
  Assert.IsTrue(R.Out.Contains('--max-dependants 1'), R.Out);
end;

procedure TDLV170VerifyEditTest.V9_BufferBeforeTheWrite;
begin
  FFx.Put('new\edit.txt', Base(TWICE_OLD, TWICE_NEW));
  var R: TC4Res:= Verify(UNIT_BASE, ['--buffer', FFx.P('new\edit.txt')]);
  Assert.AreEqual(1, R.Code, R.Out);
  Assert.IsTrue(Errors(R.J).Contains('DemoUser.pas(13) E2035;'), 'a dependant sees the buffer, not the disk; ' + R.Out);
  Assert.AreEqual(SRC_BASE.Replace(LF, #13#10), FFx.Text(UNIT_BASE), 'the unit on disk is unchanged');
  Assert.AreEqual(0, Verify(UNIT_BASE, nil).Code, 'control: the unit on disk is clean');
end;

procedure TDLV170VerifyEditTest.V10_SettingsOlderThanTheProject;
begin
  TFile.Delete(FFx.P(DEMO_DB)); { the index must not be what finds it }
  FFx.Put(CFG, FFx.Text(CFG).Replace('DemoUser', 'DemoGone'));
  FFx.Put('Demo.dproj', '<Project><ItemGroup><DCCReference Include="DemoUser.pas"/></ItemGroup></Project>' + LF);
  FFx.Put(UNIT_BASE, Base(TWICE_OLD, TWICE_NEW));
  var R: TC4Res:= Verify(UNIT_BASE, nil);
  Assert.IsTrue(Errors(R.J).Contains('DemoUser.pas(13) E2035;'), R.Out);
end;

{ Runs --stdin: before request k the text pBefore[k] ('' = none) is written to DemoBase.pas; returns the answers. }
function TDLV170VerifyEditTest.Session(const pSteps, pBefore: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var Pipe: TT4fPipe:= TT4fPipe.Create(TDLPaths.EngineExe, ['verify-edit', '--stdin'], FFx.Work);
  try
    for var K: Integer:= 0 to High(pSteps) do
    begin
      if (K <= High(pBefore)) and (pBefore[K] <> '') then FFx.Put(UNIT_BASE, pBefore[K]);
      var Line: string:= '';
      Pipe.SendLine(FFx.P(pSteps[K]));
      Assert.IsTrue(Pipe.ReadLine(ANSWER_MS, Line), 'an answer to request ' + IntToStr(K + 1) + '; ' + Pipe.StdErr);
      Result:= Result + [Line];
    end;
    Pipe.CloseStdIn;
    Assert.IsTrue(Pipe.WaitExit(ANSWER_MS), 'the end of stdin ends the verb');
  finally
    Pipe.Free;
  end;
end;

procedure TDLV170VerifyEditTest.W1_WarmSession;
begin
  var A: TArray<string>:= Session([UNIT_BASE, UNIT_BASE, UNIT_BASE], ['', Base(TWICE_OLD, TWICE_NEW), SRC_BASE]);
  var Verdicts, Warm: string;
  for var Line in A do
  begin
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Line);
    try
      Verdicts:= Verdicts + Str(J, 'verdict') + ' ';
      Warm:= Warm + Str(J, 'warm') + ' ';
    finally
      J.Free;
    end;
  end;
  Assert.AreEqual('ok errors ok ', Verdicts, string.Join(LF, A));
  Assert.AreEqual('false true true ', Warm, 'one DelphiLSP for all three; ' + string.Join(LF, A));
end;

procedure TDLV170VerifyEditTest.W2_WarmSessionSeesOtherChangedUnits;
begin
  { DemoFar depends on DemoBase only through DemoUser: no request opens DemoBase or DemoUser }
  var A: TArray<string>:= Session(['DemoFar.pas', 'DemoFar.pas'], ['', Base(VAL_OLD, VAL_NEW)]);
  Assert.IsTrue(A[0].Contains('"verdict":"ok"'), A[0]);
  Assert.IsTrue(A[1].Contains('"verdict":"errors"') and A[1].Contains('E2035'), A[1]);
end;

procedure TDLV170VerifyEditTest.X1_ServerDies;
begin
  var R: TC4Res:= Verify(UNIT_BASE, ['--delphi-lsp', GetEnvironmentVariable('SystemRoot') + '\System32\where.exe']);
  Assert.AreEqual('not-checked', Str(R.J, 'verdict'), R.Out);
  Assert.AreEqual(2, R.Code, R.Out);
end;

procedure TDLV170VerifyEditTest.X2_TextOutput;
begin
  FFx.Put(UNIT_BASE, Base(BODY_OLD, 'Xx * 2'));
  var R: TC4Res:= FFx.Run(['verify-edit', FFx.P(UNIT_BASE)]);
  Assert.AreEqual(1, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('DemoBase.pas(15): Error E2003: Undeclared identifier: ''Xx'''), R.Out);
  Assert.IsTrue(R.Out.Contains('verify-edit: ERRORS'), R.Out);
  Assert.IsTrue(R.Out.Contains('not a build'), R.Out);
  TFile.Delete(FFx.P(CFG));
  R:= FFx.Run(['verify-edit', FFx.P(UNIT_BASE)]);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('verify-edit: NOT CHECKED'), R.Out);
end;

procedure TDLV170VerifyEditTest.Y1_OkSaysWhatWasNotChecked;
begin
  AddUnresolvedCaller(FFx);
  var R: TC4Res:= Verify(UNIT_BASE, nil);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('1', Str(R.J, 'coverage.unresolvedMatches'), R.Out);
  Assert.AreEqual('DemoOdd.pas ', Names(R.J, 'coverage.unresolvedUnits'), R.Out);
  Assert.AreEqual('3', Str(R.J, 'coverage.dependantsChecked'), R.Out);
  R:= FFx.Run(['verify-edit', FFx.P(UNIT_BASE)]);
  Assert.IsTrue(R.Out.Contains('OK for what was checked'), R.Out);
  Assert.IsTrue(R.Out.Contains('DemoBase.pas and 3 of 3 dependant(s)'), R.Out);
  Assert.IsTrue(R.Out.Contains('not checked: 1 unresolved name match(es) in 1 other unit(s): DemoOdd.pas'), R.Out);
end;

procedure TDLV170VerifyEditTest.Y2_NoneAndUnknownAreDifferent;
begin
  var R: TC4Res:= Verify(UNIT_BASE, nil);
  Assert.AreEqual('0', Str(R.J, 'coverage.unresolvedMatches'), R.Out);
  R:= FFx.Run(['verify-edit', FFx.P(UNIT_BASE)]);
  Assert.IsTrue(R.Out.Contains('no unresolved name match in other units'), R.Out);
  TFile.Delete(FFx.P(DEMO_DB));
  R:= Verify(UNIT_BASE, nil);
  Assert.IsTrue(R.Out.Contains('"unresolvedMatches":null'), R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170VerifyEditTest);

end.
