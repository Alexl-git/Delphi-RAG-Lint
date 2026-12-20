unit DLT.V210stamphash.SameSecondEdit;

/// <summary>Incremental index: a rewrite that keeps the file length and lands in the same second as the stored stamp is
/// re-parsed, and an untouched file is still skipped.</summary>
/// <remarks>The race (an editor saves, the index reads, the editor saves again inside the same second) is made
/// deterministic by giving the file a write time whose second has not ended when the index reads it: one hour ahead.
/// That is the state the race leaves behind -- the read happened no later than the stamp's second. The runs happen once,
/// in the fixture set-up; category v210stamphash.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Same-second, same-length edit seen by the incremental index.</summary>
  [TestFixture]
  [Category('v210stamphash')]
  TDLV210StampHashTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes two units, indexes, rewrites one inside its stamp second with the same length, re-indexes twice.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>C1 first index parses both units; C2 the same-second same-length edit is re-parsed (RED before the fix);
    /// C3 the new name is in the index and the old one is gone; C4 positive control: a run with nothing changed parses
    /// nothing; C5 the settled unit has its size recorded (stamp fast path armed), the unsettled one is stored unsettled
    /// (negative, so the fast path cannot match it).</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure StampHashCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  DLT.T2f1.Common;

const
  HOURS_AHEAD = 1;
  HOURS_BACK = 5;
  OLD_NAME = 'AlphaOne';
  NEW_NAME = 'BravoTwo';
  SQL_CALM_SIZED = 'SELECT COUNT(*) AS n FROM files WHERE path LIKE ''%uCalm.pas'' AND size > 0';
  SQL_RACE_UNSETTLED = 'SELECT COUNT(*) AS n FROM files WHERE path LIKE ''%uRace.pas'' AND size < 0';

function UnitText(const pProc: string): string;
begin
  Result:= 'unit uRace;'#10#10'interface'#10#10'procedure ' + pProc + ';'#10#10'implementation'#10#10 +
    'procedure ' + pProc + ';'#10'begin'#10'end;'#10#10'end.'#10;
end;

function Found(pFx: TC4Fx; const pName: string): Boolean;
begin
  var R: TC4Res:= pFx.Run(['query', '--name', pName, '--exact', '--db', pFx.P('s.sqlite')]);
  Result:= R.Out.Contains('uRace.pas');
end;

function CountSql(pFx: TC4Fx; const pQuery: string): string;
begin
  Result:= pFx.Run(['sql', '--db', pFx.P('s.sqlite'), '--json', '--query', pQuery]).Out;
end;

procedure TDLV210StampHashTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v210stamphash');
  try
    { whole seconds: the stamp is stored as seconds, the rewrite puts back the very same value }
    var Ahead: TDateTime:= RecodeMilliSecond(IncHour(Now, HOURS_AHEAD), 0);
    Fx.Put('src\uRace.pas', UnitText(OLD_NAME));
    TFile.SetLastWriteTime(Fx.P('src\uRace.pas'), Ahead);
    Fx.Put('src\uCalm.pas', TT2f.TinyUnit('uCalm'));
    TFile.SetLastWriteTime(Fx.P('src\uCalm.pas'), IncHour(Now, -HOURS_BACK));
    var R1: string:= Fx.Index(Fx.P('src'), Fx.P('s.sqlite')).Out;
    FRec.Add('C1', TT2f.Attempted(R1) = 2, R1);
    Fx.Put('src\uRace.pas', UnitText(NEW_NAME));
    TFile.SetLastWriteTime(Fx.P('src\uRace.pas'), Ahead);
    var R2: string:= Fx.Index(Fx.P('src'), Fx.P('s.sqlite')).Out;
    FRec.Add('C2', TT2f.Attempted(R2) = 1, R2);
    FRec.Add('C3', Found(Fx, NEW_NAME) and not Found(Fx, OLD_NAME), 'new found=' + BoolToStr(Found(Fx, NEW_NAME), True) +
      ' old found=' + BoolToStr(Found(Fx, OLD_NAME), True));
    var R3: string:= Fx.Index(Fx.P('src'), Fx.P('s.sqlite')).Out;
    FRec.Add('C4', (TT2f.Attempted(R3) = 0) and (TT2f.UpToDate(R3) = 2), R3);
    var Calm: string:= CountSql(Fx, SQL_CALM_SIZED);
    var Race: string:= CountSql(Fx, SQL_RACE_UNSETTLED);
    FRec.Add('C5', C4Rx(Calm, '\[\s*\[\s*1\s*\]\s*\]') and C4Rx(Race, '\[\s*\[\s*1\s*\]\s*\]'), Calm + ' | ' + Race);
  finally
    Fx.Free;
  end;
end;

procedure TDLV210StampHashTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV210StampHashTest.StampHashCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('StampHashCheck', ['C1', 'C2', 'C3', 'C4', 'C5']);
  TDUnitX.RegisterTestFixture(TDLV210StampHashTest);

end.
