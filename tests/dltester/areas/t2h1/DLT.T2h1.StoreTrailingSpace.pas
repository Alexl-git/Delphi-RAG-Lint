unit DLT.T2h1.StoreTrailingSpace;

/// <summary>The index stores string values AS WRITTEN, trailing spaces included: stored lengths of dfm_properties Hint, dfm_nav_props Captions and a string_literals const keep their padding (computed inside SQLite), `sql --json` fetches 'tail ' with its space, and menu-tree --with-dfm answers byte-identically from the table and from the .dfm text readers (DRAGLINT_NO_FILE_FACTS=1).</summary>
/// <remarks>Twin of tests\autotest\run_store_trailing_space.ps1 (12 tests, same expectations). Controls K0..K2 pin the padded fixture and the unchanged plain and leading-space values. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_store_trailing_space.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1StoreTrailingSpaceTest = class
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
    procedure H1StoreTrailingSpaceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T2h1.Common;

function StoredLen(pFx: TC4Fx; const pDb, pQuery: string): Integer;
begin
  Result:= -1;
  var C: TArray<string>:= TT2h.Col0(pFx, pDb, pQuery);
  if Length(C) = 1 then
    Result:= StrToIntDef(C[0], -1);
end;

procedure TDLT2h1StoreTrailingSpaceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2htrail');
  try
    Fx.CopyFixture('tests\fixtures\dfm-trailing-space');
    var DfmText: string:= Fx.Text('uTS152Main.dfm');
    var PasText: string:= Fx.Text('uTS152Main.pas');
    FRec.Add('K0', DfmText.Contains('Caption = ''OGP  ''') and DfmText.Contains('Hint = ''tail ''') and PasText.Contains('''Pad  '''),
      'the fixture lost its padded values');
    var Proj: string:= Fx.P('TS152.dproj');
    var Db: string:= Fx.P('ts152.sqlite');
    var R: TC4Res:= Fx.IndexProject(Proj, Db);
    FRec.Add('A0a', R.Code = 0, 'index exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var N: Integer:= StoredLen(Fx, Db, 'SELECT count(*) FROM dfm_properties');
    FRec.Add('A0b', N > 0, 'dfm_properties rows=' + IntToStr(N));
    var L: Integer:= StoredLen(Fx, Db, 'SELECT length(value_text) FROM dfm_properties WHERE name=''Hint''');
    FRec.Add('A1', L = 5, 'dfm_properties Hint stored length ' + IntToStr(L) + ', expected 5 (tail + space)');  // dl:ok magic-literal@3d3e -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    L:= StoredLen(Fx, Db, 'SELECT length(value) FROM dfm_nav_props WHERE name=''Caption'' AND value LIKE ''OGP%''');
    FRec.Add('A2', L = 5, 'dfm_nav_props Caption OGP stored length ' + IntToStr(L) + ', expected 5');  // dl:ok magic-literal@efae -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    L:= StoredLen(Fx, Db, 'SELECT length(value) FROM dfm_nav_props WHERE name=''Caption'' AND value LIKE ''Trailing%''');
    FRec.Add('A3', L = 10, 'dfm_nav_props form Caption stored length ' + IntToStr(L) + ', expected 10');  // dl:ok magic-literal@1111 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    L:= StoredLen(Fx, Db, 'SELECT length(text) FROM string_literals WHERE kind=''const'' AND text LIKE ''Pad%''');
    FRec.Add('A4', L = 5, 'string_literals const Pad stored length ' + IntToStr(L) + ', expected 5');  // dl:ok magic-literal@673c -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    L:= StoredLen(Fx, Db, 'SELECT length(value) FROM dfm_nav_props WHERE name=''Caption'' AND value LIKE ''Plain%''');
    FRec.Add('K1', L = 5, 'control Plain stored length ' + IntToStr(L) + ', expected 5');  // dl:ok magic-literal@c896 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    L:= StoredLen(Fx, Db, 'SELECT length(value) FROM dfm_nav_props WHERE name=''Caption'' AND value LIKE ''%lead''');
    FRec.Add('K2', L = 6, 'control leading spaces stored length ' + IntToStr(L) + ', expected 6');  // dl:ok magic-literal@654a -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    var V: TArray<string>:= TT2h.Col0(Fx, Db, 'SELECT value_text FROM dfm_properties WHERE name=''Hint''');
    var Got: string:= (if Length(V) = 1 then V[0] else '<none>');
    FRec.Add('B1', Got = 'tail ', 'sql --json fetched [' + Got + '], expected [tail ]');
    Fx.OutOnly:= True;
    var OnR: TC4Res:= Fx.Run(['menu-tree', '--project', Proj, '--db', Db, '--with-dfm', '--format', 'paths']);
    TT2h.SetEnv('DRAGLINT_NO_FILE_FACTS', '1');
    var OffR: TC4Res;
    try
      OffR:= Fx.Run(['menu-tree', '--project', Proj, '--db', Db, '--with-dfm', '--format', 'paths']);
    finally
      TT2h.SetEnv('DRAGLINT_NO_FILE_FACTS', '');
    end;
    FRec.Add('C0', OffR.Out.Contains('Main menu > OGP  ' + #9), 'menu-tree text path lost the value: ' + OffR.Out);
    FRec.Add('C1', (OnR.Out <> '') and (OnR.Out = OffR.Out), 'menu-tree table [' + OnR.Out + '] differs from text [' + OffR.Out + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1StoreTrailingSpaceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1StoreTrailingSpaceTest.H1StoreTrailingSpaceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1StoreTrailingSpaceCheck', ['K0', 'A0a', 'A0b', 'A1', 'A2', 'A3', 'A4', 'K1', 'K2', 'B1', 'C0', 'C1']);
  TDUnitX.RegisterTestFixture(TDLT2h1StoreTrailingSpaceTest);

end.
