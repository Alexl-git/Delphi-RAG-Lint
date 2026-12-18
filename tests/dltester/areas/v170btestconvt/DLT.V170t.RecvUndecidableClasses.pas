unit DLT.V170t.RecvUndecidableClasses;

/// <summary>Twin of run_recv_undecidable_classes.ps1 (spec 2026-11-06-recv-undecidable, classes D02, D03, D04, D12): dotted calls the library oracle
/// declined although Delphi's own lookup decides them. D02 a library global hidden by a same-named type in a unit the file does not use (Application);
/// D04 a library routine named through its unit (System.SysUtils.DeleteFile); D03 the implicit TObject root (sb.Free on a class with no written
/// parent, a project class with a complete chain, a library class behind a generic ancestor, a type name with several class candidates that all give the
/// same member); D12 a class-level var section (FVM.LoadSettings). A wrong binding is worse than none, so each class carries controls that must stay
/// unbound.</summary>
/// <remarks>3 setup checks + 31 table rows + D12a = 35 checks of the runner -> 35 tests, conditions as the runner's (-ceq targets compare case-sensitively;
/// an external answer needs an empty edge; D12a reads the edge only). The sources are tests\dltester\areas\v170btestconvt\fixtures\und_*.fix.
/// Not thread-safe. Category v170btestconvt.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.V170t.Recv;

type
  /// <summary>run_recv_undecidable_classes.ps1 twin.</summary>
  [TestFixture]
  [Category('v170btestconvt')]
  TDLV170tRecvUndecidableClassesTest = class
  strict private
    FRec: TC4Rec;
    FRx: TRecvFx;
  public
    /// <summary>Indexes the fixture and records every check once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V170tUndecidableCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils;

type
  TUndRow = record
    Kind: Char;   // E = external answer, N = stays unbound
    Id: string;
    FileName: string;
    Rcv: string;
    Name: string;
    Want: string;
  end;

const
  MIN_SITES = 30;   // the runner's `$rows.Count -ge 30
  ID_D12A = 'D12a uProj FVM.LoadSettings -> a local edge to uProj.TVm.LoadSettings';
  ROWS: array[0..30] of TUndRow = (
    (Kind: 'E'; Id: 'D02a'; FileName: 'uD02Vcl'; Rcv: 'Application'; Name: 'ProcessMessages'; Want: 'Vcl.Forms.TApplication.ProcessMessages'),
    (Kind: 'E'; Id: 'D02b'; FileName: 'uD02Vcl'; Rcv: 'Screen'; Name: 'Refresh'; Want: 'Vcl.Forms.TScreen.Refresh'),
    (Kind: 'N'; Id: 'D02c'; FileName: 'uD02Both'; Rcv: 'Application'; Name: 'ProcessMessages'; Want: ''),
    (Kind: 'N'; Id: 'D02d'; FileName: 'uD02None'; Rcv: 'Application'; Name: 'ProcessMessages'; Want: ''),
    (Kind: 'N'; Id: 'D02e'; FileName: 'uD02Seen'; Rcv: 'Application'; Name: 'ProcessMessages'; Want: ''),
    (Kind: 'E'; Id: 'D04a'; FileName: 'uD04'; Rcv: 'System.SysUtils'; Name: 'DeleteFile'; Want: 'System.SysUtils.DeleteFile'),
    (Kind: 'E'; Id: 'D04b'; FileName: 'uD04'; Rcv: 'SysUtils'; Name: 'OnlyInSysUtils'; Want: 'System.SysUtils.OnlyInSysUtils'),
    (Kind: 'E'; Id: 'D04c'; FileName: 'uD04'; Rcv: 'Winapi.Windows'; Name: 'CloseHandle'; Want: 'Winapi.Windows.CloseHandle'),
    (Kind: 'E'; Id: 'D04d'; FileName: 'uD04'; Rcv: 'Windows'; Name: 'CloseHandle'; Want: 'Winapi.Windows.CloseHandle'),
    (Kind: 'E'; Id: 'D04e'; FileName: 'uD04'; Rcv: 'System'; Name: 'Pos'; Want: 'System.Pos'),
    (Kind: 'N'; Id: 'D04f'; FileName: 'uD04'; Rcv: 'System.SysUtils'; Name: 'NoSuchRoutine'; Want: ''),
    (Kind: 'N'; Id: 'D04g'; FileName: 'uD04'; Rcv: 'NotUsedUnit'; Name: 'HiddenRoutine'; Want: ''),
    (Kind: 'E'; Id: 'D03a'; FileName: 'uD03'; Rcv: 'N'; Name: 'Free'; Want: 'System.TObject.Free'),
    (Kind: 'E'; Id: 'D03b'; FileName: 'uD03'; Rcv: 'C'; Name: 'Free'; Want: 'System.TObject.Free'),
    (Kind: 'E'; Id: 'D03c'; FileName: 'uD03'; Rcv: 'G'; Name: 'Free'; Want: 'System.TObject.Free'),
    (Kind: 'E'; Id: 'D03d'; FileName: 'uD03'; Rcv: 'S'; Name: 'Free'; Want: 'System.TObject.Free'),
    (Kind: 'E'; Id: 'D03e'; FileName: 'uD03'; Rcv: 'D'; Name: 'Free'; Want: 'System.TObject.Free'),
    (Kind: 'E'; Id: 'D03f'; FileName: 'uD03'; Rcv: 'OD'; Name: 'Free'; Want: 'System.TObject.Free'),
    (Kind: 'E'; Id: 'D03g'; FileName: 'uD03'; Rcv: 'E'; Name: 'ToArray'; Want: 'Gen.Coll.TEnumerable.ToArray'),
    (Kind: 'E'; Id: 'D03h'; FileName: 'uD03'; Rcv: 'L'; Name: 'Free'; Want: 'System.TObject.Free'),
    (Kind: 'N'; Id: 'D03i'; FileName: 'uD03'; Rcv: 'N'; Name: 'NoSuchMember'; Want: ''),
    (Kind: 'N'; Id: 'D03j'; FileName: 'uD03'; Rcv: 'R'; Name: 'Free'; Want: ''),
    (Kind: 'N'; Id: 'D03k'; FileName: 'uD03'; Rcv: 'I'; Name: 'Free'; Want: ''),
    (Kind: 'N'; Id: 'D03l'; FileName: 'uD03'; Rcv: 'B'; Name: 'Free'; Want: ''),
    (Kind: 'N'; Id: 'D03m'; FileName: 'uD03'; Rcv: 'LU'; Name: 'Free'; Want: ''),
    (Kind: 'N'; Id: 'D03n'; FileName: 'uD03'; Rcv: 'LR'; Name: 'Free'; Want: ''),
    (Kind: 'N'; Id: 'D03o'; FileName: 'uD03'; Rcv: 'LI'; Name: 'Free'; Want: ''),
    (Kind: 'E'; Id: 'D03p'; FileName: 'uD03'; Rcv: 'L2'; Name: 'Add'; Want: 'Old.Classes.TList.Add'),
    (Kind: 'E'; Id: 'D03q'; FileName: 'uD03'; Rcv: 'W'; Name: 'Free'; Want: 'Other.Classes.TTwice.Free'),
    (Kind: 'N'; Id: 'D03r'; FileName: 'uD03'; Rcv: 'M'; Name: 'Free'; Want: ''),
    (Kind: 'E'; Id: 'D12b'; FileName: 'uProj'; Rcv: 'FList'; Name: 'Free'; Want: 'System.TObject.Free')
);

/// <summary>The check label of a row, as the runner prints it (without the "got" detail).</summary>
function LabelOf(const pRow: TUndRow): string;
begin
  if pRow.Kind = 'E' then
    Result:= Format('%s %s %s.%s -> %s', [pRow.Id, pRow.FileName, pRow.Rcv, pRow.Name, pRow.Want])
  else
    Result:= Format('%s CONTROL %s %s.%s stays unbound', [pRow.Id, pRow.FileName, pRow.Rcv, pRow.Name]);
end;

procedure TDLV170tRecvUndecidableClassesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FRx:= TRecvFx.Create('v170t-und', 'und');
  FRx.IndexBoth;
  FRec.Add('V library index built', FRx.LibOk);
  FRec.Add('V app index built', FRx.AppOk);
  FRx.ReadSites(1);
  FRec.Add('V the sites were read', Length(FRx.Rows) >= MIN_SITES, IntToStr(Length(FRx.Rows)));
  for var R: TUndRow in ROWS do
  begin
    var S: TRecvSite:= FRx.Site(R.FileName, R.Rcv, R.Name);
    var Ok: Boolean;
    Ok:= if R.Kind = 'E' then S.Found and (S.Ext = R.Want) and (S.Edge = '') else S.Found and (S.Ext = '') and (S.Edge = '');
    FRec.Add(LabelOf(R), Ok, Format('ext=''%s'' edge=''%s''', [S.Ext, S.Edge]));
    if R.Id = 'D03r' then
    begin
      var D: TRecvSite:= FRx.Site('uProj', 'FVM', 'LoadSettings');
      FRec.Add(ID_D12A, D.Found and (D.Edge = 'uProj.TVm.LoadSettings'), D.Edge);
    end;
  end;
end;

procedure TDLV170tRecvUndecidableClassesTest.TearDownFixture;
begin
  FRec.Free;
  FRx.Free;
end;

procedure TDLV170tRecvUndecidableClassesTest.T1V170tUndecidableCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>All ids of the fixture, in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['V library index built', 'V app index built', 'V the sites were read'];
  for var R: TUndRow in ROWS do
  begin
    Result:= Result + [LabelOf(R)];
    if R.Id = 'D03r' then
      Result:= Result + [ID_D12A];
  end;
end;

initialization
  TC4Registry.Add('T1V170tUndecidableCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLV170tRecvUndecidableClassesTest);

end.