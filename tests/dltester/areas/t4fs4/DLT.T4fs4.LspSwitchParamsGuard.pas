unit DLT.T4fs4.LspSwitchParamsGuard;

/// <summary>Twin of run_lsp_switch_params_guard.ps1: `drag-lint-switch --delphi --on --params "..."` registers the PARAMETERS the IDE launches the server with (the defect: CreateEntry took AParams but the one call site passed a literal empty string, so every registration launched drag-lint.exe with no parameters and the merge proxy, selected by `lsp --proxy`, never started). The registry is read DIRECTLY (a tool reporting what it believes it wrote is no evidence), under a scratch HKCU root; the real Embarcadero LSP key is never touched.</summary>
/// <remarks>8 checks as the runner (1:1). The staged drag-lint-switch.exe (TS4Switch.Exe) is spawned with --reg-root pointing at HKCU\Software\DragLintTest\SwitchParamsGuardTwin (a root of its own, so a concurrent runner cannot collide); TRegistry reads Parameters and FileName. The scratch root is deleted before and after (HKCU restored: the parent DragLintTest key is removed again when it is left empty). Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_switch_params_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspSwitchParamsGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SwitchParamsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Win.Registry,
  Winapi.Windows,
  DLT.Process,
  DLT.T4fs4.SwitchCommon;

const
  ParentKey = 'Software\DragLintTest';
  RegRoot = 'Software\DragLintTest\SwitchParamsGuardTwin';
  Wanted = 'lsp --proxy --delphilsp-exe C:\x\DelphiLSP.exe';

function FirstLine(const pText: string): string;
begin
  var L: TArray<string>:= pText.Split([#10]);
  Result:= if Length(L) > 0 then L[0].Trim else '';
end;

{ The first subkey of the scratch root ('' when none). }
function FirstEntry(pReg: TRegistry): string;
begin
  Result:= '';
  if pReg.OpenKeyReadOnly(RegRoot) then
  try
    var L: TStringList:= TStringList.Create;
    try
      pReg.GetKeyNames(L);
      if L.Count > 0 then Result:= L[0];
    finally
      L.Free;
    end;
  finally
    pReg.CloseKey;
  end;
end;

function ValueOf(pReg: TRegistry; const pEntry, pName: string): string;
begin
  Result:= '';
  if pReg.OpenKeyReadOnly(RegRoot + '\' + pEntry) then
  try
    if pReg.ValueExists(pName) then Result:= pReg.ReadString(pName);
  finally
    pReg.CloseKey;
  end;
end;

procedure Cleanup(pReg: TRegistry);
begin
  pReg.DeleteKey(RegRoot);
  if pReg.OpenKeyReadOnly(ParentKey) then
  begin
    var L: TStringList:= TStringList.Create;
    try
      pReg.GetKeyNames(L);
      var Vals: TStringList:= TStringList.Create;
      try
        pReg.GetValueNames(Vals);
        var Empty: Boolean:= (L.Count = 0) and (Vals.Count = 0);
        pReg.CloseKey;
        if Empty then pReg.DeleteKey(ParentKey);
      finally
        Vals.Free;
      end;
    finally
      L.Free;
    end;
  end;
end;

procedure TDLT4fs4LspSwitchParamsGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4-swparams');
  var Reg: TRegistry:= TRegistry.Create(KEY_ALL_ACCESS);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if TS4Switch.Missing <> '' then Exit;  // reported once by RequireStaged in the checks
    FRec.Add('the scratch reg-root is NOT the real Embarcadero LSP key', not RegRoot.ToLower.Contains('embarcadero'), RegRoot);
    Reg.DeleteKey(RegRoot);
    var FakeExe: string:= Fx.P('draglint-switch-guard-fake.exe');
    TFile.WriteAllText(FakeExe, 'not a real exe', TEncoding.ASCII);
    try
      var OnR: TDLProcResult:= TS4Switch.Run(['--delphi', '--on', '--exe', FakeExe, '--params', Wanted, '--reg-root', RegRoot], Fx.Work);
      FRec.Add('--params is an accepted argument', not OnR.Both.ToLower.Contains('unknown argument'), FirstLine(OnR.Both));
      FRec.Add('--on succeeded', (OnR.ExitCode = 0) or (OnR.ExitCode = 1), 'exit ' + IntToStr(OnR.ExitCode));
      var Entry: string:= FirstEntry(Reg);
      FRec.Add('an entry was created under the scratch root', Entry <> '');
      var Params: string:= if Entry <> '' then ValueOf(Reg, Entry, 'Parameters') else '';
      FRec.Add('Parameters is NON-EMPTY', Params <> '', 'got: ''' + Params + '''');
      FRec.Add('Parameters is exactly what was passed', Params = Wanted, 'got: ''' + Params + '''');
      var ExePath: string:= if Entry <> '' then ValueOf(Reg, Entry, 'FileName') else '';
      FRec.Add('the same entry also recorded the --exe path (value FileName)', SameText(ExePath, FakeExe), 'got: ''' + ExePath + '''');
      TS4Switch.Run(['--delphi', '--off', '--exe', FakeExe, '--reg-root', RegRoot, '--backup-dir', Fx.Work], Fx.Work);
      var Left: Integer:= 0;
      if Reg.OpenKeyReadOnly(RegRoot) then
      try
        var L: TStringList:= TStringList.Create;
        try
          Reg.GetKeyNames(L);
          Left:= L.Count;
        finally
          L.Free;
        end;
      finally
        Reg.CloseKey;
      end;
      FRec.Add('--off removes the entry again', Left = 0, 'entries left: ' + IntToStr(Left));
    finally
      Cleanup(Reg);
    end;
  finally
    Reg.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspSwitchParamsGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs4LspSwitchParamsGuardTest.T1SwitchParamsCheck(const pId: string);
begin
  TS4Switch.RequireStaged;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SwitchParamsCheck', ['the scratch reg-root is NOT the real Embarcadero LSP key', '--params is an accepted argument', '--on succeeded', 'an entry was created under the scratch root',
    'Parameters is NON-EMPTY', 'Parameters is exactly what was passed', 'the same entry also recorded the --exe path (value FileName)', '--off removes the entry again']);
  TDUnitX.RegisterTestFixture(TDLT4fs4LspSwitchParamsGuardTest);

end.
