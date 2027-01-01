program LookupSourceTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.62 lane LOOKUP-RES -- console tests for DRagLint.FieldRepo.LookupSource: the lookup source resolver
  (spec docs\superpowers\specs\2026-12-01-fieldrepo-lookup-source-design.md sections 2-4 and 6.1; contract
  docs\superpowers\specs\2026-12-01-contracts-162.md section 2). The index is a FAKE ILookupFacts, so the search,
  the DFM test, the code proof, the ranking and the review are tested without an index; the DFMs are written to a
  temp folder per case (fixture names of spec section 9).

  Soundness rule 2: every negative case (filtered in code, SQL in code, escapes, event filter) has its positive
  control (the same form without that mention resolves PROVED); the accepted case has its control (no marker ->
  warning). Rule 3: the 1.60 blocked fixture (two datasets of one form) is now RANKED with "2 equal candidates".

  Output: one PASS / FAIL line per check, then "SUMMARY pass=N fail=M". Exit code 0 only when fail=0. }

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DRagLint.Core.DelphiName in '..\..\src\core\DRagLint.Core.DelphiName.pas',
  DRagLint.Core.NameRegEx in '..\..\src\core\DRagLint.Core.NameRegEx.pas',
  DRagLint.FieldRepo.OrmNames in '..\..\src\sql\DRagLint.FieldRepo.OrmNames.pas',
  DRagLint.FieldRepo.LookupTier in '..\..\src\sql\DRagLint.FieldRepo.LookupTier.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Sql.WideBind in '..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.FieldRepo.LookupFacts in '..\..\src\sql\DRagLint.FieldRepo.LookupFacts.pas',
  DRagLint.FieldRepo.LookupSource in '..\..\src\sql\DRagLint.FieldRepo.LookupSource.pas',
  DRagLint.Analysis.V163Facts in '..\..\src\analysis\DRagLint.Analysis.V163Facts.pas',
  DRagLint.Core.ControlChannel in '..\..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.Interfaces in '..\..\src\core\DRagLint.Core.Interfaces.pas',
  DRagLint.Core.JsonFile in '..\..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.Model in '..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.OutputEncoding in '..\..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.Versions in '..\..\src\core\DRagLint.Core.Versions.pas',
  DRagLint.Lint.Compliance in '..\..\src\lint\DRagLint.Lint.Compliance.pas',
  DRagLint.Lint.MarkerHash in '..\..\src\lint\DRagLint.Lint.MarkerHash.pas',
  DRagLint.Lint.ReviewMarker in '..\..\src\lint\DRagLint.Lint.ReviewMarker.pas',
  DRagLint.Analysis.Cfg in '..\..\src\analysis\DRagLint.Analysis.Cfg.pas',
  DRagLint.Lint.BodyShape in '..\..\src\lint\DRagLint.Lint.BodyShape.pas',
  DRagLint.Lint.RuleCatalog in '..\..\src\lint\DRagLint.Lint.RuleCatalog.pas',
  DRagLint.Parser.DFM in '..\..\src\parser\DRagLint.Parser.DFM.pas',
  DRagLint.Parser.DfmNav in '..\..\src\parser\DRagLint.Parser.DfmNav.pas',
  DRagLint.Parser.DFMProps in '..\..\src\parser\DRagLint.Parser.DFMProps.pas',
  DRagLint.Parser.TreeErrors in '..\..\src\parser\DRagLint.Parser.TreeErrors.pas',
  DRagLint.Preprocess.Types in '..\..\src\preprocess\DRagLint.Preprocess.Types.pas',
  DRagLint.Project.OwnRoots in '..\..\src\project\DRagLint.Project.OwnRoots.pas',
  DRagLint.Project.Settings in '..\..\src\project\DRagLint.Project.Settings.pas',
  DRagLint.FieldRepo.CaptionRule in '..\..\src\sql\DRagLint.FieldRepo.CaptionRule.pas',
  DRagLint.FieldRepo.CaptionSources in '..\..\src\sql\DRagLint.FieldRepo.CaptionSources.pas',
  DRagLint.FieldRepo.DfmRead in '..\..\src\sql\DRagLint.FieldRepo.DfmRead.pas',
  DRagLint.FieldRepo.DfmReadInherit in '..\..\src\sql\DRagLint.FieldRepo.DfmReadInherit.pas',
  DRagLint.FieldRepo.DfmReadSql in '..\..\src\sql\DRagLint.FieldRepo.DfmReadSql.pas',
  DRagLint.FieldRepo.DfmWrite in '..\..\src\sql\DRagLint.FieldRepo.DfmWrite.pas',
  DRagLint.FieldRepo.DomainBind in '..\..\src\sql\DRagLint.FieldRepo.DomainBind.pas',
  DRagLint.FieldRepo.FbTypes in '..\..\src\sql\DRagLint.FieldRepo.FbTypes.pas',
  DRagLint.FieldRepo.CalcPlace in '..\..\src\sql\DRagLint.FieldRepo.CalcPlace.pas',
  DRagLint.FieldRepo.HandlersRegions in '..\..\src\sql\DRagLint.FieldRepo.HandlersRegions.pas',
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.OrmBase in '..\..\src\sql\DRagLint.FieldRepo.OrmBase.pas',
  DRagLint.FieldRepo.OrmGen in '..\..\src\sql\DRagLint.FieldRepo.OrmGen.pas',
  DRagLint.FieldRepo.OrmHeaders in '..\..\src\sql\DRagLint.FieldRepo.OrmHeaders.pas',
  DRagLint.FieldRepo.OrmLegacyForm in '..\..\src\sql\DRagLint.FieldRepo.OrmLegacyForm.pas',
  DRagLint.FieldRepo.OrmPublicBase in '..\..\src\sql\DRagLint.FieldRepo.OrmPublicBase.pas',
  DRagLint.FieldRepo.OrmStreamForm in '..\..\src\sql\DRagLint.FieldRepo.OrmStreamForm.pas',
  DRagLint.FieldRepo.OrmBlocks in '..\..\src\sql\DRagLint.FieldRepo.OrmBlocks.pas',
  DRagLint.FieldRepo.OrmFile in '..\..\src\sql\DRagLint.FieldRepo.OrmFile.pas',
  DRagLint.FieldRepo.OrmStorage in '..\..\src\sql\DRagLint.FieldRepo.OrmStorage.pas',
  DRagLint.FieldRepo.OrmListService in '..\..\src\sql\DRagLint.FieldRepo.OrmListService.pas',
  DRagLint.FieldRepo.FieldMarks in '..\..\src\sql\DRagLint.FieldRepo.FieldMarks.pas',
  DRagLint.FieldRepo.OrmSensitive in '..\..\src\sql\DRagLint.FieldRepo.OrmSensitive.pas',
  DRagLint.FieldRepo.OrmNewKey in '..\..\src\sql\DRagLint.FieldRepo.OrmNewKey.pas',
  DRagLint.FieldRepo.OrmUnitSet in '..\..\src\sql\DRagLint.FieldRepo.OrmUnitSet.pas',
  DRagLint.FieldRepo.OrmUses in '..\..\src\sql\DRagLint.FieldRepo.OrmUses.pas',
  DRagLint.FieldRepo.Schema in '..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.Storage.FileMembership in '..\..\src\storage\DRagLint.Storage.FileMembership.pas',
  DRagLint.Storage.IndexAge in '..\..\src\storage\DRagLint.Storage.IndexAge.pas',
  DRagLint.Storage.Schema in '..\..\src\storage\DRagLint.Storage.Schema.pas',
  TreeSitter in '..\..\third_party\delphi-tree-sitter\TreeSitter.pas',
  TreeSitterLib in '..\..\third_party\delphi-tree-sitter\TreeSitterLib.pas',
  DRagLint.Lint.TargetCompiler in '..\..\src\lint\DRagLint.Lint.TargetCompiler.pas',
  DRagLint.V280.CompilerNeeds in '..\..\src\lint\v280\DRagLint.V280.CompilerNeeds.pas',
  DRagLint.Charts.Diff in '..\..\src\charts\DRagLint.Charts.Diff.pas',
  DRagLint.Core.BackupFile in '..\..\src\core\DRagLint.Core.BackupFile.pas',
  DRagLint.Refactor.TextEdit in '..\..\src\refactor\DRagLint.Refactor.TextEdit.pas',
  DRagLint.Project.LegacyOptions in '..\..\src\project\DRagLint.Project.LegacyOptions.pas',
  DRagLint.Index.NonUnit in '..\..\src\index\DRagLint.Index.NonUnit.pas',
  DRagLint.Core.ThreadEnd in '..\..\src\core\DRagLint.Core.ThreadEnd.pas',
  DRagLint.FieldRepo.OrmFieldLabels in '..\..\src\sql\DRagLint.FieldRepo.OrmFieldLabels.pas',
  DRagLint.Lint.Config in '..\..\src\lint\DRagLint.Lint.Config.pas';

var
  GPass: Integer = 0;
  GFail: Integer = 0;
  GRoot: string;

procedure Check(const pName: string; pCond: Boolean; const pDetail: string = '');
begin
  if pCond then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, ' ', pDetail);
  end;
end;

type
  /// <summary>An ILookupFacts the test fills by hand.</summary>
  TFakeFacts = class(TInterfacedObject, ILookupFacts)
  public
    Indexed: Boolean;
    Mods: TArray<TLookupModule>;
    UsesMap: TDictionary<string, Boolean>;
    FieldMap: TDictionary<string, string>;
    MentionMap: TDictionary<string, TArray<TLookupMention>>;
    EventMap: TDictionary<string, TArray<string>>;
    HandlerMap: TDictionary<string, TArray<TLookupMention>>;
    Unresolved: TDictionary<string, TArray<TLookupMention>>;
    Loads: TArray<TLookupLoadCall>;
    WriteMap: TDictionary<string, TArray<TLookupMention>>;
    DeclMap: TDictionary<string, string>;
    constructor Create(pIndexed: Boolean);
    destructor Destroy; override;
    function HasIndex: Boolean;
    function IndexNote: string;
    function Modules: TArray<TLookupModule>;
    function UnitUses(const pUnitFile, pUnitName: string): Boolean;
    function FieldOfComponent(const pDfmFile, pComponent: string): string;
    function Mentions(const pFieldQName: string): TArray<TLookupMention>;
    function UnresolvedMentions(const pComponent: string): TArray<TLookupMention>;
    function EventHandlers(const pDfmFile, pComponent: string): TArray<string>;
    function HandlerMentions(const pRoutine: string): TArray<TLookupMention>;
    function CodeDatasets(const pTable: string): TArray<TLookupLoadCall>;
    function FieldWrites(const pFieldQName: string): TArray<TLookupMention>;
    function FieldDeclaration(const pFieldQName: string; out pUnitFile: string; out pLine: Integer): Boolean;
    function HasReviewMarker(const pUnitFile: string; pLine: Integer; const pRule: string): Boolean;
    function IsStale(const pFile: string): Boolean;
    { test helpers }
    procedure AddField(const pDfm, pComponent, pQName: string; const pMentions: TArray<TLookupMention>);
  end;

constructor TFakeFacts.Create(pIndexed: Boolean);
begin
  inherited Create;
  Indexed:= pIndexed;
  UsesMap:= TDictionary<string, Boolean>.Create;
  FieldMap:= TDictionary<string, string>.Create;
  MentionMap:= TDictionary<string, TArray<TLookupMention>>.Create;
  EventMap:= TDictionary<string, TArray<string>>.Create;
  HandlerMap:= TDictionary<string, TArray<TLookupMention>>.Create;
  Unresolved:= TDictionary<string, TArray<TLookupMention>>.Create;
  WriteMap:= TDictionary<string, TArray<TLookupMention>>.Create;
  DeclMap:= TDictionary<string, string>.Create;
end;

destructor TFakeFacts.Destroy;
begin
  UsesMap.Free;
  FieldMap.Free;
  MentionMap.Free;
  EventMap.Free;
  HandlerMap.Free;
  Unresolved.Free;
  WriteMap.Free;
  DeclMap.Free;
  inherited;
end;

function Key2(const pA, pB: string): string;
begin
  Result:= UpperCase(ExtractFileName(pA)) + '|' + UpperCase(pB);
end;

function TFakeFacts.HasIndex: Boolean;
begin
  Result:= Indexed;
end;

function TFakeFacts.IndexNote: string;
begin
  Result:= if Indexed then '' else 'index: none -- fake';
end;

function TFakeFacts.Modules: TArray<TLookupModule>;
begin
  Result:= Mods;
end;

function TFakeFacts.UnitUses(const pUnitFile, pUnitName: string): Boolean;
begin
  Result:= UsesMap.ContainsKey(Key2(pUnitFile, pUnitName));
end;

function TFakeFacts.FieldOfComponent(const pDfmFile, pComponent: string): string;
begin
  if not FieldMap.TryGetValue(Key2(pDfmFile, pComponent), Result) then Result:= '';
end;

function TFakeFacts.Mentions(const pFieldQName: string): TArray<TLookupMention>;
begin
  if not MentionMap.TryGetValue(pFieldQName, Result) then Result:= nil;
end;

function TFakeFacts.UnresolvedMentions(const pComponent: string): TArray<TLookupMention>;
begin
  if not Unresolved.TryGetValue(UpperCase(pComponent), Result) then Result:= nil;
end;

function TFakeFacts.EventHandlers(const pDfmFile, pComponent: string): TArray<string>;
begin
  if not EventMap.TryGetValue(Key2(pDfmFile, pComponent), Result) then Result:= nil;
end;

function TFakeFacts.HandlerMentions(const pRoutine: string): TArray<TLookupMention>;
begin
  if not HandlerMap.TryGetValue(pRoutine, Result) then Result:= nil;
end;

function TFakeFacts.CodeDatasets(const pTable: string): TArray<TLookupLoadCall>;
var
  L: TLookupLoadCall;
begin
  Result:= nil;
  for L in Loads do
    if SameText(L.Table, pTable) then Result:= Result + [L];
end;

function TFakeFacts.FieldWrites(const pFieldQName: string): TArray<TLookupMention>;
begin
  if not WriteMap.TryGetValue(pFieldQName, Result) then Result:= nil;
end;

function TFakeFacts.FieldDeclaration(const pFieldQName: string; out pUnitFile: string; out pLine: Integer): Boolean;
var
  V: string;
begin
  pUnitFile:= '';
  pLine:= 0;
  Result:= DeclMap.TryGetValue(pFieldQName, V);
  if Result then
  begin
    pUnitFile:= V.Substring(0, V.LastIndexOf('|'));
    pLine:= StrToInt(V.Substring(V.LastIndexOf('|') + 1));
  end;
end;

function TFakeFacts.HasReviewMarker(const pUnitFile: string; pLine: Integer; const pRule: string): Boolean;
begin
  Result:= False; // the resolver falls back to the line text
end;

function TFakeFacts.IsStale(const pFile: string): Boolean;
begin
  Result:= False;
end;

procedure TFakeFacts.AddField(const pDfm, pComponent, pQName: string; const pMentions: TArray<TLookupMention>);
begin
  FieldMap.AddOrSetValue(Key2(pDfm, pComponent), pQName);
  MentionMap.AddOrSetValue(pQName, pMentions);
end;

function M(const pMember: string; pLine: Integer = 10; const pContext: string = ''): TLookupMention;
begin
  Result:= Default(TLookupMention);
  Result.FileName:= 'uOrders.pas';
  Result.Line:= pLine;
  Result.Member:= pMember;
  Result.Context:= pContext;
  Result.Routine:= 'uOrders.TOrders.FormShow';
  Result.ArgCount:= -1;
end;

{ ---- fixtures ---- }

const
  CRLF = #13#10;

function DsText(const pName, pClass, pSql: string; const pExtra: string = ''): string;
begin
  Result:= '  object ' + pName + ': ' + pClass + CRLF;
  if pSql <> '' then
    Result:= Result + '    SQL.Strings = (' + CRLF + '      ''' + pSql + ''')' + CRLF;
  Result:= Result + pExtra + '  end' + CRLF;
end;

function OrdersText(const pCurrent: string): string;
begin
  Result:= '  object qryOrders: TFDQuery' + CRLF +
    '    SQL.Strings = (' + CRLF + '      ''SELECT ID, UNIT_ID FROM ORDERS'')' + CRLF +
    '    object qryOrdersUNITNAME: TStringField' + CRLF +
    '      FieldKind = fkLookup' + CRLF +
    '      FieldName = ''UNITNAME''' + CRLF +
    (if pCurrent <> '' then '      LookupDataSet = ' + pCurrent + CRLF else '') +
    '      LookupKeyFields = ''ID''' + CRLF +
    '      LookupResultField = ''NAME''' + CRLF +
    '      KeyFields = ''UNIT_ID''' + CRLF +
    '      Size = 40' + CRLF +
    '      Lookup = True' + CRLF +
    '    end' + CRLF +
    '  end' + CRLF;
end;

function CaseDir(const pName: string): string;
begin
  Result:= TPath.Combine(GRoot, pName);
  TDirectory.CreateDirectory(Result);
end;

function WriteForm(const pDir, pBody: string; const pUnitText: string = ''): string;
begin
  TDirectory.CreateDirectory(pDir);
  Result:= TPath.Combine(pDir, 'uOrders.dfm');
  TFile.WriteAllText(Result, 'object Orders: TOrders' + CRLF + '  Left = 0' + CRLF + pBody + 'end' + CRLF, TEncoding.ASCII);
  TFile.WriteAllText(ChangeFileExt(Result, '.pas'),
    if pUnitText <> '' then pUnitText else 'unit uOrders;' + CRLF + 'interface' + CRLF + 'uses dmMain;' + CRLF +
    'implementation' + CRLF + 'end.' + CRLF, TEncoding.ASCII);
end;

function WriteModule(const pDir, pFile, pRoot, pBody: string): string;
begin
  TDirectory.CreateDirectory(pDir);
  Result:= TPath.Combine(pDir, pFile);
  TFile.WriteAllText(Result, 'object ' + pRoot + ': T' + pRoot + CRLF + pBody + 'end' + CRLF, TEncoding.ASCII);
end;

function Req(const pForm, pCurrent, pStored: string): TLookupRequest;
begin
  Result:= Default(TLookupRequest);
  Result.Table:= 'UNITS';
  Result.FormFile:= pForm;
  Result.DatasetName:= 'qryOrders';
  Result.FieldName:= 'UNITNAME';
  Result.Current:= pCurrent;
  Result.Stored:= pStored;
end;

function Opts(const pFacts: ILookupFacts; pTier: Integer = 0): TLookupOptions;
begin
  Result:= Default(TLookupOptions);
  Result.Facts:= pFacts;
  Result.Settings:= ParseLookupSettings('{}');
  Result.Settings.Tier:= pTier;
end;

function ChosenRef(const pR: TLookupResolution): string;
begin
  Result:= if pR.Chosen >= 0 then pR.Candidates[pR.Chosen].RefName else '-';
end;

function HasText(const pList: TArray<string>; const pPart: string): Boolean;
var
  S: string;
begin
  Result:= False;
  for S in pList do
    if S.Contains(pPart) then Exit(True);
end;

function Dump(const pR: TLookupResolution): string;
var
  C: TLookupCandidate;
begin
  Result:= Format('status=%d chosen=%s checked=%s reason=[%s] warnings=[%s] cands=', [Ord(pR.Status), ChosenRef(pR),
    BoolToStr(pR.Checked, True), pR.Reason, string.Join('; ', pR.Warnings)]);
  for C in pR.Candidates do
    Result:= Result + Format('{%s proof=%d origin=%d n=%d}', [C.RefName, Ord(C.Proof), Ord(C.Origin), Length(C.Reasons)]);
end;

{ ---- cases ---- }

procedure TestSameFormNoIndex;
var
  F: string;
  R: TLookupResolution;
begin
  F:= WriteForm(CaseDir('same-form'), DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS') + OrdersText(''));
  R:= ResolveLookupSource(Req(F, '', ''), Opts(TNoLookupFacts.Create));
  Check('same-form no index: PROVED', R.Status = lsProved, Dump(R));
  Check('same-form no index: chosen qryUnits, checked', (ChosenRef(R) = 'qryUnits') and R.Checked, Dump(R));
  Check('same-form no index: DFM only', (R.Chosen >= 0) and R.Candidates[R.Chosen].DfmOnly, Dump(R));
  Check('same-form no index: warning code not searched', HasText(R.Warnings, 'code was not searched'), Dump(R));
  Check('same-form no index: lookup dataset itself is no candidate', Length(R.Candidates) = 1, Dump(R));
  Check('same-form no index: IndexNote set', R.IndexNote <> '', R.IndexNote);
end;

function IndexedSameForm(const pName: string; const pMentions: TArray<TLookupMention>; out pF: string): TFakeFacts;
begin
  pF:= WriteForm(CaseDir(pName), DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS') + OrdersText(''));
  Result:= TFakeFacts.Create(True);
  Result.AddField(pF, 'qryUnits', 'uOrders.TOrders.qryUnits', pMentions);
end;

procedure TestCodeProof;
var
  F: string;
  R: TLookupResolution;
  Facts: TFakeFacts;
begin
  { positive control: only safe members }
  Facts:= IndexedSameForm('code-control', [M('Open'), M('Locate', 12), M('', 14, 'assign:LookupDataSet')], F);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  Check('code proof control: PROVED (not DFM only)', (R.Status = lsProved) and (R.Chosen >= 0)
    and not R.Candidates[R.Chosen].DfmOnly, Dump(R));
  Check('code proof control: opened', (R.Chosen >= 0) and (R.Candidates[R.Chosen].Opened = opYes), Dump(R));
  { filtered-in-code }
  Facts:= IndexedSameForm('filtered-in-code', [M('Open'), M('Filter', 22)], F);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  Check('filtered-in-code: candidate FILTERED', (Length(R.Candidates) = 1) and (R.Candidates[0].Proof = lpFiltered), Dump(R));
  Check('filtered-in-code: not chosen, BLOCKED (tier not set)', (R.Status = lsBlocked) and (R.Chosen = -1), Dump(R));
  Check('filtered-in-code: reason names the tier setting', R.Reason.Contains('fieldrepo.lookup.tier'), R.Reason);
  Check('filtered-in-code: evidence file:line', (Length(R.Candidates) = 1) and (Length(R.Candidates[0].Reasons) > 0)
    and (R.Candidates[0].Reasons[0].Line = 22), Dump(R));
  { sql-in-code }
  Facts:= IndexedSameForm('sql-in-code', [M('Open'), M('SQL', 30)], F);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  Check('sql-in-code: RANKED, unchecked', (R.Status = lsRanked) and not R.Checked, Dump(R));
  Check('sql-in-code: reason names SQL', R.Reason.Contains('SQL'), R.Reason);
  { escapes-with }
  Facts:= IndexedSameForm('escapes-with', [M('Open'), M('', 40, 'with')], F);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  Check('escapes-with: RANKED, reason escapes', (R.Status = lsRanked) and R.Reason.Contains('escapes'), Dump(R));
  { Open with an argument }
  var Mn:= M('Open', 41);
  Mn.ArgCount:= 1;
  Facts:= IndexedSameForm('open-arg', [Mn], F);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  Check('Open(sql): RANKED', R.Status = lsRanked, Dump(R));
  { event-filter }
  Facts:= IndexedSameForm('event-filter', [M('Open')], F);
  Facts.EventMap.Add(Key2(F, 'qryUnits'), ['uOrders.TOrders.qryUnitsBeforeOpen']);
  Facts.HandlerMap.Add('uOrders.TOrders.qryUnitsBeforeOpen', [M('Filtered', 55)]);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  Check('event-filter: FILTERED through the handler', (Length(R.Candidates) = 1)
    and (R.Candidates[0].Proof = lpFiltered), Dump(R));
  { never opened }
  Facts:= IndexedSameForm('never-opened', [M('Locate')], F);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  { 1.63 REVFIX A (owner default RANKED): a proof on a dataset nothing opens is not a proof -- RANKED, unchecked }
  Check('never opened: RANKED (not PROVED), unchecked, reason + warning', (R.Status = lsRanked) and not R.Checked
    and R.Reason.Contains('never opened') and HasText(R.Warnings, 'never opened'), Dump(R));
  { unresolved mention (S-NAME) }
  Facts:= IndexedSameForm('s-name', [M('Open')], F);
  Facts.Unresolved.Add('QRYUNITS', [M('Close', 60)]);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  Check('S-NAME: RANKED unresolved mention', (R.Status = lsRanked) and R.Reason.Contains('unresolved'), Dump(R));
  { settings: unsafe_members removes a safe name }
  Facts:= IndexedSameForm('unsafe-setting', [M('Open'), M('Refresh', 70)], F);
  var O:= Opts(Facts);
  O.Settings.UnsafeMembers:= ['Refresh'];
  R:= ResolveLookupSource(Req(F, '', ''), O);
  Check('unsafe_members: Refresh -> RANKED', R.Status = lsRanked, Dump(R));
end;

procedure TestDfmTest;
var
  F: string;
  R: TLookupResolution;
begin
  F:= WriteForm(CaseDir('dfm-filtered'), DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS',
    '    Filtered = True' + CRLF) + OrdersText(''));
  R:= ResolveLookupSource(Req(F, '', ''), Opts(TNoLookupFacts.Create));
  Check('DFM Filtered = True: FILTERED, BLOCKED', (Length(R.Candidates) = 1) and (R.Candidates[0].Proof = lpFiltered)
    and (R.Status = lsBlocked), Dump(R));
  F:= WriteForm(CaseDir('dfm-params'), DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS WHERE ID = :ID')
    + OrdersText(''));
  R:= ResolveLookupSource(Req(F, '', ''), Opts(TNoLookupFacts.Create));
  Check('DFM parameters: FILTERED', (Length(R.Candidates) = 1) and (R.Candidates[0].Proof = lpFiltered), Dump(R));
  F:= WriteForm(CaseDir('dfm-onfilter'), DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS',
    '    OnFilterRecord = qryUnitsFilterRecord' + CRLF) + OrdersText(''));
  R:= ResolveLookupSource(Req(F, '', ''), Opts(TNoLookupFacts.Create));
  Check('DFM OnFilterRecord: FILTERED', (Length(R.Candidates) = 1) and (R.Candidates[0].Proof = lpFiltered), Dump(R));
  F:= WriteForm(CaseDir('dfm-recsmax'), DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS',
    '    FetchOptions.RecsMax = 50' + CRLF) + OrdersText(''));
  R:= ResolveLookupSource(Req(F, '', ''), Opts(TNoLookupFacts.Create));
  Check('DFM FetchOptions.RecsMax: FILTERED', (Length(R.Candidates) = 1) and (R.Candidates[0].Proof = lpFiltered), Dump(R));
  F:= WriteForm(CaseDir('dfm-table'), DsText('tblUnits', 'TFDTable', '', '    TableName = ''UNITS''' + CRLF)
    + OrdersText(''));
  R:= ResolveLookupSource(Req(F, '', ''), Opts(TNoLookupFacts.Create));
  Check('TFDTable TableName: PROVED (DFM only)', (R.Status = lsProved) and (ChosenRef(R) = 'tblUnits'), Dump(R));
end;

procedure TestTie;
var
  F: string;
  R: TLookupResolution;
begin
  F:= WriteForm(CaseDir('two-candidates'), DsText('qryUnitsB', 'TFDQuery', 'SELECT ID, NAME FROM UNITS')
    + DsText('qryUnitsA', 'TFDQuery', 'SELECT ID, NAME FROM UNITS') + OrdersText(''));
  R:= ResolveLookupSource(Req(F, '', ''), Opts(TNoLookupFacts.Create));
  Check('two-candidates (1.60 blocked fixture): RANKED, not BLOCKED', R.Status = lsRanked, Dump(R));
  Check('two-candidates: reason 2 equal candidates', R.Reason.Contains('2 equal candidates'), R.Reason);
  Check('two-candidates: K6 proposes qryUnitsA, unchecked', (ChosenRef(R) = 'qryUnitsA') and not R.Checked, Dump(R));
  R:= ResolveLookupSource(Req(F, '', 'qryUnitsB'), Opts(TNoLookupFacts.Create));
  Check('two-candidates-stored: K2 breaks the tie -> PROVED qryUnitsB checked', (R.Status = lsProved)
    and (ChosenRef(R) = 'qryUnitsB') and R.Checked, Dump(R));
  Check('two-candidates-stored: IsStored', (R.Chosen >= 0) and R.Candidates[R.Chosen].IsStored, Dump(R));
  R:= ResolveLookupSource(Req(F, '', 'qryGone'), Opts(TNoLookupFacts.Create));
  Check('stored-missing: warning names the stored dataset', HasText(R.Warnings, 'the stored lookup dataset qryGone is not in'),
    Dump(R));
  Check('stored-missing: resolution continues (tie)', R.Status = lsRanked, Dump(R));
end;

procedure TestCurrentAndAccepted;
var
  F, D: string;
  R: TLookupResolution;
  UnitText: string;
begin
  D:= CaseDir('current-filtered-warning');
  F:= WriteForm(D, DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS WHERE ID = :ID') + OrdersText('qryUnits'));
  R:= ResolveLookupSource(Req(F, 'qryUnits', ''), Opts(TNoLookupFacts.Create));
  Check('current-filtered-warning: current stays, RANKED (was BLOCKED in 1.61)', (R.Status = lsRanked)
    and (ChosenRef(R) = 'qryUnits') and not R.Checked, Dump(R));
  Check('current-filtered-warning: warning filtered lookup + dl:ok', HasText(R.Warnings, 'filtered lookup')
    and HasText(R.Warnings, 'dl:ok lookup-source-filtered'), Dump(R));
  { stored-filtered-accepted: the field declaration carries the marker }
  D:= CaseDir('stored-filtered-accepted');
  UnitText:= 'unit uOrders;' + CRLF + 'interface' + CRLF + 'type' + CRLF + '  TOrders = class(TForm)' + CRLF +
    '    qryOrdersUNITNAME: TStringField;  // dl:ok lookup-source-filtered@ab12 -- REVIEWED 2026-12-01: active units only' + CRLF +
    '  end;' + CRLF + 'implementation' + CRLF + 'end.' + CRLF;
  F:= WriteForm(D, DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS WHERE ACTIVE = 1') + OrdersText(''), UnitText);
  R:= ResolveLookupSource(Req(F, '', 'qryUnits'), Opts(TNoLookupFacts.Create));
  Check('stored-filtered-accepted: ACCEPTED, checked', (R.Status = lsAccepted) and R.Checked
    and (ChosenRef(R) = 'qryUnits'), Dump(R));
  Check('stored-filtered-accepted: review line 5', R.Review.Accepted and (R.Review.Line = 5), Format('%s:%d', [R.Review.UnitFile, R.Review.Line]));
  { control: no marker -> RANKED + warning }
  D:= CaseDir('stored-filtered-control');
  F:= WriteForm(D, DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS WHERE ACTIVE = 1') + OrdersText(''),
    UnitText.Replace('  // dl:ok lookup-source-filtered@ab12 -- REVIEWED 2026-12-01: active units only', ''));
  R:= ResolveLookupSource(Req(F, '', 'qryUnits'), Opts(TNoLookupFacts.Create));
  Check('stored-filtered control: RANKED + warning', (R.Status = lsRanked) and HasText(R.Warnings, 'filtered lookup'), Dump(R));
  Check('stored-filtered control: marker text to add', R.Review.MarkerText.Contains('dl:ok lookup-source-filtered'), R.Review.MarkerText);
  { current not found -> BLOCKED }
  D:= CaseDir('current-missing');
  F:= WriteForm(D, DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS') + OrdersText('qryNowhere'));
  R:= ResolveLookupSource(Req(F, 'qryNowhere', ''), Opts(TNoLookupFacts.Create));
  Check('current not found: BLOCKED', (R.Status = lsBlocked) and R.Reason.Contains('qryNowhere'), Dump(R));
end;

function DmModule(const pDfm, pUnit, pRoot: string; pSites: Integer): TLookupModule;
begin
  Result:= Default(TLookupModule);
  Result.DfmFile:= pDfm;
  Result.UnitName:= pUnit;
  Result.RootName:= pRoot;
  Result.RootClass:= 'T' + pRoot;
  Result.Kind:= 'datamodule';
  Result.GlobalVar:= pRoot;
  Result.CreateSites:= pSites;
  Result.DprOrdinal:= -1;
end;

procedure TestModules;
var
  F, D, DmFile: string;
  R: TLookupResolution;
  Facts: TFakeFacts;
  H: TArray<TLookupCandidate>;
  Why, T: string;
begin
  D:= CaseDir('other-folder-dm');
  F:= WriteForm(TPath.Combine(D, 'forms'), OrdersText(''));
  DmFile:= WriteModule(TPath.Combine(D, 'data'), 'dmMain.dfm', 'dmMain',
    DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS'));
  Facts:= TFakeFacts.Create(True);
  Facts.Mods:= [DmModule(DmFile, 'dmMain', 'dmMain', 0)];
  Facts.UsesMap.Add(Key2(ChangeFileExt(F, '.pas'), 'dmMain'), True);
  Facts.AddField(DmFile, 'qryUnits', 'dmMain.TdmMain.qryUnits', [M('Open')]);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  Check('other-folder-dm (O3): PROVED dmMain.qryUnits', (R.Status = lsProved) and (ChosenRef(R) = 'dmMain.qryUnits'), Dump(R));
  Check('other-folder-dm: origin data module in uses', (R.Chosen >= 0) and (R.Candidates[R.Chosen].Origin = loModuleInUses), Dump(R));
  T:= TableOfRef(F, 'dmMain.qryUnits', Opts(Facts), Why);
  Check('TableOfRef dmMain.qryUnits = UNITS', T = 'UNITS', T + ' / ' + Why);
  H:= HoldersOfTable('UNITS', Opts(Facts));
  Check('HoldersOfTable UNITS: dmMain.qryUnits', (Length(H) = 1) and (H[0].RefName = 'dmMain.qryUnits'), IntToStr(Length(H)));
  { O4: not in uses }
  Facts:= TFakeFacts.Create(True);
  Facts.Mods:= [DmModule(DmFile, 'dmMain', 'dmMain', 0)];
  Facts.AddField(DmFile, 'qryUnits', 'dmMain.TdmMain.qryUnits', [M('Open')]);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  Check('dm-not-in-uses (O4): RANKED, NeedsUses dmMain', (R.Status = lsRanked) and (R.Chosen >= 0)
    and (R.Candidates[R.Chosen].NeedsUses = 'dmMain'), Dump(R));
  { reachability: created in code }
  Facts:= TFakeFacts.Create(True);
  Facts.Mods:= [DmModule(DmFile, 'dmMain', 'dmMain', 2)];
  Facts.UsesMap.Add(Key2(ChangeFileExt(F, '.pas'), 'dmMain'), True);
  Facts.AddField(DmFile, 'qryUnits', 'dmMain.TdmMain.qryUnits', [M('Open')]);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  Check('dm created in code: RANKED (reach)', (R.Status = lsRanked) and R.Reason.Contains('created in code'), Dump(R));
  { same-folder module without an index: the 1.61 rule }
  D:= CaseDir('no-index-module');
  F:= WriteForm(D, OrdersText(''));
  WriteModule(D, 'dmMain.dfm', 'dmMain', DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS'));
  R:= ResolveLookupSource(Req(F, '', ''), Opts(TNoLookupFacts.Create));
  Check('no-index same-folder module: PROVED (DFM only) dmMain.qryUnits', (R.Status = lsProved)
    and (ChosenRef(R) = 'dmMain.qryUnits'), Dump(R));
end;

procedure TestFrameAndInherited;
var
  F, D: string;
  R: TLookupResolution;
begin
  D:= CaseDir('frame');
  F:= WriteForm(D, '  inline Frame1: TFrame1' + CRLF + DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS')
    .Replace(CRLF + '  ', CRLF + '    ').Replace('  object', '    object') + '  end' + CRLF + OrdersText(''));
  R:= ResolveLookupSource(Req(F, '', ''), Opts(TNoLookupFacts.Create));
  Check('frame (O5): candidate Frame1.qryUnits', (Length(R.Candidates) = 1) and (R.Candidates[0].RefName = 'Frame1.qryUnits')
    and (R.Candidates[0].Origin = loFrame), Dump(R));
  Check('frame: RANKED, unchecked (origin)', (R.Status = lsRanked) and not R.Checked, Dump(R));
  D:= CaseDir('inherited');
  TFile.WriteAllText(TPath.Combine(D, 'uBase.dfm'), 'object Base: TBase' + CRLF +
    DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS') + 'end' + CRLF, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(D, 'uBase.pas'), 'unit uBase;' + CRLF + 'interface' + CRLF + 'type' + CRLF +
    '  TBase = class(TForm)' + CRLF + '  end;' + CRLF + 'implementation' + CRLF + 'end.' + CRLF, TEncoding.ASCII);
  F:= TPath.Combine(D, 'uOrders.dfm');
  TFile.WriteAllText(F, 'inherited Orders: TOrders' + CRLF + '  inherited qryUnits: TFDQuery' + CRLF + '  end' + CRLF +
    OrdersText('') + 'end' + CRLF, TEncoding.ASCII);
  TFile.WriteAllText(ChangeFileExt(F, '.pas'), 'unit uOrders;' + CRLF + 'interface' + CRLF + 'uses uBase;' + CRLF +
    'type' + CRLF + '  TOrders = class(TBase)' + CRLF + '  end;' + CRLF + 'implementation' + CRLF + 'end.' + CRLF,
    TEncoding.ASCII);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(TNoLookupFacts.Create));
  Check('inherited (O2): candidate qryUnits reads UNITS through the ancestor', (Length(R.Candidates) = 1)
    and (R.Candidates[0].Origin = loInherited) and SameText(R.Candidates[0].TableName, 'UNITS'), Dump(R));
  Check('inherited: PROVED (DFM only), checked', (R.Status = lsProved) and R.Checked, Dump(R));
  { REVFIX-B S9: editing the ANCESTOR dfm (the form's own file unchanged) must not leave the cached scan in place }
  TFile.WriteAllText(TPath.Combine(D, 'uBase.dfm'), 'object Base: TBase' + CRLF +
    DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM OTHERTABLE') + 'end' + CRLF, TEncoding.ASCII);
  TFile.SetLastWriteTime(TPath.Combine(D, 'uBase.dfm'), Now + 1);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(TNoLookupFacts.Create));
  Check('inherited, ancestor edited: the scan is read again (qryUnits no longer reads UNITS, so no candidate)',
    Length(R.Candidates) = 0, Dump(R));
  TFile.WriteAllText(TPath.Combine(D, 'uBase.dfm'), 'object Base: TBase' + CRLF +
    DsText('qryUnits', 'TFDQuery', 'SELECT ID, NAME FROM UNITS') + 'end' + CRLF, TEncoding.ASCII);
  TFile.SetLastWriteTime(TPath.Combine(D, 'uBase.dfm'), Now + 2);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(TNoLookupFacts.Create));
  Check('inherited, ancestor edited back: the candidate returns (control: the candidate comes back)',
    (Length(R.Candidates) = 1) and (R.Status = lsProved), Dump(R));
end;

procedure TestFallbackAndCode;
var
  F: string;
  R: TLookupResolution;
  O: TLookupOptions;
  Facts: TFakeFacts;
  L: TLookupLoadCall;
begin
  F:= WriteForm(CaseDir('tier-not-set'), OrdersText(''));
  R:= ResolveLookupSource(Req(F, '', ''), Opts(TNoLookupFacts.Create));
  Check('tier-not-set: BLOCKED naming fieldrepo.lookup.tier', (R.Status = lsBlocked)
    and R.Reason.Contains('fieldrepo.lookup.tier'), Dump(R));
  O:= Opts(TNoLookupFacts.Create, 2);
  O.Fallback:= function(const pRequest: TLookupRequest): TLookupFallback
    begin
      Result:= Default(TLookupFallback);
      Result.Tier:= 2;
      Result.Kind:= 'table';
      Result.Available:= True;
      Result.RefName:= 'tblLookup' + pRequest.Table;
    end;
  R:= ResolveLookupSource(Req(F, '', ''), O);
  Check('fallback available: LAYER, unchecked', (R.Status = lsLayer) and not R.Checked and R.Fallback.Available
    and (R.Fallback.RefName = 'tblLookupUNITS'), Dump(R));
  R:= ResolveLookupSource(Req(F, '', '@layer'), O);
  Check('@layer stored: LAYER without a search', (R.Status = lsLayer) and (Length(R.Candidates) = 0), Dump(R));
  R:= ResolveLookupSource(Req(F, '', '@layer'), Opts(TNoLookupFacts.Create));
  Check('@layer stored, tier not set: BLOCKED', R.Status = lsBlocked, Dump(R));
  { code-created-loader (O6 / S1) }
  Facts:= TFakeFacts.Create(True);
  L:= Default(TLookupLoadCall);
  L.FieldQName:= 'uOrders.TOrders.FMTUnits';
  L.Table:= 'UNITS';
  L.WhereIsEmptyLiteral:= True;
  L.WhereKnown:= True;
  L.FileName:= 'uOrders.pas';
  L.Line:= 90;
  Facts.Loads:= [L];
  Facts.WriteMap.Add(L.FieldQName, [M('', 88, 'assign:')]);
  Facts.MentionMap.Add(L.FieldQName, [M('LoadFromStream', 91)]);
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  Check('code-created-loader: candidate code-created, wiring code', (Length(R.Candidates) = 1)
    and (R.Candidates[0].Origin = loCodeCreated) and (R.Candidates[0].Wiring = lwCode), Dump(R));
  Check('code-created-loader: RANKED (origin), unchecked', (R.Status = lsRanked) and not R.Checked, Dump(R));
  L.RolesGuessed:= True;
  Facts.Loads:= [L];
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  Check('guessed loader roles: candidate RANKED', (Length(R.Candidates) = 1) and (R.Candidates[0].Proof = lpRanked), Dump(R));
  L.RolesGuessed:= False;
  L.WhereIsEmptyLiteral:= False;
  Facts.Loads:= [L];
  R:= ResolveLookupSource(Req(F, '', ''), Opts(Facts));
  Check('loader with a WHERE literal: FILTERED', (Length(R.Candidates) = 1) and (R.Candidates[0].Proof = lpFiltered), Dump(R));
end;

{ TIndexLookupFacts against the fixture index tests\fixtures\fieldrepo\lookupsrc\index-basic (the runner indexes it
  and passes: <db> <fixture root>). }
procedure TestIndexFacts(const pDb, pFix: string);
var
  Facts: ILookupFacts;
  S: TLookupSettings;
  Mods: TArray<TLookupModule>;
  Mn: TArray<TLookupMention>;
  L: TArray<TLookupLoadCall>;
  O: TLookupOptions;
  R: TLookupResolution;
  Form, Dm, Members: string;
  X: TLookupMention;
  DmMod: TLookupModule;
begin
  S:= ParseLookupSettings('{"fieldrepo": {"lookup": {"loaders": [{"routine": "uOrders.TOrders.LoadTable", ' +
    '"dataset": 0, "table": 1, "where": 2}]}}}');
  Facts:= TIndexLookupFacts.Create([pDb], S);
  Form:= TPath.Combine(pFix, 'forms\uOrders.dfm');
  Dm:= TPath.Combine(pFix, 'data\dmMain.dfm');
  Check('IX HasIndex', Facts.HasIndex);
  Mods:= Facts.Modules;
  DmMod:= Default(TLookupModule);
  for var Md in Mods do
    if SameText(Md.RootName, 'dmMain') then DmMod:= Md;
  Check('IX Modules: 2 roots', Length(Mods) = 2, IntToStr(Length(Mods)));
  Check('IX dmMain is a datamodule, global var, 0 create sites, CreateForm first', (DmMod.Kind = 'datamodule')
    and SameText(DmMod.GlobalVar, 'dmMain') and (DmMod.CreateSites = 0) and (DmMod.DprOrdinal = 0),
    Format('%s %s %d %d', [DmMod.Kind, DmMod.GlobalVar, DmMod.CreateSites, DmMod.DprOrdinal]));
  Check('IX UnitUses uOrders -> dmMain', Facts.UnitUses(ChangeFileExt(Form, '.pas'), 'dmMain'));
  Check('IX UnitUses dmMain -/-> uOrders', not Facts.UnitUses(ChangeFileExt(Dm, '.pas'), 'uOrders'));
  Check('IX FieldOfComponent', Facts.FieldOfComponent(Dm, 'qryUnits') = 'dmMain.TdmMain.qryUnits',
    Facts.FieldOfComponent(Dm, 'qryUnits'));
  Mn:= Facts.Mentions('dmMain.TdmMain.qryUnits');
  Members:= '';
  for X in Mn do
    Members:= Members + X.Member + '/' + X.Context + ' ';
  Check('IX Mentions qryUnits: Open, Locate, assign:LookupDataSet', Members.Contains('Open/') and Members.Contains('Locate/')
    and Members.Contains('/assign:LookupDataSet'), Members);
  Mn:= Facts.Mentions('dmMain.TdmMain.qryCust');
  Members:= '';
  for X in Mn do
    Members:= Members + X.Member + '/' + X.Context + ' ';
  Check('IX Mentions qryCust: SQL, arg:Assigned', Members.Contains('SQL/') and Members.Contains('/arg:Assigned'), Members);
  Check('IX EventHandlers qryLocal', (Length(Facts.EventHandlers(Form, 'qryLocal')) = 1)
    and (Facts.EventHandlers(Form, 'qryLocal')[0] = 'uOrders.TOrders.qryLocalBeforeOpen'));
  Mn:= Facts.HandlerMentions('uOrders.TOrders.qryLocalBeforeOpen');
  Check('IX HandlerMentions: DataSet.Filtered', (Length(Mn) = 1) and (Mn[0].Member = 'Filtered'));
  Mn:= Facts.HandlerMentions('dmMain.TdmMain.qryCodesBeforeOpen');
  Check('IX a handler not in the index is a doubt', (Length(Mn) = 1) and (Mn[0].Member = '')
    and (Mn[0].Context <> 'assign:DataSet'));
  Check('IX FindComponent(''qryLocal'')', Length(Facts.UnresolvedMentions('qryLocal')) = 1);
  L:= Facts.CodeDatasets('CODES');
  Check('IX CodeDatasets CODES: FMTCodes, empty where', (Length(L) = 1) and (L[0].FieldQName = 'uOrders.TOrders.FMTCodes')
    and L[0].WhereKnown and L[0].WhereIsEmptyLiteral, IntToStr(Length(L)));
  Check('IX FieldWrites FMTCodes = 1', Length(Facts.FieldWrites('uOrders.TOrders.FMTCodes')) = 1);
  Check('IX IsStale = False', not Facts.IsStale(Form));
  { end to end }
  O:= Default(TLookupOptions);
  O.Facts:= Facts;
  O.Settings:= S;
  R:= ResolveLookupSource(Req(Form, 'dmMain.qryUnits', ''), O);
  Check('IX UNITS: current dmMain.qryUnits PROVED (code proof, opened)', (R.Status = lsProved) and R.Checked
    and (ChosenRef(R) = 'dmMain.qryUnits') and not R.Candidates[R.Chosen].DfmOnly, Dump(R));
  Check('IX UNITS: qryLocal FILTERED (Filter, BeforeOpen, FindComponent, Open(sql))', (Length(R.Candidates) = 2)
    and (R.Candidates[1].RefName = 'qryLocal') and (R.Candidates[1].Proof = lpFiltered), Dump(R));
  var Rq:= Req(Form, '', '');
  Rq.Table:= 'CUSTOMER';
  R:= ResolveLookupSource(Rq, O);
  { 1.63 X6-3: with the index facts read, the code SQL ('SELECT ID FROM CUSTOMER', unfiltered) is tested like DFM SQL
    and passes, but nothing opens qryCust -> RANKED "never opened" (1.63 REVFIX A; was PROVED + a warning); an index
    without the facts (pre-1.63 stamp) keeps the 1.62 answer RANKED "SQL set in code". }
  var CustSqlKnown:= False;
  for X in Facts.Mentions('dmMain.TdmMain.qryCust') do
    if SameText(X.Member, 'SQL') and X.CodeSqlKnown then
      CustSqlKnown:= True;
  if CustSqlKnown then
    Check('IX CUSTOMER: dmMain.qryCust RANKED never opened (1.63 code SQL unfiltered, nothing opens it)',
      (R.Status = lsRanked) and R.Reason.Contains('never opened') and (ChosenRef(R) = 'dmMain.qryCust') and (Length(R.Warnings) > 0)
      and R.Warnings[High(R.Warnings)].Contains('never opened'), Dump(R))
  else
    Check('IX CUSTOMER: dmMain.qryCust RANKED (SQL set in code, no 1.63 facts)', (R.Status = lsRanked)
      and R.Reason.Contains('SQL'), Dump(R));
  Rq.Table:= 'CODES';
  R:= ResolveLookupSource(Rq, O);
  Check('IX CODES: FMTCodes (O6) + dmMain.qryCodes (handler not indexed) -> RANKED', (R.Status = lsRanked)
    and (Length(R.Candidates) = 2), Dump(R));
  Check('IX HoldersOfTable UNITS: dmMain.qryUnits + Orders.qryLocal', Length(HoldersOfTable('UNITS', O)) = 2,
    IntToStr(Length(HoldersOfTable('UNITS', O))));
end;

{ ---- 1.63 LK-PROOF K6: the resolver consumes the 1.63 facts (fixture tests\fixtures\fieldrepo\lookupsrc\index-v163).
  Each case flips with the facts and keeps its negative twin; the same fixture indexed by a pre-1.63 engine, and the
  1.63 index behind a closed version gate, answer as 1.62 did (doubt, never a proof). ---- }

function V163Req(const pForm, pTable: string): TLookupRequest;
begin
  Result:= Req(pForm, '', '');
  Result.Table:= pTable;
end;

function CandOf(const pR: TLookupResolution; const pRef: string; out pC: TLookupCandidate): Boolean;
var
  C: TLookupCandidate;
begin
  Result:= False;
  pC:= Default(TLookupCandidate);
  for C in pR.Candidates do
    if SameText(C.RefName, pRef) then
    begin
      pC:= C;
      Exit(True);
    end;
end;

function ProofOfRef(const pFacts: ILookupFacts; const pForm, pTable, pRef: string; out pDump: string): TLookupProof;
var
  O: TLookupOptions;
  R: TLookupResolution;
  C: TLookupCandidate;
begin
  O:= Opts(pFacts);
  R:= ResolveLookupSource(V163Req(pForm, pTable), O);
  pDump:= Dump(R);
  Result:= if CandOf(R, pRef, C) then C.Proof else TLookupProof(-1);
end;

procedure TestV163(const pDb, pFix, pMin, pOldDb: string);
var
  Facts, Gated, Old: ILookupFacts;
  S: TLookupSettings;
  Form, D: string;
  R: TLookupResolution;
  C: TLookupCandidate;
  Mn: TArray<TLookupMention>;
  X: TLookupMention;
  Ok: Boolean;
begin
  S:= ParseLookupSettings('{}');
  Facts:= TIndexLookupFacts.Create([pDb], S, if pMin = '-' then '' else pMin);
  Gated:= TIndexLookupFacts.Create([pDb], S, '99.0.0');
  Old:= TIndexLookupFacts.Create([pOldDb], S, if pMin = '-' then '' else pMin);
  Form:= TPath.Combine(pFix, 'forms\uOrders.dfm');
  { X6-1: the facts carry the access mode of the member }
  Mn:= Facts.Mentions('dmA.TdmA.qryUnits');
  Ok:= False;
  for X in Mn do
    Ok:= Ok or (SameText(X.Member, 'Filtered') and (X.Access = 'read'));
  Check('V163 X6-1 Mentions qryUnits: Filtered with access read', Ok, IntToStr(Length(Mn)));
  { X6-1: `if dmA.qryUnits.Filtered then` is a read -- no false doubt }
  Check('V163 X6-1 UNITS (if qryUnits.Filtered): PROVED', ProofOfRef(Facts, Form, 'UNITS', 'dmA.qryUnits', D) = lpProved, D);
  Check('V163 X6-1 twin UNITW (qryUnitW.Filtered := True): FILTERED',
    ProofOfRef(Facts, Form, 'UNITW', 'dmA.qryUnitW', D) = lpFiltered, D);
  Check('V163 X6-1 pre-1.63 index: UNITS stays FILTERED (doubt kept)',
    ProofOfRef(Old, Form, 'UNITS', 'dmA.qryUnits', D) = lpFiltered, D);
  Check('V163 X6-1 version gate closed: UNITS stays FILTERED',
    ProofOfRef(Gated, Form, 'UNITS', 'dmA.qryUnits', D) = lpFiltered, D);
  { X6-3: SQL set in code is understood like SQL in the DFM }
  Check('V163 X6-3 CUSTOMER (SQL.Text := the same unfiltered SELECT): PROVED',
    ProofOfRef(Facts, Form, 'CUSTOMER', 'dmA.qryCust', D) = lpProved, D);
  Check('V163 X6-3 twin CUSTF (SQL.Text := GetSql, not foldable): RANKED',
    ProofOfRef(Facts, Form, 'CUSTF', 'dmA.qryCustF', D) = lpRanked, D);
  Check('V163 X6-3 twin CUSTW (SQL.Text := a SELECT with WHERE): FILTERED',
    ProofOfRef(Facts, Form, 'CUSTW', 'dmA.qryCustW', D) = lpFiltered, D);
  Check('V163 X6-3 pre-1.63 index: CUSTOMER stays RANKED', ProofOfRef(Old, Form, 'CUSTOMER', 'dmA.qryCust', D) = lpRanked, D);
  Check('V163 X6-3 version gate closed: CUSTOMER stays RANKED',
    ProofOfRef(Gated, Form, 'CUSTOMER', 'dmA.qryCust', D) = lpRanked, D);
  { X6-5: the argument count comes from the index, not from the source line (`Open(` + newline + `S)`) }
  Check('V163 X6-5 OPENS (Open( over two lines): RANKED', ProofOfRef(Facts, Form, 'OPENS', 'dmA.qryOpenArg', D) = lpRanked, D);
  Check('V163 X6-5 twin OPENZ (Open;): PROVED', ProofOfRef(Facts, Form, 'OPENZ', 'dmA.qryOpenNone', D) = lpProved, D);
  Check('V163 X6-5 pre-1.63 index: OPENS RANKED (the line read sees the open parenthesis)',
    ProofOfRef(Old, Form, 'OPENS', 'dmA.qryOpenArg', D) = lpRanked, D);
  { X6-4 / K5: the data module the .dpr creates before the form wins the tie }
  R:= ResolveLookupSource(V163Req(Form, 'ITEMS'), Opts(Facts));
  Check('V163 K5 ITEMS: dmA (before the form) beats dmB (after it): PROVED dmA.qryItems, checked',
    (R.Status = lsProved) and (ChosenRef(R) = 'dmA.qryItems') and R.Checked, Dump(R));
  R:= ResolveLookupSource(V163Req(Form, 'TWINS'), Opts(Facts));
  Check('V163 K5 twin TWINS: dmA and dmC both before the form: RANKED 2 equal candidates',
    (R.Status = lsRanked) and R.Reason.Contains('2 equal candidates'), Dump(R));
  { X6-2 + X6-6: an auto-detected loader whose payload puts TABLE= / WHERE= right before its parameters }
  R:= ResolveLookupSource(V163Req(Form, 'CODES'), Opts(Facts));
  Check('V163 X6-2 CODES: FMTCodes (LoadOne, roles proved, empty where) PROVED',
    CandOf(R, 'FMTCodes', C) and (C.Proof = lpProved) and (C.Origin = loCodeCreated), Dump(R));
  R:= ResolveLookupSource(V163Req(Form, 'CODEG'), Opts(Facts));
  Check('V163 X6-2 twin CODEG: FMTCodeG (LoadTwo, payload built by Build) RANKED, roles guessed',
    CandOf(R, 'FMTCodeG', C) and (C.Proof = lpRanked) and (Length(C.Reasons) > 0) and C.Reasons[0].Text.Contains('guessed'),
    Dump(R));
  R:= ResolveLookupSource(V163Req(Form, 'CODES'), Opts(Old));
  Check('V163 X6-2 pre-1.63 index: CODES RANKED (roles guessed)', CandOf(R, 'FMTCodes', C) and (C.Proof = lpRanked), Dump(R));
end;

procedure TestRoute(const pFix: string);
var
  Rt: TLookupRoute;
  U: string;
begin
  U:= TPath.Combine(pFix, 'server\served\uDLLookupCache_SERVER.PAS');
  Rt:= LookupRouteProof(U, 'units');
  Check('K5 route: UNITS in DL-LOOKUP-TABLES -> proved', Rt.State = rsProved, Rt.Reason);
  Check('K5 route: the region lists CODES, UNITS', string.Join(',', Rt.Tables) = 'CODES,UNITS', string.Join(',', Rt.Tables));
  Rt:= LookupRouteProof(U, 'ITEMS');
  Check('K5 route: ITEMS not in the region -> not served', Rt.State = rsNotServed, Rt.Reason);
  Rt:= LookupRouteProof(TPath.Combine(pFix, 'server\noregion\uDLLookupCache_SERVER.PAS'), 'UNITS');
  Check('K5 route: no region -> unknown, never proved (the table text alone is not a proof)',
    (Rt.State = rsUnknown) and Rt.Reason.Contains('DL-LOOKUP-TABLES'), Rt.Reason);
  Rt:= LookupRouteProof(TPath.Combine(pFix, 'server\unclosed\uDLLookupCache_SERVER.PAS'), 'UNITS');
  Check('K5 route: unterminated region -> unknown', (Rt.State = rsUnknown) and Rt.Reason.Contains('endregion'), Rt.Reason);
  Rt:= LookupRouteProof(TPath.Combine(pFix, 'server\missing\uDLLookupCache_SERVER.PAS'), 'UNITS');
  Check('K5 route: missing unit -> unknown', (Rt.State = rsUnknown) and Rt.Reason.Contains('not found'), Rt.Reason);
end;


begin
  GRoot:= TPath.Combine(TPath.GetTempPath, 'drag-lint-lookupsrc-' + IntToStr(GetCurrentProcessId));
  TDirectory.CreateDirectory(GRoot);
  try
    try
      TestSameFormNoIndex;
      TestCodeProof;
      TestDfmTest;
      TestTie;
      TestCurrentAndAccepted;
      TestModules;
      TestFrameAndInherited;
      TestFallbackAndCode;
      if ParamCount >= 2 then
        TestIndexFacts(ParamStr(1), ParamStr(2))
      else
        Check('IX index facts (needs <db> <fixture root>: run through its DLTester twin DLT.T4e2.FieldrepoLookupSource)', False);
      { 1.63 LK-PROOF: <v163 db> <v163 fixture root> <min extractor or -> <pre-1.63 db of the same fixture> }
      if ParamCount >= 6 then
      begin
        TestV163(ParamStr(3), ParamStr(4), ParamStr(5), ParamStr(6));
        TestRoute(ParamStr(4));
      end;
    except
      on E: Exception do
      begin
        Inc(GFail);
        Writeln('FAIL unexpected exception ', E.ClassName, ': ', E.Message);
      end;
    end;
  finally
    TDirectory.Delete(GRoot, True);
  end;
  Writeln('SUMMARY pass=', GPass, ' fail=', GFail);
  if GFail > 0 then ExitCode:= 1;
end.
