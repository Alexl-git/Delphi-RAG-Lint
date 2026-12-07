unit DLT.T4as1.DprMessageboxGateGuard;

/// <summary>Twin of run_dpr_messagebox_gate_guard.ps1 (GUILOCK, dpr:313): every Application.MessageBox in ConvRulesEditor.dpr runs inside RunNativeDialog (a RunNativeDialog within the 4 lines above); the pre-fix text of the dpr (a bare MessageBox) must FAIL the same check.</summary>
/// <remarks>Same 3 checks as the runner. Pure source scan of src\tools\convrules-editor\ConvRulesEditor.dpr read in place from the repo; no engine involved. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_dpr_messagebox_gate_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1DprMessageboxGateGuardTest = class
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
    procedure T1DprGateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  GateWindow = 4;
  NeedleBox = 'Application\.MessageBox\(';

/// <summary>1-based lines holding Application.MessageBox with no RunNativeDialog within the 4 lines above (or on the line).</summary>
function Bare(const pText: string): TArray<Integer>;
begin
  Result:= nil;
  var Ls: TStringList:= TStringList.Create;
  try
    Ls.Text:= pText;
    for var I: Integer:= 0 to Ls.Count - 1 do
      if TRegEx.IsMatch(Ls[I], NeedleBox) then
      begin
        var Gated: Boolean:= False;
        for var J: Integer:= (if I - GateWindow < 0 then 0 else I - GateWindow) to I do
          if Ls[J].Contains('RunNativeDialog') then
            Gated:= True;
        if not Gated then
          Result:= Result + [I + 1];
      end;
  finally
    Ls.Free;
  end;
end;

procedure TDLT4as1DprMessageboxGateGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Real: string:= TFile.ReadAllText(TDLPaths.Repo('src\tools\convrules-editor\ConvRulesEditor.dpr'), TEncoding.ASCII);
  var N: Integer:= TRegEx.Matches(Real, NeedleBox).Count;
  FRec.Add('dpr.has.messagebox', N >= 1, 'found ' + IntToStr(N) + ': the check would be vacuous');
  var B: TArray<Integer>:= Bare(Real);
  FRec.Add('dpr.messagebox.gated', Length(B) = 0, 'bare at ' + IntToStr(Length(B)) + ' line(s)');
  var Old: string:= '    on E: Exception do'#13#10'      Application.MessageBox(PChar(''x''), ''ConvRulesEditor'', 0);';
  FRec.Add('control.old.code.fails', Length(Bare(Old)) = 1, 'the check cannot fail');
end;

procedure TDLT4as1DprMessageboxGateGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1DprMessageboxGateGuardTest.T1DprGateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DprGateCheck', ['dpr.has.messagebox', 'dpr.messagebox.gated', 'control.old.code.fails']);
  TDUnitX.RegisterTestFixture(TDLT4as1DprMessageboxGateGuardTest);

end.
