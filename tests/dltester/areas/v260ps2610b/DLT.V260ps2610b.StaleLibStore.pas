unit DLT.V260ps2610b.StaleLibStore;

/// <summary>Twin of tests\autotest\pending_stale_library_store_degrades.ps1 (PS26-10B, 2.6): a lint-all run whose LIBRARY index is at an older schema degrades with a warning, never crashes.</summary>
/// <remarks>Same ten checks as the script, same order and wording (2 index exits, 3 CONTROL, the precondition, CASE A x2, B, D). The script was a draft that never ran: it handed the library to the engine through --config (the engine ignores it) and lowered the stored schema through the read-only `sql` verb on a table called meta (the table is schema_meta), so it stopped at its own precondition. The twin gives the library with --library-db and lowers schema_version through the staged sqlite3.dll on the scratch library DB, the two routes the engine supports; the warning is looked for in the whole output. When the precondition fails the four stale checks are recorded as failed ("not run"), where the script simply skipped them, so a stale run that did not happen can never read as green. Scratch folder only; no real index or library DB is opened. Category v260ps2610b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>pending_stale_library_store_degrades.ps1 twin.</summary>
  [TestFixture]
  [Category('v260ps2610b')]
  TDLPs2610bStaleLibStoreTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the two indexes, runs the control and the stale lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the script.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T3StaleLibStoreCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T4fs1.Sqlite;

const
  SL_PIDX = 'project index exits 0';
  SL_LIDX = 'library index exits 0';
  SL_CAV = 'current library: no access violation';
  SL_CFIND = 'current library: findings are reported';
  SL_CWARN = 'current library: NO stale-schema warning (so the warning cannot be unconditional)';
  SL_PRE = 'the library index really is stale now (precondition)';
  SL_AAV = 'CASE A: NO access violation';
  SL_AFIND = 'CASE A: findings are still reported';
  SL_BWARN = 'CASE B: the run WARNS, naming the schema mismatch';
  SL_DSAME = 'CASE D: project-local findings are unchanged by the degradation';
  LOWER_SQL = 'UPDATE schema_meta SET value = ''1'' WHERE key = ''schema_version''';
  STALE_SCHEMA = '1';
  SCHEMA_SQL = 'SELECT value FROM schema_meta WHERE key = ''schema_version''';

  SL_IDS: array[0..9] of string = (SL_PIDX, SL_LIDX, SL_CAV, SL_CFIND, SL_CWARN, SL_PRE, SL_AAV, SL_AFIND, SL_BWARN, SL_DSAME);

{ Joins source lines; TC4Fx.Put turns the LF into CRLF. }
function Src(const pLines: array of string): string;
begin
  Result:= string.Join(#10, pLines) + #10;
end;

{ Lines of an output that carry a finding severity tag. }
function CountFindings(const pOut: string): Integer;
begin
  Result:= 0;
  var Rx: TRegEx:= TRegEx.Create('\[(error|warning|info|hint)\]');
  for var L: string in pOut.Split([#10]) do
    if Rx.IsMatch(L) then
      Inc(Result);
end;

{ Lines of an output that match a pattern. }
function CountLines(const pOut, pPattern: string): Integer;
begin
  Result:= 0;
  var Rx: TRegEx:= TRegEx.Create(pPattern);
  for var L: string in pOut.Split([#10]) do
    if Rx.IsMatch(L) then
      Inc(Result);
end;

procedure TDLPs2610bStaleLibStoreTest.SetupFixture;
const
  WARN_RX = 'is schema v\d+, this build needs v\d+';
  AV_RX = 'AccessViolation';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('ps2610b-stalelib');
  try
    Fx.Put('proj\uThing.pas', Src(['unit uThing;', '', 'interface', '', 'type', '  TThing = class(TObject)', '  public', '    procedure DoIt;', '  end;', '', 'implementation', '',
      'procedure TThing.DoIt;', 'begin', 'end;', '', 'end.']));
    Fx.Put('lib\uLibKit.pas', Src(['unit uLibKit;', '', 'interface', '', 'type', '  TLibBase = class(TObject)', '  end;', '', 'implementation', '', 'end.']));
    var ProjDb: string:= Fx.P('proj.sqlite');
    var LibDb: string:= Fx.P('lib.sqlite');
    var Px: TC4Res:= Fx.Index(Fx.P('proj'), ProjDb);
    FRec.Add(SL_PIDX, Px.Code = 0, 'exit=' + IntToStr(Px.Code));
    var Lx: TC4Res:= Fx.Index(Fx.P('lib'), LibDb);
    FRec.Add(SL_LIDX, Lx.Code = 0, 'exit=' + IntToStr(Lx.Code));

    // CONTROL first: a CURRENT library index
    var Ok: TC4Res:= Fx.Run(['lint-all', '--db', ProjDb, '--library-db', LibDb]);
    var OkCount: Integer:= CountFindings(Ok.Out);
    var OkWarn: Integer:= CountLines(Ok.Out, WARN_RX);
    FRec.Add(SL_CAV, CountLines(Ok.Out, AV_RX) = 0, 'AccessViolation in the output');
    FRec.Add(SL_CFIND, OkCount >= 1, 'findings=' + IntToStr(OkCount));
    FRec.Add(SL_CWARN, OkWarn = 0, 'warnings=' + IntToStr(OkWarn));

    // STALE: hand-edit the library index schema_version DOWN
    var Lowered: Boolean:= False;
    try
      TT4fSqlite.Exec(LibDb, LOWER_SQL);
      Lowered:= TT4fSqlite.Scalar(LibDb, SCHEMA_SQL) = STALE_SCHEMA;
    except
      on E: ET4fSqlite do
        Lowered:= False;
    end;
    FRec.Add(SL_PRE, Lowered, 'if this fails the cases below are vacuous, not passing');
    if Lowered then
    begin
      var Stale: TC4Res:= Fx.Run(['lint-all', '--db', ProjDb, '--library-db', LibDb]);
      var StaleCount: Integer:= CountFindings(Stale.Out);
      var StaleWarn: Integer:= CountLines(Stale.Out, WARN_RX);
      FRec.Add(SL_AAV, CountLines(Stale.Out, AV_RX) = 0, 'AccessViolation in the output');
      FRec.Add(SL_AFIND, StaleCount >= 1, 'findings=' + IntToStr(StaleCount));
      FRec.Add(SL_BWARN, StaleWarn >= 1, 'warnings=' + IntToStr(StaleWarn));
      FRec.Add(SL_DSAME, StaleCount = OkCount, Format('stale=%d current=%d', [StaleCount, OkCount]));
    end
    else
      for var Id: string in [SL_AAV, SL_AFIND, SL_BWARN, SL_DSAME] do
        FRec.Add(Id, False, 'not run: the precondition failed');
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2610bStaleLibStoreTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2610bStaleLibStoreTest.T3StaleLibStoreCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T3StaleLibStoreCheck', SL_IDS);
  TDUnitX.RegisterTestFixture(TDLPs2610bStaleLibStoreTest);

end.
