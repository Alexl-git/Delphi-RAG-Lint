unit DLT.V316mem.Addresses;

/// <summary>2.16 MEM316: the 32-bit engine works with addresses above 2 GB, and a command that runs out of memory never ends with an exit code
/// that means an answer.</summary>
/// <remarks>Category v316mem. The tests take addresses away from a running engine (VirtualAllocEx, MEM_RESERVE), so a small source is enough and the
/// memory of the computer is not used. They say something about the 32-bit engine only; for the 64-bit one they pass with a SKIP note.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>The 32-bit engine with few or only high addresses.</summary>
  [TestFixture]
  [Category('v316mem')]
  TDLTV316MemAddressesTest = class
  strict private
    FFx : TC4Fx;
    FAll: TDLProcResult;
    FFound: TDLProcResult;
    function FindArgs: TArray<string>;
    function LintArgs: TArray<string>;
  public
    /// <summary>Writes and indexes the source: many units, so that the engine runs long enough to be caught.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The header of the 32-bit engine says that it can use addresses above 2 GB.</summary>
    [Test] procedure HeaderAsksForLargeAddresses;
    /// <summary>Everything below 2 GB is taken: the memory of the run lies above it, and the report is the one of an undisturbed run.</summary>
    [Test] procedure Lint_OnlyHighAddresses_SameReport;
    /// <summary>All free addresses are taken at several moments: the answer is whole, or the exit code is 3 and the reason is named.</summary>
    [Test] procedure Find_NoAddressesLeft_NeverAShortAnswer;
    /// <summary>The same for lint-all, whose exit code 1 means "findings".</summary>
    [Test] procedure Lint_NoAddressesLeft_NeverAShortReport;
    /// <summary>--workers 100: every thread takes 64 MB for its stack; the engine takes fewer threads, and the index is there.</summary>
    [Test] procedure Index_FarTooManyWorkers_Works;
  end;

  /// <summary>The watch itself, in the tester's own process.</summary>
  [TestFixture]
  [Category('v316mem')]
  TDLTV316MemWatchTest = class
  public
    /// <summary>Clears what the tests noted.</summary>
    [TearDown] procedure TearDown;
    /// <summary>An exception for a lack of memory that somebody caught turns every exit code into 3, once.</summary>
    [Test] procedure CaughtLackOfMemory_IsNotAnAnswer;
    /// <summary>Another caught exception changes nothing.</summary>
    [Test] procedure OtherException_KeepsTheCode;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.Companions,
  DLT.T3s1.Common,
  DRagLint.CLI.MemoryWatch;

const
  RUN_MS        = 900000;
  UNITS         = 60;
  LINT_UNITS    = 12; { the units a second index has, for lint-all }
  ROUTINES      = 400;
  NOT_CHECKED   = 'SKIP: says something about the 32-bit engine only';
  LOWEST        = $10000;
  TWO_GB        = $80000000;
  FOUR_GB       = $FFFF0000;
  UNDISTURBED   = MaxInt; { no run uses so many ms }
  STEP          = $10000; { VirtualAlloc reserves in steps of 64 KB }
  EXIT_NO_MEMORY = 3;
  SAYS_WHY      = 'out of memory -- the answer of this command is not complete. This is the 32-bit engine';
  LF            = #10;

type
  TAreaAction = reference to procedure(const pArea: TMemoryBasicInformation);

{ Calls pAction for every area of pProcess that begins in pFrom..pTo - 1. }
procedure ForAreas(pProcess: THandle; pFrom, pTo: NativeUInt; const pAction: TAreaAction);
begin
  var Address: NativeUInt:= pFrom;
  var Area: TMemoryBasicInformation;
  while (Address < pTo) and (VirtualQueryEx(pProcess, Pointer(Address), Area, SizeOf(Area)) <> 0) do
  begin
    pAction(Area);
    Address:= NativeUInt(Area.BaseAddress) + Area.RegionSize;
  end;
end;

{ Takes every free address of the process in pFrom..pTo - 1. }
procedure TakeAddresses(pProcess: THandle; pFrom, pTo: NativeUInt);
begin
  ForAreas(pProcess, pFrom, pTo, procedure(const pArea: TMemoryBasicInformation)
    begin
      if pArea.State <> MEM_FREE then Exit;
      var First: NativeUInt:= (NativeUInt(pArea.BaseAddress) + STEP - 1) and not NativeUInt(STEP - 1);
      var Behind: NativeUInt:= NativeUInt(pArea.BaseAddress) + pArea.RegionSize;
      if Behind > pTo then Behind:= pTo;
      Behind:= Behind and not NativeUInt(STEP - 1);
      if Behind > First then VirtualAllocEx(pProcess, Pointer(First), Behind - First, MEM_RESERVE, PAGE_NOACCESS);
    end);
end;

{ As Assert.AreEqual, but names the place only: the texts have megabytes. }
procedure CheckSame(const pWanted, pGot, pWhen: string);
const
  SHOWN = 120;
begin
  if pWanted = pGot then Exit;
  var At: Integer:= 1;
  while (At <= Length(pWanted)) and (At <= Length(pGot)) and (pWanted[At] = pGot[At]) do Inc(At);
  Assert.Fail(Format('%s: %d characters wanted, %d came; from character %d on: %s | %s', [pWhen, Length(pWanted), Length(pGot), At,
    Copy(pWanted, At, SHOWN), Copy(pGot, At, SHOWN)]));
end;

{ Bytes in use above 2 GB. }
function HighBytes(pProcess: THandle): NativeUInt;
begin
  var Sum: NativeUInt:= 0;
  ForAreas(pProcess, TWO_GB, FOUR_GB, procedure(const pArea: TMemoryBasicInformation)
    begin
      if pArea.State = MEM_COMMIT then Inc(Sum, pArea.RegionSize);
    end);
  Result:= Sum;
end;

function ProcessorMs(pProcess: THandle): Int64;
const
  UNITS_PER_MS = 10000;
begin
  var Made, Ended, Kernel, User: TFileTime;
  if not GetProcessTimes(pProcess, Made, Ended, Kernel, User) then Exit(0);
  Result:= (Int64(Kernel) + Int64(User)) div UNITS_PER_MS;
end;

{ Runs the engine and takes the addresses below pTo when it has used pAtMs of processor time. pHigh: the most it had above 2 GB. }
function RunSqueezed(const pArgs: TArray<string>; const pFolder: string; pAtMs: Int64; pTo: NativeUInt; out pHigh: NativeUInt): TDLProcResult;
const
  LOOK_MS = 5;
begin
  pHigh:= 0;
  var Child: TDLAsyncProcess:= TDLAsyncProcess.Start(TT3.Exe, pArgs, pFolder);
  try
    var Process: THandle:= OpenProcess(PROCESS_QUERY_INFORMATION or PROCESS_VM_OPERATION or PROCESS_VM_READ, False, Child.ProcessId);
    Assert.IsTrue(Process <> 0, 'the engine cannot be opened');
    try
      while Child.Running and (ProcessorMs(Process) < pAtMs) do Sleep(LOOK_MS);
      TakeAddresses(Process, LOWEST, pTo);
      while Child.Running and (Child.ElapsedMs < RUN_MS) do
      begin
        var High: NativeUInt:= HighBytes(Process);
        if High > pHigh then pHigh:= High;
        Sleep(LOOK_MS * LOOK_MS);
      end;
      Assert.IsTrue(Child.WaitOrKill(0), 'the engine did not end');
    finally
      CloseHandle(Process);
    end;
    Result:= Child.Outcome;
  finally
    Child.Free;
  end;
end;

{ TDLTV316MemAddressesTest }

procedure Only32;
begin
  if not TDLCompanions.EngineIs32Bit then Assert.Pass(NOT_CHECKED);
end;

function TDLTV316MemAddressesTest.FindArgs: TArray<string>;
begin
  Result:= ['query', 'find', '--decl-contains', 'Integer', '--kind', 'function', '--db', FFx.Db];
end;

function TDLTV316MemAddressesTest.LintArgs: TArray<string>;
begin
  Result:= TDLProcess.WithRulesBefore28(['lint-all', '--db', FFx.P('lint.sqlite'), '--library-db', 'none', '--no-reindex', '--jobs', '1', '--json']); { more rules }
end;

procedure TDLTV316MemAddressesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v316mem');
  if not TDLCompanions.EngineIs32Bit then Exit;
  for var U: Integer:= 1 to UNITS do
  begin
    var Heads: TStringBuilder:= TStringBuilder.Create;
    var Bodies: TStringBuilder:= TStringBuilder.Create;
    try
      for var R: Integer:= 1 to ROUTINES do
      begin
        Heads.AppendFormat('function Work%d(const pText: string; pCount: Integer): Integer;' + LF, [R]);
        Bodies.AppendFormat('function Work%d(const pText: string; pCount: Integer): Integer;' + LF + 'begin' + LF + '  Result := Length(pText) + pCount + %0:d;' + LF +
          'end;' + LF + LF, [R]);
      end;
      var Source: string:= Format('unit Unit%d;' + LF + LF + 'interface' + LF + LF + '%s' + LF + 'implementation' + LF + LF + '%send.' + LF, [U, Heads.ToString, Bodies.ToString]);
      FFx.Put(Format('src\Unit%d.pas', [U]), Source);
      if U <= LINT_UNITS then FFx.Put(Format('lint\Unit%d.pas', [U]), Source);
    finally
      Bodies.Free;
      Heads.Free;
    end;
  end;
  var Made: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Made.ExitCode, Made.StdErr);
  Made:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('lint'), '--db', FFx.P('lint.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Made.ExitCode, Made.StdErr);
  var High: NativeUInt;
  FAll  := RunSqueezed(LintArgs, FFx.Work, UNDISTURBED, LOWEST, High); { started as the others: TDLProcess.Run changes the report of a lint run }
  Assert.AreEqual(1, FAll.ExitCode, 'findings, and all of them: ' + FAll.StdErr);
  FFound:= TDLProcess.Run(TT3.Exe, FindArgs, FFx.Work, RUN_MS);
  Assert.AreEqual(0, FFound.ExitCode, FFound.StdErr);
  Assert.Contains(FFound.StdOut, Format('%d match(es)', [UNITS * ROUTINES]));
end;

procedure TDLTV316MemAddressesTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLTV316MemAddressesTest.HeaderAsksForLargeAddresses;
const
  AT_HEADER = $3C; AT_FLAGS = 22; LARGE_ADDRESSES = $20;
begin
  Only32;
  var Image: TBytes:= TFile.ReadAllBytes(TT3.Exe);
  var Header: Integer:= PInteger(@Image[AT_HEADER])^;
  Assert.IsTrue(PWord(@Image[Header + AT_FLAGS])^ and LARGE_ADDRESSES <> 0);
end;

procedure TDLTV316MemAddressesTest.Lint_OnlyHighAddresses_SameReport;
const
  AT_MS = 400; ENOUGH = 8 * 1024 * 1024;
begin
  Only32;
  var High: NativeUInt;
  var Ran: TDLProcResult:= RunSqueezed(LintArgs, FFx.Work, AT_MS, TWO_GB, High);
  Assert.AreEqual(FAll.ExitCode, Ran.ExitCode, Ran.StdErr);
  CheckSame(FAll.StdOut, Ran.StdOut, 'high addresses only');
  Assert.IsTrue(High > ENOUGH, Format('only %d KB were above 2 GB: the run proves nothing', [High div 1024]));
end;

procedure TDLTV316MemAddressesTest.Find_NoAddressesLeft_NeverAShortAnswer;
const
  MOMENTS: array[0..7] of Integer = (30, 60, 90, 120, 180, 240, 320, 420);
begin
  Only32;
  var Named: Integer:= 0;
  for var Moment: Integer in MOMENTS do
  begin
    var High: NativeUInt;
    var Ran: TDLProcResult:= RunSqueezed(FindArgs, FFx.Work, Moment, FOUR_GB, High);
    if Ran.ExitCode in [0, 1, 2] then CheckSame(FFound.StdOut, Ran.StdOut, Format('at %d ms, exit code %d', [Moment, Ran.ExitCode]));
    if (Ran.ExitCode = EXIT_NO_MEMORY) and Ran.StdErr.Contains(SAYS_WHY) then Inc(Named);
  end;
  Assert.IsTrue(Named > 0, 'no run was caught without memory: the test proves nothing');
end;

procedure TDLTV316MemAddressesTest.Lint_NoAddressesLeft_NeverAShortReport;
const
  MOMENTS: array[0..3] of Integer = (400, 1000, 2000, 4000);
begin
  Only32;
  var Named: Integer:= 0;
  for var Moment: Integer in MOMENTS do
  begin
    var High: NativeUInt;
    var Ran: TDLProcResult:= RunSqueezed(LintArgs, FFx.Work, Moment, FOUR_GB, High);
    if Ran.ExitCode in [0, 1, 2] then CheckSame(FAll.StdOut, Ran.StdOut, Format('at %d ms, exit code %d', [Moment, Ran.ExitCode]));
    if (Ran.ExitCode = EXIT_NO_MEMORY) and Ran.StdErr.Contains(SAYS_WHY) then Inc(Named);
  end;
  Assert.IsTrue(Named > 0, 'no run was caught without memory: the test proves nothing');
end;

procedure TDLTV316MemAddressesTest.Index_FarTooManyWorkers_Works;
begin
  Only32;
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('src'), '--db', FFx.P('many.sqlite'), '--library-db', 'none', '--workers', '100'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdErr);
  Assert.Contains(Ran.StdOut, Format('Files: %d,', [UNITS]));
end;

{ TDLTV316MemWatchTest }

procedure TDLTV316MemWatchTest.TearDown;
begin
  BeginMemoryWatch;
end;

procedure TDLTV316MemWatchTest.CaughtLackOfMemory_IsNotAnAnswer;
begin
  BeginMemoryWatch;
  Assert.IsFalse(MemoryRanOut);
  try
    raise EOutOfMemory.Create('planted');
  except // dl:ok try-except-swallowed@6b3e -- REVIEWED 2026-12-31 MEM316: the planted exception is the test
    on EOutOfMemory do; // dl:ok empty-on-handler@bd8b -- REVIEWED 2026-12-31 MEM316: swallowed on purpose, as a reader of one file does that catches everything
  end;
  Assert.IsTrue(MemoryRanOut);
  Assert.AreEqual(EXIT_NO_MEMORY, EndMemoryWatch(0));
  Assert.AreEqual(0, EndMemoryWatch(0), 'said once');
end;

procedure TDLTV316MemWatchTest.OtherException_KeepsTheCode;
begin
  BeginMemoryWatch;
  try
    raise EInOutError.Create('planted');
  except // dl:ok try-except-swallowed@d59a -- REVIEWED 2026-12-31 MEM316: the planted exception is the test
    on EInOutError do; // dl:ok empty-on-handler@59cd -- REVIEWED 2026-12-31 MEM316: the planted exception is the test
  end;
  Assert.AreEqual(1, EndMemoryWatch(1));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316MemAddressesTest);
  TDUnitX.RegisterTestFixture(TDLTV316MemWatchTest);

end.
