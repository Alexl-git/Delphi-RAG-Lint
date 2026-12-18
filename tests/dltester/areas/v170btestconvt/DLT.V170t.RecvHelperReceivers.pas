unit DLT.V170t.RecvHelperReceivers;

/// <summary>Twin of run_recv_helper_receivers.ps1 (spec 2026-11-06-recv-undecidable, classes D01 and D05): dotted calls on a LIBRARY or BUILT-IN type that
/// only a HELPER answers. D01: a PROJECT helper written for a library type (`TMemIniFileHelper = class helper for TMemINIFile`) makes `LIni.ReadBoolean`
/// a LOCAL edge of the helper's method; D05: a LIBRARY helper of a built-in type (`S.Split` is TStringHelper.Split, `B.ToString` TBooleanHelper.ToString,
/// a chain steps through a helper function's result). Controls: a helper is in scope only where its unit is used, only one helper per type is active
/// (two visible helpers decline), a member the helper lacks stays the type's own, a name nobody declares stays unbound.</summary>
/// <remarks>3 setup checks + 8 D01 + 6 D05 = 17 checks of the runner -> 17 tests, conditions as the runner's (-ceq targets compare case-sensitively; an
/// external answer needs an empty edge, a local-edge answer an empty external target). The sources are
/// tests\dltester\areas\v170btestconvt\fixtures\hlp_*.fix. Not thread-safe. Category v170btestconvt.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.V170t.Recv;

type
  /// <summary>run_recv_helper_receivers.ps1 twin.</summary>
  [TestFixture]
  [Category('v170btestconvt')]
  TDLV170tRecvHelperReceiversTest = class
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
    procedure T1V170tHelperCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils;

type
  THlpRow = record
    Kind: Char;   // E = external answer, D = local edge answer, N = stays unbound
    Id: string;
    FileName: string;
    Rcv: string;
    Name: string;
    Want: string;
  end;

const
  MIN_SITES = 14;   // the runner's `$rows.Count -ge 14
  ROWS: array[0..13] of THlpRow = (
    (Kind: 'D'; Id: 'D01a'; FileName: 'uD01'; Rcv: 'LIni'; Name: 'ReadBoolean'; Want: 'uIniHelp.TMemIniFileHelper.ReadBoolean'),
    (Kind: 'D'; Id: 'D01b'; FileName: 'uIniHelp'; Rcv: 'LIni'; Name: 'ReadBoolean'; Want: 'uIniHelp.TMemIniFileHelper.ReadBoolean'),
    (Kind: 'E'; Id: 'D01c'; FileName: 'uD01'; Rcv: 'LIni'; Name: 'ReadInteger'; Want: 'System.IniFiles.TCustomIniFile.ReadInteger'),
    (Kind: 'E'; Id: 'D01d'; FileName: 'uD01'; Rcv: 'LIni'; Name: 'ReadString'; Want: 'System.IniFiles.TMemIniFile.ReadString'),
    (Kind: 'N'; Id: 'D01e'; FileName: 'uD01'; Rcv: 'LIni'; Name: 'ReadHidden'; Want: ''),
    (Kind: 'N'; Id: 'D01f'; FileName: 'uD01'; Rcv: 'LIni'; Name: 'NoSuchIni'; Want: ''),
    (Kind: 'N'; Id: 'D01g'; FileName: 'uD01No'; Rcv: 'LIni'; Name: 'ReadBoolean'; Want: ''),
    (Kind: 'N'; Id: 'D01h'; FileName: 'uD01Two'; Rcv: 'LIni'; Name: 'ReadBoolean'; Want: ''),
    (Kind: 'E'; Id: 'D05a'; FileName: 'uD05'; Rcv: 'S'; Name: 'Split'; Want: 'System.SysUtils.TStringHelper.Split'),
    (Kind: 'E'; Id: 'D05b'; FileName: 'uD05'; Rcv: 'S.Trim'; Name: 'LastIndexOf'; Want: 'System.SysUtils.TStringHelper.LastIndexOf'),
    (Kind: 'E'; Id: 'D05c'; FileName: 'uD05'; Rcv: 'B'; Name: 'ToString'; Want: 'System.SysUtils.TBooleanHelper.ToString'),
    (Kind: 'N'; Id: 'D05d'; FileName: 'uD05'; Rcv: 'S'; Name: 'NoSuchStr'; Want: ''),
    (Kind: 'N'; Id: 'D05e'; FileName: 'uD05No'; Rcv: 'S'; Name: 'Split'; Want: ''),
    (Kind: 'N'; Id: 'D05f'; FileName: 'uD05Two'; Rcv: 'S'; Name: 'Split'; Want: ''));

/// <summary>The check label of a row, as the runner prints it (without the "got" detail).</summary>
function LabelOf(const pRow: THlpRow): string;
begin
  case pRow.Kind of
    'E': Result:= Format('%s %s %s.%s -> external %s', [pRow.Id, pRow.FileName, pRow.Rcv, pRow.Name, pRow.Want]);
    'D': Result:= Format('%s %s %s.%s -> local edge %s', [pRow.Id, pRow.FileName, pRow.Rcv, pRow.Name, pRow.Want]);
  else
    Result:= Format('%s CONTROL %s %s.%s stays unbound', [pRow.Id, pRow.FileName, pRow.Rcv, pRow.Name]);
  end;
end;

procedure TDLV170tRecvHelperReceiversTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FRx:= TRecvFx.Create('v170t-hlp', 'hlp');
  FRx.IndexBoth;
  FRec.Add('V library index built', FRx.LibOk);
  FRec.Add('V app index built', FRx.AppOk);
  FRx.ReadSites(1);
  FRec.Add('V the sites were read', Length(FRx.Rows) >= MIN_SITES, IntToStr(Length(FRx.Rows)));
  for var R: THlpRow in ROWS do
  begin
    var S: TRecvSite:= FRx.Site(R.FileName, R.Rcv, R.Name);
    var Ok: Boolean;
    case R.Kind of
      'E': Ok:= S.Found and (S.Ext = R.Want) and (S.Edge = '');
      'D': Ok:= S.Found and (S.Edge = R.Want) and (S.Ext = '');
    else
      Ok:= S.Found and (S.Ext = '') and (S.Edge = '');
    end;
    FRec.Add(LabelOf(R), Ok, Format('ext=''%s'' edge=''%s''', [S.Ext, S.Edge]));
  end;
end;

procedure TDLV170tRecvHelperReceiversTest.TearDownFixture;
begin
  FRec.Free;
  FRx.Free;
end;

procedure TDLV170tRecvHelperReceiversTest.T1V170tHelperCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>All ids of the fixture, in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['V library index built', 'V app index built', 'V the sites were read'];
  for var R: THlpRow in ROWS do
    Result:= Result + [LabelOf(R)];
end;

initialization
  TC4Registry.Add('T1V170tHelperCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLV170tRecvHelperReceiversTest);

end.
