unit DLT.D2b3.IndentKeep;

/// <summary>The writer keeps the declaration's indent for every doc line, within the 1000-column fact limit (run_doc_indent_keep.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_indent_keep.ps1 (15 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Identifies one recorded check of the fixture.</summary>
  TChkId = (ckK1ExitsZero,
    ckK1ControlBlockWritten,
    ckK1TwoSpaceIndent,
    ckK1CyclesStable,
    ckK1LintZero,
    ckK2DeclarationIndent,
    ckK2NextCycleNoOp,
    ckK3ControlWrapped,
    ckK3KeepsTwoSpaces,
    ckK3LinesWithinLimit,
    ckK3LintZero,
    ckK3SecondApplyNoOp,
    ckK4LockedEndsCleanly,
    ckK4LockedNoException,
    ckK4bVanishedEndsCleanly);

  /// <summary>Arms K1-K4b: odd-indented fixtures documented by the engine, then lint and unreadable-file checks.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3IndentKeepTest = class
  strict private
    FWork: string;
    FFlags: array[TChkId] of Boolean;
    FMsgs: array[TChkId] of string;
    procedure Chk(pIdx: TChkId; pOk: Boolean; const pMsg: string);
    procedure Pass(pIdx: TChkId);
  public
    /// <summary>Runs every arm once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>K1: document --apply exits 0 on every cycle.</summary>
    [Test] procedure K1ExitsZero;
    /// <summary>K1: POSITIVE CONTROL the block is still there and written by the engine.</summary>
    [Test] procedure K1ControlBlockWritten;
    /// <summary>K1: every /// line sits at exactly two spaces.</summary>
    [Test] procedure K1TwoSpaceIndent;
    /// <summary>K1: cycles 2 and 3 are edits=0 and byte-identical to cycle 1.</summary>
    [Test] procedure K1CyclesStable;
    /// <summary>K1: lint --rule doc-engine-refresh reports 0.</summary>
    [Test] procedure K1LintZero;
    /// <summary>K2: a mixed-indent block lands at the declaration indent.</summary>
    [Test] procedure K2DeclarationIndent;
    /// <summary>K2: the next cycle is a no-op.</summary>
    [Test] procedure K2NextCycleNoOp;
    /// <summary>K3: POSITIVE CONTROL the block is wrapped over several lines.</summary>
    [Test] procedure K3ControlWrapped;
    /// <summary>K3: every /// line keeps two spaces.</summary>
    [Test] procedure K3KeepsTwoSpaces;
    /// <summary>K3: every physical line is within the fact limit.</summary>
    [Test] procedure K3LinesWithinLimit;
    /// <summary>K3: lint --rule doc-engine-refresh reports 0.</summary>
    [Test] procedure K3LintZero;
    /// <summary>K3: a second document --apply is a no-op.</summary>
    [Test] procedure K3SecondApplyNoOp;
    /// <summary>K4: doc-drift over a LOCKED source file ends cleanly.</summary>
    [Test] procedure K4LockedEndsCleanly;
    /// <summary>K4: with no unhandled exception text.</summary>
    [Test] procedure K4LockedNoException;
    /// <summary>K4b: doc-drift over a VANISHED source file ends cleanly.</summary>
    [Test] procedure K4bVanishedEndsCleanly;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.D2b3.Util,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.Process,
  DLT.WorkDir;

const
  CFactMax = 1000;
  CCallers = 200;
  CCycles = 3;
  CWrapMin = 4;
  CExitOk = 0;
  CExitFindings = 1;
  CExitFatal = 3;
  CKeep = '''
unit Keep;
interface
  /// <summary>Two-space block directly above a column-0 declaration.</summary>
procedure KeepDirect;
type
  TMixed = class
  public
      /// <value>Mixed block: first line deeper than the rest.</value>
    /// <summary>Declaration indent wins for a mixed block.</summary>
    procedure MixedMember;
  end;
procedure CallsKeep;
implementation
procedure KeepDirect;
begin
end;
procedure TMixed.MixedMember;
begin
end;
procedure CallsKeep;
var M: TMixed;
begin
  KeepDirect;
  M.MixedMember;
end;
end.
''';

type
  TCycle = record
    Action: string;
    Edits: Integer;
    Code: Integer;
    Md5: string;
  end;

function Indent(const pS: string): string;
begin
  Result:= pS.Substring(0, pS.Length - pS.TrimLeft.Length);
end;

function BlockOf(const pUnit, pDeclPat: string): TArray<string>;
begin
  var B: string:= TD1.BlockAbove(TD1.Lines(TD1.Get(pUnit)), pDeclPat);
  Result:= if B = '' then nil else B.Split([#10]);
end;

function BadIndent(const pBlock: TArray<string>; const pWant: string): Integer;
begin
  Result:= 0;
  for var L: string in pBlock do
    if Indent(L) <> pWant then Inc(Result);
end;

function MaxLineLen(const pPath: string): Integer;
begin
  Result:= 0;
  for var L: string in TD1.Lines(TD1.Get(pPath)) do
    if L.Length > Result then Result:= L.Length;
end;

function DriftCount(const pFile, pDb, pWork: string): Integer;  // dl:ok duplicate-code@a3d2 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  Result:= -1;
  var Raw: string:= TD1.Spawn(['lint', pFile, '--db', pDb, '--rule', 'doc-engine-refresh', '--project-rules', '--json'], pWork).StdOut;
  var A: Integer:= Raw.IndexOf('[');
  var B: Integer:= Raw.LastIndexOf(']');
  if (A < 0) or (B <= A) then Exit;
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(A, B - A + 1));
  try
    if Arr is not TJSONArray then Exit;
    Result:= 0;
    for var E: TJSONValue in TJSONArray(Arr) do
    begin
      var Rule: string:= E.GetValue<string>('rule', '');
      if (Rule = 'doc-drift') or (Rule = 'doc-engine-refresh') then Inc(Result);
    end;
  finally
    Arr.Free;
  end;
end;

function Cycle(const pDpr, pDb, pUnit, pQname, pWork: string): TCycle;
begin
  TDLEngine.Run(['index', '--project', pDpr, '--db', pDb], pWork);
  var R: TDLProcResult:= TD1.Spawn(['document', '--qname', pQname, '--db', pDb, '--apply', '--no-backup', '--json'], pWork);
  var O: string:= R.StdOut + R.StdErr;
  Result.Action:= '?';
  var M: TMatch:= TRegEx.Match(O, '"action":"(\w+)"');
  if M.Success then Result.Action:= M.Groups[1].Value;
  Result.Edits:= -1;
  M:= TRegEx.Match(O, '"edits":(\d+)');
  if M.Success then Result.Edits:= StrToInt(M.Groups[1].Value);
  Result.Code:= R.ExitCode;
  Result.Md5:= TD1.Md5(pUnit);
end;

procedure TDLD2b3IndentKeepTest.Chk(pIdx: TChkId; pOk: Boolean; const pMsg: string);
begin
  FFlags[pIdx]:= pOk;
  FMsgs[pIdx]:= pMsg;
end;

procedure TDLD2b3IndentKeepTest.Pass(pIdx: TChkId);
begin
  Assert.IsTrue(FFlags[pIdx], FMsgs[pIdx]);
end;

procedure TDLD2b3IndentKeepTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2b3indent');
  var U1: string:= FWork + '\Keep.pas';
  var D1: string:= FWork + '\K.dpr';
  var B1: string:= FWork + '\k.sqlite';
  TD1.Put(U1, CKeep);
  TD1.Put(D1, 'program K;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses Keep in ''Keep.pas'';'#10#10'begin'#10'end.'#10);
  var C: TArray<TCycle>:= [];
  var Bad: Integer:= 0;
  var Desc: TArray<string>:= [];
  for var I: Integer:= 1 to CCycles do
  begin
    var One: TCycle:= Cycle(D1, B1, U1, 'Keep.KeepDirect', FWork);
    C:= C + [One];
    if One.Code <> 0 then Inc(Bad);
    Desc:= Desc + [Format('%s/%d', [One.Action, One.Edits])];
  end;
  Chk(ckK1ExitsZero, Bad = 0, string.Join(' ', Desc));
  var Blk: TArray<string>:= BlockOf(U1, '^procedure KeepDirect;');
  Chk(ckK1ControlBlockWritten, (Length(Blk) >= 2) and TD1.M(string.Join(#10, Blk), 'drag-lint:auto'), string.Join(' | ', Blk));
  Chk(ckK1TwoSpaceIndent, (Length(Blk) > 0) and (BadIndent(Blk, '  ') = 0), string.Join(' | ', Blk));
  Chk(ckK1CyclesStable, (C[1].Edits = 0) and (C[2].Edits = 0) and (C[1].Md5 = C[0].Md5) and (C[2].Md5 = C[0].Md5), string.Join(' ', Desc));
  TDLEngine.Run(['index', '--project', D1, '--db', B1], FWork);
  Chk(ckK1LintZero, DriftCount(U1, B1, FWork) = 0, 'doc-engine-refresh findings');
  var Cm: TArray<TCycle>:= [];
  for var I: Integer:= 1 to 2 do Cm:= Cm + [Cycle(D1, B1, U1, 'Keep.TMixed.MixedMember', FWork)];
  var BlkM: TArray<string>:= BlockOf(U1, '^    procedure MixedMember;');
  Chk(ckK2DeclarationIndent, (Length(BlkM) > 0) and (BadIndent(BlkM, '    ') = 0), string.Join(' | ', BlkM));
  Chk(ckK2NextCycleNoOp, Cm[1].Edits = 0, Cm[1].Action + '/' + Cm[1].Edits.ToString);
  // K3: the indent the writer keeps counts against the 1000-column limit
  var Db3: string:= FWork + '\k3.sqlite';
  var U3: string:= FWork + '\S2.pas';
  var D3: string:= FWork + '\K3.dpr';
  TD1.Put(U3, 'unit S2;   // dl:shared ProjA, ProjB'#10#10'interface'#10#10'  /// <summary>Two-space block, column-0 type.</summary>'#10'type TC = class end;'#10#10'implementation'#10#10'end.'#10);
  var Decls: string:= TD2b3.Rows('procedure Pqqqqqqq%.3d;'#10, CCallers);
  var Impls: string:= TD2b3.Rows('procedure Pqqqqqqq%.3d; var L: TC; begin L:= nil; L.Free; end;'#10, CCallers);
  TD1.Put(FWork + '\Caller2.pas', 'unit Caller2;'#10#10'interface'#10#10 + Decls + #10'implementation'#10#10'uses S2;'#10#10 + Impls + #10'end.'#10);
  TD1.Put(D3, 'program K3;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses S2 in ''S2.pas'', Caller2 in ''Caller2.pas'';'#10#10'begin'#10'end.'#10);
  TDLEngine.Run(['index', '--project', D3, '--db', Db3], FWork);
  var R: TDLProcResult:= TD1.Spawn(['document', '--unit', U3, '--db', Db3, '--apply', '--no-backup'], FWork);
  var Blk3: TArray<string>:= BlockOf(U3, '^type TC = class end;');
  Chk(ckK3ControlWrapped, Length(Blk3) > CWrapMin, Format('%d lines; %s', [Length(Blk3), R.StdOut.Trim]));
  Chk(ckK3KeepsTwoSpaces, (Length(Blk3) > 0) and (BadIndent(Blk3, '  ') = 0), 'a /// line lost its two spaces');
  Chk(ckK3LinesWithinLimit, MaxLineLen(U3) <= CFactMax, 'max ' + MaxLineLen(U3).ToString);
  TDLEngine.Run(['index', '--project', D3, '--db', Db3], FWork);
  Chk(ckK3LintZero, DriftCount(U3, Db3, FWork) = 0, 'doc-engine-refresh findings');
  var H: string:= TD1.Md5(U3);
  TD1.Spawn(['document', '--unit', U3, '--db', Db3, '--apply', '--no-backup'], FWork);
  Chk(ckK3SecondApplyNoOp, TD1.Md5(U3) = H, 'file hash changed');
  // K4: an unreadable source file must never crash drift
  TDLEngine.Run(['index', '--project', D1, '--db', B1], FWork);
  var Fs: TFileStream:= TFileStream.Create(U1, fmOpenRead or fmShareExclusive);
  var R4: TDLRunResult;
  try
    R4:= TDLEngine.Run(['lint-all', '--db', B1, '--rule', 'doc-drift', '--project-rules', '--json'], FWork);
  finally
    Fs.Free;
  end;
  var O4: string:= R4.StdOut + R4.StdErr;
  // 2.6 LOCKENABLE26: the locked file is skipped and named; the run is never clean (2) unless findings make it 1
  Chk(ckK4LockedEndsCleanly, ((R4.ExitCode = 2) or (R4.ExitCode = CExitFindings)) and TD1.M(O4, 'unreadable-files'), 'exit ' + R4.ExitCode.ToString + ' ' + O4.Trim);
  Chk(ckK4LockedNoException, not TD1.M(O4, 'Access violation|Unhandled|Runtime error'), O4.Trim);
  var Moved: string:= U1 + '.moved';
  TFile.Move(U1, Moved);
  var R4b: TDLRunResult;
  try
    R4b:= TDLEngine.Run(['lint-all', '--db', B1, '--rule', 'doc-drift', '--project-rules', '--json'], FWork, True);  // pAllowCrash: an unreadable file may end the run with exit 3
  finally
    TFile.Move(Moved, U1);
  end;
  Chk(ckK4bVanishedEndsCleanly, ((R4b.ExitCode = CExitOk) or (R4b.ExitCode = CExitFindings) or (R4b.ExitCode = CExitFatal)) and
    not TD1.M(R4b.StdOut + R4b.StdErr, 'Access violation|Unhandled|Runtime error'), 'exit ' + R4b.ExitCode.ToString);
end;

procedure TDLD2b3IndentKeepTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3IndentKeepTest.K1ExitsZero;
begin
  Pass(ckK1ExitsZero);
end;

procedure TDLD2b3IndentKeepTest.K1ControlBlockWritten;
begin
  Pass(ckK1ControlBlockWritten);
end;

procedure TDLD2b3IndentKeepTest.K1TwoSpaceIndent;
begin
  Pass(ckK1TwoSpaceIndent);
end;

procedure TDLD2b3IndentKeepTest.K1CyclesStable;
begin
  Pass(ckK1CyclesStable);
end;

procedure TDLD2b3IndentKeepTest.K1LintZero;
begin
  Pass(ckK1LintZero);
end;

procedure TDLD2b3IndentKeepTest.K2DeclarationIndent;
begin
  Pass(ckK2DeclarationIndent);
end;

procedure TDLD2b3IndentKeepTest.K2NextCycleNoOp;
begin
  Pass(ckK2NextCycleNoOp);
end;

procedure TDLD2b3IndentKeepTest.K3ControlWrapped;
begin
  Pass(ckK3ControlWrapped);
end;

procedure TDLD2b3IndentKeepTest.K3KeepsTwoSpaces;
begin
  Pass(ckK3KeepsTwoSpaces);
end;

procedure TDLD2b3IndentKeepTest.K3LinesWithinLimit;
begin
  Pass(ckK3LinesWithinLimit);
end;

procedure TDLD2b3IndentKeepTest.K3LintZero;
begin
  Pass(ckK3LintZero);
end;

procedure TDLD2b3IndentKeepTest.K3SecondApplyNoOp;
begin
  Pass(ckK3SecondApplyNoOp);
end;

procedure TDLD2b3IndentKeepTest.K4LockedEndsCleanly;
begin
  Pass(ckK4LockedEndsCleanly);
end;

procedure TDLD2b3IndentKeepTest.K4LockedNoException;
begin
  Pass(ckK4LockedNoException);
end;

procedure TDLD2b3IndentKeepTest.K4bVanishedEndsCleanly;
begin
  Pass(ckK4bVanishedEndsCleanly);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3IndentKeepTest);

end.
