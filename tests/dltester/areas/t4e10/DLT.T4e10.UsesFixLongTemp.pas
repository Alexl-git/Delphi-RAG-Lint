unit DLT.T4e10.UsesFixLongTemp;

/// <summary>COMPILE-TRUNC (1.69): dcc cuts the `path(line) ` prefix of a message at 128 characters, so a
/// compile that FAILED used to read as clean and `uses-fix --apply` wrote a move that does not compile.</summary>
/// <remarks>Two halves. White-box: TCompileChecker.ParseLine reads a truncated-prefix message as far as the text
/// allows (file and line unknown, never invented) and TCompileChecker.RunCommand never reports a non-zero compiler
/// exit as clean. Black-box: the engine runs with a TEMP of more than 100 characters (so the per-edit shadow copy of
/// the unit is compiled from a path past the cut), a failing move leaves Orders.pas byte-identical and a good move in
/// the same long path IS applied (positive control). Every engine call runs inside one TT4eDcc.Slot.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Truncated dcc64 prefixes and uses-fix under a long TEMP.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10UsesFixLongTempTest = class
  public
    /// <summary>A message whose path(line) prefix was cut parses: severity, code and text kept, line unknown (0).</summary>
    [Test] procedure TruncatedPrefixParses;
    /// <summary>What the cut left whole is kept: the file name, and the line when its closing bracket survived.</summary>
    [Test] procedure CutKeepsWhatIsWhole;
    /// <summary>A normal-length message still parses with its file and line.</summary>
    [Test] procedure NormalPrefixUnchanged;
    /// <summary>A non-zero compiler exit with no parsable message is reported as an Error finding, never as clean.</summary>
    [Test] procedure NonZeroExitIsNeverClean;
    /// <summary>A zero exit with no message stays clean.</summary>
    [Test] procedure ZeroExitStaysClean;
    /// <summary>Long TEMP: a failing move is skipped as not verified and the file is untouched.</summary>
    [Test] procedure LongTempFailingMoveLeavesFileUnchanged;
    /// <summary>Long TEMP: a good move is applied (positive control).</summary>
    [Test] procedure LongTempGoodMoveIsApplied;
    /// <summary>The same Fatal in the baseline and after the move proves nothing: skipped, file untouched.</summary>
    [Test] procedure FatalInBaselineMoveIsNotApplied;
    /// <summary>check-unit of a unit whose dependency does not compile exits 1 and names the dependency by its long path.</summary>
    [Test] procedure CheckUnitFailedDependencyIsNotClean;
    /// <summary>dcc ends a cut prefix with a #0: the message after it, and every message after that, is read.</summary>
    [Test] procedure TextAfterNulIsRead;
    /// <summary>A dependency that failed before the move too, and a Fatal cut in the trial only: skipped, file untouched.</summary>
    [Test] procedure CutFatalMoveIsNotApplied;
    /// <summary>A unit that did not compile before the move is not changed, although no error is new.</summary>
    [Test] procedure UnitWithAnErrorOfItsOwnIsNotChanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.StrUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DRagLint.Core.Model,
  DRagLint.Diagnostics.CompileCheck,
  DLT.T2c4.Common,
  DLT.T4e.Dcc,
  DLT.T4e10.Common;

const
  DCC_CUT = 128;
  LONG_TEMP_LEN = 110;
  DEEP_DIR_TOTAL = 175; { past the 128-character cut, and short enough for Shop.sqlite + its journal under MAX_PATH when TEMP is long }
  MIN_DEEP_NAME = 12;
  MIN_LONG_TEMP = 100;
  MIN_SHORT_TEMP = 8;
  MIN_CUT_TEMP = 106; { TEMP + \draglint_usesfix_* in 8.3 + \Orders.pas(6) is past the 128 characters of dcc }
  DRIVE_CUT = 3;
  REL_CUT = 12;
  NORMAL_LINE = 27;
  TAIL_LINES = 12;
  EXIT_FAIL = 3;
  { AppMain that uses no other unit of the shop: the only messages are those of Orders }
  LONE_APPMAIN = 'unit AppMain;'#13#10'interface'#13#10'type'#13#10'  TAppMain = class'#13#10'    OrderCount: Integer;'#13#10
    + '    procedure Note(const pText: string);'#13#10'  end;'#13#10'var AppMainForm: TAppMain;'#13#10'implementation'#13#10
    + 'procedure TAppMain.Note(const pText: string);'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  BROKEN_STOCK = 'unit Stock;'#13#10'interface'#13#10'var Broken: TNoSuchType;'#13#10'implementation'#13#10'end.'#13#10;

/// <summary>A deep project folder below pWork: its full path is about DEEP_DIR_TOTAL characters whatever the length of TEMP.</summary>
function DeepSub(const pWork: string): string;
begin
  Result:= StringOfChar('d', Max(MIN_DEEP_NAME, DEEP_DIR_TOTAL - Length(pWork) - Length('\\S'))) + '\S';
end;

function DriveRoot: string;
begin
  Result:= 'C' + TPath.VolumeSeparatorChar + TPath.DirectorySeparatorChar;
end;

function OrdersText(const pDecl, pEndLine: string; const pUses: string = '  AppMain;'): string;
begin
  var L: TArray<string>:= ['unit Orders;', '', 'interface', '', 'uses', pUses, '', pDecl, '', 'implementation', '', 'uses',
    '  System.SysUtils;', '', 'procedure TakeOrders;', 'begin', '  Inc(AppMainForm.OrderCount, 3);',
    '  AppMainForm.Note(''orders taken: '' + IntToStr(AppMainForm.OrderCount));', pEndLine, '', 'end.'];
  Result:= string.Join(#13#10, L) + #13#10;
end;

/// <summary>A folder below pWork whose 8.3 spelling is past MIN_CUT_TEMP characters: its names have eight letters, so
/// Windows has no shorter spelling of them.</summary>
function TempWithoutShortName(const pWork: string): string;
begin
  var Depth: Integer:= 0;
  repeat
    Inc(Depth);
    Result:= pWork + DupeString('\tuvwxyzt', Depth);
    TDirectory.CreateDirectory(Result);
  until Length(ExtractShortPathName(Result)) > MIN_CUT_TEMP;
end;

/// <summary>Runs uses-fix --apply on a fresh copy of the cyclefix shop with Orders.pas = pText, TEMP and TMP pointing at a
/// folder of more than 100 characters; returns the engine result and the bytes of Orders.pas before. pStock, when not
/// empty, replaces the unit it names (Stock.pas) after the index run; pNoShortName = a project folder with a short path and a TEMP
/// that is long in its 8.3 spelling too.</summary>
function UsesFixApplyLongTemp(const pTag, pText: string; out pBefore, pAfter: TBytes; out pTempLen: Integer; const pStock: string = '';
  pNoShortName: Boolean = False): TC4Res;
begin
  var Fx: TT4e10Fx:= TT4e10Fx.Create(pTag);
  var OldTemp: string:= GetEnvironmentVariable('TEMP'); // dl-hyg:ok saved only to be restored in the finally; nothing is written there
  var OldTmp: string:= GetEnvironmentVariable('TMP'); // dl-hyg:ok saved only to be restored in the finally; nothing is written there
  try
    var Sub: string:= if pNoShortName then 'S' else DeepSub(Fx.Work); { a deep project folder: the compiler's own messages about the project units are cut too }
    var Dir: string:= Fx.P(Sub);
    Fx.CopyFixture('tests\cyclefix\shop', Sub);
    var UnitPath: string:= TPath.Combine(Dir, 'Orders.pas');
    { indexed as the plain shop (the move is proposed), then rewritten: the compiler, not the index, has the last word }
    TFile.WriteAllText(UnitPath, if pStock = '' then OrdersText('procedure TakeOrders;', 'end;') else pText, TEncoding.ASCII);
    var Db: string:= TPath.Combine(Dir, 'Shop.sqlite');
    var Proj: string:= TPath.Combine(Dir, 'Shop.dproj');
    Fx.Run(['index', '--project', Proj, '--db', Db, '--library-db', 'none']);
    TFile.WriteAllText(UnitPath, pText, TEncoding.ASCII);
    if pStock <> '' then TFile.WriteAllText(TPath.Combine(Dir, pStock.Split([' ', ';'])[1] + '.pas'), pStock, TEncoding.ASCII);
    pBefore:= TFile.ReadAllBytes(UnitPath);
    var LongTmp: string:= Fx.Work + '\' + StringOfChar('t', Max(MIN_SHORT_TEMP, LONG_TEMP_LEN - Length(Fx.Work) - 1));
    if pNoShortName then
      LongTmp:= TempWithoutShortName(Fx.Work);
    TDirectory.CreateDirectory(LongTmp);
    pTempLen:= if pNoShortName then Length(ExtractShortPathName(LongTmp)) else Length(LongTmp);
    SetEnvironmentVariable('TEMP', PChar(LongTmp));
    SetEnvironmentVariable('TMP', PChar(LongTmp));
    var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-15 COMPILE-TRUNC: the reference IS the held gate slot (uses-fix compiles)
    Result:= Fx.Run(['uses-fix', UnitPath, '--project', Proj, '--db', Db, '--platform', 'win64', '--format', 'text', '--apply']);
    Held:= nil;
    pAfter:= TFile.ReadAllBytes(UnitPath);
  finally
    SetEnvironmentVariable('TEMP', PChar(OldTemp));
    SetEnvironmentVariable('TMP', PChar(OldTmp));
    Fx.Free;
  end;
end;

procedure TDLT4e10UsesFixLongTempTest.TruncatedPrefixParses;
begin
  var Line: string:= DriveRoot + StringOfChar('x', DCC_CUT - DRIVE_CUT) + 'Error: E2003 Undeclared identifier: ''Foo''';
  var F: TCompilerFinding;
  Assert.IsTrue(TCompileChecker.ParseLine(Line, F), 'the cut-prefix line is recognised');
  Assert.AreEqual('E2003', F.Code);
  Assert.AreEqual('Error', F.Severity);
  Assert.IsTrue(F.Message.StartsWith('Undeclared identifier: ''Foo'' (file and line unknown: '), F.Message);
  Assert.AreEqual(0, F.LineNo, 'the line is unknown, not invented');
  Assert.AreEqual('', F.RawPath, 'a cut path is not a file');
  Line:= StringOfChar('x', DCC_CUT - REL_CUT) + '\draglint_u' + 'Error: E2003 relative path, cut'; // dcc prints a path relative to its cwd too
  Assert.IsTrue(TCompileChecker.ParseLine(Line, F), 'a cut relative path is recognised');
  Assert.AreEqual('E2003', F.Code);
  Line:= DriveRoot + StringOfChar('x', DCC_CUT - DRIVE_CUT) + 'Fatal: F2063 Could not compile used unit ''Stock.pas''';
  Assert.IsTrue(TCompileChecker.ParseLine(Line, F));
  Assert.AreEqual('Error', F.Severity, 'severity is normalised exactly as for a full-length line');
  Assert.AreEqual('F2063', F.Code);
end;

procedure TDLT4e10UsesFixLongTempTest.CutKeepsWhatIsWhole;
begin
  { the shapes dcc32 / dcc64 37.0 print when the cut falls inside or just after `(line) ` }
  var Dir: string:= DriveRoot + StringOfChar('x', MIN_LONG_TEMP);
  var F: TCompilerFinding;
  Assert.IsTrue(TCompileChecker.ParseLine(Dir + '\Orders.pas(27)Error: E2003 Undeclared identifier: ''Foo''', F));
  Assert.AreEqual(Dir + '\Orders.pas', F.RawPath);
  Assert.AreEqual(NORMAL_LINE, F.LineNo, 'the closing bracket survived: the line is whole');
  Assert.AreEqual('Undeclared identifier: ''Foo''', F.Message);
  Assert.IsTrue(TCompileChecker.ParseLine(Dir + '\Orders.pas(27Error: E2003 Undeclared identifier: ''Foo''', F));
  Assert.AreEqual(Dir + '\Orders.pas', F.RawPath);
  Assert.AreEqual(0, F.LineNo, '27 may be the start of 271');
  Assert.IsTrue(F.Message.Contains('(line unknown: '), F.Message);
  Assert.IsTrue(TCompileChecker.ParseLine(Dir + '\Orders.pasError: E2003 Undeclared identifier: ''Foo''', F));
  Assert.AreEqual(Dir + '\Orders.pas', F.RawPath);
  Assert.AreEqual(0, F.LineNo);
end;

procedure TDLT4e10UsesFixLongTempTest.NormalPrefixUnchanged;
begin
  var F: TCompilerFinding;
  Assert.IsTrue(TCompileChecker.ParseLine(DriveRoot + 'p\Orders.pas(27) Error: E2003 Undeclared identifier: ''Foo''', F));
  Assert.AreEqual(DriveRoot + 'p\Orders.pas', F.RawPath);
  Assert.AreEqual(NORMAL_LINE, F.LineNo);
  Assert.AreEqual('E2003', F.Code);
  Assert.IsFalse(TCompileChecker.ParseLine('Error: E2003 something with no path at all', F), 'a short line is not a cut prefix');
  Assert.IsFalse(TCompileChecker.ParseLine('The word Error: E2003 inside ordinary tool chatter', F));
end;

procedure TDLT4e10UsesFixLongTempTest.NonZeroExitIsNeverClean;
begin
  var R: TCompileCheckResult:= TCompileChecker.RunCommand('cmd.exe /c "echo nothing parsable here & exit ' + IntToStr(EXIT_FAIL) + '"');
  Assert.AreEqual(EXIT_FAIL, R.ExitCode);
  var Errors: Integer:= 0;
  for var F: TCompilerFinding in R.Findings do
    if SameText(F.Severity, 'Error') or SameText(F.Severity, 'Fatal') then
      Inc(Errors);
  Assert.IsTrue(Errors > 0, 'a failed compile carries an Error finding even when no message could be parsed');
  Assert.AreEqual(0, R.Findings[0].LineNo, 'file / line unknown are said so, not invented');
  Assert.IsTrue(R.Findings[0].RawPath = '', 'no file is invented');
end;

procedure TDLT4e10UsesFixLongTempTest.TextAfterNulIsRead;
begin
  { what dcc writes when it cuts a prefix: the 128 characters, a #0, then the message }
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10uflt-z');
  try
    var Said: string:= Fx.P('said.txt');
    TFile.WriteAllText(Said, StringOfChar('x', DCC_CUT - REL_CUT) + '\Orders.pas(' + #0 + 'Fatal: F2063 Could not compile used unit ''Stock.pas'''#13#10
      + 'Stock.pas(3) Error: E2003 Undeclared identifier: ''TNoSuchType'''#13#10, TEncoding.ASCII);
    var R: TCompileCheckResult:= TCompileChecker.RunCommand('cmd.exe /c "type "' + Said + '" & exit ' + IntToStr(EXIT_FAIL) + '"');
    Assert.AreEqual(2, Integer(Length(R.Findings)), 'both messages are read; got: ' + R.StdoutText);
    Assert.AreEqual('F2063', R.Findings[0].Code);
    Assert.AreEqual('E2003', R.Findings[1].Code);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e10UsesFixLongTempTest.CutFatalMoveIsNotApplied;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass('SKIP: no rsvars');
    Exit;
  end;
  var Before: TBytes;
  var After: TBytes;
  var TempLen: Integer;
  { a short project folder, so the error in Stock is read whole each time; the Fatal in Orders is cut in the trial only }
  var R: TC4Res:= UsesFixApplyLongTemp('t4e10uflt-g', OrdersText('procedure TakeOrders;', 'end;', '  Stock,'#13#10'  AppMain;'), Before, After, TempLen, BROKEN_STOCK, True);
  Assert.IsTrue(TempLen > MIN_CUT_TEMP, 'the 8.3 spelling of TEMP is long too');
  Assert.IsTrue(TRegEx.IsMatch(R.Out, 'skip\s+AppMain\s+\(move did not verify: .*F2063'), 'skipped, the Fatal named; got: ' + TT4e10.Tail(R.Out, TAIL_LINES));
  Assert.IsTrue(C4SameBytes(Before, After), 'Orders.pas is byte-identical after --apply');
end;

procedure TDLT4e10UsesFixLongTempTest.UnitWithAnErrorOfItsOwnIsNotChanged;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass('SKIP: no rsvars');
    Exit;
  end;
  var Before: TBytes;
  var After: TBytes;
  var TempLen: Integer;
  { the uses clause on one line: the move adds no line, so the E2003 of the body is the same before and after it }
  var R: TC4Res:= UsesFixApplyLongTemp('t4e10uflt-o', OrdersText('procedure TakeOrders;', '  NoSuchRoutine; end;').Replace('uses'#13#10'  System.SysUtils;', 'uses System.SysUtils;'),
    Before, After, TempLen, LONE_APPMAIN);
  Assert.IsTrue(TRegEx.IsMatch(R.Out, 'skip\s+AppMain\s+\(move did not verify: .*E2003'), 'skipped, the error named; got: ' + TT4e10.Tail(R.Out, TAIL_LINES));
  Assert.IsTrue(C4SameBytes(Before, After), 'Orders.pas is byte-identical after --apply');
end;

procedure TDLT4e10UsesFixLongTempTest.ZeroExitStaysClean;
begin
  var R: TCompileCheckResult:= TCompileChecker.RunCommand('cmd.exe /c "echo fine"');
  Assert.AreEqual(0, R.ExitCode);
  Assert.IsTrue(Length(R.Findings) = 0, 'no finding');
end;

procedure TDLT4e10UsesFixLongTempTest.LongTempFailingMoveLeavesFileUnchanged;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass('SKIP: no rsvars');
    Exit;
  end;
  var Before: TBytes;
  var After: TBytes;
  var TempLen: Integer;
  var R: TC4Res:= UsesFixApplyLongTemp('t4e10uflt-n', OrdersText('procedure TakeOrders; function Main: TAppMain;',
    'end; function Main: TAppMain; begin Result:= AppMainForm; end;'), Before, After, TempLen);
  Assert.IsTrue(TempLen > MIN_LONG_TEMP, 'the TEMP of the run is past 100 characters');
  Assert.IsTrue(TRegEx.IsMatch(R.Out, 'skip\s+AppMain\s+\(move did not verify: '), 'skipped as not verified; got: ' + TT4e10.Tail(R.Out, TAIL_LINES));
  Assert.IsFalse(C4Rx(R.Out, 'APPLIED'), 'nothing applied');
  Assert.IsTrue(C4SameBytes(Before, After), 'Orders.pas is byte-identical after --apply');
end;

procedure TDLT4e10UsesFixLongTempTest.LongTempGoodMoveIsApplied;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass('SKIP: no rsvars');
    Exit;
  end;
  var Before: TBytes;
  var After: TBytes;
  var TempLen: Integer;
  var R: TC4Res:= UsesFixApplyLongTemp('t4e10uflt-p', OrdersText('procedure TakeOrders;', 'end;'), Before, After, TempLen);
  Assert.IsTrue(TempLen > MIN_LONG_TEMP);
  Assert.IsTrue(C4Rx(R.Out, 'APPLIED 1 move\(s\)'), 'the good move is applied; got: ' + TT4e10.Tail(R.Out, TAIL_LINES));
  Assert.IsFalse(C4SameBytes(Before, After), 'Orders.pas changed');
end;

procedure TDLT4e10UsesFixLongTempTest.FatalInBaselineMoveIsNotApplied;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass('SKIP: no rsvars');
    Exit;
  end;
  var Before: TBytes;
  var After: TBytes;
  var TempLen: Integer;
  { Stock is compiled first, before and after the move, and fails each time: the same F2063 on the same line }
  var R: TC4Res:= UsesFixApplyLongTemp('t4e10uflt-f', OrdersText('procedure TakeOrders;', 'end;', '  Stock,'#13#10'  AppMain;'), Before, After, TempLen, BROKEN_STOCK);
  Assert.IsTrue(TRegEx.IsMatch(R.Out, 'skip\s+AppMain\s+\(move did not verify: .*F2063'), 'skipped, the Fatal named; got: ' + TT4e10.Tail(R.Out, TAIL_LINES));
  Assert.IsTrue(C4SameBytes(Before, After), 'Orders.pas is byte-identical after --apply');
end;

procedure TDLT4e10UsesFixLongTempTest.CheckUnitFailedDependencyIsNotClean;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass('SKIP: no rsvars');
    Exit;
  end;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10uflt-c');
  try
    var Sub: string:= DeepSub(Fx.Work);
    var Dir: string:= Fx.P(Sub);
    Fx.CopyFixture('tests\cyclefix\shop', Sub);
    var UnitPath: string:= TPath.Combine(Dir, 'Orders.pas');
    { Orders uses AppMain, AppMain uses Stock: with Stock broken dcc names Stock and AppMain, never Orders }
    TFile.WriteAllText(UnitPath, OrdersText('procedure TakeOrders;', 'end;'), TEncoding.ASCII);
    var Db: string:= TPath.Combine(Dir, 'Shop.sqlite');
    var Proj: string:= TPath.Combine(Dir, 'Shop.dproj');
    Fx.Run(['index', '--project', Proj, '--db', Db, '--library-db', 'none']);
    var Args: TArray<string>:= ['check-unit', UnitPath, '--project', Proj, '--db', Db, '--platform', 'win64', '--format', 'text'];
    var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-16 COMPILE-TRUNC: the reference IS the held gate slot (check-unit compiles)
    var Good: TC4Res:= Fx.Run(Args);
    TFile.WriteAllText(TPath.Combine(Dir, 'Stock.pas'), BROKEN_STOCK, TEncoding.ASCII);
    var Bad: TC4Res:= Fx.Run(Args);
    Held:= nil;
    Assert.AreEqual(0, Good.Code, 'control: the project compiles; got: ' + TT4e10.Tail(Good.Out, TAIL_LINES));
    Assert.AreEqual(1, Bad.Code, 'a failed dependency is a failed check; got: ' + TT4e10.Tail(Bad.Out, TAIL_LINES));
    Assert.IsTrue(Bad.Out.Contains('E2003'), 'the dependency error is shown');
    Assert.IsTrue(Bad.Out.Contains(Sub + '\Stock.pas(3)'), 'by its long path, not the 8.3 one; got: ' + TT4e10.Tail(Bad.Out, TAIL_LINES));
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT4e10UsesFixLongTempTest);

end.
