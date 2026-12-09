unit DLT.T4fs14.FreshDbNotes;

/// <summary>Twin of run_fresh_db_notes.ps1 (V-C, 1.31.5): a NEW database prints none of the four stale-DB notes (no resolver stamp, no scan_type, the one-in-three reason with "limit 0", the "expensive shape" line) and its whole-DB reason names the new database with the real file count; an OLD database (stamp rows removed) still gets notes 1 and 2 (positive control), the slow-pass line returns when DRAGLINT_WHOLEDB_SLOW_REFS lowers the threshold, and an old database with every file rewritten keeps the one-in-three reason with real counts.</summary>
/// <remarks>Twin of run_fresh_db_notes.ps1. 16 checks, label for label (cases A, B, D, C in the runner's order). The runner's DlSqlite DELETE is TT4.Exec on the scratch DB. DRAGLINT_WHOLEDB_SLOW_REFS is set for the case-B index only and cleared afterwards, as the runner does. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fresh_db_notes.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14FreshDbNotesTest = class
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
    procedure T1FreshDbNotesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.T4ds1.Common,
  DLT.T4fs14.Common;

const
  RxStamp = 'no resolver stamp';
  RxScan = 'records no scan_type';
  RxShare = 'rewrote more than one file in three';
  RxLimit0 = 'limit 0\)';
  RxSlow = 'expensive shape';
  SlowVar = 'DRAGLINT_WHOLEDB_SLOW_REFS';

{ Emit-All of the runner: the three units, each body carrying pExtra. }
procedure EmitAll(pFx: TC4Fx; const pExtra: string);
begin
  pFx.Put('src\uCallee.pas', 'unit uCallee;'#10'interface'#10'procedure Target;'#10'implementation'#10'procedure Target;'#10'begin'#10 + pExtra + #10'end;'#10'end.'#10);
  pFx.Put('src\uCaller.pas', 'unit uCaller;'#10'interface'#10'uses uCallee;'#10'procedure Go;'#10'implementation'#10'procedure Go;'#10'begin'#10'  Target;'#10 + pExtra + #10'end;'#10'end.'#10);
  pFx.Put('src\uThird.pas', 'unit uThird;'#10'interface'#10'uses uCaller;'#10'procedure Run;'#10'implementation'#10'procedure Run;'#10'begin'#10'  Go;'#10 + pExtra + #10'end;'#10'end.'#10);
end;

{ The lines of an output that carry the whole-DB reason, joined with a space (the runner's detail). }
function WhyLines(const pOut: string): string;
begin
  Result:= '';
  for var L: string in pOut.Replace(#13#10, #10).Split([#10]) do
    if TT14.Rx(L, 'whole database because') then Result:= Result + (if Result = '' then '' else ' ') + L;
end;

procedure TDLT4fs14FreshDbNotesTest.SetupFixture;
const
  PAUSE_MS = 1100;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-freshdb');
  var Saved: string:= GetEnvironmentVariable(SlowVar);
  try
    EmitAll(Fx, '');
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('fresh.sqlite');

    // CASE A -- a NEW database prints none of the four notes
    FRec.Add('the DB does not exist before the run', not TFile.Exists(Db), Db);
    var A: string:= TT14.Idx(Fx, Src, Db, []).Both;
    FRec.Add('the fixture indexed', TFile.Exists(Db), Db);
    FRec.Add('A1 no "no resolver stamp" note', not TT14.Rx(A, RxStamp));
    FRec.Add('A2 no "records no scan_type" note', not TT14.Rx(A, RxScan));
    FRec.Add('A3 no one-in-three reason / "limit 0"', not (TT14.Rx(A, RxShare) or TT14.Rx(A, RxLimit0)));
    FRec.Add('A4 no "expensive shape" line on a 3-file DB', not TT14.Rx(A, RxSlow));
    FRec.Add('A5 the whole-DB reason names the new database', TT14.Rx(A, 'whole database because the database held no files before this run'), WhyLines(A));
    FRec.Add('A6 and gives the real file count (3 new)', TT14.Rx(A, '\b3 file\(s\), all new'));
    FRec.Add('A7 the edges were still derived (calls pass ran)', TT14.Rx(A, 'starting WHOLE-DB pass'));

    // CASE B -- an OLD database (stamps removed) still gets notes 1 and 2
    TT4.Exec(Db, 'DELETE FROM schema_meta WHERE key IN (''resolver_fingerprint'',''scan_type'')');
    Winapi.Windows.SetEnvironmentVariable(SlowVar, '1');
    var B: string;
    try
      B:= TT14.Idx(Fx, Src, Db, []).Both;
    finally
      Winapi.Windows.SetEnvironmentVariable(SlowVar, nil);
    end;
    FRec.Add('B1 "no resolver stamp" note appears', TT14.Rx(B, RxStamp));
    FRec.Add('B2 "records no scan_type" note appears', TT14.Rx(B, RxScan));

    // CASE D
    FRec.Add('D1 slow-pass line returns when the threshold is lowered', TT14.Rx(B, RxSlow), 'RED means note 4 was deleted rather than gated');

    // CASE C -- an OLD database with every file rewritten keeps the share reason
    Sleep(PAUSE_MS);
    EmitAll(Fx, '  ;');
    var C: string:= TT14.Idx(Fx, Src, Db, []).Both;
    var Why: string:= WhyLines(C);
    FRec.Add('C1 the one-in-three reason appears', TT14.Rx(C, RxShare), Why);
    FRec.Add('C2 with real counts (3 written: 0 new, 3 changed)', TT14.Rx(C, '3 written: 0 new, 3 changed'), Why);
    FRec.Add('C3 and not the new-database reason', not TT14.Rx(C, 'held no files before this run'));
    FRec.Add('C4 no "expensive shape" line at default threshold', not TT14.Rx(C, RxSlow));
  finally
    if Saved = '' then Winapi.Windows.SetEnvironmentVariable(SlowVar, nil)
    else Winapi.Windows.SetEnvironmentVariable(SlowVar, PChar(Saved));
    Fx.Free;
  end;
end;

procedure TDLT4fs14FreshDbNotesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14FreshDbNotesTest.T1FreshDbNotesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FreshDbNotesCheck', ['the DB does not exist before the run', 'the fixture indexed', 'A1 no "no resolver stamp" note', 'A2 no "records no scan_type" note',
    'A3 no one-in-three reason / "limit 0"', 'A4 no "expensive shape" line on a 3-file DB', 'A5 the whole-DB reason names the new database',
    'A6 and gives the real file count (3 new)', 'A7 the edges were still derived (calls pass ran)', 'B1 "no resolver stamp" note appears',
    'B2 "records no scan_type" note appears', 'D1 slow-pass line returns when the threshold is lowered', 'C1 the one-in-three reason appears',
    'C2 with real counts (3 written: 0 new, 3 changed)', 'C3 and not the new-database reason', 'C4 no "expensive shape" line at default threshold']);
  TDUnitX.RegisterTestFixture(TDLT4fs14FreshDbNotesTest);

end.
