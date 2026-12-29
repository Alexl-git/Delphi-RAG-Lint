unit DLT.T4e9.StyFixes;

/// <summary>Twin of run_v151_STY_fixes.ps1: lane STY autofix guard (boolean-assign-if): the fix writes the expected bytes, the rule is quiet afterwards and the fixed unit compiles (dcc64); the unfixed fixture reports the rule 4 times (control).</summary>
/// <remarks>FIXDCC: the compile smoke runs through TT4e9.GatedBat (gated, scratch); the engine on the process route (TT4e9Fx). 4 checks -> 4 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_STY_fixes.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9StyFixesTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e9StyFixesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  System.DateUtils,
  DLT.Process,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e9.Common;

const
  C_CTL = 'control: unfixed fixture reports boolean-assign-if x4';
  C_BYTES = 'applied bytes equal the expected fixed unit';
  C_QUIET = 'fixed unit no longer reports the rule';
  C_DCC = 'fixed unit compiles (dcc64)';
  RULE_RX = '"rule"\s*:\s*"boolean-assign-if"';
  FIXTURE = 'tests\autofix\fixtures\boolean-assign-if';

function Ids: TArray<string>;
begin
  Result:= [C_CTL, C_BYTES, C_QUIET, C_DCC];
end;

function Dcc64Exe: string;
begin
  Result:= TPath.Combine(TPath.GetDirectoryName(T4E_RSVARS), 'dcc64.exe');
end;

function Lf(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10);
end;

procedure TDLT4e9StyFixesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9sty');
  try
    try
      Fx.CopyFixture(FIXTURE, 'fx');
      var Tgt: string:= Fx.P('fx\basic.pas');
      Fx.OutOnly:= True;
      var R: TC4Res:= Fx.Run(['lint', Tgt, '--enable', 'boolean-assign-if', '--json']);
      FRec.Add(C_CTL, C4Cnt(R.Out, RULE_RX) = 4, 'count ' + C4Cnt(R.Out, RULE_RX).ToString);  // dl:ok magic-literal@3058 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      Fx.Run(['lint', '--file', Tgt, '--fix', '--apply', '--no-compile-gate', '--no-backup', '--enable', 'boolean-assign-if']);
      var Got: string:= Lf(TFile.ReadAllText(Tgt));
      var Want: string:= Lf(TFile.ReadAllText(Fx.P('fx\basic.fixed.pas')));
      FRec.Add(C_BYTES, Got = Want, 'fixed bytes differ from basic.fixed.pas');
      R:= Fx.Run(['lint', Tgt, '--enable', 'boolean-assign-if', '--json']);
      FRec.Add(C_QUIET, C4Cnt(R.Out, RULE_RX) = 0, 'count ' + C4Cnt(R.Out, RULE_RX).ToString);
      if TFile.Exists(Dcc64Exe) then
      begin
        var Lib: string:= TPath.GetFullPath(TPath.Combine(TPath.GetDirectoryName(T4E_RSVARS), '..\lib\win64\release'));
        var B: TDLProcResult:= TT4e9.GatedBat(Fx.Work, 'sty.bat', ['cd /d "' + Fx.P('fx') + '"',
          'dcc64 -Q -NSSystem "-U' + Lib + '" basic.pas']);
        FRec.Add(C_DCC, C4Rx(B.StdOut, 'lines,') and not C4Rx(B.StdOut, 'Error'), TT4e9.Tail(B.StdOut, 4));  // dl:ok magic-literal@b25c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      end
      else
        FRec.Add(C_DCC, True, 'SKIP compile gate: dcc64 not found');
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9StyFixesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9StyFixesTest.TT4e9StyFixesCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9StyFixesCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9StyFixesTest);

end.
