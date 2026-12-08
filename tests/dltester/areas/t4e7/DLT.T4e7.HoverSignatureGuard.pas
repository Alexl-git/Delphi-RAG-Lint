unit DLT.T4e7.HoverSignatureGuard;

/// <summary>Twin of run_hover_signature_guard.ps1: the hover header shows a PROPERTY's and a FIELD's declared type (new
/// composer) where the old composer did not, while a routine, an enum value and a bare symbol render byte-identically,
/// through the HoverSignatureHarness.dpr console harness.</summary>
/// <remarks>FIXDCC: the harness is built by TT4e7.HarnessBuild (gated dcc64, -U src\delphi-plugin) into a TT4e7Fx scratch folder.
/// The key=value output is read the runner's way (leading blanks allowed, value trimmed, keys case-insensitive; a missing
/// key is PowerShell $null, so two missing keys compare equal under -ceq). The runner has no SKIP.
/// 12 checks -> 12 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_signature_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7HoverSignatureGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the harness once, runs it and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7HoverSignatureGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4e7.Common;

const
  TAIL_LINES = 6;
  DONE_LINES = 3;
  C_BUILD = 'HoverSignatureHarness.dpr builds (Win64 Debug)';
  C_DONE = 'harness ran to completion';
  C_P1 = 'PROP: the new composer shows ": Boolean"';
  C_P2 = 'PROP: the OLD composer did NOT (the guard discriminates)';
  C_PE = 'PROPEV: a non-trivial property type survives verbatim';
  C_F1 = 'FIELD: a field shows its type too';
  C_F2 = 'FIELD: the OLD composer did NOT';
  C_U1 = 'FUNC: a routine is byte-identical to before';
  C_U2 = 'FUNC: the parameter list is NOT pasted where the return type goes';
  C_E1 = 'ENUMVAL: still renders " = 0", not ": 0"';
  C_E2 = 'ENUMVAL: byte-identical to before';
  C_BARE = 'BARE: a symbol with nothing to add is unchanged';

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_DONE, C_P1, C_P2, C_PE, C_F1, C_F2, C_U1, C_U2, C_E1, C_E2, C_BARE];
end;

procedure TDLT4e7HoverSignatureGuardTest.SetupFixture;  // dl:ok duplicate-code@7501 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7hoversig');
  try
    try
      var OutDir: string:= Fx.P('out');
      var B: TDLProcResult:= TT4e7.HarnessBuild(TDLPaths.Repo('tests\autotest\fixtures\hoversignature'),
        'HoverSignatureHarness.dpr', '-U"' + TDLPaths.Repo('src\delphi-plugin') + '"', OutDir);
      var BuildOk: Boolean:= TT4e7.BuildOk(B);
      FRec.Add(C_BUILD, BuildOk, TT4e7.Tail(B.StdOut, TAIL_LINES));
      var Exe: string:= TPath.Combine(OutDir, 'HoverSignatureHarness.exe');
      if not BuildOk or not TFile.Exists(Exe) then
      begin
        TT4e7.NotReached(FRec, Ids, FRec.Count, 'FATAL: harness exe not found (the runner exits 1)');
        Exit;
      end;
      var Out: string:= TDLProcess.Run(Exe, [], OutDir).Both;
      var Kv: TDictionary<string, string>:= TT4e7.KeyValues(Out, True);
      try
        var V: TFunc<string, string>:=
          function(pKey: string): string
          begin
            if not Kv.TryGetValue(pKey, Result) then
              Result:= '';
          end;
        var Same: TFunc<string, string, Boolean>:=
          function(pA, pB: string): Boolean
          begin
            Result:= (Kv.ContainsKey(pA) = Kv.ContainsKey(pB)) and (V(pA) = V(pB));
          end;
        FRec.Add(C_DONE, C4Rx(Out, 'DONE'), TT4e7.Tail(Out, DONE_LINES));
        FRec.Add(C_P1, SameText(V('PROP.NEW'), 'property Vcl.ExtCtrls.TTimer.Enabled: Boolean'), 'got ''' + V('PROP.NEW') + '''');
        FRec.Add(C_P2, SameText(V('PROP.OLD'), 'property Vcl.ExtCtrls.TTimer.Enabled'), 'got ''' + V('PROP.OLD') + '''');
        FRec.Add(C_PE, C4Rx(V('PROPEV.NEW'), ':\s*TNotifyEvent$'), 'got ''' + V('PROPEV.NEW') + '''');
        FRec.Add(C_F1, C4Rx(V('FIELD.NEW'), ':\s*TComponentName$'), 'got ''' + V('FIELD.NEW') + '''');
        FRec.Add(C_F2, not V('FIELD.OLD').Contains(':'), 'got ''' + V('FIELD.OLD') + '''');
        FRec.Add(C_U1, Same('FUNC.NEW', 'FUNC.OLD'), 'new=''' + V('FUNC.NEW') + ''' old=''' + V('FUNC.OLD') + '''');
        FRec.Add(C_U2, SameText(V('FUNC.NEW'), 'function System.SysUtils.Trim(const S: string): string'),
          'got ''' + V('FUNC.NEW') + '''');
        FRec.Add(C_E1, C4Rx(V('ENUMVAL.NEW'), '\s=\s0$'), 'got ''' + V('ENUMVAL.NEW') + '''');
        FRec.Add(C_E2, Same('ENUMVAL.NEW', 'ENUMVAL.OLD'), 'new=''' + V('ENUMVAL.NEW') + ''' old=''' + V('ENUMVAL.OLD') + '''');
        FRec.Add(C_BARE, Same('BARE.NEW', 'BARE.OLD'), 'new=''' + V('BARE.NEW') + ''' old=''' + V('BARE.OLD') + '''');
      finally
        Kv.Free;
      end;
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7HoverSignatureGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7HoverSignatureGuardTest.TT4e7HoverSignatureGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7HoverSignatureGuardCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7HoverSignatureGuardTest);

end.
