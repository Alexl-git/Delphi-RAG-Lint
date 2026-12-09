unit DLT.T4fs14.IndexPrune;

/// <summary>`index` of a FOLDER prunes indexed files that no longer exist on disk BY DEFAULT and `--no-prune` opts out; the prune removes the dependent symbols with the file row, never touches the files outside the folders it just walked (two folders in ONE database, a file deleted from each, only the first folder walked), and a second run reports "no vanished files" and changes nothing.</summary>
/// <remarks>Twin of run_index_prune.ps1: 12 checks, one test case each, same conditions and order. The runner read the files and symbols tables through the engine's sqlite3.dll; the twin reads them with FireDAC SQLite (DLT.T4fs14.Common TT14Db) from the scratch index. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_prune.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14IndexPruneTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1IndexPruneCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4f.Common,
  DLT.T4fs14.Common;

const
  IdBase1 = 'baseline indexed all 4 units';
  IdBase2 = 'baseline has Gone.pas symbols';
  IdNoPrune = '--no-prune leaves the vanished file row alone';
  IdExit = 'default-prune index exits 0';
  IdReports = 'it reports what it removed';
  IdGone = 'vanished file is GONE from the index';
  IdKeep = 'surviving files are untouched';
  IdSymGone = 'dependent symbols went with it';
  IdSymKeep = 'surviving symbols are untouched';
  IdOutside = 'a MISSING file OUTSIDE the walked root is NOT pruned';
  IdSecond = 'second run reports nothing to remove';
  IdSame = 'second run changed nothing';

function UnitText(const pName: string): string;
begin
  Result:= 'unit ' + pName + ';'#10#10'interface'#10#10'procedure Routine_' + pName + ';'#10#10'implementation'#10#10'procedure Routine_' + pName + ';'#10'begin'#10'end;'#10#10'end.'#10;
end;

function Files(const pDb: string): TArray<string>;
begin
  Result:= nil;
  for var Row: TArray<string> in TT14Db.Rows(pDb, 'SELECT path FROM files ORDER BY path') do Result:= Result + [Row[0]];
end;

function Syms(const pDb: string): TArray<string>;
begin
  Result:= nil;
  for var Row: TArray<string> in TT14Db.Rows(pDb, 'SELECT name FROM symbols WHERE name LIKE ''Routine%'' ORDER BY name') do Result:= Result + [Row[0]];
end;

function HasLeaf(const pRows: TArray<string>; const pLeaf: string): Boolean;
begin
  for var R: string in pRows do
    if R.EndsWith('\' + pLeaf, True) then Exit(True);
  Result:= False;
end;

function Contains(const pRows: TArray<string>; const pName: string): Boolean;
begin
  for var R: string in pRows do
    if SameText(R, pName) then Exit(True);
  Result:= False;
end;

procedure TDLT4fs14IndexPruneTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-prune');
  try
    var Main: string:= Fx.P('main');
    var Other: string:= Fx.P('other');
    Fx.Put('main\Keep1.pas', UnitText('Keep1'));
    Fx.Put('main\Keep2.pas', UnitText('Keep2'));
    Fx.Put('main\Gone.pas', UnitText('Gone'));
    Fx.Put('other\OtherGone.pas', UnitText('OtherGone'));
    var Db: string:= TT4fDb.Guard(Fx.P('prune.sqlite'));

    // BASELINE: both folders indexed into one DB
    Fx.Run(['index', Main, '--db', Db, '--quiet']);
    Fx.Run(['index', Other, '--db', Db, '--quiet']);
    var Files0: TArray<string>:= Files(Db);
    FRec.Add(IdBase1, HasLeaf(Files0, 'Keep1.pas') and HasLeaf(Files0, 'Keep2.pas') and HasLeaf(Files0, 'Gone.pas') and HasLeaf(Files0, 'OtherGone.pas'), 'count=' + IntToStr(Length(Files0)));
    FRec.Add(IdBase2, Contains(Syms(Db), 'Routine_Gone'), 'Routine_Gone missing');

    // delete one unit from EACH folder
    TFile.Delete(TPath.Combine(Main, 'Gone.pas'));
    TFile.Delete(TPath.Combine(Other, 'OtherGone.pas'));

    // 1) --no-prune is the explicit opt-out
    Fx.Run(['index', Main, '--db', Db, '--no-prune', '--quiet']);
    FRec.Add(IdNoPrune, HasLeaf(Files(Db), 'Gone.pas'), 'Gone.pas row missing');

    // 2) a plain folder walk prunes BY DEFAULT, scoped to main only
    var Out2: TC4Res:= Fx.Run(['index', Main, '--db', Db, '--quiet']);
    FRec.Add(IdExit, Out2.Code = 0, 'exit=' + IntToStr(Out2.Code));
    FRec.Add(IdReports, C4Rx(Out2.Out, 'Gone\.pas'), Out2.Out);
    var Files2: TArray<string>:= Files(Db);
    FRec.Add(IdGone, not HasLeaf(Files2, 'Gone.pas'), 'Gone.pas row still there');
    FRec.Add(IdKeep, HasLeaf(Files2, 'Keep1.pas') and HasLeaf(Files2, 'Keep2.pas'), 'Keep rows missing');
    var Syms2: TArray<string>:= Syms(Db);
    FRec.Add(IdSymGone, not Contains(Syms2, 'Routine_Gone'), 'Routine_Gone still there');
    FRec.Add(IdSymKeep, Contains(Syms2, 'Routine_Keep1') and Contains(Syms2, 'Routine_Keep2'), 'Keep symbols missing');
    FRec.Add(IdOutside, HasLeaf(Files2, 'OtherGone.pas'), 'indexing one folder must never purge the rest of a shared DB');

    // 3) idempotence
    var Out3: TC4Res:= Fx.Run(['index', Main, '--db', Db, '--quiet']);
    FRec.Add(IdSecond, C4Rx(Out3.Out, 'no vanished files'), Out3.Out);
    var Files3: TArray<string>:= Files(Db);
    FRec.Add(IdSame, Length(Files3) = Length(Files2), IntToStr(Length(Files3)) + ' vs ' + IntToStr(Length(Files2)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14IndexPruneTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14IndexPruneTest.T1IndexPruneCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexPruneCheck', [IdBase1, IdBase2, IdNoPrune, IdExit, IdReports, IdGone, IdKeep, IdSymGone, IdSymKeep, IdOutside, IdSecond, IdSame]);
  TDUnitX.RegisterTestFixture(TDLT4fs14IndexPruneTest);

end.
