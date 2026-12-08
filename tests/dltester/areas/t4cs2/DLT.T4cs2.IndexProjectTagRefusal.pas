unit DLT.T4cs2.IndexProjectTagRefusal;

/// <summary>Twin of run_index_project_tag_refusal.ps1 (1.31.2-alpha): `index --project &lt;X&gt; --db &lt;Y&gt;` refuses when Y is already stamped as ANOTHER project's index (the IDE plugin once paired the active project with the last-opened project's DB and overwrote it). R1 a project index into a DB tagged for another project exits non-zero; R2 the message names BOTH projects and points at resolve-dbs; R3 the DB is byte-identical afterwards; R5 the bare .dpr target form is refused the same way; R4 --rebuild PROCEEDS with a NOTE, restamps and leaves no row of the old project; P1 the matching project still indexes into its own DB, P2 a fresh DB accepts any project, P3 a DB whose tag was cleared (folder scan) accepts a project.</summary>
/// <remarks>19 runner checks -> 19 tests, 1:1 (ids = the runner's Check names without the "(exit n)" / "(got ...)" tails). Every engine call is a SPAWNED engine in the scratch folder; no real DB is touched. The byte-identity checks hash the DB file with SHA-256. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_project_tag_refusal.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IndexProjectTagRefusalTest = class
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
    procedure T1TagRefusalCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs2.Common;

const
  ID_V_IDX = 'V setup: AlphaApp indexes into a fresh DB (exit 0)';
  ID_V_STAMP = 'V setup: the DB is stamped AlphaApp';
  ID_V_UA = 'V setup: uA.pas is in it';
  ID_P1 = 'P1 the SAME project re-indexes into its own DB (exit 0)';
  ID_R1 = 'R1 BetaApp into AlphaApp''s DB is refused';
  ID_R2 = 'R2 the refusal names both projects and suggests resolve-dbs';
  ID_R3 = 'R3 the refused DB is byte-identical';
  ID_R3B = 'R3b no BetaApp member leaked into it';
  ID_R3C = 'R3c the stamp is still AlphaApp';
  ID_R5 = 'R5 the bare-path project form is refused too';
  ID_R5B = 'R5b ... byte-identical';
  ID_R4 = 'R4 --rebuild proceeds';
  ID_R4B = 'R4b ... and says whose index it replaced';
  ID_R4C = 'R4c ... restamped BetaApp';
  ID_R4D = 'R4d ... and no AlphaApp row survives (no mixed closure)';
  ID_P2 = 'P2 a fresh, untagged DB accepts BetaApp (exit 0)';
  ID_V_FOLDER = 'V setup: a folder scan builds an untagged DB (exit 0)';
  ID_V_EMPTY = 'V setup: its tag is empty';
  ID_P3 = 'P3 a DB with an empty tag accepts a project (exit 0)';

/// <summary>The runner's HasFile: some indexed file path ends in \Leaf.</summary>
function HasFile(pFx: TC4Fx; const pDb, pLeaf: string): Boolean;
begin
  Result:= False;
  var R: TTwinRows:= TT3.Sql(pFx, pDb, 'SELECT path FROM files');
  for var I: Integer:= 0 to R.Count - 1 do
    if R.Cell(I, 'path').EndsWith('\' + pLeaf, True) then
      Exit(True);
end;

procedure TDLT4cs2IndexProjectTagRefusalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2tagrefusal');
  try
    T4WriteTagFixture(Fx);
    var Alpha: string:= Fx.P('app\AlphaApp.dpr');
    var Beta: string:= Fx.P('app\BetaApp.dpr');
    var Db: string:= Fx.P('Alpha.sqlite');
    var R: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Alpha, '--db', Db]);
    FRec.Add(ID_V_IDX, R.ExitCode = 0, R.Both);
    var T: string:= T4TagOf(Fx, Db);
    FRec.Add(ID_V_STAMP, T = 'AlphaApp', 'got ''' + T + '''');
    FRec.Add(ID_V_UA, HasFile(Fx, Db, 'uA.pas'), '');
    R:= TT3.Go(Fx, ['index', '--project', Alpha, '--db', Db]);
    FRec.Add(ID_P1, R.ExitCode = 0, R.Both);
    var Before: string:= TTwinKit.HashOf(Db);
    R:= TT3.Go(Fx, ['index', '--project', Beta, '--db', Db]);
    FRec.Add(ID_R1, R.ExitCode <> 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
    FRec.Add(ID_R2, C4Rx(R.Both, 'AlphaApp') and C4Rx(R.Both, 'BetaApp') and C4Rx(R.Both, 'resolve-dbs --project'), R.Both);
    FRec.Add(ID_R3, TTwinKit.HashOf(Db) = Before, '');
    FRec.Add(ID_R3B, not HasFile(Fx, Db, 'uB.pas'), '');
    T:= T4TagOf(Fx, Db);
    FRec.Add(ID_R3C, T = 'AlphaApp', 'got ''' + T + '''');
    R:= TT3.Go(Fx, ['index', Beta, '--db', Db]);
    FRec.Add(ID_R5, R.ExitCode <> 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
    FRec.Add(ID_R5B, TTwinKit.HashOf(Db) = Before, '');
    R:= TT3.Go(Fx, ['index', '--project', Beta, '--db', Db, '--rebuild']);
    FRec.Add(ID_R4, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
    FRec.Add(ID_R4B, C4Rx(R.Both, 'NOTE: .*AlphaApp.*--rebuild replaces it with BetaApp'), R.Both);
    T:= T4TagOf(Fx, Db);
    FRec.Add(ID_R4C, T = 'BetaApp', 'got ''' + T + '''');
    FRec.Add(ID_R4D, HasFile(Fx, Db, 'uB.pas') and not HasFile(Fx, Db, 'uA.pas'), '');

    var Db2: string:= Fx.P('Fresh.sqlite');
    R:= TT3.Go(Fx, ['index', '--project', Beta, '--db', Db2]);
    FRec.Add(ID_P2, R.ExitCode = 0, R.Both);
    var Db3: string:= Fx.P('Lib.sqlite');
    R:= TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Db3]);
    FRec.Add(ID_V_FOLDER, R.ExitCode = 0, R.Both);
    T:= T4TagOf(Fx, Db3);
    FRec.Add(ID_V_EMPTY, T = '', 'got ''' + T + '''');
    R:= TT3.Go(Fx, ['index', '--project', Beta, '--db', Db3]);
    FRec.Add(ID_P3, R.ExitCode = 0, R.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IndexProjectTagRefusalTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IndexProjectTagRefusalTest.T1TagRefusalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TagRefusalCheck', [ID_V_IDX, ID_V_STAMP, ID_V_UA, ID_P1, ID_R1, ID_R2, ID_R3, ID_R3B, ID_R3C, ID_R5, ID_R5B, ID_R4, ID_R4B,
    ID_R4C, ID_R4D, ID_P2, ID_V_FOLDER, ID_V_EMPTY, ID_P3]);
  TDUnitX.RegisterTestFixture(TDLT4cs2IndexProjectTagRefusalTest);

end.
