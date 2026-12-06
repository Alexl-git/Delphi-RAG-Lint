unit DLT.T4cs3.IndexScopeListingCap;

/// <summary>Twin of run_index_scope_listing_cap.ps1: a real `index --project` run prints its compile-closure scope CAPPED (the count, 20 paths, "... and N more", a pointer to --dry-run) while --dry-run still prints all of it; the fixture is a program with 25 units (26 closure entries), and the run really indexes all 26 files (control: the cap is about printing).</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner Check names). Spawned hermetic engine, two index --project calls (dry run first, as the runner does). Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_scope_listing_cap.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3IndexScopeListingCapTest = class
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
    procedure T1IndexScopeListingCapCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Process,
  DLT.T4cs3.Common;

const
  ID_DRY_EXIT = 'dry run exits 0';
  ID_PRE = 'precondition: the closure is larger than the cap';
  ID_DRY_ALL = 'ASSERT: --dry-run lists EVERY scope entry';
  ID_RUN_EXIT = 'real run exits 0';
  ID_HEAD = 'the headline still carries the full count';
  ID_CAP = 'ASSERT: a real run prints at most 20 scope paths';
  ID_MORE = 'ASSERT: the tail says how many were left out';
  ID_POINTER = 'ASSERT: the tail names --dry-run as the way to see all of them';
  ID_CONTROL = 'CONTROL: the run really indexed the whole closure';
  UNIT_COUNT = 25;
  SAMPLE_MAX = 20;
  PATH_LINE = '^\s\s([A-Za-z]:\\|\\\\)(?!.* -> )';

/// <summary>Scope-path lines: a two-space-indented absolute path that is not a per-file progress line.</summary>
function PathLines(const pText: string): Integer;
begin
  Result:= 0;
  for var L: string in pText.Split([#10]) do
    if TT4cs3.Rx(L.TrimRight([#13]), PATH_LINE) then
      Inc(Result);
end;


procedure TDLT4cs3IndexScopeListingCapTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3scopecap');
  try
    var UseList: TStringList:= TStringList.Create;
    try
      for var I: Integer:= 1 to UNIT_COUNT do
      begin
        var N: string:= Format('CapUnit%.2d', [I]);
        TFile.WriteAllText(Fx.P(N + '.pas'), 'unit ' + N + ';'#13#10#13#10'interface'#13#10#13#10'procedure Run' + N + ';'#13#10#13#10'implementation'#13#10#13#10'procedure Run' + N + ';'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10, TEncoding.ASCII);
        UseList.Add('  ' + N + ' in ''' + N + '.pas''');
      end;
      TFile.WriteAllText(Fx.P('CapApp.dpr'), 'program CapApp;'#13#10#13#10'uses'#13#10 + UseList.Text.TrimRight.Replace(sLineBreak, ','#13#10) + ';'#13#10#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
    finally
      UseList.Free;
    end;
    var Dpr: string:= Fx.P('CapApp.dpr');
    var Db: string:= Fx.P('cap.sqlite');
    var Dry: TDLProcResult:= TT4cs3.Eng(Fx, ['index', '--project', Dpr, '--db', Db, '--platform', 'win32', '--dry-run']);
    FRec.Add(ID_DRY_EXIT, Dry.ExitCode = 0, 'exit=' + IntToStr(Dry.ExitCode));
    var DryPaths: Integer:= PathLines(Dry.Both);
    FRec.Add(ID_PRE, DryPaths > SAMPLE_MAX, 'dry-run listed ' + IntToStr(DryPaths) + ' -- at 20 or fewer the cap cannot be observed and every assertion below is vacuous');
    FRec.Add(ID_DRY_ALL, DryPaths = UNIT_COUNT + 1, 'listed ' + IntToStr(DryPaths) + ', expected ' + IntToStr(UNIT_COUNT + 1));
    var Run: TDLProcResult:= TT4cs3.Eng(Fx, ['index', '--project', Dpr, '--db', Db, '--platform', 'win32']);
    var Text: string:= Run.Both;
    FRec.Add(ID_RUN_EXIT, Run.ExitCode = 0, 'exit=' + IntToStr(Run.ExitCode));
    FRec.Add(ID_HEAD, TT4cs3.Rx(Text, 'Compile closure: ' + IntToStr(UNIT_COUNT + 1) + ' file\(s\):'));
    FRec.Add(ID_CAP, PathLines(Text) = SAMPLE_MAX, 'printed ' + IntToStr(PathLines(Text)));
    FRec.Add(ID_MORE, TT4cs3.Rx(Text, '\.\.\. and ' + IntToStr(UNIT_COUNT + 1 - SAMPLE_MAX) + ' more'));
    FRec.Add(ID_POINTER, TT4cs3.Rx(Text, '\(--dry-run lists all ' + IntToStr(UNIT_COUNT + 1) + '\)'));
    FRec.Add(ID_CONTROL, TT4cs3.Rx(Text, 'Done\. Files: 26\b'), 'the cap is about PRINTING; a run that indexed fewer files would pass the assertions above for the wrong reason');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3IndexScopeListingCapTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3IndexScopeListingCapTest.T1IndexScopeListingCapCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexScopeListingCapCheck', [
    ID_DRY_EXIT,
    ID_PRE,
    ID_DRY_ALL,
    ID_RUN_EXIT,
    ID_HEAD,
    ID_CAP,
    ID_MORE,
    ID_POINTER,
    ID_CONTROL]);
  TDUnitX.RegisterTestFixture(TDLT4cs3IndexScopeListingCapTest);

end.