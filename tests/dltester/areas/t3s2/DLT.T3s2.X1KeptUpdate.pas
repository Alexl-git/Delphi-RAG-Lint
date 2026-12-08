unit DLT.T3s2.X1KeptUpdate;

/// <summary>Twin of run_v163_X1_kept_update.ps1 (1.63 EXT163-EMIT X1, a PERF item without a new fact): re-indexing ONE big unit after a POSITION-MOVING edit (a blank line at the top, so every kept symbol / ref gets a new line) costs at most 2x the fresh index of the same text and leaves byte-identical rows in symbols, refs, call_edges, symbol_extras and call_literal_args; a trailing-comment edit is the positive control.</summary>
/// <remarks>Same 8 checks as the runner (positive control, T1, T1b, T2 x5 -> 8 tests); the check names carry the measured numbers in the runner, here the numbers are in the failure detail. The unit is GENERATED (800 classes, DLT.T3s2.Common BigUnit); the emit phase is read from the engine's own `stage: x -- started HH:mm:ss` line (1 s resolution, as the runner), every engine call is SPAWNED on ONE engine folder. Unlike the runner's T2, the twin also fails when a dump is empty (a failed query cannot pass as "equal"). Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_X1_kept_update.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2X1KeptUpdateTest = class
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
    procedure T1X1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.DateUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T3s2.Common;

const
  BigClasses = 800;
  MaxRatio = 2.0;
  MaxMsPerRow = 0.5;
  MsPerSec = 1000.0;
  Tables: array[0..4] of string = ('symbols', 'refs', 'call_edges', 'symbol_extras', 'call_literal_args');
  Orders: array[0..4] of string = ('id', 'id', 'ref_id, target_symbol_id', 'symbol_id', 'file_id, ordinal');

/// <summary>Index of a folder; returns the EMIT phase in seconds (process start to the first "stage: x -- started" line, minimum 1) and the merged log.</summary>
function TimeIndex(pFx: TC4Fx; const pDir, pDb: string; out pLog: string): Double;
begin
  var T0: TDateTime:= Now;
  pLog:= TT3.Go(pFx, ['index', pDir, '--db', pDb], False, 600000).Both;  // dl:ok large-magic-number@8cd6, magic-literal@8cd6 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  var M: TMatch:= TRegEx.Match(pLog, '(?m)^stage: \S+ -- started (\d\d):(\d\d):(\d\d)');
  if not M.Success then
    Exit(NaN);
  var St: TDateTime:= DateOf(T0) + EncodeTime(StrToInt(M.Groups[1].Value), StrToInt(M.Groups[2].Value), StrToInt(M.Groups[3].Value), 0);
  if St < IncSecond(T0, -1) then
    St:= IncDay(St, 1);
  Result:= Max(1.0, (St - T0) * SecsPerDay);

end;

procedure TDLT3s2X1KeptUpdateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2x1');
  try
    var Text: string:= TT3s2.BigUnit(BigClasses);
    var Moved: string:= #13#10 + Text;
    var Tail: string:= Text + '// trailing comment'#13#10;
    var DA: string:= Fx.P('inplace');
    var DF: string:= Fx.P('fresh');
    var DT: string:= Fx.P('tail');
    Fx.Put('inplace\uBig.pas', Text);
    Fx.Put('fresh\uBig.pas', Text);
    Fx.Put('tail\uBig.pas', Text);
    var DbA: string:= Fx.P('inplace.sqlite');
    var DbF: string:= Fx.P('fresh.sqlite');
    var DbT: string:= Fx.P('tail.sqlite');
    var Log0, LogT0, LogMove, LogFresh, LogTail: string;
    TimeIndex(Fx, DA, DbA, Log0);
    TimeIndex(Fx, DT, DbT, LogT0);
    // position-moving edit, in place
    Fx.Put('inplace\uBig.pas', Moved);
    var TMove: Double:= TimeIndex(Fx, DA, DbA, LogMove);
    // fresh index of the SAME edited text
    Fx.Put('fresh\uBig.pas', Moved);
    var TFresh: Double:= TimeIndex(Fx, DF, DbF, LogFresh);
    // positive control: trailing comment, in place
    Fx.Put('tail\uBig.pas', Tail);
    var TTail: Double:= TimeIndex(Fx, DT, DbT, LogTail);
    var RMove: Double:= TMove / TFresh;
    var RTail: Double:= TTail / TFresh;
    var Info: string:= Format('classes=%d emit phase: fresh=%.0fs move=%.0fs tail=%.0fs', [BigClasses, TFresh, TMove, TTail], TFormatSettings.Invariant);
    FRec.Add('positive control: trailing-comment in-place ratio <= MaxRatio (2.0)', RTail <= MaxRatio, Format('ratio %.2f; %s', [RTail, Info], TFormatSettings.Invariant));
    FRec.Add('T1 position-moving in-place ratio <= MaxRatio (2.0)', RMove <= MaxRatio, Format('ratio %.2f; %s', [RMove, Info], TFormatSettings.Invariant));
    var Rw: TMatch:= TRegEx.Match(LogMove, 'in-place emit: (\d+) symbol row\(s\) rewritten');
    var NRw: Integer:= (if Rw.Success then StrToInt(Rw.Groups[1].Value) else 0);
    var MsRow: Double:= (if NRw > 0 then Max(0.0, (TMove - TFresh) * MsPerSec / NRw) else NaN);
    FRec.Add('T1b extra emit cost per rewritten symbol <= MaxMsPerRow (0.5 ms)', (NRw > 0) and (MsRow <= MaxMsPerRow), Format('%.2f ms per row (%d rows); %s', [MsRow, NRw, Info], TFormatSettings.Invariant));
    for var I: Integer:= 0 to High(Tables) do
    begin
      var A: string:= TT3s2.DumpRows(Fx, DbA, Tables[I], Orders[I]);
      var B: string:= TT3s2.DumpRows(Fx, DbF, Tables[I], Orders[I]);
      FRec.Add('T2 ' + Tables[I] + ' in-place = fresh (all columns)', (A = B) and (A <> '<query failed>') and (A.Length > 0), Format('lenA=%d lenB=%d', [A.Length, B.Length]));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s2X1KeptUpdateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2X1KeptUpdateTest.T1X1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1X1Check', ['positive control: trailing-comment in-place ratio <= MaxRatio (2.0)', 'T1 position-moving in-place ratio <= MaxRatio (2.0)',
    'T1b extra emit cost per rewritten symbol <= MaxMsPerRow (0.5 ms)', 'T2 symbols in-place = fresh (all columns)', 'T2 refs in-place = fresh (all columns)',
    'T2 call_edges in-place = fresh (all columns)', 'T2 symbol_extras in-place = fresh (all columns)', 'T2 call_literal_args in-place = fresh (all columns)']);
  TDUnitX.RegisterTestFixture(TDLT3s2X1KeptUpdateTest);

end.
