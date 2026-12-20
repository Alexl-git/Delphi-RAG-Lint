unit DLT.T4e8.PropDeclType;

/// <summary>Twin of run_prop_decl_type.ps1: ResolvePropertyDeclaredType returns the FULL declared type (generic, indexed,
/// re-published), does not cache a miss and ClearPropertyDeclaredTypeCache drops a stale answer. The runner builds
/// tests\PropDeclTypeTests.dpr with the CLI dcc64 args, stages the tree-sitter DLLs and runs it; verdict = exit 0 and an
/// 'N passed, 0 failed' line.</summary>
/// <remarks>FIXDCC: build through TT4e8.BuildRun (gated, scratch). Without rsvars.bat the tests pass with a SKIP text.
/// 3 runner outcomes (compile, exit code, summary line) + one test per [PASS] label the exe prints (10), checked by its PASS line. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_prop_decl_type.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8PropDeclTypeTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Builds and runs the harness once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8PropDeclTypeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common;

const
  TAIL_LINES = 6;
  C_BUILD = 'PropDeclTypeTests.dpr compiled and produced its exe';
  C_EXIT = 'PropDeclTypeTests.exe exit 0';
  C_SUM = 'output holds an N passed, 0 failed summary';
  LABELS: array[0..9] of string = (
    'generic Map = TDictionary<string, Integer>',
    'indexed Items = TFoo',
    'indexed generic Cells = TArray<string>',
    'CONTROL plain Count = Integer',
    're-published Map = TDictionary<string, Integer>',
    're-published Map declared in PdtBase.TPBase',
    'CONTROL re-published Count = Integer',
    'PREMISE orphan Text unresolved before TPLate is indexed',
    'orphan Text = string once TPLate is indexed',
    'orphan Text = WideString after the ancestor changed + cache cleared');

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_EXIT, C_SUM];
  for var L: string in LABELS do
    Result:= Result + [L];
end;

function HasPass(const pOut, pLabel: string): Boolean;
begin
  Result:= False;
  for var L: string in TT4e8.Lines(pOut) do
  begin
    var T: string:= L.Trim;
    if T.StartsWith('[PASS]') then
      T:= T.Substring(Length('[PASS]')).TrimLeft
    else if T.StartsWith('PASS ') then
      T:= T.Substring(Length('PASS')).TrimLeft
    else
      Continue;
    if (T = pLabel) or T.StartsWith(pLabel + '  ') then
      Exit(True);
  end;
end;

procedure TDLT4e8PropDeclTypeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8propdecl');
  try
    try
      var B, R: TDLProcResult;
      var Ok: Boolean:= TT4e8.BuildRun(Fx, TDLPaths.Repo('tests'), 'PropDeclTypeTests.dpr', '-B ' + TT4e8.CliDccArgs, True, [], B, R);
      FRec.Add(C_BUILD, Ok, TT4e8.Tail(B.StdOut, TAIL_LINES));
      if not Ok then
      begin
        TT4e8.NotReached(FRec, Ids, FRec.Count, 'compile failed');
        Exit;
      end;
      FRec.Add(C_EXIT, R.ExitCode = 0, 'exit=' + R.ExitCode.ToString + ' ' + TT4e8.Tail(R.Both, TAIL_LINES));
      FRec.Add(C_SUM, C4Rx(R.Both, '(\d+) passed, 0 failed'), TT4e8.Tail(R.Both, TAIL_LINES));
      for var L: string in LABELS do
        FRec.Add(L, HasPass(R.Both, L), TT4e8.Tail(R.Both, TAIL_LINES));
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8PropDeclTypeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8PropDeclTypeTest.TT4e8PropDeclTypeCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8PropDeclTypeCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8PropDeclTypeTest);

end.
