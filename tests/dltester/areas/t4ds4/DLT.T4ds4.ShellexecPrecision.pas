unit DLT.T4ds4.ShellexecPrecision;

/// <summary>Twin of run_shellexec_precision.ps1: unsafe-shellexecute separates a benign Explorer open from command injection, over the runner fixture tests\autotest\fixtures\shellexec\uShellExec.pas: three SAFE_ opens are silent; four UNSAFE_ shapes and the interpreter-with-runtime-args case are errors, the latter saying "launches a command interpreter"; exactly 5 findings, all errors, none a warning.</summary>
/// <remarks>12 runner checks -> 12 tests, 1:1 (ids = the runner Check names). The fixture is read in place from the tree (read-only; the lint output only); one spawned engine lint, stdout only (stderr went to a file in the runner). Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_shellexec_precision.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4ShellexecPrecisionTest = class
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
    procedure T1PrecisionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..11] of string = (
    'SafeOpenFolder is SILENT',
    'SafeOpenFolderExplore is SILENT',
    'SafeOpenWithLiteralParams is SILENT',
    'UnsafeRuntimeParameters is an ERROR',
    'UnsafeRunAsVerb is an ERROR',
    'UnsafeVariableVerb is an ERROR',
    'UnsafeWinExecConcat is an ERROR',
    'UnsafeInterpreter is an ERROR',
    'and it says WHY, not the generic non-literal message',
    'exactly 5 findings -- 3 benign opens silent',
    'all 5 are errors',
    'and nothing is downgraded to a warning');
  SAFE: array[0..2] of string = ('SafeOpenFolder', 'SafeOpenFolderExplore', 'SafeOpenWithLiteralParams');
  BAD: array[0..3] of string = ('UnsafeRuntimeParameters', 'UnsafeRunAsVerb', 'UnsafeVariableVerb', 'UnsafeWinExecConcat');
  FIVE = 5;
  ROUTINE_WINDOW = 6;

/// <summary>The runner's FlaggedLineOf: the line of the ShellExecute / WinExec call in the six lines from the routine header; -1 when missing.</summary>
function CallLineOf(const pLines: TArray<string>; const pRoutine: string): Integer;
begin
  Result:= -1;
  var Idx: Integer:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], '^procedure TShellExecProbe\.' + pRoutine + '\b', [roIgnoreCase]) then
    begin
      Idx:= I;
      Break;
    end;
  if Idx < 0 then
    Exit;
  for var I: Integer:= Idx to Min(Idx + ROUTINE_WINDOW, Length(pLines)) - 1 do
    if TRegEx.IsMatch(pLines[I], '(ShellExecute|WinExec)\s*\(', [roIgnoreCase]) then
      Exit(I + 1);
end;

/// <summary>The runner's SeverityAt: the severity of the first output line naming pLine as (n) or :n: ; empty when none.</summary>
function SeverityAt(const pText: string; pLine: Integer): string;
begin
  Result:= '';
  if pLine < 1 then
    Exit;
  for var L: string in pText.Split([#10]) do
    if TRegEx.IsMatch(L, '[\(:]' + IntToStr(pLine) + '[\):]', [roIgnoreCase]) then
    begin
      var M: TMatch:= TRegEx.Match(L, '\[(error|warning|info)\]', [roIgnoreCase]);
      if M.Success then
        Exit(M.Groups[1].Value);
    end;
end;

procedure TDLT4ds4ShellexecPrecisionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4shellprec');
  try
    var Fixture: string:= TDLPaths.Repo('tests\autotest\fixtures\shellexec\uShellExec.pas');
    var Src: TArray<string>:= TFile.ReadAllLines(Fixture);
    var Text: string:= TT3.Go(Fx, ['lint', Fixture, '--rule', 'unsafe-shellexecute']).StdOut.Replace(#13#10, #10);
    for var I: Integer:= 0 to High(SAFE) do
    begin
      var Ln: Integer:= CallLineOf(Src, SAFE[I]);
      FRec.Add(IDS[I], SeverityAt(Text, Ln) = '', 'line ' + IntToStr(Ln) + ' -> ''' + SeverityAt(Text, Ln) + '''');
    end;
    for var I: Integer:= 0 to High(BAD) do
    begin
      var Ln: Integer:= CallLineOf(Src, BAD[I]);
      FRec.Add(IDS[3 + I], SameText(SeverityAt(Text, Ln), 'error'), 'line ' + IntToStr(Ln) + ' -> ''' + SeverityAt(Text, Ln) + '''');
    end;
    var LnI: Integer:= CallLineOf(Src, 'UnsafeInterpreter');
    FRec.Add(IDS[7], SameText(SeverityAt(Text, LnI), 'error'), 'line ' + IntToStr(LnI) + ' -- literal lpFile meant the old rule could not see this at all');
    FRec.Add(IDS[8], TT4s4.Rx(Text, 'launches a command interpreter'), Text);
    var N: Integer:= TRegEx.Matches(Text, 'unsafe-shellexecute', [roIgnoreCase]).Count;
    var NErr: Integer:= TRegEx.Matches(Text, '\[error\] unsafe-shellexecute', [roIgnoreCase]).Count;
    var NWarn: Integer:= TRegEx.Matches(Text, '\[warning\] unsafe-shellexecute', [roIgnoreCase]).Count;
    FRec.Add(IDS[9], N = FIVE, 'got ' + IntToStr(N));
    FRec.Add(IDS[10], NErr = FIVE, 'got ' + IntToStr(NErr));
    FRec.Add(IDS[11], NWarn = 0, 'got ' + IntToStr(NWarn));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4ShellexecPrecisionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4ShellexecPrecisionTest.T1PrecisionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PrecisionCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4ShellexecPrecisionTest);

end.
