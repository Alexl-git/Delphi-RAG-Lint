unit DLT.T4cs2.IndexProjectReportsOutOfClosure;

/// <summary>Twin of run_index_project_reports_out_of_closure.ps1: a PROJECT index must SAY when its DB holds rows outside its own compile closure, because `index --project` can neither refresh nor evict them. Two projects share ONE .sqlite: `index --project P1` prints a "scope: N indexed file(s) are outside" line naming exactly P2's two files, and the freshness note of `lint` says --project CANNOT clear them and names --rebuild. Controls: P1's own files (sibling .dfm, {$I} include, unit) are NOT reported, a single-project DB reports nothing, a LIBRARY-scanned DB reports nothing.</summary>
/// <remarks>16 runner checks -> 16 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine in the scratch folder; the fixture (two projects, an include, a DFM) is written there. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_project_reports_out_of_closure.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IndexProjectReportsOutOfClosureTest = class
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
    procedure T1OutOfClosureCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T3s1.Common;

const
  ID_SEED_P2 = 'seed: P2''s folder indexes into the shared db';
  ID_SEED_P1 = 'seed: P1 indexes into the same db';
  ID_1 = '1. a scope line names rows outside the compile closure';
  ID_2 = '2. the count is exactly P2''s two files';
  ID_2B = '2b. and the sample NAMES a P2 file';
  ID_4PRE = '4-pre. CONTROL: the extracted scope block really contains its samples';
  ID_4 = '4. CONTROL: P1''s sibling .dfm is NOT reported as out-of-closure';
  ID_4B = '4b. CONTROL: P1''s {$I} include is NOT reported as out-of-closure';
  ID_4C = '4c. CONTROL: P1''s own unit is NOT reported as out-of-closure';
  ID_3 = '3. the note says --project CANNOT clear the out-of-closure rows';
  ID_3B = '3b. and it names --rebuild as the remedy that does work';
  ID_SOLO = 'solo: indexes';
  ID_5 = '5. CONTROL: a correct project db prints NO scope line';
  ID_5B = '5b. CONTROL: and its freshness note carries no out-of-closure sentence';
  ID_LIB = 'lib: folder scan indexes';
  ID_6 = '6. CONTROL: a library db prints NO out-of-closure scope line';
  SCOPE_RX = '^scope: (\d+) indexed file\(s\) are outside';
  SETTLE_MS = 1100;

procedure TDLT4cs2IndexProjectReportsOutOfClosureTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2outofclosure');
  try
    Fx.Put('a\P1.dpr', 'program P1;'#10'uses'#10'  UnitA1 in ''UnitA1.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('a\UnitA1.pas', 'unit UnitA1;'#10'interface'#10'{$I A1Inc.inc}'#10'type'#10'  TFormA1 = class'#10'  public'#10'    procedure DoA1;'#10'  end;'#10 +
      'implementation'#10'procedure TFormA1.DoA1;'#10'begin'#10'end;'#10'end.'#10);
    Fx.Put('a\A1Inc.inc', '{ an include pulled in by UnitA1 -- in the closure, not named in the .dpr }'#10);
    Fx.Put('a\UnitA1.dfm', 'object FormA1: TFormA1'#10'  Caption = ''A1'''#10'end'#10);
    Fx.Put('b\P2.dpr', 'program P2;'#10'uses'#10'  UnitB1 in ''UnitB1.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('b\UnitB1.pas', 'unit UnitB1;'#10'interface'#10'type'#10'  TThingB1 = class'#10'  public'#10'    procedure DoB1;'#10'  end;'#10 +
      'implementation'#10'procedure TThingB1.DoB1;'#10'begin'#10'end;'#10'end.'#10);
    var ADir: string:= Fx.P('a');
    var BDir: string:= Fx.P('b');
    var Db: string:= Fx.P('x.sqlite');
    var P1: string:= Fx.P('a\P1.dpr');

    // seeding: P2's folder (untagged), then P1 --project, into ONE db
    FRec.Add(ID_SEED_P2, TT3.Go(Fx, ['index', BDir, '--db', Db]).ExitCode = 0, '');
    FRec.Add(ID_SEED_P1, TT3.Go(Fx, ['index', '--project', P1, '--db', Db]).ExitCode = 0, '');

    // case 1-2
    var Again: string:= TT3.Go(Fx, ['index', '--project', P1, '--db', Db]).Both;
    var N: Integer:= -1;
    var Found: Boolean:= False;
    for var L: string in Again.Split([#10]) do
    begin
      var M: TMatch:= TRegEx.Match(L.TrimRight, SCOPE_RX, [roIgnoreCase]);
      if M.Success then
      begin
        if not Found then
          N:= StrToInt(M.Groups[1].Value);
        Found:= True;
      end;
    end;
    FRec.Add(ID_1, Found, 'pre-fix build prints no scope line at all');
    if Found then
    begin
      FRec.Add(ID_2, N = 2, 'count=' + IntToStr(N));
      FRec.Add(ID_2B, C4Rx(Again, 'UnitB1|P2\\.dpr'), 'the listed sample must come from the other project');
    end
    else
    begin
      FRec.Add(ID_2, False, 'no scope line');
      FRec.Add(ID_2B, False, 'no scope line');
    end;

    // case 4: CONTROL -- P1's own closure files are NOT reported
    var Block: string:= '';
    var Mb: TMatch:= TRegEx.Match(Again, '(?ms)^scope: \d+ indexed file\(s\) are outside.*?(?=^\S|\z)');
    if Mb.Success then
      Block:= Mb.Value;
    FRec.Add(ID_4PRE, C4Rx(Block, 'UnitB1|P2\\.dpr'), 'without this, the three absence checks below are fail-open');
    FRec.Add(ID_4, not C4Rx(Block, 'UnitA1\.dfm'), 'block=' + Block);
    FRec.Add(ID_4B, not C4Rx(Block, 'A1Inc\.inc'), 'block=' + Block);
    FRec.Add(ID_4C, not C4Rx(Block, 'UnitA1\.pas'), 'block=' + Block);

    // case 3: the freshness note admits --project cannot clear it
    Sleep(SETTLE_MS);
    Fx.Put('b\UnitB1.pas', Fx.Text('b\UnitB1.pas') + #13#10'{ touched }'#13#10);
    var Lint: string:= TT3.Go(Fx, ['lint', Fx.P('a\UnitA1.pas'), '--db', Db]).Both;
    FRec.Add(ID_3, C4Rx(Lint, 'lie OUTSIDE this project.s compile closure'), 'pre-fix the note stops after "refresh it with: index --project"');
    FRec.Add(ID_3B, C4Rx(Lint, '--rebuild'), 'the only command that can drop these rows');

    // case 5: CONTROL -- a single-project db says nothing
    var DbSolo: string:= Fx.P('solo.sqlite');
    FRec.Add(ID_SOLO, TT3.Go(Fx, ['index', '--project', P1, '--db', DbSolo]).ExitCode = 0, '');
    var Solo2: string:= TT3.Go(Fx, ['index', '--project', P1, '--db', DbSolo]).Both;
    var SoloScope: Boolean:= False;
    for var L: string in Solo2.Split([#10]) do
      if C4Rx(L.TrimRight, SCOPE_RX) then
        SoloScope:= True;
    FRec.Add(ID_5, not SoloScope, 'out=' + Solo2);
    var SoloLint: string:= TT3.Go(Fx, ['lint', Fx.P('a\UnitA1.pas'), '--db', DbSolo]).Both;
    FRec.Add(ID_5B, not C4Rx(SoloLint, 'lie OUTSIDE this project'), 'out=' + SoloLint);

    // case 6: CONTROL -- a LIBRARY db is unaffected
    var DbLib: string:= Fx.P('lib.sqlite');
    FRec.Add(ID_LIB, TT3.Go(Fx, ['index', ADir, '--db', DbLib]).ExitCode = 0, '');
    var Lib2: string:= TT3.Go(Fx, ['index', ADir, '--db', DbLib]).Both;
    FRec.Add(ID_6, not C4Rx(Lib2, 'are outside this project'), 'out=' + Lib2);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IndexProjectReportsOutOfClosureTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IndexProjectReportsOutOfClosureTest.T1OutOfClosureCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OutOfClosureCheck', [ID_SEED_P2, ID_SEED_P1, ID_1, ID_2, ID_2B, ID_4PRE, ID_4, ID_4B, ID_4C, ID_3, ID_3B, ID_SOLO, ID_5, ID_5B, ID_LIB, ID_6]);
  TDUnitX.RegisterTestFixture(TDLT4cs2IndexProjectReportsOutOfClosureTest);

end.
