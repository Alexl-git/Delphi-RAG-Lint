unit DLT.Doc2.V1541RegTag;

/// <summary>Q21: the "Registered as" fact of a unit that two projects compile is tagged per project, reaches a fixpoint, migrates old untagged lines once, and doc-forget can list and remove a project tag.</summary>
/// <remarks>Twin of tests\autodoc\run_v1541_REGTAG.ps1 (52 checks -> 52 tests). Category doc2. The 52-step sequential scenario is replayed once in SetupFixture; every old Check is its own test by key. Two real projects (SrvApp, CliApp) are indexed with index --project.</remarks>

interface

uses
  DLT.Doc2.Util,
  DUnitX.TestFramework;

type
  /// <summary>run_v1541_REGTAG.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@8807 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('doc2')]
  TDLD2V1541RegTagTest = class
  strict private
    FWork: string;
    FRec: TD2Rec;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>PINGPONG: a further SrvApp run writes nothing.</summary>
    [Test] procedure PingPongSrvNoWrite;
    /// <summary>PINGPONG: a further CliApp run writes nothing.</summary>
    [Test] procedure PingPongCliNoWrite;
    /// <summary>TAGS: TFoo carries both registrations.</summary>
    [Test] procedure TagsFooBoth;
    /// <summary>TAGS: TFoo.Bump (a method) carries both.</summary>
    [Test] procedure TagsBumpBoth;
    /// <summary>TAGS: TBar keeps the part CliApp does not register.</summary>
    [Test] procedure TagsBarKeepsOwnPart;
    /// <summary>GENERIC: the comma inside the angle brackets stays in one entry.</summary>
    [Test] procedure GenericCommaInOneEntry;
    /// <summary>PINGPONG DRYRUN: SrvApp writes nothing.</summary>
    [Test] procedure SettledPINGPONGSrvAppWrites;
    /// <summary>PINGPONG DRIFT: SrvApp reports no stale facts block.</summary>
    [Test] procedure SettledPINGPONGSrvAppNoDrift;
    /// <summary>PINGPONG DRYRUN: CliApp writes nothing.</summary>
    [Test] procedure SettledPINGPONGCliAppWrites;
    /// <summary>PINGPONG DRIFT: CliApp reports no stale facts block.</summary>
    [Test] procedure SettledPINGPONGCliAppNoDrift;
    /// <summary>HAND: the banner is untouched.</summary>
    [Test] procedure HandBannerUntouched;
    /// <summary>HAND: the hand-written summary is untouched.</summary>
    [Test] procedure HandSummaryUntouched;
    /// <summary>SINGLE: the private unit is untagged.</summary>
    [Test] procedure SingleUntagged;
    /// <summary>SINGLE: a second run is byte-identical.</summary>
    [Test] procedure SingleSecondRunIdentical;
    /// <summary>SINGLE: no tag anywhere in the private unit.</summary>
    [Test] procedure SingleNoTag;
    /// <summary>PRIVATE: a removed registration goes plainly.</summary>
    [Test] procedure PrivateRemovedPlainly;
    /// <summary>PRIVATE: and comes back untagged.</summary>
    [Test] procedure PrivateComesBackUntagged;
    /// <summary>SHARED: one entry, two tags.</summary>
    [Test] procedure SharedOneEntryTwoTags;
    /// <summary>SHARED DRYRUN: SrvApp writes nothing.</summary>
    [Test] procedure SettledSHAREDSrvAppWrites;
    /// <summary>SHARED DRIFT: SrvApp reports no stale facts block.</summary>
    [Test] procedure SettledSHAREDSrvAppNoDrift;
    /// <summary>SHARED DRYRUN: CliApp writes nothing.</summary>
    [Test] procedure SettledSHAREDCliAppWrites;
    /// <summary>SHARED DRIFT: CliApp reports no stale facts block.</summary>
    [Test] procedure SettledSHAREDCliAppNoDrift;
    /// <summary>REMOVE: only [CliApp] goes from TFoo.</summary>
    [Test] procedure RemoveOnlyCliAppGoesFoo;
    /// <summary>REMOVE: [CliApp] goes from TFoo.Bump too.</summary>
    [Test] procedure RemoveOnlyCliAppGoesBump;
    /// <summary>REMOVE DRYRUN: SrvApp writes nothing.</summary>
    [Test] procedure SettledREMOVESrvAppWrites;
    /// <summary>REMOVE DRIFT: SrvApp reports no stale facts block.</summary>
    [Test] procedure SettledREMOVESrvAppNoDrift;
    /// <summary>REMOVE DRYRUN: CliApp writes nothing.</summary>
    [Test] procedure SettledREMOVECliAppWrites;
    /// <summary>REMOVE DRIFT: CliApp reports no stale facts block.</summary>
    [Test] procedure SettledREMOVECliAppNoDrift;
    /// <summary>DROPOWN: the last tag takes the line away.</summary>
    [Test] procedure DropOwnLastTagTakesLine;
    /// <summary>DROPOWN: the other lines stay.</summary>
    [Test] procedure DropOwnOtherLinesStay;
    /// <summary>DROPOWN DRYRUN: SrvApp writes nothing.</summary>
    [Test] procedure SettledDROPOWNSrvAppWrites;
    /// <summary>DROPOWN DRIFT: SrvApp reports no stale facts block.</summary>
    [Test] procedure SettledDROPOWNSrvAppNoDrift;
    /// <summary>DROPOWN DRYRUN: CliApp writes nothing.</summary>
    [Test] procedure SettledDROPOWNCliAppWrites;
    /// <summary>DROPOWN DRIFT: CliApp reports no stale facts block.</summary>
    [Test] procedure SettledDROPOWNCliAppNoDrift;
    /// <summary>MIGRATE: CliApp keeps the untagged line it does not render.</summary>
    [Test] procedure MigrateCliKeepsUntagged;
    /// <summary>MIGRATE: CliApp writes its own part tagged.</summary>
    [Test] procedure MigrateCliWritesOwnTagged;
    /// <summary>MIGRATE: SrvApp adopts TBar.</summary>
    [Test] procedure MigrateSrvAdoptsBar;
    /// <summary>MIGRATE: TFoo ends with both parts, the duplicate gone.</summary>
    [Test] procedure MigrateFooEndsBoth;
    /// <summary>MIGRATE: TFoo.Bump likewise.</summary>
    [Test] procedure MigrateBumpEndsBoth;
    /// <summary>MIGRATE DRYRUN: SrvApp writes nothing.</summary>
    [Test] procedure SettledMIGRATESrvAppWrites;
    /// <summary>MIGRATE DRIFT: SrvApp reports no stale facts block.</summary>
    [Test] procedure SettledMIGRATESrvAppNoDrift;
    /// <summary>MIGRATE DRYRUN: CliApp writes nothing.</summary>
    [Test] procedure SettledMIGRATECliAppWrites;
    /// <summary>MIGRATE DRIFT: CliApp reports no stale facts block.</summary>
    [Test] procedure SettledMIGRATECliAppNoDrift;
    /// <summary>NOTAG: two --db leave the tagged line alone.</summary>
    [Test] procedure NoTagTwoDbLeavesLine;
    /// <summary>RETIRED: a tag no project here can judge is kept by both.</summary>
    [Test] procedure RetiredTagKeptByBoth;
    /// <summary>FORGET: --list-tags counts the tags of this line.</summary>
    [Test] procedure ForgetListTags;
    /// <summary>FORGET: --project removes only that tag.</summary>
    [Test] procedure ForgetProjectRemovesOnlyThatTag;
    /// <summary>MARKED: the old untagged line migrates.</summary>
    [Test] procedure MarkedOldLineMigrates;
    /// <summary>MARKED: ... once.</summary>
    [Test] procedure MarkedOnce;
    /// <summary>FIRSTUNTAGGED: the other project's tagged entry survives.</summary>
    [Test] procedure FirstUntaggedOtherTagSurvives;
    /// <summary>FIRSTUNTAGGED: the line stays tagged, own part included.</summary>
    [Test] procedure FirstUntaggedLineStaysTagged;
    /// <summary>FIRSTUNTAGGED: and a second run writes nothing.</summary>
    [Test] procedure FirstUntaggedSecondRunWritesNothing;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.WorkDir;

const
  SRC_USHARED =
    'unit uShared;' + #10 +
    '' + #10 +
    'interface' + #10 +
    '' + #10 +
    '///////////////////////////////////////////////' + #10 +
    '// Hand banner -- Registered as: not a fact' + #10 +
    '///////////////////////////////////////////////' + #10 +
    '' + #10 +
    'type' + #10 +
    '  IFoo = interface' + #10 +
    '    [''{2F1B6A1E-6D9C-4C3A-9A55-0B0C1D2E3F41}'']' + #10 +
    '    procedure Run;' + #10 +
    '  end;' + #10 +
    '' + #10 +
    '  IBar = interface' + #10 +
    '    [''{2F1B6A1E-6D9C-4C3A-9A55-0B0C1D2E3F42}'']' + #10 +
    '    procedure Ping;' + #10 +
    '  end;' + #10 +
    '' + #10 +
    '  IPair<K, V> = interface' + #10 +
    '    procedure Put;' + #10 +
    '  end;' + #10 +
    '' + #10 +
    '  TFoo = class(TInterfacedObject, IFoo)' + #10 +
    '  private' + #10 +
    '    FCount: Integer;' + #10 +
    '  public' + #10 +
    '    /// <summary>Hand-written. A human may say Registered as: whatever.</summary>' + #10 +
    '    procedure Run;' + #10 +
    '    procedure Bump;' + #10 +
    '  end;' + #10 +
    '' + #10 +
    '  TBar = class(TInterfacedObject, IBar)' + #10 +
    '  public' + #10 +
    '    procedure Ping;' + #10 +
    '  end;' + #10 +
    '' + #10 +
    '  TGen = class(TInterfacedObject, IPair<string, Integer>)' + #10 +
    '  public' + #10 +
    '    procedure Put;' + #10 +
    '  end;' + #10 +
    '' + #10 +
    'implementation' + #10 +
    '' + #10 +
    'procedure TFoo.Run;' + #10 +
    'begin' + #10 +
    '  Bump;' + #10 +
    'end;' + #10 +
    '' + #10 +
    'procedure TFoo.Bump;' + #10 +
    'begin' + #10 +
    '  FCount := FCount + 1;' + #10 +
    'end;' + #10 +
    '' + #10 +
    'procedure TBar.Ping;' + #10 +
    'begin' + #10 +
    'end;' + #10 +
    '' + #10 +
    'procedure TGen.Put;' + #10 +
    'begin' + #10 +
    'end;' + #10 +
    '' + #10 +
    'end.';
  SRC_UMARKED =
    'unit uMarked;   // dl:shared SrvApp, CliApp' + #10 +
    '' + #10 +
    'interface' + #10 +
    '' + #10 +
    'type' + #10 +
    '  IMarked = interface' + #10 +
    '    [''{2F1B6A1E-6D9C-4C3A-9A55-0B0C1D2E3F43}'']' + #10 +
    '    procedure Go;' + #10 +
    '  end;' + #10 +
    '' + #10 +
    '  TMarked = class(TInterfacedObject, IMarked)' + #10 +
    '  public' + #10 +
    '    procedure Go;' + #10 +
    '  end;' + #10 +
    '' + #10 +
    'procedure RegisterMarked;' + #10 +
    '' + #10 +
    'implementation' + #10 +
    '' + #10 +
    'uses Spring.Container;' + #10 +
    '' + #10 +
    'procedure TMarked.Go;' + #10 +
    'begin' + #10 +
    'end;' + #10 +
    '' + #10 +
    'procedure RegisterMarked;' + #10 +
    'begin' + #10 +
    '  GlobalContainer.RegisterType<TMarked>.Implements<IMarked>.AsSingleton;' + #10 +
    'end;' + #10 +
    '' + #10 +
    'end.';
  SRC_UONLY =
    'unit uOnly;' + #10 +
    '' + #10 +
    'interface' + #10 +
    '' + #10 +
    'type' + #10 +
    '  IOnly = interface' + #10 +
    '    [''{2F1B6A1E-6D9C-4C3A-9A55-0B0C1D2E3F44}'']' + #10 +
    '    procedure Go;' + #10 +
    '  end;' + #10 +
    '' + #10 +
    '  TOnly = class(TInterfacedObject, IOnly)' + #10 +
    '  public' + #10 +
    '    procedure Go;' + #10 +
    '  end;' + #10 +
    '' + #10 +
    'implementation' + #10 +
    '' + #10 +
    'procedure TOnly.Go;' + #10 +
    'begin' + #10 +
    'end;' + #10 +
    '' + #10 +
    'end.';
  SRC_UFORGET = 'unit uForget;'#10#10'interface'#10#10'type'#10'  /// <remarks>'#10'  /// <!-- drag-lint:auto BEGIN -->'#10'  /// <para>Registered as: [CliApp,SrvApp]IPair&lt;string, Integer&gt; (singleton), [CliApp]IBar (transient)</para>'#10'  /// <!-- drag-lint:auto END -->'#10'  /// </remarks>'#10'  TX = class'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  BOTH = '[CliApp]IFoo (singleton), [SrvApp]IFoo (transient)';
  RE_FOO = '^\s*TFoo = class';
  RE_BAR = '^\s*TBar = class';
  RE_GEN = '^\s*TGen = class';
  RE_BUMP = '^\s*procedure Bump';
  RE_ONLY = '^\s*TOnly = class';
  RE_MARKED = '^\s*TMarked = class';
  BANNER_FIRST = 4;
  BANNER_LAST = 6;

type
  TScenario = class  // dl:ok high-response@7b2d -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  strict private
    FRec: TD2Rec;
    FRoot: string;
    FUS, FUM, FUO, FDprA, FDprB, FDbA, FDbB: string;
    function RunIn(const pArgs: array of string): string;
    function RunDoc(const pArgs: array of string): string;
    function RegLines(const pList: TArray<string>): string;
    procedure PutSrv(const pList: TArray<string>);
    procedure PutCli(const pList: TArray<string>);
    procedure IdxA;
    procedure IdxB;
    procedure DocA(const pUnit: string);
    procedure DocB(const pUnit: string);
    function Bytes(const pPath: string): string;
    function Drift(const pDb, pUnit: string): Integer;
    procedure Settled(const pName, pUnit: string);
    procedure Seed(const pUnit, pDecl, pIndent: string; const pFacts: TArray<string>);
    function Reg(const pPath, pPattern: string): string;
  public
    constructor Create(pRec: TD2Rec; const pRoot: string);
    procedure Run;
  end;

function Cat(const pA, pB: TArray<string>): TArray<string>;
begin
  Result:= pA + pB;
end;

constructor TScenario.Create(pRec: TD2Rec; const pRoot: string);
begin
  inherited Create;
  FRec:= pRec;
  FRoot:= pRoot;
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'shared'));
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'srv'));
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'cli'));
  FUS:= TPath.Combine(FRoot, 'shared\uShared.pas');
  FUM:= TPath.Combine(FRoot, 'shared\uMarked.pas');
  FUO:= TPath.Combine(FRoot, 'srv\uOnly.pas');
  FDprA:= TPath.Combine(FRoot, 'srv\SrvApp.dpr');
  FDprB:= TPath.Combine(FRoot, 'cli\CliApp.dpr');
  FDbA:= TPath.Combine(FRoot, 'SrvApp.sqlite');
  FDbB:= TPath.Combine(FRoot, 'CliApp.sqlite');
end;

function TScenario.RunIn(const pArgs: array of string): string;
begin
  Result:= TDLEngine.Run(pArgs, FRoot).Both;
end;

function TScenario.RunDoc(const pArgs: array of string): string;
begin
  Result:= TFX.Document(pArgs, FRoot).Both;
end;

function TScenario.RegLines(const pList: TArray<string>): string;
begin
  Result:= '';
  for var S: string in pList do
  begin
    var P: TArray<string>:= S.Split(['|']);
    Result:= Result + '  GlobalContainer.RegisterType<' + P[0] + '>.Implements<' + P[1] + '>.' + P[2] + ';'#10;
  end;
end;

procedure TScenario.PutSrv(const pList: TArray<string>);
begin
  TD2.Put(TPath.Combine(FRoot, 'srv\uSrvReg.pas'),
    'unit uSrvReg;'#10#10'interface'#10#10'procedure RegisterSrv;'#10#10'implementation'#10#10'uses Spring.Container, uShared, uOnly;'#10#10 +
    'procedure RegisterSrv;'#10'begin'#10 + RegLines(pList) + 'end;'#10#10'end.'#10);
end;

procedure TScenario.PutCli(const pList: TArray<string>);
begin
  TD2.Put(TPath.Combine(FRoot, 'cli\uCliReg.pas'),
    'unit uCliReg;'#10#10'interface'#10#10'procedure RegisterCli;'#10#10'implementation'#10#10'uses Spring.Container, uShared;'#10#10 +
    'procedure RegisterCli;'#10'var'#10'  B: TBar;'#10'begin'#10 + RegLines(pList) + '  B := TBar.Create;'#10'  B.Ping;'#10'end;'#10#10'end.'#10);
end;

procedure TScenario.IdxA;
begin
  RunIn(['index', '--project', FDprA, '--db', FDbA]);
end;

procedure TScenario.IdxB;
begin
  RunIn(['index', '--project', FDprB, '--db', FDbB]);
end;

procedure TScenario.DocA(const pUnit: string);
begin
  IdxA;
  RunDoc(['document', '--unit', pUnit, '--db', FDbA, '--apply', '--no-backup']);
end;

procedure TScenario.DocB(const pUnit: string);
begin
  IdxB;
  RunDoc(['document', '--unit', pUnit, '--db', FDbB, '--apply', '--no-backup']);
end;

function TScenario.Bytes(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ASCII);
end;

function TScenario.Drift(const pDb, pUnit: string): Integer;
begin
  Result:= 0;
  var Txt: string:= RunIn(['lint', pUnit, '--db', pDb, '--project-rules', '--rule', 'doc-drift']);
  for var L: string in Txt.Split([#10]) do
    if L.Contains('managed facts block is out of date') then
      Inc(Result);
end;

procedure TScenario.Settled(const pName, pUnit: string);
begin
  IdxA;
  IdxB;
  var T: string:= Bytes(pUnit);
  for var K: string in ['SrvApp', 'CliApp'] do
  begin
    var Db: string:= FDbA;
    if K = 'CliApp' then Db:= FDbB;
    var Txt: string:= RunDoc(['document', '--unit', pUnit, '--db', Db, '--apply', '--no-backup']);
    FRec.Check('settled|' + pName + '|dryrun|' + K, Bytes(pUnit) = T, Txt);
    if Bytes(pUnit) <> T then
      TFile.WriteAllText(pUnit, T, TEncoding.ASCII);
    var D: Integer:= Drift(Db, pUnit);
    FRec.Check('settled|' + pName + '|drift|' + K, D = 0, IntToStr(D) + ' stale blocks');
  end;
end;

procedure TScenario.Seed(const pUnit, pDecl, pIndent: string; const pFacts: TArray<string>);
begin
  var Lines: TArray<string>:= [pIndent + '/// <remarks>', pIndent + '/// <!-- drag-lint:auto BEGIN -->'];
  for var F: string in pFacts do
    Lines:= Lines + [pIndent + '/// <para>' + F + '</para>'];
  Lines:= Lines + [pIndent + '/// <!-- drag-lint:auto END -->', pIndent + '/// </remarks>'];
  var X: string:= string.Join(#13#10, Lines);
  TD2.Put(pUnit, Bytes(pUnit).Replace(pDecl, X + #13#10 + pDecl));
end;

function TScenario.Reg(const pPath, pPattern: string): string;
begin
  Result:= '';
  var Ls: TArray<string>:= TFile.ReadAllLines(pPath);
  var D: Integer:= -1;
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], pPattern, [roIgnoreCase]) then
    begin
      D:= I;
      Break;
    end;
  if D < 0 then Exit;
  var Acc: string:= '';
  var J: Integer:= D - 1;
  while (J >= 0) and TRegEx.IsMatch(Ls[J], '^\s*///') do
  begin
    Acc:= if Acc = '' then Ls[J] else Ls[J] + #10 + Acc;
    Dec(J);
  end;
  Acc:= TRegEx.Replace(Acc, '\n\s*///\s*', ' ');
  var M: TMatch:= TRegEx.Match(Acc, '<para>Registered as: ([^\r\n]*?)</para>', [roIgnoreCase]);
  if M.Success then
    Result:= TRegEx.Replace(M.Groups[1].Value, '\s+', ' ').Trim;
end;

procedure TScenario.Run;
begin
  var RFoo: TArray<string>:= ['TFoo|IFoo|AsTransient'];
  var RFooS: TArray<string>:= ['TFoo|IFoo|AsSingleton'];
  var RGen: TArray<string>:= ['TGen|IPair<string, Integer>|AsSingleton'];
  var RRest: TArray<string>:= Cat(['TBar|IBar|AsTransient'], RGen);
  var ROnly: TArray<string>:= ['TOnly|IOnly|AsSingleton'];
  TD2.Put(FUS, SRC_USHARED);
  TD2.Put(FUM, SRC_UMARKED);
  TD2.Put(FUO, SRC_UONLY);
  TD2.Put(FDprA, 'program SrvApp;'#10'uses uShared in ''..\shared\uShared.pas'', uMarked in ''..\shared\uMarked.pas'', uOnly in ''uOnly.pas'', uSrvReg in ''uSrvReg.pas'';'#10'begin'#10'  RegisterSrv; RegisterMarked;'#10'end.'#10);
  TD2.Put(FDprB, 'program CliApp;'#10'uses uShared in ''..\shared\uShared.pas'', uCliReg in ''uCliReg.pas'';'#10'begin'#10'  RegisterCli;'#10'end.'#10);
  PutSrv(Cat(Cat(RFoo, RRest), ROnly));
  PutCli(RFooS);
  var S0: string:= Bytes(FUS);
  var SO: string:= Bytes(FUO);

  // PINGPONG
  DocA(FUS);
  DocB(FUS);
  DocA(FUS);
  DocB(FUS);
  var R2: string:= Bytes(FUS);
  DocA(FUS);
  var A3: string:= Bytes(FUS);
  DocB(FUS);
  var B3: string:= Bytes(FUS);
  FRec.Check('pingpong-srv', A3 = R2, Reg(FUS, RE_FOO));
  FRec.Check('pingpong-cli', B3 = A3, Reg(FUS, RE_FOO));
  FRec.Check('tags-foo', Reg(FUS, RE_FOO) = BOTH, Reg(FUS, RE_FOO));
  FRec.Check('tags-bump', Reg(FUS, RE_BUMP) = BOTH, Reg(FUS, RE_BUMP));
  FRec.Check('tags-bar', Reg(FUS, RE_BAR) = '[SrvApp]IBar (transient)', Reg(FUS, RE_BAR));
  FRec.Check('generic', TRegEx.IsMatch(Reg(FUS, RE_GEN), '^\[SrvApp\]IPair&lt;string, ?Integer&gt; \(singleton\)$'), Reg(FUS, RE_GEN));
  Settled('PINGPONG', FUS);
  var SrcLines: TArray<string>:= S0.Split([#13#10]);
  var Banner: string:= string.Join(#13#10, Copy(SrcLines, BANNER_FIRST, BANNER_LAST - BANNER_FIRST + 1));
  FRec.Check('hand-banner', Bytes(FUS).Contains(Banner), Banner);
  FRec.Check('hand-summary', Bytes(FUS).Contains('/// <summary>Hand-written. A human may say Registered as: whatever.</summary>'), '');

  // SINGLE / PRIVATE
  DocA(FUO);
  var O1: string:= Bytes(FUO);
  FRec.Check('single-untagged', Reg(FUO, RE_ONLY) = 'IOnly (singleton)', Reg(FUO, RE_ONLY));
  DocA(FUO);
  FRec.Check('single-identical', Bytes(FUO) = O1, '');
  FRec.Check('single-notag', not Bytes(FUO).Contains('[SrvApp]'), '');
  PutSrv(Cat(RFoo, RRest));
  DocA(FUO);
  FRec.Check('private-removed', Reg(FUO, RE_ONLY) = '', Reg(FUO, RE_ONLY));
  PutSrv(Cat(Cat(RFoo, RRest), ROnly));
  DocA(FUO);
  FRec.Check('private-back', Reg(FUO, RE_ONLY) = 'IOnly (singleton)', Reg(FUO, RE_ONLY));

  // SHARED / REMOVE / DROPOWN
  PutCli(RFoo);
  DocB(FUS);
  DocA(FUS);
  DocB(FUS);
  FRec.Check('shared-two-tags', Reg(FUS, RE_FOO) = '[CliApp,SrvApp]IFoo (transient)', Reg(FUS, RE_FOO));
  Settled('SHARED', FUS);
  PutCli(RGen);
  DocB(FUS);
  FRec.Check('remove-foo', Reg(FUS, RE_FOO) = '[SrvApp]IFoo (transient)', Reg(FUS, RE_FOO));
  FRec.Check('remove-bump', Reg(FUS, RE_BUMP) = '[SrvApp]IFoo (transient)', Reg(FUS, RE_BUMP));
  DocA(FUS);
  Settled('REMOVE', FUS);
  PutSrv(Cat(RRest, ROnly));
  DocA(FUS);
  FRec.Check('dropown-line-gone', Reg(FUS, RE_FOO) = '', Reg(FUS, RE_FOO));
  FRec.Check('dropown-others-stay', Reg(FUS, RE_BAR) = '[SrvApp]IBar (transient)', Reg(FUS, RE_BAR));
  DocB(FUS);
  Settled('DROPOWN', FUS);
  PutSrv(Cat(Cat(RFoo, RRest), ROnly));
  PutCli(RFooS);

  // MIGRATE (old untagged lines; the project that registers less runs first)
  TD2.Put(FUS, S0);
  Seed(FUS, '  TFoo = class(', '  ', ['Used by: uSrvReg.RegisterSrv (uSrvReg.pas)', 'Used in units: uSrvReg', 'Registered as: IFoo (transient), IFoo (transient)']);
  Seed(FUS, '    procedure Bump;', '    ', ['Called from: uShared.TFoo.Run (uShared.pas)', 'Registered as: IFoo (transient), IFoo (transient)']);
  Seed(FUS, '  TBar = class(', '  ', ['Used by: uSrvReg.RegisterSrv (uSrvReg.pas)', 'Used in units: uSrvReg', 'Registered as: IBar (transient)']);
  DocB(FUS);
  FRec.Check('migrate-cli-keeps-untagged', Reg(FUS, RE_BAR) = 'IBar (transient)', Reg(FUS, RE_BAR));
  FRec.Check('migrate-cli-own-tagged', TRegEx.IsMatch(Reg(FUS, RE_FOO), '\[CliApp\]IFoo \(singleton\)'), Reg(FUS, RE_FOO));
  DocA(FUS);
  FRec.Check('migrate-srv-adopts-bar', Reg(FUS, RE_BAR) = '[SrvApp]IBar (transient)', Reg(FUS, RE_BAR));
  FRec.Check('migrate-foo-both', Reg(FUS, RE_FOO) = BOTH, Reg(FUS, RE_FOO));
  FRec.Check('migrate-bump-both', Reg(FUS, RE_BUMP) = BOTH, Reg(FUS, RE_BUMP));
  DocB(FUS);
  Settled('MIGRATE', FUS);

  // NOTAG / RETIRED / FORGET
  var T: string:= Bytes(FUS);
  RunDoc(['document', '--unit', FUS, '--db', FDbA, '--db', FDbB, '--apply', '--no-backup']);
  FRec.Check('notag', Reg(FUS, RE_FOO) = BOTH, Reg(FUS, RE_FOO));
  TD2.Put(FUS, T.Replace('Registered as: [SrvApp]IBar (transient)', 'Registered as: [OldApp,SrvApp]IBar (transient), [OldApp]IOld'));
  var T2: string:= Bytes(FUS);
  DocA(FUS);
  DocB(FUS);
  FRec.Check('retired-kept', (Bytes(FUS) = T2) and (T2 <> T), Reg(FUS, RE_BAR));
  TD2.Put(FUS, T);
  var UF: string:= TPath.Combine(FRoot, 'shared\uForget.pas');
  TD2.Put(UF, SRC_UFORGET);
  var Lst: string:= RunDoc(['doc-forget', '--scope', UF, '--list-tags']);
  FRec.Check('forget-list', (TRegEx.IsMatch(Lst, '(?m)CliApp\D+2\b|\b2\D+CliApp')) and (TRegEx.IsMatch(Lst, '(?m)SrvApp\D+1\b|\b1\D+SrvApp')), Lst);
  RunDoc(['doc-forget', '--scope', UF, '--project', 'CliApp', '--apply', '--no-backup']);
  FRec.Check('forget-project', Reg(UF, '^\s*TX = class') = '[SrvApp]IPair&lt;string, Integer&gt; (singleton)', Reg(UF, '^\s*TX = class'));

  // MARKED (dl:shared, registered by the unit itself)
  Seed(FUM, '  TMarked = class(', '  ', ['Registered as: IMarked (singleton)']);
  DocA(FUM);
  var M1: string:= Bytes(FUM);
  FRec.Check('marked-migrates', Reg(FUM, RE_MARKED) = '[SrvApp]IMarked (singleton)', Reg(FUM, RE_MARKED));
  DocA(FUM);
  FRec.Check('marked-once', Bytes(FUM) = M1, '');

  // FIRSTUNTAGGED (review R1)
  TD2.Put(FUO, SO);
  Seed(FUO, '  TOnly = class(', '  ', ['Registered as: IAlpha (singleton), [CliApp]IBeta (transient), [SrvApp]IOnly (singleton)']);
  DocA(FUO);
  FRec.Check('firstuntagged-other-survives', TRegEx.IsMatch(Reg(FUO, RE_ONLY), '\[CliApp\]IBeta \(transient\)'), Reg(FUO, RE_ONLY));
  FRec.Check('firstuntagged-tagged', Reg(FUO, RE_ONLY) = 'IAlpha (singleton), [CliApp]IBeta (transient), [SrvApp]IOnly (singleton)', Reg(FUO, RE_ONLY));
  var O2: string:= Bytes(FUO);
  DocA(FUO);
  FRec.Check('firstuntagged-second-run', Bytes(FUO) = O2, Reg(FUO, RE_ONLY));
end;

procedure TDLD2V1541RegTagTest.SetupFixture;
begin
  FRec:= TD2Rec.Create;
  FWork:= TDLWorkDir.New('d2regtag');
  var Sc: TScenario:= TScenario.Create(FRec, FWork);
  try
    Sc.Run;
  finally
    Sc.Free;
  end;
end;

procedure TDLD2V1541RegTagTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLD2V1541RegTagTest.PingPongSrvNoWrite;
begin
  Assert.IsTrue(FRec.Passed('pingpong-srv'), FRec.Detail('pingpong-srv'));
end;

procedure TDLD2V1541RegTagTest.PingPongCliNoWrite;
begin
  Assert.IsTrue(FRec.Passed('pingpong-cli'), FRec.Detail('pingpong-cli'));
end;

procedure TDLD2V1541RegTagTest.TagsFooBoth;
begin
  Assert.IsTrue(FRec.Passed('tags-foo'), FRec.Detail('tags-foo'));
end;

procedure TDLD2V1541RegTagTest.TagsBumpBoth;
begin
  Assert.IsTrue(FRec.Passed('tags-bump'), FRec.Detail('tags-bump'));
end;

procedure TDLD2V1541RegTagTest.TagsBarKeepsOwnPart;
begin
  Assert.IsTrue(FRec.Passed('tags-bar'), FRec.Detail('tags-bar'));
end;

procedure TDLD2V1541RegTagTest.GenericCommaInOneEntry;
begin
  Assert.IsTrue(FRec.Passed('generic'), FRec.Detail('generic'));
end;

procedure TDLD2V1541RegTagTest.SettledPINGPONGSrvAppWrites;
begin
  Assert.IsTrue(FRec.Passed('settled|PINGPONG|dryrun|SrvApp'), FRec.Detail('settled|PINGPONG|dryrun|SrvApp'));
end;

procedure TDLD2V1541RegTagTest.SettledPINGPONGSrvAppNoDrift;
begin
  Assert.IsTrue(FRec.Passed('settled|PINGPONG|drift|SrvApp'), FRec.Detail('settled|PINGPONG|drift|SrvApp'));
end;

procedure TDLD2V1541RegTagTest.SettledPINGPONGCliAppWrites;
begin
  Assert.IsTrue(FRec.Passed('settled|PINGPONG|dryrun|CliApp'), FRec.Detail('settled|PINGPONG|dryrun|CliApp'));
end;

procedure TDLD2V1541RegTagTest.SettledPINGPONGCliAppNoDrift;
begin
  Assert.IsTrue(FRec.Passed('settled|PINGPONG|drift|CliApp'), FRec.Detail('settled|PINGPONG|drift|CliApp'));
end;

procedure TDLD2V1541RegTagTest.HandBannerUntouched;
begin
  Assert.IsTrue(FRec.Passed('hand-banner'), FRec.Detail('hand-banner'));
end;

procedure TDLD2V1541RegTagTest.HandSummaryUntouched;
begin
  Assert.IsTrue(FRec.Passed('hand-summary'), FRec.Detail('hand-summary'));
end;

procedure TDLD2V1541RegTagTest.SingleUntagged;
begin
  Assert.IsTrue(FRec.Passed('single-untagged'), FRec.Detail('single-untagged'));
end;

procedure TDLD2V1541RegTagTest.SingleSecondRunIdentical;
begin
  Assert.IsTrue(FRec.Passed('single-identical'), FRec.Detail('single-identical'));
end;

procedure TDLD2V1541RegTagTest.SingleNoTag;
begin
  Assert.IsTrue(FRec.Passed('single-notag'), FRec.Detail('single-notag'));
end;

procedure TDLD2V1541RegTagTest.PrivateRemovedPlainly;
begin
  Assert.IsTrue(FRec.Passed('private-removed'), FRec.Detail('private-removed'));
end;

procedure TDLD2V1541RegTagTest.PrivateComesBackUntagged;
begin
  Assert.IsTrue(FRec.Passed('private-back'), FRec.Detail('private-back'));
end;

procedure TDLD2V1541RegTagTest.SharedOneEntryTwoTags;
begin
  Assert.IsTrue(FRec.Passed('shared-two-tags'), FRec.Detail('shared-two-tags'));
end;

procedure TDLD2V1541RegTagTest.SettledSHAREDSrvAppWrites;
begin
  Assert.IsTrue(FRec.Passed('settled|SHARED|dryrun|SrvApp'), FRec.Detail('settled|SHARED|dryrun|SrvApp'));
end;

procedure TDLD2V1541RegTagTest.SettledSHAREDSrvAppNoDrift;
begin
  Assert.IsTrue(FRec.Passed('settled|SHARED|drift|SrvApp'), FRec.Detail('settled|SHARED|drift|SrvApp'));
end;

procedure TDLD2V1541RegTagTest.SettledSHAREDCliAppWrites;
begin
  Assert.IsTrue(FRec.Passed('settled|SHARED|dryrun|CliApp'), FRec.Detail('settled|SHARED|dryrun|CliApp'));
end;

procedure TDLD2V1541RegTagTest.SettledSHAREDCliAppNoDrift;
begin
  Assert.IsTrue(FRec.Passed('settled|SHARED|drift|CliApp'), FRec.Detail('settled|SHARED|drift|CliApp'));
end;

procedure TDLD2V1541RegTagTest.RemoveOnlyCliAppGoesFoo;
begin
  Assert.IsTrue(FRec.Passed('remove-foo'), FRec.Detail('remove-foo'));
end;

procedure TDLD2V1541RegTagTest.RemoveOnlyCliAppGoesBump;
begin
  Assert.IsTrue(FRec.Passed('remove-bump'), FRec.Detail('remove-bump'));
end;

procedure TDLD2V1541RegTagTest.SettledREMOVESrvAppWrites;
begin
  Assert.IsTrue(FRec.Passed('settled|REMOVE|dryrun|SrvApp'), FRec.Detail('settled|REMOVE|dryrun|SrvApp'));
end;

procedure TDLD2V1541RegTagTest.SettledREMOVESrvAppNoDrift;
begin
  Assert.IsTrue(FRec.Passed('settled|REMOVE|drift|SrvApp'), FRec.Detail('settled|REMOVE|drift|SrvApp'));
end;

procedure TDLD2V1541RegTagTest.SettledREMOVECliAppWrites;
begin
  Assert.IsTrue(FRec.Passed('settled|REMOVE|dryrun|CliApp'), FRec.Detail('settled|REMOVE|dryrun|CliApp'));
end;

procedure TDLD2V1541RegTagTest.SettledREMOVECliAppNoDrift;
begin
  Assert.IsTrue(FRec.Passed('settled|REMOVE|drift|CliApp'), FRec.Detail('settled|REMOVE|drift|CliApp'));
end;

procedure TDLD2V1541RegTagTest.DropOwnLastTagTakesLine;
begin
  Assert.IsTrue(FRec.Passed('dropown-line-gone'), FRec.Detail('dropown-line-gone'));
end;

procedure TDLD2V1541RegTagTest.DropOwnOtherLinesStay;
begin
  Assert.IsTrue(FRec.Passed('dropown-others-stay'), FRec.Detail('dropown-others-stay'));
end;

procedure TDLD2V1541RegTagTest.SettledDROPOWNSrvAppWrites;
begin
  Assert.IsTrue(FRec.Passed('settled|DROPOWN|dryrun|SrvApp'), FRec.Detail('settled|DROPOWN|dryrun|SrvApp'));
end;

procedure TDLD2V1541RegTagTest.SettledDROPOWNSrvAppNoDrift;
begin
  Assert.IsTrue(FRec.Passed('settled|DROPOWN|drift|SrvApp'), FRec.Detail('settled|DROPOWN|drift|SrvApp'));
end;

procedure TDLD2V1541RegTagTest.SettledDROPOWNCliAppWrites;
begin
  Assert.IsTrue(FRec.Passed('settled|DROPOWN|dryrun|CliApp'), FRec.Detail('settled|DROPOWN|dryrun|CliApp'));
end;

procedure TDLD2V1541RegTagTest.SettledDROPOWNCliAppNoDrift;
begin
  Assert.IsTrue(FRec.Passed('settled|DROPOWN|drift|CliApp'), FRec.Detail('settled|DROPOWN|drift|CliApp'));
end;

procedure TDLD2V1541RegTagTest.MigrateCliKeepsUntagged;
begin
  Assert.IsTrue(FRec.Passed('migrate-cli-keeps-untagged'), FRec.Detail('migrate-cli-keeps-untagged'));
end;

procedure TDLD2V1541RegTagTest.MigrateCliWritesOwnTagged;
begin
  Assert.IsTrue(FRec.Passed('migrate-cli-own-tagged'), FRec.Detail('migrate-cli-own-tagged'));
end;

procedure TDLD2V1541RegTagTest.MigrateSrvAdoptsBar;
begin
  Assert.IsTrue(FRec.Passed('migrate-srv-adopts-bar'), FRec.Detail('migrate-srv-adopts-bar'));
end;

procedure TDLD2V1541RegTagTest.MigrateFooEndsBoth;
begin
  Assert.IsTrue(FRec.Passed('migrate-foo-both'), FRec.Detail('migrate-foo-both'));
end;

procedure TDLD2V1541RegTagTest.MigrateBumpEndsBoth;
begin
  Assert.IsTrue(FRec.Passed('migrate-bump-both'), FRec.Detail('migrate-bump-both'));
end;

procedure TDLD2V1541RegTagTest.SettledMIGRATESrvAppWrites;
begin
  Assert.IsTrue(FRec.Passed('settled|MIGRATE|dryrun|SrvApp'), FRec.Detail('settled|MIGRATE|dryrun|SrvApp'));
end;

procedure TDLD2V1541RegTagTest.SettledMIGRATESrvAppNoDrift;
begin
  Assert.IsTrue(FRec.Passed('settled|MIGRATE|drift|SrvApp'), FRec.Detail('settled|MIGRATE|drift|SrvApp'));
end;

procedure TDLD2V1541RegTagTest.SettledMIGRATECliAppWrites;
begin
  Assert.IsTrue(FRec.Passed('settled|MIGRATE|dryrun|CliApp'), FRec.Detail('settled|MIGRATE|dryrun|CliApp'));
end;

procedure TDLD2V1541RegTagTest.SettledMIGRATECliAppNoDrift;
begin
  Assert.IsTrue(FRec.Passed('settled|MIGRATE|drift|CliApp'), FRec.Detail('settled|MIGRATE|drift|CliApp'));
end;

procedure TDLD2V1541RegTagTest.NoTagTwoDbLeavesLine;
begin
  Assert.IsTrue(FRec.Passed('notag'), FRec.Detail('notag'));
end;

procedure TDLD2V1541RegTagTest.RetiredTagKeptByBoth;
begin
  Assert.IsTrue(FRec.Passed('retired-kept'), FRec.Detail('retired-kept'));
end;

procedure TDLD2V1541RegTagTest.ForgetListTags;
begin
  Assert.IsTrue(FRec.Passed('forget-list'), FRec.Detail('forget-list'));
end;

procedure TDLD2V1541RegTagTest.ForgetProjectRemovesOnlyThatTag;
begin
  Assert.IsTrue(FRec.Passed('forget-project'), FRec.Detail('forget-project'));
end;

procedure TDLD2V1541RegTagTest.MarkedOldLineMigrates;
begin
  Assert.IsTrue(FRec.Passed('marked-migrates'), FRec.Detail('marked-migrates'));
end;

procedure TDLD2V1541RegTagTest.MarkedOnce;
begin
  Assert.IsTrue(FRec.Passed('marked-once'), FRec.Detail('marked-once'));
end;

procedure TDLD2V1541RegTagTest.FirstUntaggedOtherTagSurvives;
begin
  Assert.IsTrue(FRec.Passed('firstuntagged-other-survives'), FRec.Detail('firstuntagged-other-survives'));
end;

procedure TDLD2V1541RegTagTest.FirstUntaggedLineStaysTagged;
begin
  Assert.IsTrue(FRec.Passed('firstuntagged-tagged'), FRec.Detail('firstuntagged-tagged'));
end;

procedure TDLD2V1541RegTagTest.FirstUntaggedSecondRunWritesNothing;
begin
  Assert.IsTrue(FRec.Passed('firstuntagged-second-run'), FRec.Detail('firstuntagged-second-run'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2V1541RegTagTest);

end.
