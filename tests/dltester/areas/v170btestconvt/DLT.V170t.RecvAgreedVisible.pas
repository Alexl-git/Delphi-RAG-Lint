unit DLT.V170t.RecvAgreedVisible;

/// <summary>Twin of run_recv_agreed_visible.ps1 (spec 2026-11-06-recv-undecidable, wave-146 b7 leftover): a type name with several library candidates
/// answers when every candidate that the file can SEE gives the same member (`L.Free` on TList binds System.TObject.Free although a third TList in a
/// unit nobody uses has an unknown parent); with that unit also used the veto stands (unbound); a member the visible candidates disagree on binds the
/// unit used LAST and the reversed uses list binds the other; `TList&lt;Integer&gt;` can only be the one-parameter TList.</summary>
/// <remarks>9 checks of the runner -> 9 tests (V library index built, V app index built, V the sites were read, A1, A2, A3, A3b, A4, A5), conditions as the
/// runner's (-ceq targets compare case-sensitively, file / receiver / name case-insensitively as -eq). The runner's here-string sources are
/// tests\dltester\areas\v170btestconvt\fixtures\agr_*.fix; the library and the project are indexed with the engine as the runner does. Not thread-safe.
/// Category v170btestconvt.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.V170t.Recv;

type
  /// <summary>run_recv_agreed_visible.ps1 twin.</summary>
  [TestFixture]
  [Category('v170btestconvt')]
  TDLV170tRecvAgreedVisibleTest = class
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
    procedure T1V170tAgreedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils;

const
  MIN_SITES = 5;   // the runner's `$rows.Count -ge 5

procedure TDLV170tRecvAgreedVisibleTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FRx:= TRecvFx.Create('v170t-agr', 'agr');
  FRx.IndexBoth;
  FRec.Add('V library index built', FRx.LibOk);
  FRec.Add('V app index built', FRx.AppOk);
  FRx.ReadSites(2);
  FRec.Add('V the sites were read', Length(FRx.Rows) >= MIN_SITES, IntToStr(Length(FRx.Rows)));
  var S: TRecvSite:= FRx.Site('uSee', 'L', 'Free');
  FRec.Add('A1 uSee L.Free -> System.TObject.Free', S.Found and (S.Ext = 'System.TObject.Free'), S.Ext);
  S:= FRx.Site('uAll', 'L', 'Free');
  FRec.Add('A2 CONTROL uAll L.Free stays unbound: the visible Lib.C TList has an unknown parent', S.Found and (S.Ext = ''), S.Ext);
  S:= FRx.Site('uSee', 'L', 'Add');
  FRec.Add('A3 uSee L.Add (uses Lib.A, Lib.B) -> Lib.B.TList.Add: the unit used LAST declares the name', S.Found and (S.Ext = 'Lib.B.TList.Add'), S.Ext);
  S:= FRx.Site('uSeeRev', 'L', 'Add');
  FRec.Add('A3b CONTROL uSeeRev L.Add (uses Lib.B, Lib.A) -> Lib.A.TList.Add: the uses ORDER decides, not a fixed pick', S.Found and (S.Ext = 'Lib.A.TList.Add'), S.Ext);
  S:= FRx.Site('uAlias', 'L', 'Free');
  FRec.Add('A4 uAlias L.Free on a generic alias (TAccList = TList<Integer>, no ancestor row) -> System.TObject.Free', S.Found and (S.Ext = 'System.TObject.Free'), S.Ext);
  S:= FRx.Site('uAlias', 'L', 'Add');
  FRec.Add('A5 uAlias L.Add on TList<Integer> -> Lib.G.TList.Add: only Lib.G declares a ONE-parameter TList', S.Found and (S.Ext = 'Lib.G.TList.Add'), S.Ext);
end;

procedure TDLV170tRecvAgreedVisibleTest.TearDownFixture;
begin
  FRec.Free;
  FRx.Free;
end;

procedure TDLV170tRecvAgreedVisibleTest.T1V170tAgreedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V170tAgreedCheck', ['V library index built', 'V app index built', 'V the sites were read',
    'A1 uSee L.Free -> System.TObject.Free', 'A2 CONTROL uAll L.Free stays unbound: the visible Lib.C TList has an unknown parent',
    'A3 uSee L.Add (uses Lib.A, Lib.B) -> Lib.B.TList.Add: the unit used LAST declares the name',
    'A3b CONTROL uSeeRev L.Add (uses Lib.B, Lib.A) -> Lib.A.TList.Add: the uses ORDER decides, not a fixed pick',
    'A4 uAlias L.Free on a generic alias (TAccList = TList<Integer>, no ancestor row) -> System.TObject.Free',
    'A5 uAlias L.Add on TList<Integer> -> Lib.G.TList.Add: only Lib.G declares a ONE-parameter TList']);
  TDUnitX.RegisterTestFixture(TDLV170tRecvAgreedVisibleTest);

end.
