unit DLT.T2f1.IndexFreshnessDst;

/// <summary>The staleness note is FALSE for no file whose mtime falls in the OTHER DST period from the one in force now: a back-dated
/// file in the opposite DST period gives no note on an index built moments ago (D1), and a back-dated file that REALLY changed is
/// still detected (D2). On a zone without a DST transition in the last 11 months the tests pass with a SKIP message (no fixture can be built).</summary>
/// <remarks>Twin of tests\autotest\run_index_freshness_dst.ps1 (FIXTURE x2, VACUITY, D1, D2 = 5 tests, same expectations). SKIP-ONLY
/// when the local zone has no DST (see TWINNED.txt). `lint-all` runs in a CHILD engine process (TDLProcess; the engine notes staleness once per process, so an in-process run
/// would stay silent); category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_freshness_dst.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexFreshnessDstTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once (or records why it cannot).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure F1FreshnessDstCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2f1.Common;

const
  MONTHS_BACK_MAX = 11;
  DAYS_FURTHER_BACK = 10;

procedure TDLT2f1IndexFreshnessDstTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var NowDt: TDateTime:= Now;
  var NowDst: Boolean:= TTimeZone.Local.IsDaylightTime(NowDt);
  var Other: TDateTime:= 0;
  var Found: Boolean:= False;
  for var Back: Integer:= 1 to MONTHS_BACK_MAX do
  begin
    var Cand: TDateTime:= IncMonth(NowDt, -Back);
    if TTimeZone.Local.IsDaylightTime(Cand) <> NowDst then
    begin
      Other:= Cand;
      Found:= True;
      Break;
    end;
  end;
  if not Found then
  begin
    FSkip:= 'SKIP: local zone ' + TTimeZone.Local.ID + ' has no DST transition in the last 11 months; the defect is a local-to-UTC offset mismatch and cannot be reproduced here';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1freshdst');
  try
    Fx.Put('src\uNow.pas', 'unit uNow;'#10'interface'#10'function Widen(AValue: Integer): Integer;'#10'implementation'#10 +
      'function Widen(AValue: Integer): Integer;'#10'var'#10'  Scratch: Integer;'#10'begin'#10'  if AValue > 0 then'#10'    Scratch := AValue * 2;'#10 +
      '  Result := Scratch;'#10'end;'#10'end.'#10);
    Fx.Put('src\uBackDated.pas', 'unit uBackDated;'#10'interface'#10'procedure Emit(ACount: Integer);'#10'implementation'#10'uses'#10'  System.SysUtils;'#10 +
      'procedure Emit(ACount: Integer);'#10'var'#10'  I: Integer;'#10'  S: string;'#10'begin'#10'  for I := 0 to ACount do'#10'    if I > 2 then'#10 +
      '      S := IntToStr(I);'#10'  if S = '''' then'#10'    Exit;'#10'end;'#10'end.'#10);
    var Back: string:= Fx.P('src\uBackDated.pas');
    TFile.SetLastWriteTime(Back, Other);
    var Stamped: TDateTime:= TFile.GetLastWriteTime(Back);
    FRec.Add('FIXTURE1', TTimeZone.Local.IsDaylightTime(Stamped) <> NowDst,
      Format('now dst=%s (%s), fixture dst=%s (%s)', [BoolToStr(NowDst, True), FormatDateTime('yyyy-mm-dd', NowDt),
        BoolToStr(TTimeZone.Local.IsDaylightTime(Stamped), True), FormatDateTime('yyyy-mm-dd', Stamped)]));
    var Db: string:= Fx.P('fresh.sqlite');
    TT2f.Eng(Fx, ['index', Fx.P('src'), '--db', Db]);
    var R: TDLProcResult:= TT2f.LintAllProc(Fx, Db);
    FRec.Add('VACUITY', TRegEx.IsMatch(R.StdOut, ':\d+:\d+\s+\[(error|warning|info|hint)\]'), 'no findings -- the engine did not lint the fixture, so stderr proves nothing');
    FRec.Add('D1', not C4Rx(R.StdErr, 'indexed file\(s\) changed'), TT2f.Lines(R.StdErr, 'note:'));
    var ChangedTo: TDateTime:= Other - DAYS_FURTHER_BACK;
    TFile.SetLastWriteTime(Back, ChangedTo);
    FRec.Add('FIXTURE2', TTimeZone.Local.IsDaylightTime(TFile.GetLastWriteTime(Back)) <> NowDst, 'moved to ' + FormatDateTime('yyyy-mm-dd', ChangedTo) + ' -- if this crossed back, D2 tests the easy case');
    var R2: TDLProcResult:= TT2f.LintAllProc(Fx, Db);
    var Notes: string:= TT2f.Lines(R2.StdErr, 'indexed file\(s\) changed');
    FRec.Add('D2', (Notes <> '') and C4Rx(Notes, 'uBackDated\.pas'), 'note line(s): ' + Notes);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexFreshnessDstTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexFreshnessDstTest.F1FreshnessDstCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip)
  else
    FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1FreshnessDstCheck', ['FIXTURE1', 'VACUITY', 'D1', 'FIXTURE2', 'D2']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexFreshnessDstTest);

end.
