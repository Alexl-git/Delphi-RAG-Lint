unit DLT.T4cs3.IndexResolveOnly;

/// <summary>Twin of run_index_resolve_only.ps1: `index <dir> --resolve-only` re-derives the edges WITHOUT walking a single file: it says it skips the walk, prints no ordinary Indexing banner and no up-to-date skip counter (nothing walked), and it still resolves (the calls pass ran as a WHOLE-DB pass, call edges exist afterwards).</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner Check names). Spawned hermetic engine: index, sql COUNT(*) on call_edges (stdout only, as the runner discards stderr), index --resolve-only, sql again. Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_resolve_only.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3IndexResolveOnlyTest = class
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
    procedure T1IndexResolveOnlyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T4cs3.Common;

const
  ID_INDEXED = 'the fixture indexed';
  ID_EDGES1 = 'the first index produced call edges';
  ID_SAYS = 'it says so plainly';
  ID_NOBANNER = 'and does NOT print the ordinary Indexing banner';
  ID_NOSKIP = 'and nothing was walked, so nothing was skipped as up-to-date';
  ID_CALLS = 'the calls pass ran';
  ID_WHOLE = 'it was a WHOLE-DB pass, not a scoped one';
  ID_EDGES2 = 'call edges exist after the resolve-only run';
  SQL_EDGES = 'SELECT COUNT(*) AS n FROM call_edges';
  POSITIVE_COUNT = '\b[1-9]\d*\b';


procedure TDLT4cs3IndexResolveOnlyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3resolveonly');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    TFile.WriteAllText(Src + '\uCallee.pas', 'unit uCallee;'#13#10'interface'#13#10'procedure Target;'#13#10'implementation'#13#10'procedure Target;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(Src + '\uCaller.pas', 'unit uCaller;'#13#10'interface'#13#10'uses uCallee;'#13#10'procedure Go;'#13#10'implementation'#13#10'procedure Go;'#13#10'begin'#13#10'  Target;'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
    var Db: string:= Fx.P('ro.sqlite');
    TT4cs3.Eng(Fx, ['index', Src, '--db', Db]);
    FRec.Add(ID_INDEXED, TFile.Exists(Db), Db);
    if not TFile.Exists(Db) then
      Exit;
    var Before: string:= TT4cs3.Eng(Fx, ['sql', '--db', Db, '--query', SQL_EDGES]).StdOut;
    FRec.Add(ID_EDGES1, TT4cs3.Rx(Before, POSITIVE_COUNT), Trim(Before));
    var Ro: string:= TT4cs3.Eng(Fx, ['index', Src, '--db', Db, '--resolve-only']).Both;
    FRec.Add(ID_SAYS, TT4cs3.Rx(Ro, 'skipping the walk'));
    FRec.Add(ID_NOBANNER, not TT4cs3.Rx(Ro, '(?m)^Indexing\.\.\.'), 'a run that announces a walk it did not do is a lie the operator acts on');
    FRec.Add(ID_NOSKIP, not TT4cs3.Rx(Ro, 'skipped \d+ up-to-date'), 'that counter only appears when a walk actually visited files');
    FRec.Add(ID_CALLS, TT4cs3.Rx(Ro, 'resolve: calls'), 'RED means the flag announced a re-derive and then skipped it');
    FRec.Add(ID_WHOLE, TT4cs3.Rx(Ro, 'WHOLE-DB pass'), 'with no changed files a scoped pass would rebuild nothing');
    var After: string:= TT4cs3.Eng(Fx, ['sql', '--db', Db, '--query', SQL_EDGES]).StdOut;
    FRec.Add(ID_EDGES2, TT4cs3.Rx(After, POSITIVE_COUNT), Trim(After));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3IndexResolveOnlyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3IndexResolveOnlyTest.T1IndexResolveOnlyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexResolveOnlyCheck', [
    ID_INDEXED,
    ID_EDGES1,
    ID_SAYS,
    ID_NOBANNER,
    ID_NOSKIP,
    ID_CALLS,
    ID_WHOLE,
    ID_EDGES2]);
  TDUnitX.RegisterTestFixture(TDLT4cs3IndexResolveOnlyTest);

end.