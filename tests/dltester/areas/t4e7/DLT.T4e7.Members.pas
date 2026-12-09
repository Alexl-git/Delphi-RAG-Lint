unit DLT.T4e7.Members;

/// <summary>Twin of run_members.ps1: PairDfmSiblings (src\core\DRagLint.Project.Members.pas) pairs a .pas with its sibling
/// .dfm when that .dfm exists, through the MembersHarness.dpr console harness on tests\autotest\fixtures\members.</summary>
/// <remarks>FIXDCC: the harness is built by TT4e7.HarnessBuild (gated dcc64, the runner's line) into a TT4e7Fx scratch folder
/// instead of the fixture folder; the fixture units are only read. The runner has no SKIP. 8 checks -> 8 tests. Category
/// t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_members.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7MembersTest = class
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
    procedure TT4e7MembersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e7.Common;

const
  TAIL_LINES = 8;
  FIXTURE = 'tests\autotest\fixtures\members';
  C_BUILD = 'MembersHarness.dpr builds (Win64 Debug)';
  C_LINES = 'harness returns 2 lines';
  C_U1 = 'member 1 UnitPath correct';
  C_D1 = 'member 1 DfmPath correct';
  C_H1 = 'member 1 HasDfm true';
  C_U2 = 'member 2 UnitPath correct';
  C_D2 = 'member 2 DfmPath empty';
  C_H2 = 'member 2 HasDfm false';

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_LINES, C_U1, C_D1, C_H1, C_U2, C_D2, C_H2];
end;

/// <summary>PowerShell `-split '\|'` field pI ('' past the end).</summary>
function Field(const pParts: TArray<string>; pI: Integer): string;
begin
  Result:= (if (pI >= 0) and (pI < Length(pParts)) then pParts[pI] else '');
end;

procedure TDLT4e7MembersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7members');
  try
    try
      var Dir: string:= TDLPaths.Repo(FIXTURE);
      var OutDir: string:= Fx.P('out');
      var B: TDLProcResult:= TT4e7.HarnessBuild(Dir, 'MembersHarness.dpr', '-U"' + TDLPaths.Repo('src\core') + '"', OutDir);  // dl:ok duplicate-code@8c94 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
      var BuildOk: Boolean:= TT4e7.BuildOk(B);
      FRec.Add(C_BUILD, BuildOk, TT4e7.Tail(B.StdOut, TAIL_LINES));
      var Exe: string:= TPath.Combine(OutDir, 'MembersHarness.exe');
      if not BuildOk or not TFile.Exists(Exe) then
      begin
        TT4e7.NotReached(FRec, Ids, FRec.Count, 'FATAL: harness exe not found (the runner exits 1)');
        Exit;
      end;
      var WithFormPas: string:= TPath.Combine(Dir, 'uWithForm.pas');
      var NoFormPas: string:= TPath.Combine(Dir, 'uNoForm.pas');
      var WithFormDfm: string:= TPath.Combine(Dir, 'uWithForm.dfm');
      var R: TDLProcResult:= TDLProcess.Run(Exe, [WithFormPas, NoFormPas], OutDir);
      var Out: string:= R.Both.Trim;
      var L: TArray<string>:= TT4e7.Lines(Out);
      FRec.Add(C_LINES, Length(L) = 2, Format('got %d: %s', [Length(L), Out]));
      if Length(L) < 2 then
      begin
        TT4e7.NotReached(FRec, Ids, FRec.Count, 'fewer than 2 lines');
        Exit;
      end;
      var L1: TArray<string>:= L[0].Split(['|']);
      var L2: TArray<string>:= L[1].Split(['|']);
      FRec.Add(C_U1, SameText(Field(L1, 0), WithFormPas), Field(L1, 0));
      FRec.Add(C_D1, SameText(Field(L1, 1), WithFormDfm), Field(L1, 1));
      FRec.Add(C_H1, SameText(Field(L1, 2), 'True'), Field(L1, 2));
      FRec.Add(C_U2, SameText(Field(L2, 0), NoFormPas), Field(L2, 0));
      FRec.Add(C_D2, Field(L2, 1) = '', '''' + Field(L2, 1) + '''');
      FRec.Add(C_H2, SameText(Field(L2, 2), 'False'), Field(L2, 2));
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7MembersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7MembersTest.TT4e7MembersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7MembersCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7MembersTest);

end.
