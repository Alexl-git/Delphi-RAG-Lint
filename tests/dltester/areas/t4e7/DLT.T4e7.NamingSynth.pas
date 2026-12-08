unit DLT.T4e7.NamingSynth;

/// <summary>Twin of run_naming_synth.ps1: SynthesizeCasedName (src\refactor\DRagLint.Refactor.NamingFix.pas) re-cases an
/// identifier to a target style without changing its letters, through the NameSynthHarness.dpr console harness.</summary>
/// <remarks>FIXDCC: the harness is built by TT4e7.HarnessBuild (gated dcc64 with the CLI .dproj search path and unit scopes)
/// into a TT4e7Fx scratch folder, the tree-sitter DLLs staged beside it. The runner has no SKIP. The twin compares the
/// recased name CASE-SENSITIVELY: the runner's `-eq` ignores case, so its 'MyValue -> myValue' row could not see a recasing
/// that did nothing. Build check + 5 cases:
/// 6 checks -> 6 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_naming_synth.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7NamingSynthTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the harness once, runs every case and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7NamingSynthCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e7.Common;

type
  /// <summary>One row of the runner's case table.</summary>
  TSynthCase = record
    Name, Old, Style, Expect: string;
  end;

const
  TAIL_LINES = 8;
  C_BUILD = 'NameSynthHarness.dpr builds (Win64 Debug)';
  CASES: array[0..4] of TSynthCase = (
    (Name: 'doThing PascalCase -> DoThing'; Old: 'doThing'; Style: 'PascalCase'; Expect: 'DoThing'),
    (Name: 'DoThing PascalCase -> DoThing (idempotent)'; Old: 'DoThing'; Style: 'PascalCase'; Expect: 'DoThing'),
    (Name: 'MyValue camelCase -> myValue'; Old: 'MyValue'; Style: 'camelCase'; Expect: 'myValue'),
    (Name: 'maxCount UPPER_CASE -> MAXCOUNT (pure recase)'; Old: 'maxCount'; Style: 'UPPER_CASE'; Expect: 'MAXCOUNT'),
    (Name: 'X PascalCase -> X (single-char)'; Old: 'X'; Style: 'PascalCase'; Expect: 'X'));

function Ids: TArray<string>;
begin
  Result:= [C_BUILD];
  for var C: TSynthCase in CASES do
    Result:= Result + [C.Name];
end;

procedure TDLT4e7NamingSynthTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7namesynth');
  try
    try
      var OutDir: string:= Fx.P('out');
      var B: TDLProcResult:= TT4e7.HarnessBuild(TDLPaths.Repo('tests\autotest\fixtures\namesynth'), 'NameSynthHarness.dpr',
        TT4e7.CliDccArgs, OutDir);
      var BuildOk: Boolean:= TT4e7.BuildOk(B);
      FRec.Add(C_BUILD, BuildOk, TT4e7.Tail(B.StdOut, TAIL_LINES));
      var Exe: string:= TPath.Combine(OutDir, 'NameSynthHarness.exe');
      if not BuildOk or not TFile.Exists(Exe) then
      begin
        TT4e7.NotReached(FRec, Ids, FRec.Count, 'FATAL: harness exe not found (the runner exits 1)');
        Exit;
      end;
      TT4e7.CopyTreeSitterDlls(OutDir);
      for var C: TSynthCase in CASES do
      begin
        var Got: string:= TDLProcess.Run(Exe, [C.Old, C.Style], OutDir).Both.Trim;
        FRec.Add(C.Name, Got = C.Expect, Format('got=''%s'' expect=''%s''', [Got, C.Expect]));
      end;
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7NamingSynthTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7NamingSynthTest.TT4e7NamingSynthCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7NamingSynthCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7NamingSynthTest);

end.
