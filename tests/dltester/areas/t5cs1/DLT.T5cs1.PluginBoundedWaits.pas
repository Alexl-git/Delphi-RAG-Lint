unit DLT.T5cs1.PluginBoundedWaits;

/// <summary>Twin of run_plugin_bounded_waits.ps1: no unbounded wait (WaitForSingleObject / WaitForMultipleObjects with INFINITE, or a bare .WaitFor;) in DragLint.Plugin.ProcRun.pas and DragLint.Plugin.Editor.pas (comments skipped), with a positive control (planted waits are found) and a negative control (comments and bounded waits are not flagged).</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1. Pure source-text reads (no engine). The runner prints four PASS lines and has no Check function: one test per PASS line. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_plugin_bounded_waits.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1PluginBoundedWaitsTest = class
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
    procedure T1PluginBoundedWaitsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  ID_01 = 'positive control';
  ID_02 = 'negative control';
  ID_03 = 'DragLint.Plugin.ProcRun.pas';
  ID_04 = 'DragLint.Plugin.Editor.pas';

  WAIT_PATTERN = 'Wait(ForSingleObject|ForMultipleObjects)\s*\([^;]*\bINFINITE\s*\)|\.WaitFor\s*;';

/// <summary>The runner's Get-Unbounded: the 1-based line numbers holding an unbounded wait, brace and line comments skipped.</summary>
function Unbounded(const pLines: TArray<string>): TArray<Integer>;
begin
  Result:= nil;
  var InBrace: Boolean:= False;
  for var I: Integer:= 0 to High(pLines) do
  begin
    var L: string:= pLines[I];
    if InBrace then
    begin
      if L.Contains('}') then
      begin
        InBrace:= False;
        L:= TRegEx.Replace(L, '^[^}]*\}', '');
      end
      else
        Continue;
    end;
    L:= TRegEx.Replace(L, '\{[^}]*\}', '');
    L:= TRegEx.Replace(L, '//.*$', '');
    L:= TRegEx.Replace(L, '\(\*.*?\*\)', '');
    if L.Contains('{') then
    begin
      InBrace:= True;
      L:= TRegEx.Replace(L, '\{.*$', '');
    end;
    if C4Rx(L, WAIT_PATTERN) then
      Result:= Result + [I + 1];
  end;
end;

procedure TDLT5cs1PluginBoundedWaitsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Ctl: TArray<Integer>:= Unbounded(['  WaitForSingleObject(PI.hProcess, INFINITE);', '  T.WaitFor;']);
  FRec.Add(ID_01, Length(Ctl) = 2, 'planted waits found: ' + IntToStr(Length(Ctl)) + ' of 2');
  var Neg: TArray<Integer>:= Unbounded(['{ INFINITE is fine }', '  // WaitForSingleObject(H, INFINITE);', '  WaitForSingleObject(H, 2000);']);
  FRec.Add(ID_02, Length(Neg) = 0, 'comment/bounded flagged: ' + IntToStr(Length(Neg)));
  var Ids: TArray<string>:= [ID_03, ID_04];
  for var U: string in Ids do
  begin
    var Hits: TArray<Integer>:= Unbounded(TFile.ReadAllLines(TDLPaths.Repo('src\delphi-plugin\' + U)));
    var Txt: string:= '';
    for var H: Integer in Hits do
      Txt:= Txt + IntToStr(H) + ',';
    FRec.Add(U, Length(Hits) = 0, 'unbounded wait at line(s) ' + Txt);
  end;
end;

procedure TDLT5cs1PluginBoundedWaitsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1PluginBoundedWaitsTest.T1PluginBoundedWaitsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PluginBoundedWaitsCheck', [ID_01, ID_02, ID_03, ID_04]);
  TDUnitX.RegisterTestFixture(TDLT5cs1PluginBoundedWaitsTest);

end.
