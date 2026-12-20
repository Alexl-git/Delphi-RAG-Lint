unit DLT.T210c14.ForinSite;

/// <summary>Twin of run_forin_site.ps1 : builds tests\ForInSiteTests.dpr with the gated dcc64 and runs it; one test per check line the
/// harness prints, plus the build and the exit code.</summary>
/// <remarks>The harness is built by TT210c14.RunDpr (gated dcc64, the engine source folders on -U, -B) into a scratch
/// folder, never into the tree. The runner has no SKIP of its own; a failed build or a missing exe records every check
/// as red ("not reached"). Build + 18 harness checks + exit code: 20 checks -> 20 tests. Category t210c14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_forin_site.ps1 twin.</summary>
  [TestFixture]
  [Category('t210c14')]
  TDLT210c14ForinSiteTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds and runs the harness once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT210c14ForinSiteCheck(const pId: string);
  end;

implementation

uses
  DLT.T210c14.Common;

const
  HARNESS_DPR = 'ForInSiteTests.dpr';
  FX_TAG = 't210c14forin';

function Ids: TArray<string>;
begin
  Result:= TT210c14.AllIds([
    'N1 member-access Current over an iterable named Current is implicit',
    'N2 call MoveNext over an iterable named MoveNext is implicit',
    'N3 call GetEnumerator over an iterable named GetEnumerator is implicit',
    'N4 member-access Current over Current.Items is implicit',
    'NC1 the iterable''s own read of Current (receiver '''') is not implicit',
    'NC2 explicit E.Current (receiver E) is not implicit',
    'NC3 explicit E.MoveNext (receiver E) is not implicit',
    'NC4 explicit L.GetEnumerator().Current (after a dot) is not implicit',
    'NC5 explicit Current.GetEnumerator().Current (after a dot) is not implicit',
    'NC6 explicit GetEnumerator.GetEnumerator, second word (after a dot) is not implicit',
    'NC7 a bare GetEnumerator call (receiver '''') is not implicit',
    'NC8 a too-long receiver answers as the text-only test (False here)',
    'NC9 MoveNext whose receiver lacks the enumerator suffix is not implicit',
    'NC10 an iterable that merely starts with the word (Currently) does not count',
    'PC1 Current over FItems is implicit',
    'PC2 Current over CurrentList is implicit',
    'PC3 another name is never implicit',
    'PC4 text-only overload unchanged: Current over FItems'
  ]);
end;

procedure TDLT210c14ForinSiteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TT210c14.RunDpr(FRec, Ids, HARNESS_DPR, FX_TAG);
end;

procedure TDLT210c14ForinSiteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210c14ForinSiteTest.TT210c14ForinSiteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT210c14ForinSiteCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT210c14ForinSiteTest);

end.
