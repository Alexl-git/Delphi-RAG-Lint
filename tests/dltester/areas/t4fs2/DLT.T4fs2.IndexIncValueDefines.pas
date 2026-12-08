unit DLT.T4fs2.IndexIncValueDefines;

/// <summary>Twin of run_index_inc_value_defines.ps1 (1.39 value defines): `index --project` preprocesses with the exact define VALUES of the
/// .dproj ({$IF DEBUG2 = 3}, {$IF Defined(FEATX) and (DEBUG2 > 1)}, {$IFDEF DEBUG2}, {$IFOPT R+} / {$R-}, {$IF CompilerVersion >= 37}), so the
/// right includes (A.INC / B.INC / C.INC / D.INC / ROn.inc / RLocal.inc / CV.inc) are indexed; `pp-profile` carries the value lines;
/// flipping DEBUG2=3 -> 4 changes the indexer fingerprint and swaps A.INC for B.INC; a delphilsp.json -D value and -$R+ switch serve the
/// same way when the .dproj has no Config marker.</summary>
/// <remarks>One test per Check line of the runner (16). Every engine call is spawned on a scratch copy of tests\fixtures\inc_value_defines
/// in a TC4Fx folder; the DBs are scratch files. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_inc_value_defines.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2IndexIncValueDefinesTest = class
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
    procedure T1IndexIncValueDefinesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  LSP_JSON = '{ "settings": { "project": "file:///x/VDef.dpr", "dllname": "dcc64370.dll", "dccOptions": "-$O- -$R+ -DDEBUG2=3;FEATX -E.\\Win64\\Debug" } }';
  CONFIG_MARK = '<Config Condition="''$(Config)''==''''">Debug</Config>';

type
  /// <summary>The script.</summary>
  TRun = class
  strict private
    FFx: TC4Fx;
  public
    constructor Create(pFx: TC4Fx);
    function Index(const pProj, pDb: string; const pExtra: array of string): string;
    function Col0(const pDb, pQuery: string): TArray<string>;
    function IncLeaves(const pDb: string): TArray<string>;
    function Fp(const pDb: string): string;
  end;

function HasLeaf(const pSet: TArray<string>; const pLeaf: string): Boolean;
begin
  Result:= False;
  for var S: string in pSet do
    if SameText(S, pLeaf) then
      Exit(True);
end;

function Joined(const pSet: TArray<string>): string;
begin
  Result:= string.Join(',', pSet);
end;

constructor TRun.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
end;

function TRun.Index(const pProj, pDb: string; const pExtra: array of string): string;
begin
  var A: TArray<string>:= ['index', '--project', pProj, '--db', TT4fDb.Guard(pDb), '--platform', 'win64', '--library-db', 'none'];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= TS2.Go(FFx, A).Both;
end;

function TRun.Col0(const pDb, pQuery: string): TArray<string>;
begin
  Result:= nil;
  var J: TJSONObject:= TS2.Obj(TS2.Txt(FFx, ['sql', '--db', TT4fDb.Guard(pDb), '--query', pQuery, '--json']));
  try
    var Rows: TJSONArray:= nil;
    if J <> nil then
      Rows:= J.GetValue<TJSONArray>('rows', nil);
    if Rows = nil then
      Exit;
    for var R: TJSONValue in Rows do
      Result:= Result + [TJSONArray(R).Items[0].Value];
  finally
    J.Free;
  end;
end;

function TRun.IncLeaves(const pDb: string): TArray<string>;
begin
  Result:= nil;
  for var P: string in Col0(pDb, 'SELECT path FROM files WHERE path LIKE ''%.inc''') do
    Result:= Result + [ExtractFileName(P.Replace('/', '\'))];
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(pA, pB);
    end));
end;

function TRun.Fp(const pDb: string): string;
begin
  Result:= string.Join('', Col0(pDb, 'SELECT value FROM schema_meta WHERE key = ''indexer_fingerprint'''));
end;

function HasLine(const pLines: TArray<string>; const pLine: string): Boolean;
begin
  Result:= HasLeaf(pLines, pLine);
end;

procedure TDLT4fs2IndexIncValueDefinesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2incv');
  try
    Fx.CopyFixture('tests\fixtures\inc_value_defines', 'inc_value_defines');
    var Proj: string:= Fx.P('inc_value_defines\app\VDef.dproj');
    var Run: TRun:= TRun.Create(Fx);
    try
      // ---- the profile carries the value
      var Prof: TArray<string>:= nil;
      for var L: string in TS2.Go(Fx, ['pp-profile', '--dproj', Proj, '--platform', 'Win64', '--config', 'Debug']).Both.Replace(#13#10, #10).Split([#10]) do
        Prof:= Prof + [L.Trim];
      FRec.Add('pp-profile: debug2 is a define', HasLine(Prof, 'debug2'));
      FRec.Add('pp-profile: debug2=3 is a value line', HasLine(Prof, 'debug2=3'));
      FRec.Add('pp-profile: compilerversion=35 is a value line (VDef.dproj ProjectVersion 19.5, as index)', HasLine(Prof, 'compilerversion=35'));
      FRec.Add('pp-profile: $r+ (DCC_RangeChecking of the Debug config)', HasLine(Prof, '$r+'));
      // ---- index: the includes the exact values select
      var Db: string:= Fx.P('v.sqlite');
      Run.Index(Proj, Db, []);
      var Inc: TArray<string>:= Run.IncLeaves(Db);
      FRec.Add('{$IF DEBUG2 = 3}: A.INC indexed, B.INC not', HasLeaf(Inc, 'A.INC') and not HasLeaf(Inc, 'B.INC'), Joined(Inc));
      FRec.Add('{$IF Defined(FEATX) and (DEBUG2 > 1)}: C.INC indexed', HasLeaf(Inc, 'C.INC'), Joined(Inc));
      FRec.Add('{$IFDEF DEBUG2} (a value define is defined): D.INC indexed', HasLeaf(Inc, 'D.INC'), Joined(Inc));
      FRec.Add('{$IFOPT R+} under DCC_RangeChecking=true: ROn.inc indexed, ROff.inc not', HasLeaf(Inc, 'ROn.inc') and not HasLeaf(Inc, 'ROff.inc'), Joined(Inc));
      FRec.Add('{$R-} then {$IFOPT R-}: RLocal.inc indexed (in-source switch)', HasLeaf(Inc, 'RLocal.inc'), Joined(Inc));
      FRec.Add('{$IF CompilerVersion >= 37} under ProjectVersion 19.5 (CompilerVersion 35): CV.inc NOT indexed', not HasLeaf(Inc, 'CV.inc'), 'fingerprint: ' + Run.Fp(Db));
      var DbCv: string:= Fx.P('v37.sqlite');
      Run.Index(Proj, DbCv, ['--target-compiler', '37']);
      FRec.Add('{$IF CompilerVersion >= 37} with --target-compiler 37: CV.inc indexed (positive control)', HasLeaf(Run.IncLeaves(DbCv), 'CV.inc'),
        'fingerprint: ' + Run.Fp(DbCv));
      // ---- flip the value
      var Fp0: string:= Run.Fp(Db);
      TFile.WriteAllText(Proj, TFile.ReadAllText(Proj).Replace('DEBUG2=3', 'DEBUG2=4'), TEncoding.ASCII);
      Run.Index(Proj, Db, []);
      var Fp1: string:= Run.Fp(Db);
      var Inc2: TArray<string>:= Run.IncLeaves(Db);
      FRec.Add('DEBUG2=3 -> DEBUG2=4: indexer fingerprint changed', (Fp0 <> '') and (Fp0 <> Fp1), Fp0 + ' -> ' + Fp1);
      FRec.Add('DEBUG2=4: B.INC indexed, A.INC gone', HasLeaf(Inc2, 'B.INC') and not HasLeaf(Inc2, 'A.INC'), Joined(Inc2));
      FRec.Add('DEBUG2=4: C.INC still indexed (4 > 1)', HasLeaf(Inc2, 'C.INC'), Joined(Inc2));
      // ---- delphilsp.json: the -D value and the -$ switch
      var LspDir: string:= Fx.P('lsp');
      TDirectory.Copy(Fx.P('inc_value_defines\app'), LspDir);
      var LspProj: string:= TPath.Combine(LspDir, 'VDef.dproj');
      TFile.WriteAllText(LspProj, TFile.ReadAllText(LspProj).Replace(CONFIG_MARK, '').Replace('DEBUG2=4', 'BASEONLY'), TEncoding.ASCII);
      TFile.WriteAllText(TPath.Combine(LspDir, 'VDef.delphilsp.json'), LSP_JSON, TEncoding.ASCII);
      var LspDb: string:= Fx.P('lsp.sqlite');
      Run.Index(LspProj, LspDb, []);
      var IncL: TArray<string>:= Run.IncLeaves(LspDb);
      FRec.Add('delphilsp -DDEBUG2=3: A.INC indexed, B.INC not', HasLeaf(IncL, 'A.INC') and not HasLeaf(IncL, 'B.INC'), Joined(IncL));
      FRec.Add('delphilsp -$R+: ROn.inc indexed', HasLeaf(IncL, 'ROn.inc'), Joined(IncL));
    finally
      Run.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2IndexIncValueDefinesTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2IndexIncValueDefinesTest.T1IndexIncValueDefinesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1IndexIncValueDefinesCheck', [
    'pp-profile: debug2 is a define', 'pp-profile: debug2=3 is a value line',
    'pp-profile: compilerversion=35 is a value line (VDef.dproj ProjectVersion 19.5, as index)',
    'pp-profile: $r+ (DCC_RangeChecking of the Debug config)', '{$IF DEBUG2 = 3}: A.INC indexed, B.INC not',
    '{$IF Defined(FEATX) and (DEBUG2 > 1)}: C.INC indexed', '{$IFDEF DEBUG2} (a value define is defined): D.INC indexed',
    '{$IFOPT R+} under DCC_RangeChecking=true: ROn.inc indexed, ROff.inc not', '{$R-} then {$IFOPT R-}: RLocal.inc indexed (in-source switch)',
    '{$IF CompilerVersion >= 37} under ProjectVersion 19.5 (CompilerVersion 35): CV.inc NOT indexed',
    '{$IF CompilerVersion >= 37} with --target-compiler 37: CV.inc indexed (positive control)',
    'DEBUG2=3 -> DEBUG2=4: indexer fingerprint changed', 'DEBUG2=4: B.INC indexed, A.INC gone', 'DEBUG2=4: C.INC still indexed (4 > 1)',
    'delphilsp -DDEBUG2=3: A.INC indexed, B.INC not', 'delphilsp -$R+: ROn.inc indexed']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2IndexIncValueDefinesTest);

end.
