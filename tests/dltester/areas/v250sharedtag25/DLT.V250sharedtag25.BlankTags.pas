unit DLT.V250sharedtag25.BlankTags;

/// <summary>2.5 SHAREDTAG25: TSharedScope.ResolvePath skipped a manifest sibling whose project tag equalled the own
/// one, so two folder-built indexes (both tags BLANK) were taken for "another DB of this project" and a shared-scope
/// rule (unused-public-symbol here) never saw the other project. Two indexes are the same project only when both tags
/// are set and equal, or when they are the same DB. This area pins: two blank-tag folder indexes are two projects,
/// the same DB twice is one project, two DBs with the same SET tag are one project.</summary>
/// <remarks>Fixture: shared\Shared.pas (UsedInP2 is called only by P2; DeadEverywhere by nobody). Manifest blank.json:
/// folder sections F1 (P1 + shared) and F2 (P2 + shared), tags blank. Manifest dup.json: F1 and F1c, a byte copy of
/// F1.sqlite. Manifest tag.json: closure sections TA (P1\P1.dproj) and TB (other\P1.dproj, which compiles P2Main
/// too), both tagged P1. Lint of the first section with --rule unused-public-symbol --json. Controls: DeadEverywhere
/// stays reported in every case; the dup and tag rows keep UsedInP2 reported (no other project). Category
/// v250sharedtag25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Blank project tag versus shared-scope sibling resolution.</summary>
  [TestFixture]
  [Category('v250sharedtag25')]
  TDLTV250sharedtag25BlankTagsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, indexes the sections and lints under the three manifests.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250sharedtag25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4cs2.Common;

const
  RULE_UP = 'unused-public-symbol';
  CRLF = #13#10;

  IDS: array[0..9] of string = ('indexed_all', 'tags_as_expected', 'json_parsed', 'blank_pair_other_project_seen',
    'blank_pair_dead_reported', 'blank_pair_dead_names_sibling', 'dup_db_one_project', 'dup_db_dead_reported',
    'same_tag_one_project', 'same_tag_dead_reported');

/// <summary>Joins pLines with CRLF (fixture sources are 7-bit ASCII, CRLF).</summary>
function Src(const pLines: array of string): string;
begin
  Result:= string.Join(CRLF, pLines) + CRLF;
end;

/// <summary>pPath with every backslash doubled, for a JSON string literal.</summary>
function Js(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '\\');
end;

/// <summary>The messages of the unused-public-symbol rows of a lint --json document (a bare array); pOk False when it does not parse.</summary>
function ParseMessages(const pJson: string; out pOk: Boolean): TArray<string>;
begin
  Result:= nil;
  pOk:= False;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  if not Assigned(V) then Exit;
  try
    if V is TJSONArray then
    begin
      pOk:= True;
      for var E: TJSONValue in TJSONArray(V) do
        if (E is TJSONObject) and SameStr(TJSONObject(E).GetValue<string>('rule', ''), RULE_UP) then
          Result:= Result + [TJSONObject(E).GetValue<string>('message', '')];
    end;
  finally
    V.Free;
  end;
end;

/// <summary>The message naming routine pName, or '' when no row names it.</summary>
function MessageOf(const pMsgs: TArray<string>; const pName: string): string;
begin
  Result:= '';
  for var M: string in pMsgs do
    if M.Contains(' ' + pName + ' ') then
      Exit(M);
end;

/// <summary>The index DB of section pSec: folder sections land in the manifest outDir, a one-project closure section beside its project.</summary>
function DbOf(pFx: TC4Fx; const pSec: string): string;
begin
  case IndexText(pSec, ['TA', 'TB']) of
    0: Result:= pFx.P('P1\_D-RAG\P1.sqlite');
    1: Result:= pFx.P('other\_D-RAG\P1.sqlite');
  else Result:= pFx.P('db\' + pSec + '.sqlite');
  end;
end;

/// <summary>Writes a manifest pName with one section per entry of pSections, each (name, include list).</summary>
procedure PutManifest(pFx: TC4Fx; const pName: string; const pSections: array of string);
begin
  var Lines: TArray<string>:= ['{', '  "isolated": true,', '  "indexes": {', '    "outDir": "' + Js(pFx.P('db')) + '",',
    '    "sections": ['];
  for var I: Integer:= 0 to High(pSections) do
    Lines:= Lines + ['      ' + pSections[I] + (if I < High(pSections) then ',' else '')];
  pFx.Put(pName, Src(Lines + ['    ]', '  }', '}']));
end;

/// <summary>A consumer program pName that names the shared unit and its own unit (plus pExtra when given).</summary>
function ProgSrc(const pName, pExtra: string): string;
begin
  Result:= Src(['program ' + pName + ';', '', 'uses', '  Shared in ''..\shared\Shared.pas'',', pExtra +
    '  ' + pName + 'Main in ''' + pName + 'Main.pas'';', '', 'begin', 'end.']);
end;

/// <summary>The .dproj of program pName.</summary>
function ProjSrc(const pName: string): string;
begin
  Result:= Src(['<Project><PropertyGroup><ProjectVersion>18.8</ProjectVersion><MainSource>' + pName +
    '.dpr</MainSource></PropertyGroup></Project>']);
end;

procedure TDLTV250sharedtag25BlankTagsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250sharedtag25');
  try
    Fx.Put('shared\Shared.pas', Src(['unit Shared;', '', 'interface', '', 'procedure UsedInP2;', 'procedure DeadEverywhere;',
      '', 'implementation', '', 'procedure UsedInP2;', 'begin', 'end;', '', 'procedure DeadEverywhere;', 'begin',
      'end;', '', 'end.']));
    Fx.Put('P1\P1Main.pas', Src(['unit P1Main;', '', 'interface', '', 'procedure RunOne;', '', 'implementation', '',
      'uses Shared;', '', 'procedure RunOne;', 'begin', 'end;', '', 'end.']));
    Fx.Put('P2\P2Main.pas', Src(['unit P2Main;', '', 'interface', '', 'procedure RunTwo;', '', 'implementation', '',
      'uses Shared;', '', 'procedure RunTwo;', 'begin', '  UsedInP2;', 'end;', '', 'end.']));
    { Own.pas lives in P1's folder: a closure index of P1 reports its unused routines; other\OtherMain calls UsedByOther }
    Fx.Put('P1\Own.pas', Src(['unit Own;', '', 'interface', '', 'procedure UsedByOther;', 'procedure DeadOwn;', '', 'implementation', '', 'procedure UsedByOther;', 'begin', 'end;', '', 'procedure DeadOwn;', 'begin', 'end;', '', 'end.']));
    Fx.Put('other\OtherMain.pas', Src(['unit OtherMain;', '', 'interface', '', 'procedure RunOther;', '', 'implementation', '', 'uses Own;', '', 'procedure RunOther;', 'begin', '  UsedByOther;', 'end;', '', 'end.']));
    Fx.Put('P1\P1.dpr', ProgSrc('P1', '  Own in ''Own.pas'',' + CRLF));
    Fx.Put('P1\P1.dproj', ProjSrc('P1'));
    Fx.Put('P2\P2.dpr', ProgSrc('P2', ''));
    Fx.Put('P2\P2.dproj', ProjSrc('P2'));
    { other\P1.dproj has the SAME base name (so the same project tag) but compiles P2Main too }
    Fx.Put('other\P1.dpr', Src(['program P1;', '', 'uses', '  Shared in ''..\shared\Shared.pas'',',
      '  P2Main in ''..\P2\P2Main.pas'',', '  Own in ''..\P1\Own.pas'',', '  OtherMain in ''OtherMain.pas'';', '', 'begin', 'end.']));
    Fx.Put('other\P1.dproj', ProjSrc('P1'));
    var F1: string:= '{ "name": "F1", "include": ["' + Js(Fx.P('P1')) + '", "' + Js(Fx.P('shared')) + '"] }';
    var F2: string:= '{ "name": "F2", "include": ["' + Js(Fx.P('P2')) + '", "' + Js(Fx.P('shared')) + '"] }';
    var F1c: string:= '{ "name": "F1c", "include": ["' + Js(Fx.P('P1')) + '", "' + Js(Fx.P('shared')) + '"] }';
    var TA: string:= '{ "name": "TA", "include": ["' + Js(Fx.P('P1\P1.dproj')) + '"] }';
    var TB: string:= '{ "name": "TB", "include": ["' + Js(Fx.P('other\P1.dproj')) + '"] }';
    PutManifest(Fx, 'blank.json', [F1, F2]);
    PutManifest(Fx, 'dup.json', [F1, F1c]);
    PutManifest(Fx, 'tag.json', [TA, TB]);
    var Ok: Boolean:= True;
    var Log: TArray<string>:= nil;
    for var Sec: string in ['F1', 'F2', 'TA', 'TB'] do
    begin
      var R: TDLProcResult:= TT3.Go(Fx, ['index', '--all', '--only', Sec, '--config', Fx.P('blank.json')]);
      if Sec.StartsWith('T') then R:= TT3.Go(Fx, ['index', '--all', '--only', Sec, '--config', Fx.P('tag.json')]);
      Ok:= Ok and (R.ExitCode = 0) and TFile.Exists(DbOf(Fx, Sec));
      Log:= Log + [R.StdOut + R.StdErr];
    end;
    { F1c: a byte copy of F1 (the same DB listed twice by the manifest) }
    TFile.Copy(Fx.P('db\F1.sqlite'), Fx.P('db\F1c.sqlite'), True);
    FRec.Add('indexed_all', Ok and TFile.Exists(Fx.P('db\F1c.sqlite')), string.Join(' ', Log));
    FRec.Add('tags_as_expected', (T4TagOf(Fx, Fx.P('db\F1.sqlite')) = '') and (T4TagOf(Fx, Fx.P('db\F2.sqlite')) = '') and
      ContainsText(T4TagOf(Fx, DbOf(Fx, 'TA')), 'P1') and ContainsText(T4TagOf(Fx, DbOf(Fx, 'TB')), 'P1'),
      '[' + T4TagOf(Fx, Fx.P('db\F1.sqlite')) + '][' + T4TagOf(Fx, DbOf(Fx, 'TA')) + ']');

    var OkB, OkD, OkT: Boolean;
    var Blank: TArray<string>:= ParseMessages(TT3.Go(Fx, ['lint-all', '--db', Fx.P('db\F1.sqlite'), '--config',
      Fx.P('blank.json'), '--rule', RULE_UP, '--json']).StdOut, OkB);
    var Dup: TArray<string>:= ParseMessages(TT3.Go(Fx, ['lint-all', '--db', Fx.P('db\F1.sqlite'), '--config',
      Fx.P('dup.json'), '--rule', RULE_UP, '--json']).StdOut, OkD);
    var Tag: TArray<string>:= ParseMessages(TT3.Go(Fx, ['lint-all', '--db', DbOf(Fx, 'TA'), '--config',
      Fx.P('tag.json'), '--rule', RULE_UP, '--json']).StdOut, OkT);
    FRec.Add('json_parsed', OkB and OkD and OkT, Format('blank=%d dup=%d tag=%d', [Length(Blank), Length(Dup), Length(Tag)]));
    FRec.Add('blank_pair_other_project_seen', OkB and (MessageOf(Blank, 'UsedInP2') = ''), MessageOf(Blank, 'UsedInP2'));
    FRec.Add('blank_pair_dead_reported', MessageOf(Blank, 'DeadEverywhere') <> '', string.Join(' | ', Blank));
    FRec.Add('blank_pair_dead_names_sibling', ContainsText(MessageOf(Blank, 'DeadEverywhere'), 'F2'),
      MessageOf(Blank, 'DeadEverywhere'));
    FRec.Add('dup_db_one_project', OkD and (MessageOf(Dup, 'UsedInP2') <> ''), string.Join(' | ', Dup));
    FRec.Add('dup_db_dead_reported', MessageOf(Dup, 'DeadEverywhere') <> '', string.Join(' | ', Dup));
    FRec.Add('same_tag_one_project', OkT and (MessageOf(Tag, 'UsedByOther') <> ''), string.Join(' | ', Tag));
    FRec.Add('same_tag_dead_reported', MessageOf(Tag, 'DeadOwn') <> '', string.Join(' | ', Tag));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250sharedtag25BlankTagsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250sharedtag25BlankTagsTest.V250sharedtag25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250sharedtag25Check', IDS);
  TDUnitX.RegisterTestFixture(TDLTV250sharedtag25BlankTagsTest);

end.
