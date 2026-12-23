unit DLT.T4fs1.ExceptionUnitWriter;

/// <summary>Twin of run_exception_unit_writer.ps1: `exceptions-sync` harvests the literal messages of `raise Exception.Create('..')` sites and writes one exception class per distinct message into a managed block (`{ drag-lint:auto BEGIN/END exceptions }`) of the configured exceptions unit. Controls: dry run is inert, apply declares classes (message as same-line // comment, hostile and padded messages, specifier-only pair collapses), apply is idempotent, a new colliding message APPENDS (never renumbers), a human rename survives, the call-site rewrite (`lint --fix`), the no-literal raise is skipped, creation of an absent unit, the generated unit lints clean, a configured root in another unit reaches the uses clause, --json is one document, an unconfigured project is untouched.</summary>
/// <remarks>Same 53 checks as the runner (1:1). The runner was listed as lsp/serve-blocked by a keyword match; it is pure CLI. The runner worked in C:\TEMP bare; the twin works in a TC4Fx scratch folder (cwd of every spawned engine = scratch\cwd). The fixture units are tests\dltester\areas\t4fs1\fixtures\*.pas.txt (read, never written). Every engine call is spawned (DLT.T3s1.Common TT3.Go); every index lands in the scratch project's own out\ folder. Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_exception_unit_writer.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1ExceptionUnitWriterTest = class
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
    procedure T1ExcWriterCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  DefsName = 'uExceptionDefinitions.pas';

type
  /// <summary>The runner's Sync result.</summary>
  TSync = record
    /// <summary>Merged output.</summary>
    Output: string;
    /// <summary>Exit code.</summary>
    Code: Integer;
    /// <summary>True when the verb really ran (no usage banner, exit 0).</summary>
    Ran: Boolean;
  end;

var
  GFx: TC4Fx;
  /// <summary>The runner's two failure-only checks of Sync: any call printed the usage banner (verb unknown) / exited non-zero.</summary>
  GSyncBanner, GSyncNonZero: Boolean;

/// <summary>A fixture file of this area as text.</summary>
function Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4fs1\fixtures\' + pName + '.txt'), TEncoding.ASCII);
end;

/// <summary>Rx match, PowerShell -match (case-insensitive).</summary>
function M(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRx, [roIgnoreCase]);
end;

/// <summary>The runner's TreeHash: every .pas / .dpr under pRoot, path=SHA256 lines.</summary>
function TreeHash(const pRoot: string): string;
begin
  var Files: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pRoot, '*', TSearchOption.soAllDirectories) do
      if SameText(ExtractFileExt(F), '.pas') or SameText(ExtractFileExt(F), '.dpr') then
        Files.Add(F);
    Files.Sort(TComparer<string>.Construct(function(const pA, pB: string): Integer begin Result:= CompareText(pA, pB); end));
    Result:= '';
    for var F: string in Files do
      Result:= Result + F.Substring(pRoot.Length) + '=' + THashSHA2.GetHashStringFromFile(F) + #10;
  finally
    Files.Free;
  end;
end;

/// <summary>The runner's NewManifest: a manifest with one section over src.</summary>
function NewManifest(const pProj, pSection, pDb: string): string;
begin
  Result:= pProj + '\manifest.drag-lint.json';
  GFx.Put(Result, '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
    '  "indexes": { "outDir": "out", "sections": [ { "name": "' + pSection + '", "db": "' + pDb + '", "include": ["src"] } ] }'#10'}');
end;

/// <summary>The runner's Reindex: `index --all --config manifest --only section --jobs 1`.</summary>
procedure Reindex(const pManifest, pSection: string);
begin
  TT3.Go(GFx, ['index', '--all', '--config', GFx.P(pManifest), '--only', pSection, '--jobs', '1']);
end;

/// <summary>The runner's Sync: exceptions-sync on a DB with a config; Ran is False for the usage banner or a non-zero exit.</summary>
function Sync(const pDb, pCfg: string; pApply: Boolean): TSync;
begin
  var R: TDLProcResult:= (if pApply then TT3.Go(GFx, ['exceptions-sync', '--db', TT4fDb.Guard(pDb), '--config', pCfg, '--apply']) else
    TT3.Go(GFx, ['exceptions-sync', '--db', TT4fDb.Guard(pDb), '--config', pCfg]));
  Result.Output:= R.Both;
  Result.Code:= R.ExitCode;
  var Banner: Boolean:= TRegEx.IsMatch(R.Both, '(?m)^Usage:') or R.Both.Contains('drag-lint index <path>');
  GSyncBanner:= GSyncBanner or Banner;
  GSyncNonZero:= GSyncNonZero or ((R.ExitCode <> 0) and not Banner);
  Result.Ran:= (R.ExitCode = 0) and not TRegEx.IsMatch(R.Both, '(?m)^Usage:') and not R.Both.Contains('drag-lint index <path>');
end;

/// <summary>The text between the managed-block markers ('' when absent).</summary>
function BlockOf(const pText: string): string;
begin
  var Mt: TMatch:= TRegEx.Match(pText, '(?s)\{\s*drag-lint:auto BEGIN exceptions\s*\}(.*?)\{\s*drag-lint:auto END exceptions\s*\}');
  Result:= (if Mt.Success then Mt.Groups[1].Value else '');
end;

/// <summary>Distinct sorted capture-1 values of pRx over pText.</summary>
function Names(const pText, pRx: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var Mt: TMatch in TRegEx.Matches(pText, pRx, [roIgnoreCase]) do
      if not L.Contains(Mt.Groups[1].Value) then
        L.Add(Mt.Groups[1].Value);
    L.Sort(TComparer<string>.Construct(function(const pA, pB: string): Integer begin Result:= CompareText(pA, pB); end));
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

/// <summary>True when pList holds pItem.</summary>
function InList(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if S = pItem then
      Exit(True);
end;

/// <summary>Number of names in pA that are not in pB.</summary>
function MissingIn(const pA, pB: TArray<string>): Integer;
begin
  Result:= 0;
  for var S: string in pA do
    if not InList(pB, S) then
      Inc(Result);
end;

/// <summary>Joined names.</summary>
function J(const pNames: TArray<string>): string;
begin
  Result:= string.Join(', ', pNames);
end;

/// <summary>How many files named pName exist under pDir.</summary>
function Copies(const pDir, pName: string): TArray<string>;
begin
  Result:= TDirectory.GetFiles(pDir, pName, TSearchOption.soAllDirectories);
end;

procedure TDLT4fs1ExceptionUnitWriterTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GFx:= TC4Fx.Create('t4fs1-exw');
  GSyncBanner:= False;
  GSyncNonZero:= False;
  try
    var Cwd: string:= GFx.P('cwd');
    TDirectory.CreateDirectory(Cwd);
    GFx.Cwd:= Cwd;
    var RaisesA: string:= Fix('uRaises.pas');
    var DefsA: string:= Fix('uExceptionDefinitions.pas');
    var ProjA: string:= GFx.P('a');
    GFx.Put('a\src\uRaises.pas', RaisesA);
    GFx.Put('a\src\' + DefsName, DefsA);
    var CfgOn: string:= GFx.P('on.json');
    var CfgOff: string:= GFx.P('off.json');
    GFx.Put('on.json', '{ "exceptions": { } }');
    GFx.Put('off.json', '{ }');
    var ManA: string:= NewManifest('a', 'SecA', 'a.sqlite');
    var DbA: string:= GFx.P('a\out\a.sqlite');
    Reindex(ManA, 'SecA');
    var DefsPathA: string:= 'a\src\' + DefsName;
    // ---- control 7: dry run
    var BeforeDry: string:= TreeHash(ProjA);
    var Dry: TSync:= Sync(DbA, CfgOn, False);
    var AfterDry: string:= TreeHash(ProjA);
    FRec.Add('DRY RUN: the verb ran at all', Dry.Ran, 'gates every "nothing changed" assertion below');
    FRec.Add('DRY RUN: changes NOTHING on disk', (BeforeDry = AfterDry) and Dry.Ran, 'without --apply the writer must be inert');
    FRec.Add('DRY RUN: still REPORTS the class it would add', M(Dry.Output, 'EDataChannelNotSetUpProperly'), 'a silent dry run is indistinguishable from a broken one');
    FRec.Add('DRY RUN: names itself a dry run AND says how to make it real', M(Dry.Output, '(?i)dry.run') and M(Dry.Output, '(?i)--apply'), 'matching --apply alone also matches the usage banner');
    // ---- apply
    var Hash0: string:= TreeHash(ProjA);
    Sync(DbA, CfgOn, True);
    var Hash1: string:= TreeHash(ProjA);
    FRec.Add('APPLY: the first run actually changed the tree', Hash0 <> Hash1, 'without this, IDEMPOTENCE below passes with the writer switched off');
    var Block1: string:= BlockOf(GFx.Text(DefsPathA));
    FRec.Add('the managed block is still delimited after the write', Block1 <> '');
    FRec.Add('and it is no longer empty', Block1.Trim <> '', 'the stub started with an EMPTY block');
    FRec.Add('a class was declared for the Data Channel message', M(Block1, 'EDataChannelNotSetUpProperly\s*=\s*class\('));
    FRec.Add('the declaration carries the message in a SAME-LINE // comment', M(Block1, 'EDataChannelNotSetUpProperly\s*=\s*class\([^)]*\);\s*//\s*Data Channel %d is not set up properly'));
    FRec.Add('the block emits its own `type` keyword', M(Block1, '(?m)^\s*type\s*$'), 'a type outside an empty block does not compile');
    FRec.Add('HOSTILE: the } in the message did not end anything', M(Block1, '//.*\}brace\{'), 'a brace comment would have ended at the }');
    FRec.Add('HOSTILE: doubled quotes are unescaped exactly once', M(Block1, '//.*''quoted'''));
    FRec.Add('HOSTILE: its declaration is still one legal line', M(Block1, '(?m)^\s*E[A-Za-z0-9]+\s*=\s*class\([^)]*\);\s*//.*\}brace\{'));
    FRec.Add('WHITESPACE: the padded message is stored trimmed', M(Block1, '(?m)^  EPaddedMessageNeedsTrimming = class\([^)]*\); // Padded message needs trimming\r?$'),
      'written verbatim, it would not survive its own read-back');
    var Lookup: TArray<string>:= Names(Block1, '(?m)^\s*(E[A-Za-z0-9]*Lookup[A-Za-z0-9]*)\s*=\s*class\(');
    FRec.Add('COLLAPSE: %s and %d variants share ONE class', Length(Lookup) = 1, 'got: ' + J(Lookup));
    var S2: TSync:= Sync(DbA, CfgOn, True);
    var Hash2: string:= TreeHash(ProjA);
    FRec.Add('IDEMPOTENCE: a second --apply changes NO file at all', (Hash1 = Hash2) and S2.Ran and (Hash0 <> Hash1), 'KILL CONDITION');
    FRec.Add('IDEMPOTENCE: and it says it added nothing', M(S2.Output, '(?i)\b0 new\b|no new class|unchanged|already up to date'), 'second run said: ' + S2.Output.Trim);
    // ---- control 3: append, never renumber
    var Before3: TArray<string>:= Names(Block1, '(?m)^\s*(EOrderLineQuantityMustExceedZero\d*)\s*=\s*class\(');
    FRec.Add('two different messages sharing a base got a numeric suffix', Length(Before3) = 2, 'got: ' + J(Before3));
    var Appended: string:= GFx.Text('a\src\uRaises.pas').Replace('procedure OrderThisItem',
      'procedure OrderOneMore;'#13#10'begin'#13#10'  raise Exception.Create(''An order line quantity must exceed zero for one more'');'#13#10'end;'#13#10'procedure OrderThisItem');
    GFx.Put('a\src\uRaises.pas', Appended);
    Reindex(ManA, 'SecA');
    Sync(DbA, CfgOn, True);
    var Block3: string:= BlockOf(GFx.Text(DefsPathA));
    var After3: TArray<string>:= Names(Block3, '(?m)^\s*(EOrderLineQuantityMustExceedZero\d*)\s*=\s*class\(');
    FRec.Add('APPEND: the earlier-sorting message became a THIRD class', Length(After3) = 3, 'got: ' + J(After3));  // dl:ok magic-literal@30f3 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    FRec.Add('APPEND: the two existing names are untouched', (Length(Before3) = 2) and (Length(After3) = 3) and (MissingIn(Before3, After3) = 0),  // dl:ok magic-literal@1d13 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
      'before: ' + J(Before3) + ' | after: ' + J(After3));
    // ---- control 4: rename survives
    GFx.Put(DefsPathA, GFx.Text(DefsPathA).Replace('EDataChannelNotSetUpProperly', 'EChannelBad'));
    Reindex(ManA, 'SecA');
    Sync(DbA, CfgOn, True);
    var Block4: string:= BlockOf(GFx.Text(DefsPathA));
    FRec.Add('RENAME: the hand-chosen name is still there', M(Block4, 'EChannelBad\s*=\s*class\('));
    FRec.Add('RENAME: no duplicate class was appended for the same message', M(Block4, 'EChannelBad\s*=\s*class\(') and not M(Block4, 'EDataChannelNotSetUpProperly'),
      'the key is the comment, so renaming the class must not orphan the message');
    var ChanCount: Integer:= TRegEx.Matches(Block4, '//\s*Data Channel %d is not set up properly').Count;
    FRec.Add('RENAME: the message appears exactly ONCE in the block', ChanCount = 1, 'occurrences: ' + IntToStr(ChanCount));
    // ---- controls 6,8: the call-site rewrite
    { 2.4 DLAUTOFIX24: raise-bare-exception is a suggestion-tier fix -- a batch --apply never writes it, one site at a time
      (--fix-line L --fix-rule raise-bare-exception --apply) does (docs\wiki\autofix-tiers.md). So the sites are fixed one by one,
      the first remaining raise Exception.Create(' each round (a uses edit moves the lines below it), until none is left. }
    var Fix6: string:= '';
    while True do
    begin
      var Site: TMatch:= TRegEx.Match(GFx.Text('a\src\uRaises.pas'), 'raise\s+Exception\.Create\(''');
      if not Site.Success then
        Break;
      var SiteLine: Integer:= TRegEx.Matches(Copy(GFx.Text('a\src\uRaises.pas'), 1, Site.Index - 1), #10).Count + 1;
      Fix6:= Fix6 + TT3.Go(GFx, ['lint', GFx.P('a\src\uRaises.pas'), '--db', TT4fDb.Guard(DbA), '--config', CfgOn, '--fix', '--fix-line', IntToStr(SiteLine),
        '--fix-rule', 'raise-bare-exception', '--apply', '--no-compile-gate']).Both;
      if TRegEx.Match(GFx.Text('a\src\uRaises.pas'), 'raise\s+Exception\.Create\(''').Index = Site.Index then
        Break;  { no progress: the site was not rewritten, the checks below say so }
    end;
    var Src6: string:= GFx.Text('a\src\uRaises.pas');
    FRec.Add('REWRITE: lint --fix --apply was not refused by the compile gate', not TRegEx.IsMatch(Fix6, 'REFUSED \('));
    FRec.Add('REWRITE: the renamed class is what the raise site now names', M(Src6, 'raise\s+EChannelBad\.Create\('), 'the rewrite must read the map from the UNIT, not re-derive a name');
    FRec.Add('REWRITE: the message argument is untouched', M(Src6, 'raise\s+EChannelBad\.Create\(''Data Channel %d is not set up properly''\)'));
    FRec.Add('REWRITE: uses gained the exceptions unit', M(Src6, '(?m)^\s*uses\b[^;]*uExceptionDefinitions'), 'uses clause did not gain it');
    FRec.Add('REWRITE: no bare Exception.Create with a literal survives', not M(Src6, 'raise\s+Exception\.Create\('''));
    FRec.Add('SKIP: the no-literal raise is NOT rewritten', M(Src6, 'raise\s+Exception\.Create\(M\)'), 'no literal means no name');
    var DeclCount: Integer:= TRegEx.Matches(Block4, '(?m)^\s*E[A-Za-z0-9]+\s*=\s*class\(').Count;
    FRec.Add('SKIP: the unit holds exactly 7 classes -- one per distinct literal', DeclCount = 7, 'declared: ' + IntToStr(DeclCount));  // dl:ok magic-literal@3ab5 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    var LintOut: string:= TT3.Go(GFx, ['lint-all', '--db', TT4fDb.Guard(DbA), '--config', CfgOn, '--quiet']).Both;
    FRec.Add('SKIP: it still produces a raise-bare-exception finding', M(LintOut, 'uRaises\.pas:\d+:.*raise-bare-exception'), 'skipped by the NAMER, not by the RULE');
    // ---- control 1: creation
    GFx.Put('b\src\uRaises.pas', RaisesA);
    var ManB: string:= NewManifest('b', 'SecB', 'b.sqlite');
    var DbB: string:= GFx.P('b\out\b.sqlite');
    Reindex(ManB, 'SecB');
    var SB: TSync:= Sync(DbB, CfgOn, True);
    var MadeB: TArray<string>:= Copies(GFx.P('b'), DefsName);
    FRec.Add('CREATION: the unit was created', Length(MadeB) = 1, 'found ' + IntToStr(Length(MadeB)) + ' copies');
    FRec.Add('CREATION: the console SAYS it created a file', M(SB.Output, '(?i)creat'), 'a silently created unit in an unexpected folder costs a day');
    var BlockB: string:= '';
    var TextB: string:= '';
    if Length(MadeB) = 1 then
    begin
      TextB:= TFile.ReadAllText(MadeB[0], TEncoding.ASCII);
      BlockB:= BlockOf(TextB);
    end;
    FRec.Add('CREATION: the new unit carries a delimited managed block', (Length(MadeB) = 1) and (BlockB <> ''));
    FRec.Add('CREATION: with the derived class and its message', (Length(MadeB) = 1) and M(BlockB, 'EDataChannelNotSetUpProperly\s*=\s*class\([^)]*\);\s*//\s*Data Channel'));
    FRec.Add('CREATION: and the unit name matches the configured default', (Length(MadeB) = 1) and M(TextB, '(?m)^\s*unit\s+uExceptionDefinitions\s*;'));
    // ---- control 11: generated unit lint-clean (after a reindex)
    Reindex(ManB, 'SecB');
    var GenLint: string:= (if Length(MadeB) >= 1 then TT3.Go(GFx, ['lint', MadeB[0], '--db', TT4fDb.Guard(DbB)]).Both else '');
    FRec.Add('GENERATED: the unit parses -- no parser-error, no syntax-error', (Length(MadeB) >= 1) and not M(GenLint, 'parser-error|syntax-error'));
    FRec.Add('GENERATED: and it is lint-clean', (Length(MadeB) >= 1) and M(GenLint, '(?m)^0 finding\(s\)'), 'lint said: ' + GenLint.Trim);
    // ---- control 13: configured root in another unit
    GFx.Put('d\src\uRaises.pas', RaisesA);
    GFx.Put('d\src\uBase.pas', Fix('uBase.pas'));
    GFx.Put('d\src\' + DefsName, DefsA);
    var CfgRoot: string:= GFx.P('root.json');
    GFx.Put('root.json', '{ "exceptions": { "root": "EMicroniteError" } }');
    var ManD: string:= NewManifest('d', 'SecD', 'd.sqlite');
    var DbD: string:= GFx.P('d\out\d.sqlite');
    Reindex(ManD, 'SecD');
    Sync(DbD, CfgRoot, True);
    var DefsD: string:= GFx.Text('d\src\' + DefsName);
    FRec.Add('ROOT: the generated classes descend from the configured root', M(DefsD, 'E[A-Za-z0-9]+\s*=\s*class\(EMicroniteError\);'), 'without this the "root" config key does nothing');
    FRec.Add('ROOT: the exceptions unit now USES the unit declaring the root', M(DefsD, '(?s)interface.*?\buses\b[^;]*\buBase\b[^;]*;'));
    var HD1: string:= TreeHash(GFx.P('d'));
    var SD2: TSync:= Sync(DbD, CfgRoot, True);
    var DefsD2: string:= GFx.Text('d\src\' + DefsName);
    var UBaseCount: Integer:= TRegEx.Matches(DefsD2, '(?m)^\s*uBase\s*,').Count;
    FRec.Add('ROOT: a second run does not add uBase twice', (UBaseCount <= 1) and (HD1 = TreeHash(GFx.P('d'))) and SD2.Ran, 'uBase entries: ' + IntToStr(UBaseCount));
    // ---- control 14: --json
    var JOn: TDLProcResult:= TT3.Go(GFx, ['exceptions-sync', '--db', TT4fDb.Guard(DbA), '--config', CfgOn, '--json']);
    var JOff: TDLProcResult:= TT3.Go(GFx, ['exceptions-sync', '--db', TT4fDb.Guard(DbA), '--config', CfgOff, '--json']);
    var Parsed: TJSONValue:= TJSONObject.ParseJSONValue(JOn.StdOut);
    var OffParsed: TJSONValue:= TJSONObject.ParseJSONValue(JOff.StdOut);
    try
      FRec.Add('JSON: stdout parses as one document', Parsed <> nil, 'stdout began: ' + Copy(JOn.StdOut, 1, 80));  // dl:ok large-magic-number@650e, magic-literal@650e -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
      FRec.Add('JSON: no prose leaked onto stdout', not M(JOn.StdOut, '(?m)^exceptions-sync:'), 'a status line beside the document is what makes it unparseable');
      FRec.Add('JSON: the prose went to stderr instead', M(JOn.StdErr, 'exceptions-sync:'));
      if Parsed <> nil then
      begin
        var Sum: Integer:= StrToIntDef(TT4s1.Str(Parsed, 'covered'), 0) + StrToIntDef(TT4s1.Str(Parsed, 'duplicate'), 0) + StrToIntDef(TT4s1.Str(Parsed, 'skipped'), 0);
        var Added: TJSONValue:= Parsed.FindValue('added');
        if Added is TJSONArray then
          Sum:= Sum + TJSONArray(Added).Count;
        FRec.Add('JSON: covered + duplicate + skipped + added == sites', Sum = StrToIntDef(TT4s1.Str(Parsed, 'sites'), -1), IntToStr(Sum) + ' vs sites=' + TT4s1.Str(Parsed, 'sites'));
        FRec.Add('JSON: it names the unit it would write', M(TT4s1.Str(Parsed, 'unit'), 'uExceptionDefinitions\.pas$'), 'unit=' + TT4s1.Str(Parsed, 'unit'));
        FRec.Add('JSON: a dry run reports applied=false', SameText(TT4s1.Str(Parsed, 'applied'), 'false'), 'without --apply nothing was written');
      end;
      FRec.Add('JSON: UNCONFIGURED still emits a DOCUMENT, not prose', (OffParsed <> nil) and SameText(TT4s1.Str(OffParsed, 'configured'), 'false'));
    finally
      OffParsed.Free;
      Parsed.Free;
    end;
    // ---- control 9: unconfigured is free
    GFx.Put('c\src\uRaises.pas', RaisesA);
    var ManC: string:= NewManifest('c', 'SecC', 'c.sqlite');
    var DbC: string:= GFx.P('c\out\c.sqlite');
    Reindex(ManC, 'SecC');
    var BeforeC: string:= TreeHash(GFx.P('c'));
    var SC: TSync:= Sync(DbC, CfgOff, True);
    var AfterC: string:= TreeHash(GFx.P('c'));
    FRec.Add('UNCONFIGURED: --apply with no exceptions block writes nothing', (BeforeC = AfterC) and SC.Ran, 'an absent block is the off switch and must stay free');
    FRec.Add('UNCONFIGURED: no unit is created', (Length(Copies(GFx.P('c'), DefsName)) = 0) and SC.Ran);
    FRec.Add('UNCONFIGURED: it says why it did nothing', M(SC.Output, '(?i)exceptions'), 'silence here reads exactly like a crash');
    // the runner's Sync fails these two only when they break; the twin asserts them over every Sync call, so each is a check that ran
    FRec.Add('exceptions-sync is a real verb', not GSyncBanner, 'the CLI printed its usage banner -- the verb is unknown, so every control is vacuous');
    FRec.Add('exceptions-sync exited 0', not GSyncNonZero, 'a Sync call exited non-zero');
  finally
    FreeAndNil(GFx);
  end;
end;

procedure TDLT4fs1ExceptionUnitWriterTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1ExceptionUnitWriterTest.T1ExcWriterCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExcWriterCheck', ['DRY RUN: the verb ran at all', 'DRY RUN: changes NOTHING on disk', 'DRY RUN: still REPORTS the class it would add',
    'DRY RUN: names itself a dry run AND says how to make it real', 'APPLY: the first run actually changed the tree', 'the managed block is still delimited after the write',
    'and it is no longer empty', 'a class was declared for the Data Channel message', 'the declaration carries the message in a SAME-LINE // comment',
    'the block emits its own `type` keyword', 'HOSTILE: the } in the message did not end anything', 'HOSTILE: doubled quotes are unescaped exactly once',
    'HOSTILE: its declaration is still one legal line', 'WHITESPACE: the padded message is stored trimmed', 'COLLAPSE: %s and %d variants share ONE class',
    'IDEMPOTENCE: a second --apply changes NO file at all', 'IDEMPOTENCE: and it says it added nothing', 'two different messages sharing a base got a numeric suffix',
    'APPEND: the earlier-sorting message became a THIRD class', 'APPEND: the two existing names are untouched', 'RENAME: the hand-chosen name is still there',
    'RENAME: no duplicate class was appended for the same message', 'RENAME: the message appears exactly ONCE in the block',
    'REWRITE: lint --fix --apply was not refused by the compile gate', 'REWRITE: the renamed class is what the raise site now names',
    'REWRITE: the message argument is untouched', 'REWRITE: uses gained the exceptions unit', 'REWRITE: no bare Exception.Create with a literal survives',
    'SKIP: the no-literal raise is NOT rewritten', 'SKIP: the unit holds exactly 7 classes -- one per distinct literal', 'SKIP: it still produces a raise-bare-exception finding',
    'CREATION: the unit was created', 'CREATION: the console SAYS it created a file', 'CREATION: the new unit carries a delimited managed block',
    'CREATION: with the derived class and its message', 'CREATION: and the unit name matches the configured default',
    'GENERATED: the unit parses -- no parser-error, no syntax-error', 'GENERATED: and it is lint-clean',
    'ROOT: the generated classes descend from the configured root', 'ROOT: the exceptions unit now USES the unit declaring the root', 'ROOT: a second run does not add uBase twice',
    'JSON: stdout parses as one document', 'JSON: no prose leaked onto stdout', 'JSON: the prose went to stderr instead', 'JSON: covered + duplicate + skipped + added == sites',
    'JSON: it names the unit it would write', 'JSON: a dry run reports applied=false', 'JSON: UNCONFIGURED still emits a DOCUMENT, not prose',
    'UNCONFIGURED: --apply with no exceptions block writes nothing', 'UNCONFIGURED: no unit is created', 'UNCONFIGURED: it says why it did nothing',
    'exceptions-sync is a real verb', 'exceptions-sync exited 0']);
  TDUnitX.RegisterTestFixture(TDLT4fs1ExceptionUnitWriterTest);

end.
