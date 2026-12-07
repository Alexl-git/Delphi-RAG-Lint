unit DLT.T4cs3.IndexUtcStamps;

/// <summary>Twin of run_index_utc_stamps.ps1: the index stores UTC epoch seconds, derived from the system clock and the file FILETIME, never from a local TDateTime round trip (the US DST-end day defect): parsed_at is within 120 s of the real UTC clock; mtime_unix of files stamped 2026-11-01 06:30:00Z and 07:30:00Z (the two 01:30 of the repeated hour) and of an ordinary day 2026-07-15 12:00:00Z equals that instant exactly.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner Check names, one pair per file). The UTC clock is read from GetSystemTimeAsFileTime, not from a local-time conversion (that conversion is the defect under test). Rows are read with `sql --json`. Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_utc_stamps.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3IndexUtcStampsTest = class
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
    procedure T1IndexUtcStampsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.Math,
  Winapi.Windows,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs3.Common;

const
  ID_BUILT = 'fixture index built';
  ID_STORED = 'three files stored';
  ID_MT_A = '2-4 mtime_unix of uA is its exact UTC instant';
  ID_PA_A = '1 parsed_at of uA is the real UTC clock (+-120 s)';
  ID_MT_B = '2-4 mtime_unix of uB is its exact UTC instant';
  ID_PA_B = '1 parsed_at of uB is the real UTC clock (+-120 s)';
  ID_MT_C = '2-4 mtime_unix of uC is its exact UTC instant';
  ID_PA_C = '1 parsed_at of uC is the real UTC clock (+-120 s)';
  CLOCK_SLACK = 120;
  FILETIME_UNIX_EPOCH = 116_444_736_000_000_000;
  FILETIME_TICKS_PER_SEC = 10_000_000;
  HIGH_DWORD_SHIFT = 32;
  FIRST_ROW_FILES = 3;

/// <summary>The real UTC clock in unix seconds, straight from the system FILETIME.</summary>
function UtcNowUnix: Int64;
var
  Ft: TFileTime;
begin
  GetSystemTimeAsFileTime(Ft);
  Result:= (Int64(Ft.dwHighDateTime) shl HIGH_DWORD_SHIFT or Ft.dwLowDateTime - FILETIME_UNIX_EPOCH) div FILETIME_TICKS_PER_SEC;
end;

/// <summary>Unix seconds of a UTC instant (no local-time conversion).</summary>
function UtcUnix(pYear, pMonth, pDay, pHour, pMin: Word): Int64;
begin
  Result:= DateTimeToUnix(EncodeDate(pYear, pMonth, pDay) + EncodeTime(pHour, pMin, 0, 0), True);
end;


procedure TDLT4cs3IndexUtcStampsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3utc');
  try
    var Names: TArray<string>:= ['uA', 'uB', 'uC'];
    var Want: TArray<Int64>:= [UtcUnix(2026, 11, 1, 6, 30), UtcUnix(2026, 11, 1, 7, 30), UtcUnix(2026, 7, 15, 12, 0)];  // dl:ok large-magic-number@5e32, magic-literal@5e32 -- REVIEWED 2026-12-06 DTEST4C: fixture UTC instants copied from the runner (2026-11-01 06:30/07:30Z and 2026-07-15 12:00Z); each literal is a date or time part, a named constant per part would hide the instant
    var Ids: TArray<string>:= [ID_MT_A, ID_PA_A, ID_MT_B, ID_PA_B, ID_MT_C, ID_PA_C];
    TDirectory.CreateDirectory(Fx.P('src'));
    for var I: Integer:= 0 to High(Names) do
    begin
      var P: string:= Fx.P('src\' + Names[I] + '.pas');
      TFile.WriteAllText(P, TT4cs3.TinyUnit(Names[I]), TEncoding.ASCII);
      TFile.SetLastWriteTimeUtc(P, UnixToDateTime(Want[I], True));
    end;
    var Db: string:= Fx.P('u.sqlite');
    var Before: Int64:= UtcNowUnix;
    var Code: Integer:= TT4cs3.Eng(Fx, ['index', Fx.P('src'), '--db', Db]).ExitCode;
    var After: Int64:= UtcNowUnix;
    FRec.Add(ID_BUILT, (Code = 0) and TFile.Exists(Db), 'exit=' + IntToStr(Code));
    var R: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT path, mtime_unix, parsed_at FROM files ORDER BY path');
    FRec.Add(ID_STORED, R.Count = FIRST_ROW_FILES, 'rows=' + IntToStr(R.Count));
    for var Row: Integer:= 0 to R.Count - 1 do
    begin
      var Leaf: string:= ChangeFileExt(ExtractFileName(R.Cell(Row, 'path')), '');
      var K: Integer:= -1;
      for var J: Integer:= 0 to High(Names) do
        if SameText(Names[J], Leaf) then
          K:= J;
      if K < 0 then
        Continue;
      var Mt: Int64:= StrToInt64Def(R.Cell(Row, 'mtime_unix'), -1);
      var Pa: Int64:= StrToInt64Def(R.Cell(Row, 'parsed_at'), -1);
      FRec.Add(Ids[K * 2], Mt = Want[K], 'got=' + IntToStr(Mt) + ' want=' + IntToStr(Want[K]) + ' delta=' + IntToStr(Mt - Want[K]));
      FRec.Add(Ids[K * 2 + 1], InRange(Pa, Before - CLOCK_SLACK, After + CLOCK_SLACK), 'got=' + IntToStr(Pa) + ' clock=' + IntToStr(Before) + ' delta=' + IntToStr(Pa - Before));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3IndexUtcStampsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3IndexUtcStampsTest.T1IndexUtcStampsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexUtcStampsCheck', [
    ID_BUILT,
    ID_STORED,
    ID_MT_A,
    ID_PA_A,
    ID_MT_B,
    ID_PA_B,
    ID_MT_C,
    ID_PA_C]);
  TDUnitX.RegisterTestFixture(TDLT4cs3IndexUtcStampsTest);

end.