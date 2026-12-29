program ConvRulesModelTests;

{ Self-contained console test runner for the ConvRules.Model DSL model.
  No DUnitX dependency (keeps the utility lean); prints PASS/FAIL per case and
  exits non-zero on any failure so the build/CI can gate on it. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils
  , System.IOUtils
  , System.Classes
  , System.StrUtils
  , Vcl.Dialogs // mbYes ..: OfferButtons
  , System.UITypes // mrYes ..: RaiseRerunPlan's asker
  , System.Generics.Collections
  , System.JSON
  , Winapi.Windows
  , Winapi.Messages // N1: WM_LBUTTONDOWN & co. pin ConvertClickLost's named constants
  , ConvRules.Model in '..\ConvRules.Model.pas'  // dl:unit ConvRules.Model accepted -- the tests read BOOK_DEPTH_DEFAULT to pin the model's own default, so the const travels with the unit under test
  , ConvRules.TextEncoding in '..\ConvRules.TextEncoding.pas'
  , ConvRules.Mappings in '..\ConvRules.Mappings.pas'
  , ConvRules.Units in '..\ConvRules.Units.pas'
  , ConvRules.Casts in '..\ConvRules.Casts.pas'
  , ConvRules.ConvCatalog in '..\ConvRules.ConvCatalog.pas'
  , DRagLint.Core.PageHint in '..\..\..\core\DRagLint.Core.PageHint.pas'
  , DRagLint.Core.SourcePages in '..\..\..\core\DRagLint.Core.SourcePages.pas'
  , DRagLint.Core.Encoding in '..\..\..\core\DRagLint.Core.Encoding.pas'
  , DRagLint.Core.FormText in '..\..\..\core\DRagLint.Core.FormText.pas'
  , DRagLint.Core.JobObject in '..\..\..\core\DRagLint.Core.JobObject.pas'
  , DRagLint.Convert.CastLib in '..\..\..\report\DRagLint.Convert.CastLib.pas'
  , DRagLint.Convert.GlyphExpr in '..\..\..\report\DRagLint.Convert.GlyphExpr.pas'
  , ConvRules.Glyph in '..\ConvRules.Glyph.pas'  // dl:unit ConvRules.Glyph accepted -- the tests read GLYPH_KIND_STITCHED to pin the stitched/to-do split, so the const travels with the unit under test
  , ConvRules.BlockFile in '..\ConvRules.BlockFile.pas'
  , ConvRules.BlockOps in '..\ConvRules.BlockOps.pas'
  , ConvRules.WorkingSet in '..\ConvRules.WorkingSet.pas'
  , ConvRules.Engine in '..\ConvRules.Engine.pas'
  , ConvRules.Platform in '..\ConvRules.Platform.pas'
  , ConvRules.StatusLine in '..\ConvRules.StatusLine.pas'
  , DRagLint.UI.Theme in '..\..\..\common\DRagLint.UI.Theme.pas'
  , ConvRules.Theme in '..\ConvRules.Theme.pas'
  , ConvRules.Usage in '..\ConvRules.Usage.pas'
  , ConvRules.FormTypes in '..\ConvRules.FormTypes.pas'
  , ConvRules.RuleCatalog in '..\ConvRules.RuleCatalog.pas'
  , ConvRules.SkipList in '..\ConvRules.SkipList.pas'
  , ConvRules.UnitPick in '..\ConvRules.UnitPick.pas'
  , ConvRules.UsesHarvest in '..\ConvRules.UsesHarvest.pas'
  , ConvRules.UnitStatus in '..\ConvRules.UnitStatus.pas'
  , ConvRules.UnitMask in '..\ConvRules.UnitMask.pas'
  , ConvRules.WorkList in '..\ConvRules.WorkList.pas'  // dl:unit ConvRules.WorkList accepted -- the tests read the PAS_USE_* statuses and WORK_* texts to pin the unit's own contract, so the consts travel with the unit under test
  , ConvRules.ConvertRun in '..\ConvRules.ConvertRun.pas'
  , ConvRules.ConvertBatch in '..\ConvRules.ConvertBatch.pas'
  , ConvRules.ConvertRunner in '..\ConvRules.ConvertRunner.pas'
  , ConvRules.ConvertRerun in '..\ConvRules.ConvertRerun.pas'
  , ConvRules.ConvertEncoding in '..\ConvRules.ConvertEncoding.pas'
  , ConvRules.QualifyFix in '..\ConvRules.QualifyFix.pas'
  , DRagLint.Core.DirWalk in '..\..\..\core\DRagLint.Core.DirWalk.pas'
  , ConvRules.ConvertRequest in '..\ConvRules.ConvertRequest.pas'  // dl:unit ConvRules.ConvertRequest accepted -- the tests read SCOPE_PROJECT_UNSUPPORTED to pin the refusal text of the contract, so the const travels with the unit under test
  , ConvRules.ValidateScope in '..\ConvRules.ValidateScope.pas'
  , ConvRules.EngineProgress in '..\ConvRules.EngineProgress.pas'  // dl:unit ConvRules.EngineProgress accepted -- the tests read ENGINE_OUTCOME_TIMEOUT / ENGINE_OUTCOME_CANCELLED / PROGRESS_INTERVAL_S to pin the exit-code contract, so the consts travel with the unit under test
  , ConvRules.Inheritance in '..\ConvRules.Inheritance.pas'  // dl:unit ConvRules.Inheritance accepted -- the tests read MAX_CHAIN_DEPTH / OUTSIDE_NO_ANCESTOR / ANALYSIS_CANCELLED / GATE_CANCELLED_TEXT / BINARY_DFM_SIGNATURE to pin the unit's own texts and limits, so the consts travel with the unit under test
  , ConvRules.InheritanceEngine in '..\ConvRules.InheritanceEngine.pas'
  , ConvRules.AncestorOrder in '..\ConvRules.AncestorOrder.pas'
  , ConvRules.InputGate in '..\ConvRules.InputGate.pas'  // dl:unit ConvRules.InputGate accepted -- the tests read GATE_* / LOST_COMMAND_UNNAMED to pin the unit's Win32 numbers and texts, so the consts travel with the unit under test
  , ConvRules.MigrateRules in '..\ConvRules.MigrateRules.pas'  // dl:unit ConvRules.MigrateRules accepted -- the tests read MIGRATE_REFUSAL_* to pin the engine's own sentences, so the consts travel with the unit under test
  , ConvRules.Migrate in '..\ConvRules.Migrate.pas'
  , ConvRules.RuleChains in '..\ConvRules.RuleChains.pas'
  , ConvRules.MigrateRun in '..\ConvRules.MigrateRun.pas'  // dl:unit ConvRules.Migrate accepted -- the tests read REPORT_STATUS_* / MIGRATE_GLOBAL_TEXT to pin the unit's own texts
  , ConvRules.OutputEncoding in '..\ConvRules.OutputEncoding.pas'
  , ConvRules.CapabilityProbe in '..\ConvRules.CapabilityProbe.pas'  // dl:unit ConvRules.CapabilityProbe accepted -- the tests read REQUIRED_ENGINE_VERSION / REDUCED_FEATURES_TEXT to pin the probe's own contract, so the consts travel with the unit under test
  ;

var
  GPass: Integer = 0;
  GFail: Integer = 0;
  GSkip: Integer = 0;
  { Owns every node handed out by ParseAll, so the fixture can return a plain
    TArray<TRuleNode> the caller never has to free. Created on first use, freed once
    at the end of the run. }
  GParseBook: TRuleBook = nil;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  if ACond then
  begin
    Inc(GPass);
    Writeln('PASS  ', AName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL  ', AName, '  ', ADetail);
  end;
end; // procedure

{ A test that could not run because its environment precondition (a real index DB
  or the exe) is absent -- recorded as SKIP, not FAIL, so the model-test suite
  still passes on a machine without the big library indexes. }
procedure Skip(const AName, AReason: string);
begin
  Inc(GSkip);
  Writeln('SKIP  ', AName, '  (', AReason, ')');
end;

{ Case-insensitive membership over a bare-name array (what a picker's Items hold). }
function Contains(const AArr: TArray<string>; const AName: string): Boolean;
var
  S: string;
begin
  for S in AArr do
    if SameText(S, AName) then
      Exit(True);
  Result:= False;
end;

{ Case-insensitive count of a name in a bare-name array. }
function CountOf(const AArr: TArray<string>; const AName: string): Integer;
var
  S: string;
begin
  Result:= 0;
  for S in AArr do
    if SameText(S, AName) then
      Inc(Result);
end;

{ Round-trip: an untouched file must re-emit byte-faithfully (modulo the canonical
  trailing CRLF the model adds per line). }
procedure TestRoundTrip;
const
  SRC = '#convert Unit.TFrom -> Unit.TTo, Unit'#13#10 + '// a hand comment'#13#10 + '; another comment'#13#10 + '#link Text <- Text'#13#10 +
  '#link Style.Font.Size <- Font.Size : IntToStr'#13#10 + '#default Caption = ''untitled'''#13#10 + '#ignore TabOrder'#13#10 + '#remove SessionName'#13#10 +
  '#remove DFM: Origin'#13#10 + '#unuse BDE.DBTables'#13#10 + '#migrate TTransIsolation -> TFDTxIsolation, FireDAC.Stan.Option'#13#10 + 'ukModify -> arUpdate'#13#10 +
  '#note candidates: Color, Sub.Color'#13#10 + ''#13#10;
var
  Book: TRuleBook;
  Out : string   ;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(SRC);
    Out:= Book.SaveToString;
    Check('roundtrip.byte-faithful', Out = SRC, Format('got %d bytes, want %d', [Length(Out), Length(SRC)]));
  finally
    Book.Free;
  end;
end;

procedure TestParseKinds;
var
  Book: TRuleBook;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(
      '#convert A.TFrom -> B.TTo, B'#13#10 + '#link ToP <- FromP'#13#10 + '#link ToC <- FromC : IntToStr'#13#10 + '#default Cap = ''x'''#13#10 + '#ignore Skip'#13#10 +
      '#remove Prop1'#13#10 + '#remove DFM: Prop2'#13#10 + '#unuse SomeUnit'#13#10 + '#note hi'#13#10 + '// c'#13#10 + 'x -> y'#13#10);

    Check('parse.convert.kind', Book.Nodes[0].Kind = rnkConvert);
    Check('parse.convert.from' , Book.Nodes[0].FromType = 'A.TFrom', Book.Nodes[0].FromType);
    Check('parse.convert.to'   , Book.Nodes[0].ToType   = 'B.TTo'  , Book.Nodes[0].ToType  );
    Check('parse.convert.units', Book.Nodes[0].Units    = 'B'      , Book.Nodes[0].Units   );

    Check('parse.link.kind', Book.Nodes[1].Kind = rnkLink);
    Check('parse.link.to'  , Book.Nodes[1].LinkTo   = 'ToP'  , Book.Nodes[1].LinkTo  );
    Check('parse.link.from', Book.Nodes[1].LinkFrom = 'FromP', Book.Nodes[1].LinkFrom);
    Check('parse.link.nocast', Book.Nodes[1].Cast = '', '[' + Book.Nodes[1].Cast + ']');

    Check('parse.link.cast'     , Book.Nodes[2].Cast     = 'IntToStr', Book.Nodes[2].Cast    );
    Check('parse.link.cast.from', Book.Nodes[2].LinkFrom = 'FromC'   , Book.Nodes[2].LinkFrom);

    Check('parse.default.to'   , Book.Nodes[3].DefTo    = 'Cap'  , Book.Nodes[3].DefTo   );
    Check('parse.default.value', Book.Nodes[3].DefValue = '''x''', Book.Nodes[3].DefValue);

    Check('parse.ignore', Book.Nodes[4].IgnorePath = 'Skip', Book.Nodes[4].IgnorePath);

    Check('parse.remove.plain', (Book.Nodes[5].Kind = rnkRemove) and not Book.Nodes[5].RemoveDfmOnly and (Book.Nodes[5].RemoveProp = 'Prop1'));
    Check('parse.remove.dfm', (Book.Nodes[6].Kind = rnkRemove) and Book.Nodes[6].RemoveDfmOnly and (Book.Nodes[6].RemoveProp = 'Prop2'), Book.Nodes[6].RemoveProp);

    Check('parse.unuse', Book.Nodes[7].UnuseUnit = 'SomeUnit', Book.Nodes[7].UnuseUnit);
    Check('parse.note' , Book.Nodes[8].NoteText  = 'hi'      , Book.Nodes[8].NoteText );
    Check('parse.comment', Book.Nodes[9 ].Kind = rnkComment);
    Check('parse.pcre'   , Book.Nodes[10].Kind = rnkPcre   );
  finally
    Book.Free;
  end; // try
end; // procedure

{ A ':' that is NOT a valid cast tail (has a space / dot) must stay in FromPath. }
procedure TestCastGuard;
var
  Book: TRuleBook;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(
      '#link ToP <- From.Path'#13#10 + // dotted path, no cast
      '#link ToP <- FromP : Not A Cast'#13#10); // tail has spaces -> not a cast
    Check('cast.guard.dotted.nocast', Book.Nodes[0].Cast = '', '[' + Book.Nodes[0].Cast + ']');
    Check('cast.guard.dotted.from', Book.Nodes[0].LinkFrom = 'From.Path', Book.Nodes[0].LinkFrom);
    Check('cast.guard.spaces.nocast', Book.Nodes[1].Cast = '', '[' + Book.Nodes[1].Cast + ']');
  finally
    Book.Free;
  end;
end; // procedure

procedure TestBlockHelpers;
var
  Book  : TRuleBook        ;
  Heads : TArray<Integer>  ;
  Links : TArray<TRuleNode>;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString( '#convert A -> B'#13#10 + '#link a <- a'#13#10 + '#link b <- b'#13#10 + '#convert C -> D'#13#10 + '#link c <- c'#13#10);
    Heads:= Book.ConvertHeaders;
    Check('block.headers.count', Length(Heads) = 2, IntToStr(Length(Heads)));
    Links:= Book.LinksForBlock(Heads[0]);
    Check('block.links.first', Length(Links) = 2, IntToStr(Length(Links)));
    Links:= Book.LinksForBlock(Heads[1]);
    Check('block.links.second', Length(Links) = 1, IntToStr(Length(Links)));
  finally
    Book.Free;
  end; // try
end; // procedure

{ Editing a typed field marks the node Dirty and re-emits from fields. }
procedure TestEditReemit;
var
  Book: TRuleBook;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString('#link ToP <- ???'#13#10);
    Book.Nodes[0].LinkFrom:= 'RealSource';
    Book.Nodes[0].Cast    := 'IntToStr';
    Book.Nodes[0].Dirty   := True;
    Check('edit.reemit', Book.Nodes[0].Emit = '#link ToP <- RealSource : IntToStr', Book.Nodes[0].Emit);
  finally
    Book.Free;
  end;
end; // procedure

procedure TestCastClassifier;
begin
  // identity: same family -> no casts, but IsCastable true
  Check('cast.same.int', ValidCasts('Integer', 'Int64') = [], 'expected identity');
  Check('cast.same.castable', IsCastable('Integer', 'Int64' ));
  Check('cast.same.family'  , SameFamily('Double' , 'Single'));

  // numeric -> string
  Check('cast.int2str'  , ValidCasts('Integer', 'string') = [cfIntToStr  ]);
  Check('cast.float2str', ValidCasts('Double' , 'string') = [cfFloatToStr]);

  // string -> numeric (two options each)
  Check('cast.str2int'  , ValidCasts('string', 'Integer') = [cfStrToInt  , cfStrToIntDef  ]);
  Check('cast.str2float', ValidCasts('string', 'Double' ) = [cfStrToFloat, cfStrToFloatDef]);

  // widening / narrowing
  Check('cast.int2float', ValidCasts('Integer', 'Double') = [cfIntToFloat]);
  Check('cast.float2int', ValidCasts('Double', 'Integer') = [cfTrunc, cfRound]);

  // bool -> string
  Check('cast.bool2str', ValidCasts('Boolean', 'string') = [cfBoolToStr]);

  // SAME class/enum type is an identity link -> ALWAYS castable, no cast needed
  Check('cast.sameclass.castable', IsCastable('TFont', 'TFont'));
  Check('cast.sameclass.nocast', ValidCasts('TFont', 'TFont') = []);
  Check('cast.sameenum.castable', IsCastable('TAlignment', 'TAlignment'));
  Check('cast.sameclass.ci'     , IsCastable('tfont'     , 'TFont'     )); // case-insensitive

  // DIFFERENT incompatible types -> blocked
  Check('cast.enum.blocked' , not IsCastable('TAlignment', 'TColor'  ));
  Check('cast.class.blocked', not IsCastable('TFont'     , 'TStrings'));

  // name round-trip
  Check('cast.name.int2str', CastFnName(cfIntToStr) = 'IntToStr', CastFnName(cfIntToStr));
  Check('cast.name.parse'  , CastFnFromName('round') = cfRound);
  Check('cast.name.unknown', CastFnFromName('Bogus') = cfNone );
end; // procedure

{ Unknown-type inference: a property inherited from an unresolved parent comes back
  type='unknown' (e.g. TcxButton.Align). When the same-named From property HAS a
  type, adopt it for both -> the pair becomes an identity link, not blocked. }
procedure TestUnknownTypeInference;
var
  f: string;
  t: string;
begin
  Check('unknown.detect.word' , IsUnknownType('unknown'));
  Check('unknown.detect.empty', IsUnknownType(''       ));
  Check('unknown.detect.ci'   , IsUnknownType('Unknown'));
  Check('unknown.detect.real', not IsUnknownType('TAlign'));

  // To side unknown (the real TabcToggleBtn.Align -> TcxButton.Align case).
  f:= 'TAlign'; t:= 'unknown';
  ResolveUnknownTypes(f, t);
  Check('unknown.infer.to', (f = 'TAlign') and (t = 'TAlign'), Format('[%s/%s]', [f, t]));
  Check('unknown.infer.to.castable', IsCastable(f, t)); // identity now

  // From side unknown (symmetric).
  f:= ''; t:= 'TColor';
  ResolveUnknownTypes(f, t);
  Check('unknown.infer.from', (f = 'TColor') and (t = 'TColor'), Format('[%s/%s]', [f, t]));

  // Both unknown -> ResolveUnknownTypes can't infer (leaves both as-is), but the
  // pair is still same-named-same-unresolved-parent, so IsCastable's identical-name
  // rule treats it as an identity link. That is the intended, useful outcome: two
  // same-named properties both inherited from an unresolved parent are the same
  // member (both Align from TControl), so the link is allowed.
  f:= 'unknown'; t:= 'unknown';
  ResolveUnknownTypes(f, t);
  Check('unknown.both.unresolved', IsUnknownType(f) and IsUnknownType(t));
  Check('unknown.both.identity', IsCastable('unknown', 'unknown'));

  // Known-but-different types are NOT touched (no false identity).
  f:= 'TAlign'; t:= 'TColor';
  ResolveUnknownTypes(f, t);
  Check('unknown.known.untouched', (f = 'TAlign') and (t = 'TColor'));
end; // procedure

{ Parse a real captured proptree/1 JSON fixture (schema stability + leaf fields). }
procedure TestProptreeParse;
var
  FixturePath: string   ;
  Json       : string   ;
  Tree       : TProptree;
  Found      : Boolean  ;
  L          : TPropLeaf;
begin
  FixturePath:= TPath.Combine(ExtractFilePath(ParamStr(0)), 'fixtures\proptree-tfont.json');
  if not TFile.Exists(FixturePath) then
    // fixture lives next to the .dpr when run from the tests dir
    FixturePath:= 'fixtures\proptree-tfont.json';
  if not TFile.Exists(FixturePath) then
  begin
    Check('proptree.fixture.present', False, 'fixture not found: ' + FixturePath);
    Exit;
  end;
  Json:= TFile.ReadAllText(FixturePath);
  Tree:= ParseProptreeJson(Json);
  Check('proptree.roottype', Tree.RootType = 'TFont', Tree.RootType);
  Check('proptree.hasleaves', Length(Tree.Leaves) > 0, IntToStr(Length(Tree.Leaves)));
  // every leaf has a path + a declared_in
  Found:= True;
  for L in Tree.Leaves do
    if (L.Path = '') or (L.DeclaredIn = '') then
      Found:= False;
  Check('proptree.leaves.wellformed', Found);
  // a known scalar leaf: PixelsPerInch : Integer
  Found:= False;
  for L in Tree.Leaves do
    if (L.Path = 'PixelsPerInch') and (L.TypeName = 'Integer') then
      Found:= True;
  Check('proptree.leaf.pixelsperinch', Found);
end; // procedure

{ The real bug: drag-lint appends a "(loaded defaults ...)" line AFTER the JSON.
  The parser must tolerate preamble/trailing noise by slicing the JSON object. }
procedure TestProptreeNoise;
const
  NOISY = '{'#13#10 + '  "schema": "proptree/1",'#13#10 + '  "root_type": "TFoo",'#13#10 + '  "properties": ['#13#10 +
  '    { "path": "Size", "type": "Integer", "declared_in": "U.TFoo",'#13#10 + '      "kind": "scalar", "is_class_typed": false }'#13#10 + '  ]'#13#10 + '}'#13#10 +
  '(loaded defaults from C:\Projects\.drag-lint.json)'#13#10;
var
  Tree: TProptree;
begin
  Tree:= ParseProptreeJson(NOISY);
  Check('proptree.noise.roottype', Tree.RootType = 'TFoo', Tree.RootType);
  Check('proptree.noise.leafcount', Length(Tree.Leaves) = 1, IntToStr(Length(Tree.Leaves)));
  if Length(Tree.Leaves) = 1 then
    Check('proptree.noise.leafpath', Tree.Leaves[0].Path = 'Size', Tree.Leaves[0].Path);
end;

{ A reply with no JSON object raises EProptreeParse (not the root Exception), so a
  caller can catch the malformed reply on its own. }
procedure TestProptreeNotObject;
var
  LClass: string;
begin
  LClass:= '(nothing raised)';
  try
    ParseProptreeJson('engine died');
  except
    on E: Exception do
      LClass:= E.ClassName;
  end;
  Check('proptree.not.object.raises.EProptreeParse', LClass = 'EProptreeParse', LClass);
end;

{ B4 review: the Convert tab asks JobRunsBatched on the job RunConversion receives; a
  scoped job (IDE request) with several units stays per-unit, as the runner decides. }
procedure TestJobRunsBatched;
var
  LJob: TConvertJob;
begin
  LJob:= Default(TConvertJob);
  LJob.Units         := ['A.pas', 'B.pas']; // only the count is read
  LJob.BatchSupported:= True;
  Check('batch.job.whole.unit.on', JobRunsBatched(LJob));
  LJob.Scope.Kind:= skSelected;
  Check('batch.job.scoped.off', not JobRunsBatched(LJob));
  LJob.Scope.Kind   := skWholeUnit;
  LJob.BatchOverride:= 'Off';
  Check('batch.job.env.off', not JobRunsBatched(LJob));
  LJob.BatchOverride:= '';
  LJob.Units        := ['A.pas'];
  Check('batch.job.one.unit.off', not JobRunsBatched(LJob));
end;

{ ENC-N4: a raise on some units no longer drops the whole job to per-unit: the units
  WITHOUT a raise stay batched, only the raised ones (their .pas or sibling .dfm in
  RaiseFiles) run per-unit. }
procedure TestBatchSplit;
var
  LBatched, LPerUnit: TArray<string>;
  LJob              : TConvertJob;
begin
  BatchSplit(['A.pas', 'B.pas', 'C.pas'], [], True, True, '', LBatched, LPerUnit);
  Check('batch.split.noraise.all.batched', (Length(LBatched) = 3) and (Length(LPerUnit) = 0));
  BatchSplit(['A.pas', 'B.pas', 'C.pas', 'D.pas'], ['b.PAS', 'D.dfm'], True, True, '', LBatched, LPerUnit);
  Check('batch.split.mixed.batched', (Length(LBatched) = 2) and (LBatched[0] = 'A.pas') and (LBatched[1] = 'C.pas'));
  Check('batch.split.mixed.perunit', (Length(LPerUnit) = 2) and (LPerUnit[0] = 'B.pas') and (LPerUnit[1] = 'D.pas'));
  BatchSplit(['A.pas', 'B.pas', 'C.pas'], ['B.pas'], True, True, '', LBatched, LPerUnit);
  Check('batch.split.keeps.order.when.two.left', (Length(LBatched) = 2) and (Length(LPerUnit) = 1));
  BatchSplit(['A.pas', 'B.pas', 'C.pas'], ['B.pas', 'C.pas'], True, True, '', LBatched, LPerUnit);
  Check('batch.split.one.left.all.perunit', (Length(LBatched) = 0) and (Length(LPerUnit) = 3) and (LPerUnit[0] = 'A.pas'));
  BatchSplit(['A.pas', 'B.pas'], [], True, False, '', LBatched, LPerUnit);
  Check('batch.split.scoped.all.perunit', (Length(LBatched) = 0) and (Length(LPerUnit) = 2));
  BatchSplit(['A.pas', 'B.pas'], [], True, True, 'off', LBatched, LPerUnit);
  Check('batch.split.env.off.all.perunit', (Length(LBatched) = 0) and (Length(LPerUnit) = 2));
  BatchSplit(['A.pas', 'B.pas'], [], False, True, '', LBatched, LPerUnit);
  Check('batch.split.cap.off.all.perunit', (Length(LBatched) = 0) and (Length(LPerUnit) = 2));
  LJob:= Default(TConvertJob);
  LJob.Units         := ['A.pas', 'B.pas', 'C.pas'];
  LJob.BatchSupported:= True;
  LJob.RaiseFiles    := ['B.pas'];
  Check('batch.split.job.mixed.batched', JobRunsBatched(LJob));
  LJob.RaiseFiles:= ['B.pas', 'C.pas'];
  Check('batch.split.job.one.left.perunit', not JobRunsBatched(LJob));
end;

{ ENC-N4 follow-up: the two parts of a mixed run read as ONE run (one total, steps and
  progress continue), a stop or cancel in the batch part keeps the per-unit part from
  starting, and NotReachedUnits counts rows of both kinds as reached. }
procedure TestMixedRun;
var
  LStep, LOut      : TRunStep;
  LRows, LRowsOut  : TArray<TConvertRow>;
  LSteps           : TArray<TRunStep>;
  LDones, LTotals  : TArray<Integer>;
  LUnitsRan        : Boolean;
  LCancelAnswers   : Integer;
  function RowOf(const AUnit, ABook: string; AStatus: TConvertStatus; AStopped: Boolean): TConvertRow;
  begin
    Result:= Default(TConvertRow);
    Result.UnitPas   := AUnit;
    Result.Book      := ABook;
    Result.Status    := AStatus;
    Result.StoppedRun:= AStopped;
  end;
  function PartOf(const ARowsToGive: TArray<TConvertRow>; AStepNo: Integer; APollCancel: Boolean; ARan: TProc): TMixedPartFn;
  begin
    Result:= function(const AProgress: TConvertProgress; const ACancelled: TFunc<Boolean>; const AOnStep: TRunStepFn): TArray<TConvertRow>
      var
        LS: TRunStep;
        K : Integer;
      begin
        ARan();
        LS:= Default(TRunStep);
        LS.Phase    := rpApply;
        LS.UnitNo   := AStepNo;
        LS.UnitCount:= Length(ARowsToGive);
        LS.TotalElapsedMs:= 5;
        if Assigned(AOnStep) then
          AOnStep(LS);
        if APollCancel and Assigned(ACancelled) then
          ACancelled();
        for K:= 0 to High(ARowsToGive) do
          if Assigned(AProgress) then
            AProgress(ARowsToGive[K], K + 1, Length(ARowsToGive));
        Result:= ARowsToGive;
      end;
  end;
var
  LBatchRan: Boolean;
begin
  // ContinuedStep: unit numbers shift by the earlier part, the run-level 0 stays 0.
  LStep:= Default(TRunStep);
  LStep.UnitNo:= 1;
  LStep.UnitCount:= 2;
  LStep.TotalElapsedMs:= 7;
  LOut:= ContinuedStep(LStep, 3, 5, 100);
  Check('mixed.step.shifted', (LOut.UnitNo = 4) and (LOut.UnitCount = 5) and (LOut.TotalElapsedMs = 107));
  LStep.UnitNo:= 0;
  Check('mixed.step.runlevel.zero', ContinuedStep(LStep, 3, 5, 0).UnitNo = 0);

  // PerUnitPartMayStart
  LRows:= [RowOf('A.pas', 'b', csConverted, False)];
  Check('mixed.mayStart.clean', PerUnitPartMayStart(LRows, False));
  Check('mixed.mayStart.cancel.seen', not PerUnitPartMayStart(LRows, True));
  LRows:= [RowOf('A.pas', 'b', csConfigError, True), RowOf('B.pas', 'b', csConfigError, False)];
  Check('mixed.mayStart.stopped', not PerUnitPartMayStart(LRows, False));

  // RunMixedParts: 2 batched units x 1 book, then 1 per-unit x 1 book: one total of 3, steps 1..3.
  LSteps:= nil; LDones:= nil; LTotals:= nil; LUnitsRan:= False; LBatchRan:= False;
  LRowsOut:= RunMixedParts(2, 1, 1,
    procedure(const ARow: TConvertRow; ADone, ATotal: Integer)
    begin
      LDones := LDones + [ADone];
      LTotals:= LTotals + [ATotal];
    end, nil,
    procedure(const AStep: TRunStep)
    begin
      LSteps:= LSteps + [AStep];
    end,
    PartOf([RowOf('A.pas', 'b', csConverted, False), RowOf('C.pas', 'b', csConverted, False)], 2, False, procedure begin LBatchRan:= True end),
    PartOf([RowOf('B.pas', 'b', csConverted, False)], 1, False, procedure begin LUnitsRan:= True end));
  Check('mixed.run.rows.concatenated', (Length(LRowsOut) = 3) and (LRowsOut[2].UnitPas = 'B.pas'));
  Check('mixed.run.progress.continues', (Length(LDones) = 3) and (LDones[0] = 1) and (LDones[1] = 2) and (LDones[2] = 3));
  Check('mixed.run.one.total', (Length(LTotals) = 3) and (LTotals[0] = 3) and (LTotals[1] = 3) and (LTotals[2] = 3));
  Check('mixed.run.steps.continue', (Length(LSteps) = 2) and (LSteps[0].UnitNo = 2) and (LSteps[1].UnitNo = 3)
    and (LSteps[0].UnitCount = 3) and (LSteps[1].UnitCount = 3));

  // A config stop in the batch part: the per-unit part never starts.
  LUnitsRan:= False; LBatchRan:= False;
  LRowsOut:= RunMixedParts(2, 1, 1, nil, nil, nil,
    PartOf([RowOf('A.pas', 'b', csConfigError, True), RowOf('C.pas', 'b', csConfigError, False)], 1, False, procedure begin LBatchRan:= True end),
    PartOf([RowOf('B.pas', 'b', csConverted, False)], 1, False, procedure begin LUnitsRan:= True end));
  Check('mixed.stop.perunit.not.started', LBatchRan and not LUnitsRan and (Length(LRowsOut) = 2));
  Check('mixed.stop.perunit.notreached', string.Join(',', NotReachedUnits(LRowsOut, ['A.pas', 'B.pas', 'C.pas'], ['b'])) = 'B.pas');

  // A cancel seen in the batch part: the per-unit part never starts.
  LUnitsRan:= False; LBatchRan:= False; LCancelAnswers:= 0;
  LRowsOut:= RunMixedParts(2, 1, 1, nil,
    function: Boolean
    begin
      Inc(LCancelAnswers);
      Result:= True;
    end, nil,
    PartOf([RowOf('A.pas', 'b', csConverted, False)], 1, True, procedure begin LBatchRan:= True end),
    PartOf([RowOf('B.pas', 'b', csConverted, False)], 1, False, procedure begin LUnitsRan:= True end));
  Check('mixed.cancel.perunit.not.started', LBatchRan and not LUnitsRan and (LCancelAnswers = 1));

  // NotReachedUnits on a complete mixed run: batch rows and per-unit rows both count as reached.
  LRows:= [RowOf('A.pas', 'b1', csConverted, False), RowOf('A.pas', 'b2', csConverted, False),
    RowOf('C.pas', 'b1', csConverted, False), RowOf('C.pas', 'b2', csOutOfScope, False),
    RowOf('B.pas', 'b1', csConverted, False), RowOf('B.pas', 'b2', csConverted, False)];
  Check('mixed.notreached.none', Length(NotReachedUnits(LRows, ['A.pas', 'B.pas', 'C.pas'], ['b1', 'b2'])) = 0);
  // ... and when the raised unit's rows are missing it is the one not reached.
  SetLength(LRows, 4);
  Check('mixed.notreached.raised.only', string.Join(',', NotReachedUnits(LRows, ['A.pas', 'B.pas', 'C.pas'], ['b1', 'b2'])) = 'B.pas');
end;

{ proptree/2 (engine schema v17): per-leaf is_writable / visibility / member_kind,
  with proptree/1 back-compat defaults (absent is_writable => True; absent
  member_kind => 'property'; absent visibility => ''). }
procedure TestProptree2Fields;
const
  J2 = '{'#13#10 + '  "schema": "proptree/2",'#13#10 + '  "root_type": "TFoo",'#13#10 + '  "properties": ['#13#10 +
  '    { "path": "Caption", "type": "string", "declared_in": "U.TFoo", "kind": "scalar",'#13#10 +
  '      "is_class_typed": false, "is_writable": true, "visibility": "published", "member_kind": "property" },'#13#10 +
  '    { "path": "Handle", "type": "HWND", "declared_in": "U.TFoo", "kind": "scalar",'#13#10 +
  '      "is_class_typed": false, "is_writable": false, "visibility": "public", "member_kind": "property" },'#13#10 +
  '    { "path": "FBuf", "type": "TBytes", "declared_in": "U.TFoo", "kind": "scalar",'#13#10 +
  '      "is_class_typed": false, "is_writable": true, "visibility": "public", "member_kind": "field" },'#13#10 +
  '    { "path": "Legacy", "type": "Integer", "declared_in": "U.TFoo", "kind": "scalar",'#13#10 + '      "is_class_typed": false }'#13#10 + '  ]'#13#10 + '}'#13#10;
var
  Tree: TProptree;

  function LeafOf(const P: string): TPropLeaf;
  var
    x: TPropLeaf;
  begin
    Result:= Default(TPropLeaf);
    for x in Tree.Leaves do
      if SameText(x.Path, P) then
        Exit(x);
  end;

begin
  Tree:= ParseProptreeJson(J2);
  Check('proptree2.count', Length(Tree.Leaves) = 4, IntToStr(Length(Tree.Leaves)));
  Check('proptree2.caption.writable', LeafOf('Caption').IsWritable);
  Check('proptree2.caption.vis', LeafOf('Caption').Visibility = 'published', LeafOf('Caption').Visibility);
  Check('proptree2.handle.readonly', not LeafOf('Handle').IsWritable);
  Check('proptree2.field.kind', LeafOf('FBuf').MemberKind = 'field', LeafOf('FBuf').MemberKind);
  Check('proptree2.field.writable', LeafOf('FBuf').IsWritable);
  // proptree/1 back-compat: the field-less "Legacy" leaf gets safe defaults.
  Check('proptree2.compat.writable', LeafOf('Legacy').IsWritable);
  Check('proptree2.compat.kind', LeafOf('Legacy').MemberKind = 'property', LeafOf('Legacy').MemberKind);
  Check('proptree2.compat.vis', LeafOf('Legacy').Visibility = '', '[' + LeafOf('Legacy').Visibility + ']');
end; // begin

{ Save must DROP #convert blocks with no #link (empty rules), keep complete ones
  and any leading non-block content. }
procedure TestSaveComplete;
var
  Book   : TRuleBook;
  dropped: Integer  ;
  outp   : string   ;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(
      '// header comment'#13#10 + '#convert A.TFrom -> B.TTo'#13#10 + // complete: has a link
      '#link X <- Y'#13#10 + '#convert C.TFoo -> D.TBar'#13#10 + // EMPTY: no link -> dropped
      '#note nothing mapped yet'#13#10 + '#convert E.TA -> F.TB'#13#10 + // complete
      '#link P <- Q'#13#10);
    outp:= Book.SaveCompleteToString(dropped);
    Check('savecomplete.dropcount', dropped = 1, IntToStr(dropped));
    Check('savecomplete.keeps.comment', Pos('// header comment'        , outp) > 0);
    Check('savecomplete.keeps.first'  , Pos('#convert A.TFrom -> B.TTo', outp) > 0);
    Check('savecomplete.drops.empty', Pos('C.TFoo', outp) = 0, 'empty rule leaked');
    Check('savecomplete.keeps.last', Pos('#convert E.TA -> F.TB', outp) > 0);
  finally
    Book.Free;
  end; // try
end; // procedure

{ ---------------------------------------------------------------------------
  IN-PROCESS PICKER DATASOURCE tests.

  These do NOT poke the DB with a shell `query` -- they drive the SAME code path
  the editor's combo boxes use: a real TEngineAdapter, its ListDescendantsOf /
  ListProjectUnits methods (spawn drag-lint, parse, filter, dedupe). Whatever
  these return is exactly what would populate FCbFrom / FCbTo / FCbUnit. So a
  PASS proves the item survives the exe's own parsing/filtering, not merely that
  the raw DB row exists -- if the code filtered TOvcTable/TTable/VARINSP out, the
  Contains() assert fails here even though the DB has the row.

  The DB sets below are copied from ConvRulesEditor.dpr (FromDbs / ToDbs / the
  project DB the From-Unit picker uses). Skipped (not failed) when the exe or the
  required DBs are absent, so the suite still passes on a lean machine. }
const
  LiveLibDir = 'C:\Projects\.drag-lint\';

function LibWin32: string;
begin
  Result:= LibDbsFor(cpWin32, LiveLibDir)[0];
end;

function LibWin64: string;
begin
  Result:= LibDbsFor(cpWin64, LiveLibDir)[0];
end;

const
  { ORM3's CLIENT project index. It is per-PROJECT and lives in that project's own
    _D-RAG folder: the union DB this used to name (DB\ORM3\drag-lint.sqlite) was
    DELETED in the 2026-08-11 one-DB-per-project migration. A --db that does not
    exist makes the engine exit 2, so every call carrying it fails; resolve with
    `drag-lint resolve-dbs --in <file.pas>` rather than guessing a path. }
  ProjectDb = 'C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite';

const
  /// <summary>Environment variable naming the engine the live tests run, when no
  /// drag-lint.exe sits beside the runner.</summary>
  TEST_ENGINE_ENV = 'CONVRULES_TEST_ENGINE';

/// <summary>The engine the live tests run, chosen EXPLICITLY.</summary>
/// <param name="ARunnerDir">The test runner's folder.</param>
/// <param name="AEnvExe">The value of CONVRULES_TEST_ENGINE ('' when unset).</param>
/// <param name="AWhy">Why the answer is '' (empty otherwise).</param>
/// <returns>ARunnerDir\drag-lint.exe when it exists, else AEnvExe when it names an
/// existing file, else ''. Never third_party\dll-win64 by default: that folder is the
/// live engine the engine stream rebuilds without warning.</returns>
function ChooseTestEngine(const ARunnerDir, AEnvExe: string; out AWhy: string): string;
begin
  AWhy:= '';
  Result:= TPath.Combine(ARunnerDir, 'drag-lint.exe');
  if TFile.Exists(Result) then
    Exit;
  if AEnvExe <> '' then
  begin
    if TFile.Exists(AEnvExe) then
      Exit(AEnvExe);
    AWhy:= Format('%s names %s, which does not exist', [TEST_ENGINE_ENV, AEnvExe]);
    Exit('');
  end;
  AWhy:= Format('no drag-lint.exe beside the runner (%s) and %s is not set -- copy a ' + 'pinned engine beside the runner or name one; live tests SKIP', [ARunnerDir, TEST_ENGINE_ENV]);
  Result:= '';
end; // function
var
  GEngineWhy: string = '';

{ The engine every live test runs (ChooseTestEngine on this runner's folder and
  CONVRULES_TEST_ENGINE). '' when none was named; GEngineWhy then says why. }
function ResolveExe: string;
begin
  Result:= ChooseTestEngine(ExtractFilePath(ParamStr(0)), GetEnvironmentVariable(TEST_ENGINE_ENV), GEngineWhy);
end; // function
{ True if the ORM3 project DB answers a units query -- i.e. it exists AND is at or above
  the exe's own SCHEMA_VERSION. The gate is `>=`, so a NEWER DB is fine; only an OLDER one
  is refused ("index schema vN < vM ... migrate", 0 rows), in which case ORM3-dependent
  live tests SKIP (environment not ready) rather than FAIL, matching the absent-DB policy.

  SAY THE SCHEMA GENERICALLY, NEVER A HARDCODED VERSION. These messages said "pre-v17"
  from the v17 era until 2026-09-15, by which point the engine wanted v22 and ORM3 sat at
  v21. The skip then reported a version pair that had not been current for months, and a
  session debugging it lost time to a message that named the wrong schema with complete
  confidence. The engine prints the real pair; this text must not compete with it. }
function Orm3Queryable(const AExe: string): Boolean;
var
  Adapter: TEngineAdapter;
  Units  : TArray<string>;
  Err    : string        ;
begin
  Result:= False;
  if (AExe = '') or not TFile.Exists(ProjectDb) then
    Exit;
  Adapter:= TEngineAdapter.Create(AExe, [ProjectDb]);
  try
    Result:= Adapter.ListProjectUnits(Units, Err) and (Length(Units) > 0);
  finally
    Adapter.Free;
  end;
end; // function

procedure TestPickerDatasource;
var
  Exe    : string        ;
  Adapter: TEngineAdapter;
  FromSet: TArray<string>;
  ToSet  : TArray<string>;
  Units  : TArray<string>;
  Err    : string        ;
  OK     : Boolean       ;
begin
  Exe:= ResolveExe;
  if Exe = '' then
  begin
    Skip('picker.datasource', 'drag-lint.exe not found');
    Exit;
  end;

  // --- FROM picker: what FCbFrom would hold ---
  // Editor: ListDescendantsOf('TComponent', GEditorFromDbs=[Win32,Win64,proj]).
  if not (TFile.Exists(LibWin32) and TFile.Exists(LibWin64) and TFile.Exists(ProjectDb)) then
    Skip('picker.from.datasource', 'library-Win32/Win64 or ORM3 project db absent')
  else
  begin
    Adapter:= TEngineAdapter.Create(Exe, [LibWin32, LibWin64, ProjectDb]);
    try
      OK:= Adapter.ListDescendantsOf('TComponent', [LibWin32, LibWin64, ProjectDb], FromSet, Err);
      Check('picker.from.query.ok', OK, Err);
      Check('picker.from.nonempty', Length(FromSet) > 100, Format('only %d classes', [Length(FromSet)]));
      // The three the user reported missing -- assert they SURVIVE the exe's
      // parse+dedupe and reach the combo's Items.
      Check('picker.from.has.TOvcTable', Contains(FromSet, 'TOvcTable'), 'Orpheus TOvcTable not in FROM datasource');
      Check('picker.from.has.TTable'   , Contains(FromSet, 'TTable'   ), 'BDE TTable not in FROM datasource'       );
      // Sanity anchors: a plain VCL control + a DevExpress control.
      Check('picker.from.has.TEdit'  , Contains(FromSet, 'TEdit'  ));
      Check('picker.from.has.TcxGrid', Contains(FromSet, 'TcxGrid'));
    finally
      Adapter.Free;
    end; // try
  end; // else

  // --- TO picker: what FCbTo would hold ---
  // Editor: ListDescendantsOf('TControl', GEditorToDbs=[Win64,proj]).
  if not (TFile.Exists(LibWin64) and TFile.Exists(ProjectDb)) then
    Skip('picker.to.datasource', 'library-Win64 or ORM3 project db absent')
  else
  begin
    Adapter:= TEngineAdapter.Create(Exe, [LibWin64, ProjectDb]);
    try
      OK:= Adapter.ListDescendantsOf('TControl', [LibWin64, ProjectDb], ToSet, Err);
      Check('picker.to.query.ok', OK, Err);
      Check('picker.to.has.TcxGrid', Contains(ToSet, 'TcxGrid'));
      // TTable is non-visual (TComponent, not TControl) -> must NOT be a TO option.
      Check('picker.to.excludes.TTable', not Contains(ToSet, 'TTable'), 'non-visual TTable leaked into the TO (target control) datasource');
    finally
      Adapter.Free;
    end;
  end; // else

  // --- From-Unit picker: what FCbUnit would hold ---
  // Editor: ListProjectUnits over the adapter's DBs (project DB carries units).
  if (not TFile.Exists(ProjectDb)) or (not Orm3Queryable(Exe)) then
    Skip('picker.unit.datasource', 'ORM3 project db absent or below the exe schema (re-index)')
  else
  begin
    Adapter:= TEngineAdapter.Create(Exe, [ProjectDb]);
    try
      OK:= Adapter.ListProjectUnits(Units, Err);
      Check('picker.unit.query.ok', OK, Err);
      Check('picker.unit.nonempty', Length(Units) > 100, Format('only %d units', [Length(Units)]));
      // VARINSP was the fixture here until 2026-10-26: it is NOT in Micronite2027's compile
      // closure (absent from the .dpr; its only user, SelectData.pas, is not a member either),
      // so the per-project index correctly leaves it out and this check failed for a fixture
      // reason. AssignGroups is a .dpr member with a .dfm (the fill test below uses it too).
      Check('picker.unit.has.AssignGroups', Contains(Units, 'AssignGroups'), 'AssignGroups not in From-Unit datasource (reindex Micronite2027.dproj)');
    finally
      Adapter.Free;
    end;
  end; // else
end; // procedure

{ ---------------------------------------------------------------------------
  "Fill From-column" datasource -- ListControlTypesInUnit.

  This is the code behind the editor's "Fill From-column" button: given a
  project unit the user picked, it must return the component TYPES declared in
  that unit's form so they can be pre-filled into the grid's From column. The
  bug: for VARINSP it returned [] (nothing appeared). This drives the real
  TEngineAdapter method and asserts the actual components come back. The fixture is
  AssignGroups (a Micronite2027 .dpr member): VARINSP is outside that project's compile
  closure, so ResolveUnitFile finds no file for it and the answer is [] by design.
  Skipped (not failed) when the exe / ORM3 db / AssignGroups.dfm are absent. }
procedure TestFillFromUnit;
const
  // AssignGroups.dfm declares 16 distinct component types (2026-10-26).
  MIN_FORM_TYPES = 10;
var
  Exe    : string        ;
  Adapter: TEngineAdapter;
  Types  : TArray<string>;
  Err    : string        ;
  OK     : Boolean       ;
begin
  Exe:= ResolveExe;
  if (Exe = '') or (not TFile.Exists(ProjectDb))
     // ProjectDb is <CLIENT>\_D-RAG\<name>.sqlite: the form sits in <CLIENT>.
     or (not TFile.Exists(TPath.Combine(TPath.GetDirectoryName(TPath.GetDirectoryName(ProjectDb)), 'AssignGroups.dfm')))
     or (not Orm3Queryable(Exe)) then
  begin
    Skip('fill.from-unit.assigngroups', 'exe / ORM3 db / AssignGroups.dfm absent, or ORM3 below the exe schema');
    Exit;
  end;
  // The editor passes the FROM db set (both libs + project) as the control set
  // source; ListControlTypesInUnit resolves the unit's file via the adapter DBs.
  Adapter:= TEngineAdapter.Create(Exe, [LibWin32, LibWin64, ProjectDb]);
  try
    OK:= Adapter.ListControlTypesInUnit('AssignGroups', [], Types, Err);
    Check('fill.from-unit.ok', OK, Err);
    // The button was silent because this came back empty. It must not.
    Check('fill.from-unit.nonempty', Length(Types) > MIN_FORM_TYPES, Format('AssignGroups returned only %d types (expected its form components)', [Length(Types)]));
    // Concrete components in AssignGroups.dfm: a top-level control, a non-visual
    // component, and a column nested three objects deep.
    Check('fill.from-unit.has.TPanel'         , Contains(Types, 'TPanel'         ));
    Check('fill.from-unit.has.TdxBarManager'  , Contains(Types, 'TdxBarManager'  ));
    Check('fill.from-unit.has.TcxGridDBColumn', Contains(Types, 'TcxGridDBColumn'));
  finally
    Adapter.Free;
  end; // try
end; // procedure

{ ---------------------------------------------------------------------------
  Bare class name -> proptree. The pickers hand GetProptree a BARE class name
  (TabcToggleBtn, TcxButton), but `proptree --qname` needs a UNIT-QUALIFIED name
  (Abcbtn.TabcToggleBtn). The bug: GetProptree passed the bare name straight
  through -> "class not found" (which exits 0) -> empty tree -> the editor showed
  "<Class> is not indexed (no properties found)". After the fix GetProptree
  auto-qualifies a bare, unique class name. Skipped when the exe/libs are absent. }
procedure TestProptreeBareClass;
var
  Exe    : string        ;
  Adapter: TEngineAdapter;
  Tree   : TProptree     ;
  Err    : string        ;
  Note   : string        ;
  OK     : Boolean       ;
begin
  Exe:= ResolveExe;
  if (Exe = '') or (not TFile.Exists(LibWin64)) or (not TFile.Exists(ProjectDb)) then
  begin
    Skip('proptree.bareclass', 'exe / library-Win64 / ORM3 project db absent');
    Exit;
  end;
  Adapter:= TEngineAdapter.Create(Exe, [LibWin32, LibWin64, ProjectDb]);
  try
    // TabcToggleBtn is Abcbtn.TabcToggleBtn -- the exact class the user picked.
    OK:= Adapter.GetProptree('TabcToggleBtn', Tree, Err, Note);
    Check('proptree.bareclass.ok', OK, Err);
    Check('proptree.bareclass.nonempty', Length(Tree.Leaves) > 0, Format('TabcToggleBtn resolved to %d leaves (bug: bare name not qualified)', [Length(Tree.Leaves)]));
    // An already-qualified name must still work (no double-qualify regression).
    OK:= Adapter.GetProptree('Abcbtn.TabcToggleBtn', Tree, Err, Note);
    Check('proptree.qualified.still.ok', OK and (Length(Tree.Leaves) > 0), Err);
  finally
    Adapter.Free;
  end; // try
end; // procedure

{ Live proptree/2: GetProptree at the published surface returns a BOUNDED tree whose
  leaves the parser populated with member_kind, and (published => no fields). Uses
  TcxButton (the user's real target -- fast; other controls can explode without the
  engine's --refs-as-leaves). Skipped when the exe / library-Win64 db is absent. }
procedure TestProptree2Live;
var
  Exe      : string        ;
  Adapter  : TEngineAdapter;
  Tree     : TProptree     ;
  Err      : string        ;
  Note     : string        ;
  OK       : Boolean       ;
  sawField : Boolean       ;
  allKinded: Boolean       ;
  L        : TPropLeaf     ;
begin
  Exe:= ResolveExe;
  if (Exe = '') or (not TFile.Exists(LibWin64)) then
  begin
    Skip('proptree2.live', 'exe / library-Win64 db absent');
    Exit;
  end;
  Adapter:= TEngineAdapter.Create(Exe, [LibWin32, LibWin64, ProjectDb]);
  try
    OK:= Adapter.GetProptree('TcxButton', Tree, Err, Note, 'published');
    if not OK or (Length(Tree.Leaves) = 0) then
    begin
      Skip('proptree2.live', 'TcxButton not resolved at published surface (pre-proptree/2 exe?): ' + Err);
      Exit;
    end;
    // Bounded -- a pathological (refs-expanding) tree would be many thousands of leaves.
    Check('proptree2.live.bounded', Length(Tree.Leaves) < 2000, Format('%d leaves (unbounded? engine --refs-as-leaves missing)', [Length(Tree.Leaves)]));
    // The parser populated member_kind on every leaf...
    allKinded:= True;
    for L in Tree.Leaves do
      if L.MemberKind = '' then
        allKinded:= False;
    Check('proptree2.live.memberkind', allKinded, 'a leaf had empty member_kind');
    // ...and the published surface carries no field members.
    sawField:= False;
    for L in Tree.Leaves do
      if SameText(L.MemberKind, 'field') then
        sawField:= True;
    Check('proptree2.live.nofields', not sawField, 'published surface leaked a field member');
  finally
    Adapter.Free;
  end; // try
end; // procedure

procedure TestPlatform;
const
  LibDir = 'C:\Lib\';
var
  d32  : TArray<string>;
  d64  : TArray<string>;
  dboth: TArray<string>;
  TmpDir: string;
begin
  // ParsePlatform: case-insensitive, default fallback.
  Check('platform.parse.win32'           , ParsePlatform('Win32', cpBoth ) = cpWin32);
  Check('platform.parse.win64'           , ParsePlatform('WIN64', cpBoth ) = cpWin64);
  Check('platform.parse.both'            , ParsePlatform('both' , cpWin32) = cpBoth );
  Check('platform.parse.empty->default'  , ParsePlatform(''     , cpWin64) = cpWin64);
  Check('platform.parse.unknown->default', ParsePlatform('arm'  , cpWin32) = cpWin32);

  // PlatformToStr round-trips the tokens.
  Check('platform.tostr.win32', PlatformToStr(cpWin32) = 'win32');
  Check('platform.tostr.win64', PlatformToStr(cpWin64) = 'win64');
  Check('platform.tostr.both' , PlatformToStr(cpBoth ) = 'both' );

  // LibDbsFor: one lib for a single platform, both for cpBoth (Win32 first).
  d32:= LibDbsFor(cpWin32, LibDir);
  Check('platform.libdbs.win32.count', Length(d32) = 1);
  Check('platform.libdbs.win32.path', d32[0] = 'C:\Lib\library-Win32.sqlite');
  d64:= LibDbsFor(cpWin64, LibDir);
  Check('platform.libdbs.win64.path', (Length(d64) = 1) and (d64[0] = 'C:\Lib\library-Win64.sqlite'));
  dboth:= LibDbsFor(cpBoth, LibDir);
  Check('platform.libdbs.both.count', Length(dboth) = 2);
  Check('platform.libdbs.both.order', (dboth[0] = 'C:\Lib\library-Win32.sqlite') and (dboth[1] = 'C:\Lib\library-Win64.sqlite'));

  // 2.7: the library folder comes from the engine's resolve-dbs answer, not from a path of the build machine.
  Check('platform.libdir.found', LibDirFromEngine('app\App.sqlite'#13#10'idx\library-Win64-D13.sqlite'#13#10) = 'idx');
  Check('platform.libdir.none' , LibDirFromEngine('app\App.sqlite'#13#10'library-of-forms\Forms.sqlite') = '');
  Check('platform.libdir.empty', LibDirFromEngine('') = '');

  // COND-LIBVER: the -D13 name wins when it exists, the legacy name is the fallback.
  // Temp dir only -- never the real C:\Projects\.drag-lint.
  TmpDir:= TPath.Combine(TPath.GetTempPath, 'convlib-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(TmpDir);
  try
    // legacy only -> legacy names
    TFile.WriteAllText(TPath.Combine(TmpDir, 'library-Win32.sqlite'), 'x');
    TFile.WriteAllText(TPath.Combine(TmpDir, 'library-Win64.sqlite'), 'x');
    dboth:= LibDbsFor(cpBoth, TmpDir);
    Check('platform.libdbs.legacy.fallback',
      (dboth[0] = TPath.Combine(TmpDir, 'library-Win32.sqlite'))
      and (dboth[1] = TPath.Combine(TmpDir, 'library-Win64.sqlite')));
    // Win64 gains a -D13 file -> Win64 switches, Win32 stays legacy
    TFile.WriteAllText(TPath.Combine(TmpDir, 'library-Win64-D13.sqlite'), 'x');
    dboth:= LibDbsFor(cpBoth, TmpDir);
    Check('platform.libdbs.d13.preferred',
      dboth[1] = TPath.Combine(TmpDir, 'library-Win64-D13.sqlite'));
    Check('platform.libdbs.d13.other.stays.legacy',
      dboth[0] = TPath.Combine(TmpDir, 'library-Win32.sqlite'));
    // both -D13 present -> both switch (positive control for the preference)
    TFile.WriteAllText(TPath.Combine(TmpDir, 'library-Win32-D13.sqlite'), 'x');
    d32:= LibDbsFor(cpWin32, TmpDir);
    Check('platform.libdbs.d13.win32',
      (Length(d32) = 1) and (d32[0] = TPath.Combine(TmpDir, 'library-Win32-D13.sqlite')));
  finally
    TDirectory.Delete(TmpDir, True);
  end; // try
end; // procedure

procedure TestEngineSetDbs;
var
  eng: TEngineAdapter;
begin
  eng:= TEngineAdapter.Create('drag-lint.exe', ['a.sqlite']);
  try
    Check('engine.dblist.initial', (Length(eng.DbList) = 1) and (eng.DbList[0] = 'a.sqlite'));
    eng.SetDbs(['x.sqlite', 'y.sqlite']);
    Check('engine.setdbs.count', Length(eng.DbList) = 2);
    Check('engine.setdbs.values', (eng.DbList[0] = 'x.sqlite') and (eng.DbList[1] = 'y.sqlite'));
  finally
    eng.Free;
  end;
end; // procedure

{ Platform selection actually re-scopes the FROM picker: TOvcTable (Orpheus) is
  indexed under Win64 only, so a Win64-only FROM DB set lists it and a Win32-only
  set does not -- driven through the exact ListDescendantsOf path the pickers use.
  Skipped (not failed) when the exe or the library DBs are absent. }
procedure TestPlatformRescope;
const
  LibDir = 'C:\Projects\.drag-lint\';
  { ORM3's CLIENT project index. It is per-PROJECT and lives in that project's own
    _D-RAG folder: the union DB this used to name (DB\ORM3\drag-lint.sqlite) was
    DELETED in the 2026-08-11 one-DB-per-project migration. A --db that does not
    exist makes the engine exit 2, so every call carrying it fails; resolve with
    `drag-lint resolve-dbs --in <file.pas>` rather than guessing a path. }
  ProjectDb = 'C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite';
var
  Exe      : string        ;
  eng      : TEngineAdapter;
  win64Only: TArray<string>;
  win32Only: TArray<string>;
  Err      : string        ;
  ok64     : Boolean       ;
  ok32     : Boolean       ;
begin
  Exe:= ResolveExe;
  if (Exe = '') or (not TFile.Exists(LibDbsFor(cpWin64, LibDir)[0]))
     or (not TFile.Exists(LibDbsFor(cpWin32, LibDir)[0]))
     or (not TFile.Exists(ProjectDb)) then
  begin
    Skip('platform.rescope', 'exe, library DBs or ORM3 project db absent');
    Exit;
  end;
  eng:= TEngineAdapter.Create(Exe, LibDbsFor(cpBoth, LibDir) + [ProjectDb]);
  try
    ok64:= eng.ListDescendantsOf('TComponent', LibDbsFor(cpWin64, LibDir) + [ProjectDb], win64Only, Err);
    ok32:= eng.ListDescendantsOf('TComponent', LibDbsFor(cpWin32, LibDir) + [ProjectDb], win32Only, Err);
    Check('platform.rescope.win64.query.ok', ok64, Err);
    Check('platform.rescope.win32.query.ok', ok32, Err);
    // v17 re-indexed both platform libraries to the SAME corpus (equal counts,
    // Orpheus TOvc* now present in both), so platform rescoping no longer yields
    // distinct sets here -- record SKIP rather than assert stale platform facts.
    if Length(win32Only) = Length(win64Only) then
      Skip('platform.rescope.distinct', 'v17 libraries appear unified (win32 count == win64 count)')
    else
    begin
      Check('platform.rescope.win64.has.TOvcTable', Contains(win64Only, 'TOvcTable'));
      Check('platform.rescope.win32<>win64', Length(win32Only) <> Length(win64Only));
    end;
  finally
    eng.Free;
  end; // try
end; // procedure

{ The picker-side platform DEFAULTS (single-sourced in ConvRules.Platform, consumed
  by both ConvRulesEditor.dpr and ConvRules.MainForm's globals).

  FROM defaulted to cpBoth, which put library-Win32.sqlite -- a 9.5 MB fragment of
  the ~1.9 GB corpus, authoritative for nothing -- FIRST in the DB list that
  `proptree` resolves a qname from (first DB that answers wins). Measured
  2026-07-29 the fragment did not in fact shadow anything (identical leaf counts,
  identical 6180-name descendant lists), so this pins the default rather than a
  truncation claim. cpBoth must remain SELECTABLE -- only the default moved. }
procedure TestPlatformDefaults;
const
  LibDir = 'C:\Lib\';
var
  d       : TArray<string>;
  S       : string        ;
  sawWin32: Boolean       ;
  sawWin64: Boolean       ;
begin
  Check('platform.default.from.win64', DEFAULT_FROM_PLATFORM = cpWin64, 'FROM default is ' + PlatformToStr(DEFAULT_FROM_PLATFORM) + ' -- must not union the library-Win32 fragment');
  Check('platform.default.to.win64', DEFAULT_TO_PLATFORM = cpWin64, 'TO default is ' + PlatformToStr(DEFAULT_TO_PLATFORM));

  // The DEFAULT FROM db set must not name the fragment at all.
  d:= LibDbsFor(DEFAULT_FROM_PLATFORM, LibDir);
  sawWin32:= False; sawWin64:= False;
  for S in d do
  begin
    if Pos('library-Win32', S) > 0 then
      sawWin32:= True;
    if Pos('library-Win64', S) > 0 then
      sawWin64:= True;
  end;
  Check('platform.default.from.excludes.win32.fragment', not sawWin32, 'the default FROM db set still lists library-Win32.sqlite');
  Check('platform.default.from.includes.win64', sawWin64, 'the default FROM db set does not list library-Win64.sqlite');

  // cpBoth is still reachable: the ABILITY to union deliberately was not removed.
  Check('platform.both.still.parses', ParsePlatform('both', cpWin64) = cpBoth);
  Check('platform.both.still.unions', Length(LibDbsFor(cpBoth, LibDir)) = 2);

  // The platform combos set ItemIndex := Ord(<platform>) over items (Win32,Win64,
  // Both) and read it back as TConvPlatform(ItemIndex). Changing a default only
  // stays consistent while that round-trip holds for the value chosen.
  Check(
    'platform.default.from.itemindex.inrange', (Ord(DEFAULT_FROM_PLATFORM) >= Ord(cpWin32)) and (Ord(DEFAULT_FROM_PLATFORM) <= Ord(cpBoth)),
    Format('Ord=%d', [Ord(DEFAULT_FROM_PLATFORM)]));
  Check('platform.default.from.itemindex.roundtrips', TConvPlatform(Ord(DEFAULT_FROM_PLATFORM)) = DEFAULT_FROM_PLATFORM);
  Check('platform.default.to.itemindex.roundtrips'  , TConvPlatform(Ord(DEFAULT_TO_PLATFORM  )) = DEFAULT_TO_PLATFORM  );
end; // procedure

{ The engine watchdog must sit ABOVE the slowest call the editor can issue, not
  inside it. At 30000 ms it was below legitimate work on two paths: ValidateText
  (convert-validate) measured 29.83 s -- essentially ON the bound -- and the
  pre-fix proptree call measured 20.11 s warm here and 74-79 s on a colder index.
  Pure: asserts the constant, because the failure mode is a value chosen too small.
  The floor is 3x the slowest measured live call, not the value itself, so tuning
  180000 up or down stays free while a return to 30000 does not. }
procedure TestEngineTimeoutHeadroom;
begin
  Check(
    'engine.timeout.above.slowest.recorded.call', ENGINE_TIMEOUT_MS >= 90000,
    Format('ENGINE_TIMEOUT_MS=%d ms; the slowest call the editor issues measured ' + '29.83 s (convert-validate) and a pre-fix proptree call took 74-79 s on a ' + 'cold index, so a watchdog at or below that fires on legitimate work', [ENGINE_TIMEOUT_MS])
  );
end;

{ GetProptree must pass --refs-as-leaves. A TComponent-typed property is a
  REFERENCE to a separate component, not an owned sub-object; recursing into it
  invents targets that cannot be assigned (Action.ActionComponent.Name,
  Action.Components.Tag) and is what made the walk unbounded.

  Checked through the real GetProptree path, by consequence rather than by
  inspecting the command line: with the flag TcxButton has a bare 'Action' leaf and
  NOTHING beneath it (measured 0 'Action.*' paths, vs 8 without the flag), while
  owned TPersistent sub-objects are still expanded -- the latter guards against
  "fixing" the cost with --depth 1, which drops 523 of 696 leaves, all nested.
  Skipped when the exe / library-Win64 db is absent. }
{ A HARD engine failure during class-name resolution must be REPORTED, not swallowed.

  ResolveClassQName calls QueryJsonFor and discards its error: `if not QueryJsonFor(...)
  then Exit;` returns the BARE name unchanged. That treats "zero hits" (exit 1) and
  "the engine could not run" (exit 2, e.g. a --db that does not exist) as the same
  outcome. The bare name then reaches proptree, which -- unlike query -- tolerates a
  nonexistent --db and answers from the rest, so it runs happily and reports
  "class not found: <Type>".

  That is how a DEAD DB PATH surfaced as a message about the CLASS. It cost a whole
  debugging session on 2026-09-09: 12 tests failed naming picker/proptree/class,
  and the actual cause was one stale constant naming an index deleted in August.

  The assertion is not "it fails" -- it already failed. It is that the message names
  the CAUSE. Uses a deliberately absent DB alongside a good one, which is exactly the
  shape that misled us: query refuses the list outright while proptree accepts it. }
{ A unit to convert need not be a MEMBER of the project. The From Unit box accepts
  an absolute path to a loose .pas/.dfm pair, and ListControlTypesInUnit has to read
  that .dfm directly.

  Why this needs its own test: ResolveUnitFile answers by asking the index
  (`query --name`), and a project DB holds only that project's members -- so a
  browsed file resolves to NOTHING. The failure is silent and reads as a property of
  the FORM rather than of the lookup: ListControlTypesInUnit returns True with zero
  types, and the UI reports "No form components found", which is exactly what a
  genuinely empty form looks like. }
{ The conversion catalog: "what can this property become?".

  Every pre-existing cast API answers the PAIR question (is From->To allowed),
  because every existing caller already knew both ends. The user picking a From
  property knows only one, so the catalog is the only thing that can populate a
  list of targets. These cases pin the three sources it merges. }
procedure TestConvCatalog;
var
  Defs : TArray<TCastDef>;
  Enums: TArray<TEnumDef>;
  Opts : TArray<TConvOption>;

  function Find(const ATo: string; out AOpt: TConvOption): Boolean;
  var
    o: TConvOption;
  begin
    for o in Opts do
      if SameText(o.ToType, ATo) then
      begin
        AOpt := o;
        Exit(True);
      end;
    AOpt := Default(TConvOption);
    Result := False;
  end;

var
  Opt: TConvOption;
begin
  // The real shipped library, built inline so the test does not depend on a file.
  SetLength(Defs, 1);
  Defs[0].Name        := 'AssignGraphic';
  Defs[0].Accepts     := ['TPicture', 'TBitmap', 'TGraphic'];
  Defs[0].Yields      := ['TdxSmartGlyph'];
  Defs[0].PasTemplate := '{dst}.Assign({src});';

  SetLength(Enums, 1);
  Enums[0].Name     := 'ButtonLayout';
  Enums[0].FromType := 'Vcl.Buttons.TButtonLayout';
  Enums[0].ToType   := 'dxCore.TdxButtonLayout';

  // 1. An unresolved type cannot be reasoned about -> no options, not a guess.
  Opts := ConversionsFor('', Defs, Enums);
  Check('convcat.empty.type', Length(Opts) = 0, IntToStr(Length(Opts)));
  Opts := ConversionsFor('unknown', Defs, Enums);
  Check('convcat.unknown.type', Length(Opts) = 0, IntToStr(Length(Opts)));

  // 2. A class with no library cast still offers itself: TFont <- TFont is a
  //    legal identity #link, and the pool must not look empty for it.
  // The two follow-up assertions FOLD IN the Find, deliberately. Default(TConvOption)
  // has Kind = ckIdentity (ordinal 0) and CastName = '' -- exactly what identity
  // expects -- so `Find(...); Check(Opt.Kind = ckIdentity)` PASSES when nothing was
  // found at all. Measured: both passed against the empty stub. An assertion that
  // cannot fail is worse than no assertion.
  Opts := ConversionsFor('TFont', Defs, Enums);
  Check('convcat.identity.present', Find('TFont', Opt), 'identity missing');
  Check('convcat.identity.kind', Find('TFont', Opt) and (Opt.Kind = ckIdentity),
    ConvKindLabel(Opt.Kind));
  Check('convcat.identity.nocast', Find('TFont', Opt) and (Opt.CastName = ''),
    Opt.CastName);

  // 3. Scalars come from ConvRules.Casts, and only the ones that REALLY exist.
  Opts := ConversionsFor('Integer', Defs, Enums);
  Check('convcat.int.to.string', Find('string', Opt), 'Integer->string missing');
  Check('convcat.int.to.string.kind', Opt.Kind = ckScalar, ConvKindLabel(Opt.Kind));
  Check('convcat.int.to.double', Find('Double', Opt), 'Integer->Double missing');

  // Boolean converts to string ONLY. Listing Integer/Byte here would be an
  // aspiration: the user could pick a target the engine cannot honour.
  Opts := ConversionsFor('Boolean', Defs, Enums);
  Check('convcat.bool.to.string', Find('string', Opt), 'Boolean->string missing');
  Check('convcat.bool.no.integer', not Find('Integer', Opt),
    'Boolean->Integer is not a real cast and must not be offered');

  // 4. The class cast the owner needs, from BOTH accepted source types.
  Opts := ConversionsFor('TPicture', Defs, Enums);
  Check('convcat.picture.glyph', Find('TdxSmartGlyph', Opt), 'TPicture->TdxSmartGlyph missing');
  Check('convcat.picture.kind', Opt.Kind = ckClass, ConvKindLabel(Opt.Kind));
  Check('convcat.picture.castname', Opt.CastName = 'AssignGraphic', Opt.CastName);
  Check('convcat.picture.detail', Pos('Assign', Opt.Detail) > 0, Opt.Detail);

  Opts := ConversionsFor('TBitmap', Defs, Enums);
  Check('convcat.bitmap.glyph', Find('TdxSmartGlyph', Opt), 'TBitmap->TdxSmartGlyph missing');
  Check('convcat.bitmap.castname', Opt.CastName = 'AssignGraphic', Opt.CastName);

  // 5. Enum casts are matched on the DECLARED from-type of the enum block.
  Opts := ConversionsFor('Vcl.Buttons.TButtonLayout', Defs, Enums);
  Check('convcat.enum.present', Find('dxCore.TdxButtonLayout', Opt), 'enum target missing');
  Check('convcat.enum.kind', Opt.Kind = ckEnum, ConvKindLabel(Opt.Kind));
  Check('convcat.enum.castname', Opt.CastName = 'ButtonLayout', Opt.CastName);

  // 6. The rendered row is what the UI list shows.
  Opts := ConversionsFor('TPicture', Defs, Enums);
  Find('TdxSmartGlyph', Opt);
  Check('convcat.text.hastype', Pos('TdxSmartGlyph', ConvOptionText(Opt)) > 0, ConvOptionText(Opt));
  Check('convcat.text.hascast', Pos('AssignGraphic', ConvOptionText(Opt)) > 0, ConvOptionText(Opt));
end;

{ 1.27.0 VALUE casts in the catalog (StripDB). A value cast keeps the type and
  changes the value, so its target type is the From type itself -- and the old
  one-entry-per-target-type dedupe let identity `string [same]` swallow it
  (measured on the re-pin probe 2026-10-11). Parsed from the SHIPPED castlib
  beside the test engine (the pin's), else the repo copy it is deployed from. }
procedure TestConvCatalogValueCast;
var
  P   : string;
  Lib : TCastLib;
  Opts: TArray<TConvOption>;
  Opt : TConvOption;

  function FindCast(const ACastName: string; out AOpt: TConvOption): Boolean;
  var
    o: TConvOption;
  begin
    for o in Opts do
      if SameText(o.CastName, ACastName) then
      begin
        AOpt := o;
        Exit(True);
      end;
    AOpt := Default(TConvOption);
    Result := False;
  end;

begin
  P := '';
  if ResolveExe <> '' then
    P := TPath.Combine(ExtractFilePath(ResolveExe), 'casts.castlib');
  if (P = '') or not TFile.Exists(P) then
    P := TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)),
      '..\..\..\..\docs\examples\convrules\casts.castlib'));
  if not TFile.Exists(P) then
  begin
    Skip('catalog.value.cast', 'casts.castlib not found: ' + P);
    Exit;
  end;
  Lib := ParseCastLib(P);

  Opts := ConversionsFor('string', Lib.Casts, Lib.Enums);
  Check('catalog.value.cast.offered', FindCast('StripDB', Opt)
    and (Opt.Kind = ckValue) and SameText(Opt.ToType, 'string'),
    Format('%d option(s); StripDB kind=%s to=%s from %s',
      [Length(Opts), ConvKindLabel(Opt.Kind), Opt.ToType, P]));
  Check('catalog.value.cast.identity.kept', (Length(Opts) > 0)
    and (Opts[0].Kind = ckIdentity) and SameText(Opts[0].ToType, 'string')
    and (Opts[0].CastName = ''),
    'identity string [same] must stay first');

  Opts := ConversionsFor('TPicture', Lib.Casts, Lib.Enums);
  Check('catalog.class.cast.not.value', FindCast('AssignGraphic', Opt)
    and (Opt.Kind = ckClass), ConvKindLabel(Opt.Kind));

  Opts := ConversionsFor('Integer', Lib.Casts, Lib.Enums);
  Check('catalog.value.cast.not.for.integer', not FindCast('StripDB', Opt),
    'StripDB accepts string only');
end;

{ C-1: the picker offers StripDB for the string ALIAS TFileName. `accepts` is an
  exact-name match (no alias walk), so the REPO castlib lists TFileName beside
  string; the control proves the old `accepts string` list does not offer it. }
procedure TestConvCatalogTFileNameStripDB;
const
  OLD_LIB = 'cast StripDB'#13#10 + '  accepts string'#13#10 + '  yields  string'#13#10 +
    '  value   strip-db'#13#10 + 'end'#13#10;
var
  P   : string;
  Lib : TCastLib;
  Defs: TArray<TCastDef>;

  function Offers(const ADefs: TArray<TCastDef>; const AFrom: string): Boolean;
  var
    o: TConvOption;
  begin
    for o in ConversionsFor(AFrom, ADefs, Lib.Enums) do
      if SameText(o.CastName, 'StripDB') and (o.Kind = ckValue) then
        Exit(True);
    Result := False;
  end;

begin
  Defs := LoadCastLibText(OLD_LIB);
  Check('catalog.tfilename.control.old.string', Offers(Defs, 'string'), 'old list offers string');
  Check('catalog.tfilename.control.old.notfilename', not Offers(Defs, 'TFileName'),
    'old `accepts string` must NOT offer TFileName');
  P := TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)),
    '..\..\..\..\docs\examples\convrules\casts.castlib'));
  if not TFile.Exists(P) then
  begin
    Skip('catalog.tfilename.repo', 'casts.castlib not found: ' + P);
    Exit;
  end;
  Lib := ParseCastLib(P);
  Check('catalog.tfilename.repo.offered', Offers(Lib.Casts, 'TFileName'), P);
  Check('catalog.tfilename.repo.string.kept', Offers(Lib.Casts, 'string'), P);
end;

procedure TestControlTypesFromNonProjectUnit;
var
  Exe    : string        ;
  Dir    : string        ;
  Pas    : string        ;
  Dfm    : string        ;
  Adapter: TEngineAdapter;
  Types  : TArray<string>;
  Err    : string        ;
  OK     : Boolean       ;
  Found  : Boolean       ;
begin
  Exe:= ResolveExe;
  if Exe = '' then
  begin
    Skip('browseunit.types', 'engine exe absent');
    Exit;
  end;

  Dir:= TPath.Combine(TPath.GetTempPath, 'convrules_browseunit_test');
  TDirectory.CreateDirectory(Dir);
  Pas:= TPath.Combine(Dir, 'LooseUnit.pas');
  Dfm:= TPath.Combine(Dir, 'LooseUnit.dfm');
  try
    TFile.WriteAllText(Pas, 'unit LooseUnit;'#13#10 + 'interface'#13#10 + 'implementation'#13#10 + 'end.'#13#10);
    TFile.WriteAllText(
      Dfm, 'object LooseForm: TLooseForm'#13#10 + '  object Grid1: TOvcTable'#13#10 + '  end'#13#10 + '  object Btn1: TabcToggleBtn'#13#10 + '  end'#13#10 + 'end'#13#10);

    // No --db at all: the point is that this path must NOT need the index.
    Adapter:= TEngineAdapter.Create(Exe, []);
    try
      OK:= Adapter.ListControlTypesInUnit(Pas, nil, Types, Err);
      Check('browseunit.types.ok', OK, 'reading a loose unit must not error: ' + Err);
      // THREE, not two: the ROOT `object LooseForm: TLooseForm` is itself an
      // `object <Name>: <TType>` line, so the form's own class is in the list
      // alongside the two components. That is the documented contract -- every
      // DFM object -- and the pre-existing VARINSP test relies on it too. Pinned
      // here because a first draft of this test asserted 2 and failed against
      // CORRECT code.
      Check('browseunit.types.count', Length(Types) = 3, Format('expected 3 DFM object types (root form + 2 components), got %d', [Length(Types)]));
      Found:= False;
      for var t in Types do
        if SameText(t, 'TOvcTable') then
          Found:= True;
      Check('browseunit.types.names', Found, 'the .dfm component classes must come back for a NON-project unit');
      Found:= False;
      for var t in Types do
        if SameText(t, 'TabcToggleBtn') then
          Found:= True;
      Check('browseunit.types.names.second', Found, 'every component class must come back, not just the first');
    finally
      Adapter.Free;
    end; // try
  finally
    if TFile.Exists(Pas) then
      TFile.Delete(Pas);
    if TFile.Exists(Dfm) then
      TFile.Delete(Dfm);
  end; // try
end; // procedure

procedure TestResolveHardFailureIsReported;
var
  Exe    : string        ;
  Adapter: TEngineAdapter;
  Tree   : TProptree     ;
  Err    : string        ;
  Note   : string        ;
  OK     : Boolean       ;
const
  AbsentDb = 'C:\Projects\NO_SUCH_DB_convrules_resolve_test.sqlite';
begin
  Exe:= ResolveExe;
  if (Exe = '') or (not TFile.Exists(LibWin64)) then
  begin
    Skip('resolve.harderror', 'exe / library-Win64 db absent');
    Exit;
  end;
  if TFile.Exists(AbsentDb) then
  begin
    Skip('resolve.harderror', 'the deliberately-absent db path exists');
    Exit;
  end;
  Adapter:= TEngineAdapter.Create(Exe, [LibWin64, AbsentDb]);
  try
    OK:= Adapter.GetProptree('TabcToggleBtn', Tree, Err, Note);
    Check('resolve.harderror.fails', not OK, 'a broken --db list must not succeed');
    // The whole point: the message must not blame the class for a config fault.
    Check('resolve.harderror.not.classnotfound', Pos('class not found', Err) = 0, 'misleading -- blames the class for a dead --db: ' + Err);
    Check('resolve.harderror.names.cause', Pos('exit 2', Err) > 0, 'error must name the failing engine call: ' + Err);
  finally
    Adapter.Free;
  end;
end; // procedure

procedure TestProptreeRefsAsLeavesLive;
var
  Exe      : string        ;
  Adapter  : TEngineAdapter;
  Tree     : TProptree     ;
  Err      : string        ;
  Note     : string        ;
  L        : TPropLeaf     ;
  nUnder   : Integer       ;
  nNested  : Integer       ;
  sawAction: Boolean       ;
begin
  Exe:= ResolveExe;
  if (Exe = '') or (not TFile.Exists(LibWin64)) then
  begin
    Skip('proptree.refsasleaves', 'exe / library-Win64 db absent');
    Exit;
  end;
  Adapter:= TEngineAdapter.Create(Exe, LibDbsFor(DEFAULT_FROM_PLATFORM, 'C:\Projects\.drag-lint\') + [ProjectDb]);
  try
    if not Adapter.GetProptree('cxButtons.TcxButton', Tree, Err, Note, 'published')
       or (Length(Tree.Leaves) = 0) then
    begin
      Skip('proptree.refsasleaves', 'TcxButton did not resolve: ' + Err);
      Exit;
    end;
    nUnder:= 0; nNested:= 0; sawAction:= False;
    for L in Tree.Leaves do
    begin
      if SameText(L.Path, 'Action') then
        sawAction:= True;
      if L.Path.StartsWith('Action.', True) then
        Inc(nUnder);
      if Pos('.', L.Path) > 0 then
        Inc(nNested);
    end;
    Check('proptree.refsasleaves.reference.is.a.leaf', sawAction, 'no bare "Action" leaf -- expected the reference itself to be emitted');
    Check('proptree.refsasleaves.not.recursed', nUnder = 0, Format('%d "Action.*" paths -- --refs-as-leaves is not being passed', [nUnder]));
    Check(
      'proptree.refsasleaves.owned.still.expanded', nNested > 0,
      'no dotted paths at all -- owned sub-objects were flattened away too ' + '(--depth 1 would do this, and it is not an acceptable substitute)');
  finally
    Adapter.Free;
  end; // try
end; // procedure

{ ACCEPTANCE (the goal the whole proptree effort was for): for a TcxButton TARGET,
  Name, Tag, Left and Top must APPEAR in the To pool and be ASSIGNABLE.

  Driven through the editor's own layers, not a hand-rolled query:
    * appear  = ConvRules.Engine.GetProptree(...,'published') emits the leaf AND
                Leaf.IsWritable -- exactly the two conditions RefreshPool filters
                the To pool on (the rest of RefreshPool is the already-assigned set
                and the user's text/type filters).
    * assignable = ConvRules.Casts.IsCastable(fromType, toType), the predicate
                behind MainForm.CanCast, plus LeafWritable -- the two gates
                AssignFromPool applies before it will create a #link.
  The FROM counterpart is Vcl.StdCtrls.TButton (a plain VCL button -> TcxButton is
  the archetypal conversion); its four properties carry the same declared types.
  Also asserts the types are not 'unknown', which is what a broken cx ancestry used
  to yield for every VCL-inherited property. Skipped when the exe/db are absent. }
procedure TestAcceptanceTcxButtonToPool;
const
  Wanted: array[0..3] of string = ('Name', 'Tag', 'Left', 'Top');
var
  Exe      : string        ;
  Adapter  : TEngineAdapter;
  Note     : string        ;
  ToTree   : TProptree     ;
  FromTree : TProptree     ;
  Err      : string        ;
  i        : Integer       ;
  L        : TPropLeaf     ;
  inPool   : Boolean       ;
  ToType   : string        ;
  FromType : string        ;
begin
  Exe:= ResolveExe;
  if (Exe = '') or (not TFile.Exists(LibWin64)) then
  begin
    Skip('acceptance.tcxbutton', 'exe / library-Win64 db absent');
    Exit;
  end;
  Adapter:= TEngineAdapter.Create(Exe, LibDbsFor(DEFAULT_FROM_PLATFORM, 'C:\Projects\.drag-lint\') + [ProjectDb]);
  try
    if not Adapter.GetProptree('cxButtons.TcxButton', ToTree, Err, Note, 'published')
       or (Length(ToTree.Leaves) = 0) then
    begin
      Skip('acceptance.tcxbutton', 'TcxButton did not resolve: ' + Err);
      Exit;
    end;
    if not Adapter.GetProptree('Vcl.StdCtrls.TButton', FromTree, Err, Note, 'published')
       or (Length(FromTree.Leaves) = 0) then
    begin
      Skip('acceptance.tcxbutton', 'TButton (FROM counterpart) did not resolve: ' + Err);
      Exit;
    end;
    for i:= Low(Wanted) to High(Wanted) do
    begin
      // (1) present in the To tree AND writable => RefreshPool puts it in the pool.
      inPool:= False; ToType:= '';
      for L in ToTree.Leaves do
        if SameText(L.Path, Wanted[i]) then
        begin
          ToType:= L.TypeName;
          inPool:= L.IsWritable;
          Break;
        end;
      Check(
        'acceptance.tcxbutton.pool.' + Wanted[i], inPool,
        Format('%s is absent from the TcxButton published surface, or is read-only, ' + 'so the To pool cannot offer it', [Wanted[i]]));
      Check(
        'acceptance.tcxbutton.type.known.' + Wanted[i], not IsUnknownType(ToType),
        Format('%s has type "%s" -- an unresolved ancestry loses the type and blocks ' + 'every cast decision', [Wanted[i], ToType]));

      // (2) assignable from the plausible FROM counterpart, via the editor's gate.
      FromType:= '';
      for L in FromTree.Leaves do
        if SameText(L.Path, Wanted[i]) then begin FromType:= L.TypeName; Break; end;
      Check('acceptance.tcxbutton.from.has.' + Wanted[i], FromType <> '', Format('TButton.%s not found -- cannot judge assignability', [Wanted[i]]));
      Check(
        'acceptance.tcxbutton.assignable.' + Wanted[i], (FromType <> '') and IsCastable(FromType, ToType),
        Format('TButton.%s (%s) -> TcxButton.%s (%s) rejected by IsCastable', [Wanted[i], FromType, Wanted[i], ToType]));
    end; // for
  finally
    Adapter.Free;
  end; // try
end; // procedure

{ PropCellText single-sources the 'Path : Type' cell rendering used by the grid's
  From column, the grid's To column and the To pool. The To column showed a BARE
  path until 2026-07-30, so a To leaf's type was invisible exactly where the
  assignment decision is made. These pin the contract the three call sites share,
  including the separator that PathOfGridCell/TypeOfCell split back on. }
procedure TestPropCellText;
var
  S: string ;
  P: Integer;
begin
  Check('propcell.path.and.type', PropCellText('Left', 'Integer') = 'Left : Integer', PropCellText('Left', 'Integer'));
  Check('propcell.dotted.path.kept', PropCellText('Colors.Button.Text', 'TColor') = 'Colors.Button.Text : TColor', PropCellText('Colors.Button.Text', 'TColor'));

  // A blank type must NOT leave a dangling ' : ' -- an unresolved ancestor yields
  // an empty type, and 'Left : ' would read as a type named nothing.
  Check('propcell.blank.type.no.separator', PropCellText('Left', '') = 'Left', PropCellText('Left', ''));
  Check('propcell.whitespace.type.no.separator', PropCellText('Left', '   ') = 'Left', '[' + PropCellText('Left', '   ') + ']');

  // The separator must survive the split the readers perform (PathOfGridCell /
  // TypeOfCell live in the form unit and split on this exact ' : ').
  S:= PropCellText('Tag', 'NativeInt');
  P:= Pos         (' : ', S          );
  Check('propcell.separator.roundtrips.path', (P > 0) and (Copy(S, 1, P - 1) = 'Tag'), S);
  Check('propcell.separator.roundtrips.type', (P > 0) and (Copy(S, P + 3, Length(S)) = 'NativeInt'), S);

  // A path that already contains a colon must not be re-split by the readers at
  // the wrong place: the FIRST ' : ' is the separator.
  Check('propcell.first.separator.wins', Pos(' : ', PropCellText('A', 'B')) = 2, PropCellText('A', 'B'));
end; // procedure

{ Pure theme model. The IDE stores its theme at HKCU\Software\Embarcadero\BDS\<ver>\
  Theme, value 'Theme' (observed: 'Dark'). Only 'Dark' means dark; every other value,
  including absent/garbage, means light -- a wrong guess here makes the editor unreadable,
  so the default is the safe one. ExamineRowColor derives the used-row marking from the
  ACTIVE window colour, because the old hard-coded $00D8F5D8 is invisible on a dark style. }
procedure TestThemeModel;
begin
  Check('theme.ide.dark'   , IdeThemeToMode('Dark' ) = tmDark , 'Dark'            );
  Check('theme.ide.dark.ci', IdeThemeToMode('dArK' ) = tmDark , 'case-insensitive');
  Check('theme.ide.light'  , IdeThemeToMode('Light') = tmLight, 'Light'           );
  Check('theme.ide.gray'   , IdeThemeToMode('Gray' ) = tmLight, 'Gray is not dark');
  Check('theme.ide.empty'  , IdeThemeToMode(''     ) = tmLight, 'absent -> light' );
  Check('theme.ide.garbage', IdeThemeToMode('Zzz'  ) = tmLight, 'unknown -> light');

  // An explicit preference must WIN over whatever the IDE says.
  Check('theme.pref.light.wins'  , ResolveThemeMode(tpLight    , 'Dark' ) = tmLight);
  Check('theme.pref.dark.wins'   , ResolveThemeMode(tpDark     , 'Light') = tmDark );
  Check('theme.pref.follow'      , ResolveThemeMode(tpFollowIde, 'Dark' ) = tmDark );
  Check('theme.pref.follow.light', ResolveThemeMode(tpFollowIde, 'Light') = tmLight);

  // The marking must DIFFER from the background it sits on, in both modes -- that is
  // the whole contract. Equality here means an invisible highlight.
  Check('theme.examine.light.differs', ExamineRowColor($00FFFFFF, tmLight) <> $00FFFFFF);
  Check('theme.examine.dark.differs' , ExamineRowColor($00202020, tmDark ) <> $00202020);
  Check('theme.examine.modes.differ', ExamineRowColor($00FFFFFF, tmLight) <> ExamineRowColor($00FFFFFF, tmDark), 'light and dark must not produce the same marking');
  Check('theme.examine.light.exact', ExamineRowColor($00FFFFFF, tmLight) = $00D8FFD8, IntToHex(ExamineRowColor($00FFFFFF, tmLight), 6));

  Check('theme.pref.roundtrip.follow', StrToThemePref(ThemePrefToStr(tpFollowIde), tpLight) = tpFollowIde);
  Check('theme.pref.roundtrip.dark'  , StrToThemePref(ThemePrefToStr(tpDark     ), tpLight) = tpDark     );
  Check('theme.pref.unknown.default', StrToThemePref('nonsense', tpFollowIde) = tpFollowIde);
end; // procedure

procedure TestUnitDirectives;
const
  SRC = '#use imcFOLDERS'#13#10 + '#useswap FOLDERDEF -> imcFOLDERS'#13#10 + '#useswap ovcTable -> cxGrid, cxGridDBTableView'#13#10;
var
  Book : TRuleBook        ;
  Units: TArray<TRuleNode>;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(SRC);
    Check('unit.use.kind', Book.Nodes[0].Kind = rnkUse);
    Check('unit.use.unit', Book.Nodes[0].UseUnit = 'imcFOLDERS', Book.Nodes[0].UseUnit);
    Check('unit.swap.kind', Book.Nodes[1].Kind = rnkUseSwap);
    Check('unit.swap.old', Book.Nodes[1].SwapOld = 'FOLDERDEF', Book.Nodes[1].SwapOld);
    Check('unit.swap.new1', (Length(Book.Nodes[1].SwapNew) = 1) and (Book.Nodes[1].SwapNew[0] = 'imcFOLDERS'));
    Check('unit.swap.multi',(Length(Book.Nodes[2].SwapNew) = 2) and (Book.Nodes[2].SwapNew[0] = 'cxGrid') and (Book.Nodes[2].SwapNew[1] = 'cxGridDBTableView'));
    Check('unit.roundtrip', Book.SaveToString = SRC, Format('got %d want %d', [Length(Book.SaveToString), Length(SRC)]));
    Units:= Book.UnitNodes;
    Check('unit.gather.count', Length(Units) = 3, IntToStr(Length(Units)));
  finally
    Book.Free;
  end; // try
end; // procedure

procedure TestUnitSets;
var
  Book : TRuleBook         ;
  S    : TUnitSets         ;
  Pairs: TArray<TConvPair> ;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString( '#convert A.TFrom -> B.TTo, cxButtons'#13#10 + '#use cxButtons'#13#10 + '#useswap FOLDERDEF -> imcFOLDERS'#13#10 + '#unuse cxButtons'#13#10);
    S:= NormalizeUnitSets(Book);
    Check('norm.add.has.cxButtons' , Contains(S.Adds, 'cxButtons' ));
    Check('norm.add.has.imcFOLDERS', Contains(S.Adds, 'imcFOLDERS'));
    Check('norm.add.dedup', CountOf(S.Adds, 'cxButtons') = 1, IntToStr(CountOf(S.Adds, 'cxButtons')));
    Check('norm.remove.has.FOLDERDEF', Contains(S.Removes, 'FOLDERDEF'));
    Check('norm.conflict.addwins', Contains(S.Conflicts, 'cxButtons') and not Contains(S.Removes, 'cxButtons'));
  finally
    Book.Free;
  end; // try

  SetLength(Pairs, 1);
  Pairs[0].FromType:= 'Abcbtn.TabcToggleBtn';
  Pairs[0].ToType  := 'cxButtons.TcxButton';
  S:= DeriveUnits(
    Pairs,
    function(const ATypeName: string): string begin if ATypeName.StartsWith('cxButtons') then Exit('cxButtons'); if ATypeName.StartsWith('Abcbtn') then Exit('Abcbtn'); Result:= ''; end
  );
  Check('derive.add'   , Contains(S.Adds   , 'cxButtons'));
  Check('derive.remove', Contains(S.Removes, 'Abcbtn'   ));

  // Both types of a pair, or of two pairs, may be in one unit: the converted form needs it, so it is not removed.
  Pairs:= [Pairs[0], Default(TConvPair), Default(TConvPair)];
  Pairs[1].FromType:= 'Vcl.StdCtrls.TLabel';
  Pairs[1].ToType  := 'Vcl.StdCtrls.TStaticText';
  Pairs[2].FromType:= 'CXBUTTONS.TOldButton';
  Pairs[2].ToType  := 'cxEdit.TcxTextEdit';
  S:= DeriveUnits(Pairs, function(const ATypeName: string): string begin Result:= ATypeName.Substring(0, ATypeName.LastIndexOf('.')); end);
  Check('derive.one.unit.not.removed', not Contains(S.Removes, 'Vcl.StdCtrls') and Contains(S.Adds, 'Vcl.StdCtrls'), string.Join(',', S.Removes));
  Check('derive.unit.of.two.pairs.not.removed', not Contains(S.Removes, 'cxButtons'), string.Join(',', S.Removes));
  Check('derive.other.unit.still.removed', Contains(S.Removes, 'Abcbtn'), string.Join(',', S.Removes));
end; // procedure

{ MissingUnitNodes: what auto-derive inserts is only what the book does not
  already say, so a replacement made twice adds its unit rules once. }
procedure TestMissingUnitNodes;
var
  Book: TRuleBook;
  S   : TUnitSets;
  M   : TUnitSets;
begin
  S:= Default(TUnitSets);
  S.Adds   := ['CXEDIT', 'cxGrid'];
  S.Removes:= ['ovcef', 'OvcBase'];
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString('#use cxEdit'#13#10 + '#unuse Ovcef'#13#10);
    M:= MissingUnitNodes(Book, S);
    Check('units.missing.adds.skip.present', string.Join(',', M.Adds) = 'cxGrid', string.Join(',', M.Adds));
    Check('units.missing.removes.skip.present', string.Join(',', M.Removes) = 'OvcBase', string.Join(',', M.Removes));
  finally
    Book.Free;
  end; // try
  // Positive control: with nothing in the book, nothing is filtered out.
  Book:= TRuleBook.Create;
  try
    M:= MissingUnitNodes(Book, S);
    Check('units.missing.empty.book.keeps.all', (Length(M.Adds) = 2) and (Length(M.Removes) = 2), Format('%d/%d', [Length(M.Adds), Length(M.Removes)]));
  finally
    Book.Free;
  end; // try
end; // procedure

{ ConvRules.UnitPick: the unit picker's two filters. The form unit is outside
  this runner's closure, so every rule it applies is pinned here. }
procedure TestUnitPickFilter;
var
  All: TArray<string>;
  F  : TUnitFilter   ;
  R  : TArray<string>;
begin
  All:= ['cxGrid', 'cxEdit', 'dxBar', 'System.SysUtils', 'Vcl.Forms', 'CXLIB'];
  F:= Default(TUnitFilter);
  R:= FilterUnits(All, F);
  Check('unitpick.filter.empty.keeps.all', Length(R) = Length(All), IntToStr(Length(R)));

  F.NameText:= 'GRID';
  R:= FilterUnits(All, F);
  Check('unitpick.filter.name.substring.nocase', string.Join(',', R) = 'cxGrid', string.Join(',', R));

  F.NameText:= '';
  F.Search  := 'cx*';
  F.Mode    := usmWildcard;
  R:= FilterUnits(All, F);
  Check('unitpick.filter.wildcard', string.Join(',', R) = 'cxGrid,cxEdit,CXLIB', string.Join(',', R));

  F.NameText:= 'edit';
  R:= FilterUnits(All, F);
  Check('unitpick.filter.name.and.search', string.Join(',', R) = 'cxEdit', string.Join(',', R));

  // A mask is a whole-name match, like a file mask: 'Grid' alone matches nothing.
  F.NameText:= '';
  F.Search  := 'Grid';
  R:= FilterUnits(All, F);
  Check('unitpick.filter.wildcard.wholename', Length(R) = 0, string.Join(',', R));

  F.Search:= '^(dx|vcl)';
  F.Mode  := usmRegex;
  R:= FilterUnits(All, F);
  Check('unitpick.filter.regex.nocase', string.Join(',', R) = 'dxBar,Vcl.Forms', string.Join(',', R));
  Check('unitpick.search.regex.valid', IsValidUnitSearch(F.Search, usmRegex));

  F.Search:= '([';
  Check('unitpick.search.regex.invalid', not IsValidUnitSearch(F.Search, usmRegex));
  R:= FilterUnits(All, F);
  Check('unitpick.filter.regex.invalid.ignored', Length(R) = Length(All), IntToStr(Length(R)));

  F.Search:= '[cx';
  F.Mode  := usmWildcard;
  Check('unitpick.search.wildcard.invalid', not IsValidUnitSearch(F.Search, usmWildcard));
  R:= FilterUnits(All, F);
  Check('unitpick.filter.wildcard.invalid.ignored', Length(R) = Length(All), IntToStr(Length(R)));
  Check('unitpick.search.empty.valid', IsValidUnitSearch('', usmRegex) and IsValidUnitSearch('', usmWildcard));
end; // procedure

{ ConvRules.UnitPick.AddPickedUnit: the replacement picker's accumulator. A
  double-click adds, with no confirmation, so the list itself must refuse the
  noise -- blanks, repeats, and the old unit named as its own replacement. }
procedure TestUnitPickMulti;
var
  R: TArray<string>;
begin
  R:= AddPickedUnit(nil, '  Vcl.Forms ', 'Forms');
  Check('unitpick.multi.add.trims', string.Join(',', R) = 'Vcl.Forms', string.Join(',', R));
  R:= AddPickedUnit(R, 'Vcl.Controls', 'Forms');
  Check('unitpick.multi.add.keeps.order', string.Join(',', R) = 'Vcl.Forms,Vcl.Controls', string.Join(',', R));
  R:= AddPickedUnit(R, 'VCL.FORMS', 'Forms');
  Check('unitpick.multi.add.dedupe.nocase', string.Join(',', R) = 'Vcl.Forms,Vcl.Controls', string.Join(',', R));
  R:= AddPickedUnit(R, '   ', 'Forms');
  Check('unitpick.multi.add.blank.ignored', Length(R) = 2, IntToStr(Length(R)));
  // The reported defect: the replacement must never become (or equal) the old unit.
  R:= AddPickedUnit(R, 'forms', 'Forms');
  Check('unitpick.multi.add.old.refused', string.Join(',', R) = 'Vcl.Forms,Vcl.Controls', string.Join(',', R));
  // Positive control: with no old unit to exclude, the same name is accepted.
  R:= AddPickedUnit(nil, 'Forms', '');
  Check('unitpick.multi.add.no.exclude', string.Join(',', R) = 'Forms', string.Join(',', R));
end; // procedure

{ TRuleBook.Snapshot is the unsaved-changes baseline (Task 3's guard): equal
  snapshots = nothing Save would change. Dirty is NOT that signal -- it is a
  per-node re-emit flag, never cleared by Save and blind to deletions. }
procedure TestBookSnapshot;
const
  SRC     = '#useswap OldA -> NewA' + sLineBreak + '#unuse OldB' + sLineBreak;
  SRC_DEL = '#useswap OldA -> NewA' + sLineBreak;
  SRC_ADD = SRC + '#use NewC' + sLineBreak;
var
  Book : TRuleBook;
  Other: TRuleBook;
  Base : string;
begin
  Book := TRuleBook.Create;
  Other:= TRuleBook.Create;
  try
    Book.LoadFromString(SRC);
    Base:= Book.Snapshot;
    Check('book.snapshot.stable', Book.Snapshot = Base, Base);
    Check('book.snapshot.nonempty', Pos('#unuse OldB', Base) > 0, Base);

    Other.LoadFromString(SRC_DEL);
    Check('book.snapshot.delete.differs', Other.Snapshot <> Base, Other.Snapshot);

    Other.LoadFromString(SRC_ADD);
    Check('book.snapshot.add.differs', Other.Snapshot <> Base, Other.Snapshot);

    // Edit in place: the same book, one node changed and marked for re-emit.
    Book.UnitNodes[0].SwapNew:= ['NewA', 'NewD'];
    Book.UnitNodes[0].Dirty  := True;
    Check('book.snapshot.edit.differs', Book.Snapshot <> Base, Book.Snapshot);
  finally
    Other.Free;
    Book.Free;
  end; // try
end; // procedure

const
  { The engine's own refusal line, verbatim (DRagLint.Refactor.TextEdit.pas:452,
    Writeln(ErrOutput, ...)): the editor's capture appends stderr AFTER stdout,
    so it follows the apply/1 document, before the "(loaded defaults ...)" line. }
  HALF_DFM_LINE  = 'drag-lint: refused 74 edit(s) to C:\fix\DMREADINGS.dfm -- overlapping delete ranges (an engine defect; the file is left unchanged)';
  HALF_OK_JSON   = '{"schema":"apply/1","mode":"apply","ok":true,"error":"","refused":false,"reason":"","rule_errors":[],"edits_count":74,' +
    '"converted":["tblReadings: TTable -> TFDTable"],"todos":[],"reemit_notes":[],"warnings":[],"items":[],"component_part":"applied"}';
  HALF_EDITS     = 74;  // edits_count in HALF_OK_JSON, and the N of HALF_DFM_LINE
  HALF_DEFAULTS  = '(loaded defaults from C:\Projects\.drag-lint.json)';
  { Engine 1.25.1+ (coordinator contract, 2026-10-06): the refusal is checked before
    any write -- exit 1, ok=false, nothing written. The text-mode line, verbatim: }
  NEW_REFUSED_LINE = 'ERROR: refused 74 edit(s) to C:\fix\DMREADINGS.dfm -- overlapping delete ranges (an engine defect) -- unit not changed, nothing written';
  NEW_REFUSED_JSON = '{"schema":"apply/1","mode":"apply","ok":false,"error":"refused 74 edit(s) to C:\\fix\\DMREADINGS.dfm -- overlapping delete ranges (an engine defect) -- unit not changed, nothing written",' +
    '"refused":false,"reason":"","rule_errors":[],"edits_count":74,"converted":[],"todos":[],"reemit_notes":[],"warnings":[],"items":[]}';
  NEW_REFUSED_NOTE = 'engine refused the unit as an engine defect (.dfm edits refused: 74 edit(s), overlapping delete ranges) -- unit not changed, nothing written';

{ The half-apply guard (2026-10-06): convert-apply reported ok=true / exit 0 while
  its applier refused the .dfm's edit set -- only the stderr line says so. }
procedure TestApplyHalfWritten;
var
  Row: TApplyRow;
begin
  Row:= ParseApplyJson(HALF_OK_JSON + sLineBreak + HALF_DFM_LINE + sLineBreak + HALF_DEFAULTS + sLineBreak, APPLY_FEATURES_ALL);
  Check('half.parse.still.ok', Row.Ok and (Row.EditsCount = HALF_EDITS), Row.Error);
  Check('half.parse.refusal.read', (Length(Row.EditRefusals) = 1) and (Row.EditRefusals[0] = HALF_DFM_LINE), string.Join(' | ', Row.EditRefusals));
  Check('half.detected', ApplyHalfWritten(Row));
  Check('half.note', HalfWrittenNote(Row) = 'engine left the unit half-converted (.dfm edits refused: 74 edit(s), overlapping delete ranges) -- restored from backup; engine fix pending', HalfWrittenNote(Row));
  // The same line BEFORE the document (another capture order) reads the same.
  Row:= ParseApplyJson(HALF_DFM_LINE + sLineBreak + HALF_OK_JSON, APPLY_FEATURES_ALL);
  Check('half.detected.before.document', Row.Ok and ApplyHalfWritten(Row), string.Join(' | ', Row.EditRefusals));
  // An ordinary success: nothing refused, nothing half-written.
  Row:= ParseApplyJson(HALF_OK_JSON + sLineBreak + HALF_DEFAULTS, APPLY_FEATURES_ALL);
  Check('half.ordinary.success', Row.Ok and (Length(Row.EditRefusals) = 0) and not ApplyHalfWritten(Row), string.Join(' | ', Row.EditRefusals));
  // The phrase inside an unrelated warning is not the applier's refusal line.
  Row:= ParseApplyJson(StringReplace(HALF_OK_JSON, '"warnings":[]',
    '"warnings":["line 12: warning: Fields: overlapping delete ranges are not a property"]', []), APPLY_FEATURES_ALL);
  Check('half.phrase.in.warning.no.trigger', Row.Ok and not ApplyHalfWritten(Row), string.Join(' | ', Row.EditRefusals));
  // The applier's line carried in warnings[] (a later engine) counts, once.
  Row:= ParseApplyJson(StringReplace(HALF_OK_JSON, '"warnings":[]',
    '"warnings":["' + StringReplace(HALF_DFM_LINE, '\', '\\', [rfReplaceAll]) + '"]', []) + sLineBreak + HALF_DFM_LINE, APPLY_FEATURES_ALL);
  Check('half.in.warnings.once', ApplyHalfWritten(Row) and (Length(Row.EditRefusals) = 1), string.Join(' | ', Row.EditRefusals));
  // A failed row is not "half-written": it fails on its own already.
  Row:= ParseApplyJson('{"schema":"apply/1","ok":false,"error":"boom","rule_errors":[]}' + sLineBreak + HALF_DFM_LINE, APPLY_FEATURES_ALL);
  Check('half.not.ok.is.plain.failure', (not Row.Ok) and not ApplyHalfWritten(Row));
  // Both files refused: one part each, in order.
  Row:= ParseApplyJson(HALF_OK_JSON + sLineBreak + HALF_DFM_LINE + sLineBreak +
    'drag-lint: refused 3 edit(s) to C:\fix\DMREADINGS.pas -- overlapping delete ranges (an engine defect; the file is left unchanged)', APPLY_FEATURES_ALL);
  Check('half.note.two.files', HalfWrittenNote(Row) = 'engine left the unit half-converted (.dfm edits refused: 74 edit(s), overlapping delete ranges; ' +
    '.pas edits refused: 3 edit(s), overlapping delete ranges) -- restored from backup; engine fix pending', HalfWrittenNote(Row));

  // --- engine 1.25.1+: the plan is checked BEFORE any write; ok=false, exit 1, nothing written ---
  Row:= ParseApplyJson(NEW_REFUSED_JSON + sLineBreak + HALF_DEFAULTS, APPLY_FEATURES_ALL);
  Check('editset.new.read.from.error', (not Row.Ok) and (not Row.Refused) and (Row.RuleErrorCount = 0) and ApplyEditSetRefused(Row) and not ApplyHalfWritten(Row),
    string.Join(' | ', Row.EditRefusals));
  Check('editset.new.note', EditSetRefusedNote(Row) = NEW_REFUSED_NOTE, EditSetRefusedNote(Row));
  // The same line on stderr (text-mode prefix 'ERROR: ') after a generic document.
  Row:= ParseApplyJson('{"schema":"apply/1","ok":false,"error":"","rule_errors":[]}' + sLineBreak + NEW_REFUSED_LINE, APPLY_FEATURES_ALL);
  Check('editset.new.read.from.stderr', ApplyEditSetRefused(Row) and (EditSetRefusedNote(Row) = NEW_REFUSED_NOTE), string.Join(' | ', Row.EditRefusals));
  // An ordinary failure is not an edit-set refusal.
  Row:= ParseApplyJson('{"schema":"apply/1","ok":false,"error":"boom","rule_errors":[]}', APPLY_FEATURES_ALL);
  Check('editset.plain.failure.no', not ApplyEditSetRefused(Row));
  // The pattern is case-insensitive and takes 'edit', 'edits' and 'edit(s)'.
  Row:= ParseApplyJson('{"schema":"apply/1","ok":false,"error":"","rule_errors":[]}' + sLineBreak +
    'Error: Refused 1 edit to C:\fix\DMREADINGS.dfm -- overlapping delete ranges (an engine defect) -- unit not changed, nothing written', APPLY_FEATURES_ALL);
  Check('editset.variant.case.singular', ApplyEditSetRefused(Row) and (Pos('.dfm edits refused: 1 edit(s)', EditSetRefusedNote(Row)) > 0), string.Join(' | ', Row.EditRefusals));
end; // procedure

{ ConvRules.ConvertRun -- every decision the Convert tab makes before or after
  an engine call. The tab and the runner only execute what these return. }
procedure TestConvertRun;
var
  Existing: TArray<string>;
  Probe   : TFileProbe;
  Books   : TArray<TBookEntry>;
  Pre     : TPreflight;
  Row     : TApplyRow;
  Errs    : TArray<string>;
  Dir     : string;
  Srcs    : TArray<string>;
  Lock    : TFileStream;
  Raised  : string;
const
  BOOK_COUNT = 3; // convert-only, units-only, mixed
  JSON_EDITS = 3; // edits_count in the first apply/1 document
begin
  // --- SharedBackupPaths: one above the highest existing N; gaps not reused ---
  Existing:= [];
  Probe:= function(const APath: string): Boolean
    begin
      Result:= MatchText(APath, Existing);
    end;
  Srcs:= SharedBackupPaths(['x\A.pas'], Probe);
  Check('convertrun.bck.first', string.Join(',', Srcs) = 'x\A.pas.BCK1', string.Join(',', Srcs));
  Existing:= ['x\A.pas.BCK1', 'x\A.pas.BCK3'];
  Srcs:= SharedBackupPaths(['x\A.pas'], Probe);
  Check('convertrun.bck.above.highest', string.Join(',', Srcs) = 'x\A.pas.BCK4', string.Join(',', Srcs));
  // Another unit's backups never count.
  Srcs:= SharedBackupPaths(['x\B.pas', 'x\B.dfm'], Probe);
  Check('convertrun.bck.per.file', string.Join(',', Srcs) = 'x\B.pas.BCK1,x\B.dfm.BCK1', string.Join(',', Srcs));
  // One N per UNIT: its .pas and .dfm restore points pair up by number.
  Existing:= ['x\X.pas.BCK1', 'x\X.dfm.BCK3'];
  Srcs:= SharedBackupPaths(['x\X.pas', 'x\X.dfm'], Probe);
  Check('convertrun.bck.shared.n', string.Join(',', Srcs) = 'x\X.pas.BCK4,x\X.dfm.BCK4', string.Join(',', Srcs));

  // --- BookKindOfText ---
  Check('convertrun.kind.empty'   , BookKindOfText('// only a comment') = bkEmpty);
  Check('convertrun.kind.convert' , BookKindOfText('#convert A.TX -> B.TY, B' + sLineBreak + '#link P <- P') = bkConvertOnly);
  Check('convertrun.kind.units'   , BookKindOfText('#useswap Forms -> Vcl.Forms') = bkUnitsOnly);
  Check('convertrun.kind.mixed'   , BookKindOfText('#unuse Bde.DBTables' + sLineBreak + '#convert A.TX -> B.TY, B' + sLineBreak + '#link P <- P') = bkMixed);

  // --- MoveEntry: order is application order ---
  SetLength(Books, BOOK_COUNT);
  Books[0].Path:= 'a';
  Books[1].Path:= 'b';
  Books[2].Path:= 'c';
  Books:= MoveEntry(Books, 2, -1);
  Check('convertrun.move.up', (Books[1].Path = 'c') and (Books[2].Path = 'b'), Books[0].Path + Books[1].Path + Books[2].Path);
  Books:= MoveEntry(Books, 0, -1);
  Check('convertrun.move.clamped', Books[0].Path = 'a', Books[0].Path);

  // --- Preflight ---
  SetLength(Books, BOOK_COUNT);
  Books[0].Path:= 'Conv.rules';
  Books[0].Checked:= True;
  Books[0].Kind:= bkConvertOnly;
  Books[1].Path:= 'Units.rules';
  Books[1].Checked:= True;
  Books[1].Kind:= bkUnitsOnly;
  Books[2].Path:= 'Mixed.rules';
  Books[2].Checked:= True;
  Books[2].Kind:= bkMixed;
  // The index is a list of FILE PATHS (the project DB's files table).
  Pre:= Preflight(Books, ['p\U1.pas'], ['p\U1.pas'], False, True);
  Check('convertrun.pre.ok', Pre.Ok, string.Join(' | ', Pre.Problems));
  Check('convertrun.pre.units.only.skipped', string.Join(',', Pre.Runnable) = 'Conv.rules,Mixed.rules', string.Join(',', Pre.Runnable));
  Check('convertrun.pre.notes', Length(Pre.Notes) = 2, string.Join(' | ', Pre.Notes));
  Pre:= Preflight(Books, ['p\U1.pas'], ['p\U1.pas'], True, True);
  Check('convertrun.pre.units.supported', Length(Pre.Runnable) = BOOK_COUNT, string.Join(',', Pre.Runnable));
  Pre:= Preflight(Books, ['p\U1.pas', 'p\Loose.pas'], ['P\u1.PAS'], False, True);
  Check('convertrun.pre.unindexed.refused', (not Pre.Ok) and (Pos('Loose', string.Join(' ', Pre.Problems)) > 0), string.Join(' | ', Pre.Problems));
  Check('convertrun.pre.index.nocase', Pos('U1', string.Join(' ', Pre.Problems)) = 0, string.Join(' | ', Pre.Problems));
  // The migration case: the project indexes ITS OWN U1.pas; a same-named unit
  // from another tree is not indexed -- the engine finds the .dfm by path.
  Pre:= Preflight(Books, ['m2022\U1.pas'], ['p\U1.pas'], False, True);
  Check('convertrun.pre.same.name.foreign.path', (not Pre.Ok) and (Pos('U1.pas', string.Join(' ', Pre.Problems)) > 0), string.Join(' | ', Pre.Problems));
  Books[0].Checked:= False;
  Books[1].Checked:= False;
  Books[2].Checked:= False;
  Pre:= Preflight(Books, ['p\U1.pas'], ['p\U1.pas'], False, True);
  Check('convertrun.pre.no.book', not Pre.Ok, string.Join(' | ', Pre.Problems));
  Books[0].Checked:= True;
  Pre:= Preflight(Books, [], ['p\U1.pas'], False, True);
  Check('convertrun.pre.no.unit', not Pre.Ok, string.Join(' | ', Pre.Problems));

  // --- BookOrderNote (D2 Q6): Book-2 listed before the BDE book ---
  Check('convertrun.order.book2.first', Pos('before', BookOrderNote(['c\convrules\DataDB-to-FireDAC.rules', 'c\convrules\BDE-to-FireDAC.rules'])) > 0,
    BookOrderNote(['c\convrules\DataDB-to-FireDAC.rules', 'c\convrules\BDE-to-FireDAC.rules']));
  Check('convertrun.order.bde.first', BookOrderNote(['c\BDE-to-FireDAC.rules', 'c\DataDB-to-FireDAC.rules']) = '');
  Check('convertrun.order.book2.alone', BookOrderNote(['c\DataDB-to-FireDAC.rules']) = '');
  Check('convertrun.order.nocase', BookOrderNote(['x\datadb-to-firedac.RULES', 'x\bde-to-firedac.rules', 'x\Other.rules']) <> '');
  Check('convertrun.order.other.books', BookOrderNote(['x\Other.rules', 'x\BDE-to-FireDAC.rules']) = '');
  // --- UnappliedClassNotes (C-PRECHECK-UNAPPLIED): a ruled class this run does not apply ---
  begin
    var LDfm: string:= 'object F: TF' + #13#10 + '  object T1: TTable' + #13#10 + '  end' + #13#10 + '  object T2: TTable' + #13#10 + '  end' + #13#10
      + '  inherited T3: Data.DB.TTable' + #13#10 + '  object B: TButton' + #13#10 + '  end' + #13#10 + 'end' + #13#10;
    var LBde: string:= '#convert TTable -> TFDTable' + #13#10;
    var LNotes: TArray<string>:= UnappliedClassNotes(['#convert TButton -> TcxButton'], [LBde], ['A.dfm', 'B.dfm'], [LDfm, LDfm]);
    Check('convertrun.unapplied.reported', (Length(LNotes) = 1) and (Pos('TTable: 6 component(s) in 2 .dfm', LNotes[0]) = 1), string.Join(' | ', LNotes));
    Check('convertrun.unapplied.applied.silent', Length(UnappliedClassNotes([LBde], [], ['A.dfm'], [LDfm])) = 0);
    Check('convertrun.unapplied.noRule.silent', Length(UnappliedClassNotes([], [], ['A.dfm'], [LDfm])) = 0);
    Check('convertrun.unapplied.otherClass.silent', Length(UnappliedClassNotes([], ['#convert TQuery -> TFDQuery'], ['A.dfm'], [LDfm])) = 0);
    Check('convertrun.unapplied.noDfm', Length(UnappliedClassNotes([], [LBde], [], [])) = 0);
  end;
  Books:= [Default(TBookEntry), Default(TBookEntry)];
  Books[0].Path:= 'c\DataDB-to-FireDAC.rules';
  Books[0].Checked:= True;
  Books[0].Kind:= bkConvertOnly;
  Books[1].Path:= 'c\BDE-to-FireDAC.rules';
  Books[1].Checked:= True;
  Books[1].Kind:= bkMixed;
  Pre:= Preflight(Books, ['p\U1.pas'], ['p\U1.pas'], True, True);
  Check('convertrun.order.preflight.note', Pre.Ok and (Length(Pre.Notes) = 1) and (Pos('BDE book', Pre.Notes[0]) > 0), string.Join(' | ', Pre.Notes));
  Books[1].Checked:= False;
  Pre:= Preflight(Books, ['p\U1.pas'], ['p\U1.pas'], True, True);
  Check('convertrun.order.preflight.unchecked.bde', Length(Pre.Notes) = 0, string.Join(' | ', Pre.Notes));
  // --- ParseApplyJson (schema apply/1) ---
  Row:= ParseApplyJson('{"schema":"apply/1","ok":true,"error":"","rule_errors":[],"edits_count":3,' +
    '"converted":["Label1: TLabel -> TStaticText"],"access_sites":[],"creator_sites":[],' +
    '"todos":["t1"],"reemit_notes":["n1"],"warnings":["w1"],"items":[]}', APPLY_FEATURES_ALL);
  Check('convertrun.json.ok', Row.Ok and (Row.EditsCount = JSON_EDITS) and (Length(Row.Converted) = 1));
  Check('convertrun.json.remainder', string.Join(',', Row.Remainder) = 't1,n1,w1', string.Join(',', Row.Remainder));
  Row:= ParseApplyJson('{"schema":"apply/1","ok":false,"error":"","rule_errors":[{"line":7,"message":"link ToPath not found"}],' +
    '"edits_count":0,"converted":[],"access_sites":[],"creator_sites":[],"todos":[],"reemit_notes":[],"warnings":[],"items":[]}', APPLY_FEATURES_ALL);
  Check('convertrun.json.rule.error', (not Row.Ok) and (Pos('line 7', Row.Error) > 0) and (Row.RuleErrorCount = 1), Row.Error);
  Row:= ParseApplyJson('FATAL: something', APPLY_FEATURES_ALL);
  Check('convertrun.json.unparseable', (not Row.Ok) and (Pos('FATAL', Row.Error) > 0), Row.Error);
  // The engine prints "(loaded defaults from ...)" on stderr, and RunCapture merges
  // stderr into the same pipe: the document starts at the first '{'.
  Row:= ParseApplyJson('(loaded defaults from C:\x.json)' + sLineBreak + '{"schema":"apply/1","ok":true,"error":"","rule_errors":[],"edits_count":2,' +
    '"converted":[],"access_sites":[],"creator_sites":[],"todos":[],"reemit_notes":[],"warnings":[],"items":[]}', APPLY_FEATURES_ALL);
  Check('convertrun.json.leading.noise', Row.Ok and (Row.EditsCount = 2), Row.Error);
  // Measured 2026-09-29: the real engine writes that line AFTER the document, so
  // the parse must also stop at the last '}'.
  Row:= ParseApplyJson('{"schema":"apply/1","ok":false,"error":"conversion rules failed validation","rule_errors":[{"line":2,"message":"link ToPath not found"}],' +
    '"edits_count":0,"converted":[],"todos":[],"reemit_notes":[],"warnings":[]}' + sLineBreak + '(loaded defaults from C:\x.json)' + sLineBreak, APPLY_FEATURES_ALL);
  Check('convertrun.json.trailing.noise', (not Row.Ok) and (Row.RuleErrorCount = 1) and (Pos('line 2', Row.Error) > 0), Row.Error);
  // engine 1.20.6 refusal: ok=false, refused=true, reason, file untouched
  // (unreachable[] is always present in 1.20.6 apply/1 and must not disturb the parse)
  Row:= ParseApplyJson('{"schema":"apply/1","ok":false,"refused":true,"reason":"inherited instances of TTable are not converted yet -- unit not changed","rule_errors":[],"edits_count":0,"unreachable":[]}', APPLY_FEATURES_ALL);
  Check('apply.refused.flag', (not Row.Ok) and Row.Refused);
  Check('apply.refused.reason', Row.Error = 'inherited instances of TTable are not converted yet -- unit not changed', Row.Error);
  Row:= ParseApplyJson('{"schema":"apply/1","ok":false,"refused":true,"rule_errors":[]}', APPLY_FEATURES_ALL);
  Check('apply.refused.no.reason', Row.Refused and (Row.Error = 'convert-apply refused the unit and gave no reason'), Row.Error);
  Row:= ParseApplyJson('{"schema":"apply/1","ok":false,"error":"boom","rule_errors":[]}', APPLY_FEATURES_ALL);
  Check('apply.failed.not.refused', (not Row.Ok) and (not Row.Refused) and (Row.Error = 'boom'), Row.Error);
  Row:= ParseApplyJson('{"schema":"apply/1","ok":false,"refused":false,"error":"boom"}', APPLY_FEATURES_ALL);
  Check('apply.refused.false.is.failure', not Row.Refused);
  Check('status.text.refused', ConvertStatusText(csRefused) = 'refused -- not changed');
  Check('status.text.restore.failed.unchanged', ConvertStatusText(csRestoreFailed) = 'FAILED -- NOT restored');
  TestApplyHalfWritten;

  // --- ExpandSources: .pas / folder / .dpr, deduped case-insensitively ---
  Dir:= TPath.Combine(TPath.GetTempPath, 'convrun-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'U1.pas'), 'unit U1; interface implementation end.', TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'U2.pas'), 'unit U2; interface implementation end.', TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'P.dpr'), 'program P; uses U1 in ''U1.pas'', U2 in ''U2.pas''; begin end.', TEncoding.ASCII);
    Srcs:= ExpandSources([TPath.Combine(Dir, 'U1.pas'), TPath.Combine(Dir, 'P.dpr'), UpperCase(TPath.Combine(Dir, 'u1.pas'))], Errs);
    Check('convertrun.expand.dedupe.nocase', Length(Srcs) = 2, string.Join(' | ', Srcs));
    Check('convertrun.expand.order', SameText(ExtractFileName(Srcs[0]), 'U1.pas') and SameText(ExtractFileName(Srcs[1]), 'U2.pas'), string.Join(' | ', Srcs));
    Srcs:= ExpandSources([Dir], Errs);
    Check('convertrun.expand.folder', Length(Srcs) = 2, string.Join(' | ', Srcs));
    Srcs:= ExpandSources([TPath.Combine(Dir, 'Nope.pas')], Errs);
    Check('convertrun.expand.missing.error', (Length(Srcs) = 0) and (Length(Errs) = 1), string.Join(' | ', Errs));
    // A locked / unreadable .dpr is one AErrors line, never an exception: this
    // runs on Explorer drops, and a bad project must not crash a drop.
    Raised:= '';
    Lock:= TFileStream.Create(TPath.Combine(Dir, 'P.dpr'), fmOpenRead or fmShareExclusive);
    try
      try
        Srcs:= ExpandSources([TPath.Combine(Dir, 'P.dpr')], Errs);
      except  // not swallowed: the exception text lands in Raised and the next Check fails on it; catching keeps the rest of the run alive
        on E: Exception do
          Raised:= E.ClassName + ': ' + E.Message;
      end; // try
    finally
      Lock.Free;
    end; // try
    Check('convertrun.expand.unreadable.error', (Raised = '') and (Length(Srcs) = 0) and (Length(Errs) = 1) and (Pos('P.dpr', string.Join(' ', Errs)) > 0), Raised + ' ' + string.Join(' | ', Errs));
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end; // procedure

{ The Convert tab's source rows: an unindexed unit is flagged in the DISPLAY
  only, and an unreadable index flags nothing (unknown is not "indexed"). }
procedure TestConvertSourceRow;
var
  Flagged: Boolean;
  Text   : string;
begin
  // By FULL PATH (ExpandFileName'd, any case), never by unit name.
  Check('unitinindex.nocase', UnitInIndex('src\dmCPData.pas', ['X.pas', 'SRC\DMCPDATA.PAS']));
  Check('unitinindex.normalised', UnitInIndex('src\sub\..\My.Unit.pas', ['src\my.unit.pas']));
  Check('unitinindex.absent', not UnitInIndex('src\Foo.pas', ['src\Bar.pas', 'src\FooX.pas']));
  Check('unitinindex.foreign.path', not UnitInIndex('m2022\DM1.pas', ['client\DM1.pas']));
  Text:= SourceRowText('src\Foo.pas', ['src\Bar.pas'], True, Flagged);
  Check('sourcerow.flagged', Flagged and (Text = 'src\Foo.pas -- not in the project index'), Text);
  Text:= SourceRowText('src\dmCPData.pas', ['SRC\DMCPDATA.PAS'], True, Flagged);
  Check('sourcerow.indexed.plain', (not Flagged) and (Text = 'src\dmCPData.pas'), Text);
  Text:= SourceRowText('src\Foo.pas', nil, False, Flagged);
  Check('sourcerow.unknown.notflagged', (not Flagged) and (Text = 'src\Foo.pas'), Text);
end; // procedure

{ ConvertRunner paths that need no engine answer: a missing unit, a cancel
  between units. The engine adapter points at a non-existent exe, so any call
  that DID reach the engine would fail loudly rather than pass silently. }
procedure TestConvertRunner;
var
  Job   : TConvertJob;
  Rows  : TArray<TConvertRow>;
  Eng   : TEngineAdapter;
  Calls : Integer;
begin
  Eng:= TEngineAdapter.Create('C:\nowhere\drag-lint.exe', []);  // dl:ok hardcoded-absolute-path@4127 -- REVIEWED 2026-09-29 deliberately non-existent exe: any engine call must fail loudly
  try
    Job:= Default(TConvertJob);
    Job.Books:= [];            // no book survives validation -> nothing may run
    Job.Units:= ['C:\nowhere\Gone.pas'];  // dl:ok hardcoded-absolute-path@1575 -- REVIEWED 2026-09-29 deliberately non-existent unit (missing-unit row)
    Rows:= RunConversion(Job, Eng, nil, nil, nil);
    Check('runner.no.books.nothing.runs', Length(Rows) = 0, IntToStr(Length(Rows)));

    Calls:= 0;
    Rows:= RunConversionUnits(Job.Units, ['Book.rules'], Job, Eng,
      procedure(const ARow: TConvertRow; ADone, ATotal: Integer) begin Inc(Calls); end, nil);
    var LNote: string:= '(no row)';
    if Length(Rows) > 0 then
      LNote:= Rows[0].Note;
    Check('runner.missing.unit.row', (Length(Rows) = 1) and (Rows[0].Status = csUnitSkipped) and (Pos('not found', LNote) > 0), LNote);
    Check('runner.missing.unit.progress', Calls = 1, IntToStr(Calls));

    Rows:= RunConversionUnits(['C:\nowhere\A.pas', 'C:\nowhere\B.pas'], ['Book.rules'], Job, Eng, nil,  // dl:ok hardcoded-absolute-path@7c72 -- REVIEWED 2026-09-29 deliberately non-existent units; cancel fires before either is probed
      function: Boolean begin Result:= True; end);
    Check('runner.cancel.between.units', Length(Rows) = 0, IntToStr(Length(Rows)));
  finally
    Eng.Free;
  end; // try
end; // procedure

{ ConvertRunner row integrity and file-I/O faults, with the engine calls faked
  (review fix round 1): a later book's failure rolls back an earlier book's rows
  (and they reach AProgress only in their final status); a backup that cannot
  be taken skips the unit; a restore that cannot be done says so. None of these
  may raise out of RunConversionUnits. }
procedure TestConvertRunnerFaults;
const
  OK_JSON   = '{"schema":"apply/1","ok":true,"error":"","rule_errors":[],"edits_count":1,"converted":[],"todos":[],"reemit_notes":[],"warnings":[]}';
  FAIL_JSON = '{"schema":"apply/1","ok":false,"error":"boom","rule_errors":[],"edits_count":0}';
  REFUSED_JSON = '{"schema":"apply/1","ok":false,"refused":true,"reason":"inherited instances of TTable are not converted yet -- unit not changed","rule_errors":[],"edits_count":0}';
  REFUSED_ERRS_JSON = '{"schema":"apply/1","ok":false,"refused":true,"reason":"inherited instances of TTable are not converted yet -- unit not changed","rule_errors":[{"line":3,"message":"x not found"}],"edits_count":0}';
  ORIG      = 'unit U;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + 'end.' + sLineBreak;
  TWO_ROWS  = 2;
var
  Dir, PasR, PasL, PasF, Seen, Raised: string;
  PasI, PasJ, PasK, PasS, DfmS, Log: string;
  Rows : TArray<TConvertRow>;
  Calls: Integer;
  Index: TIndexFn;
  Lock : TFileStream;

  function Describe(const ARows: TArray<TConvertRow>): string;
  begin
    Result:= Format('%d rows', [Length(ARows)]);
    for var LRow: TConvertRow in ARows do
      Result:= Result + ' | ' + ExtractFileName(LRow.Book) + '=' + ConvertStatusText(LRow.Status) + ': ' + LRow.Note + ' [' + ExtractFileName(LRow.Backup) + ' ' + ExtractFileName(LRow.BackupDfm) + ']';
  end;

  // A writes into the unit and succeeds; B runs AOnB, then fails without rule_errors.
  function ApplyAThenFailB(const AOnB: TProc<string>): TApplyFn;
  begin
    Result:= function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        if SameText(ExtractFileName(ARulesFile), 'A.rules') then
        begin
          TFile.WriteAllText(AUnitPas, 'CONVERTED-A', TEncoding.ASCII);
          AJson := OK_JSON;
          Result:= 0;
          Exit;
        end;
        if Assigned(AOnB) then
          AOnB(AUnitPas);
        AJson := FAIL_JSON;
        Result:= 1;
      end;
  end;

  // Backups of APas's unit (.pas and .dfm) left in Dir.
  function BackupsLeft(const APas: string): Integer;
  begin
    Result:= Length(TDirectory.GetFiles(Dir, ChangeFileExt(ExtractFileName(APas), '') + '.*.BCK*'));
  end;

  // Engine 1.20.6 refusals (apply/1 "refused": true), kept out of the main body
  // so its cyclomatic complexity stays under the lint limit.
  procedure CheckRefusals;
  var
    LPas : string;
    LRows: TArray<TConvertRow>;

  begin
    // --- the FIRST book is refused: nothing changed the unit, so no restore and no backup ---
    LPas:= TPath.Combine(Dir, 'F1.pas');
    TFile.WriteAllText(LPas, ORIG, TEncoding.ASCII);
    TFile.WriteAllText(ChangeFileExt(LPas, '.dfm'), 'object F1: TF1' + sLineBreak + 'end' + sLineBreak, TEncoding.ASCII);
    LRows:= RunConversionUnits([LPas], ['A.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        AJson := REFUSED_JSON;
        Result:= 1;
      end, Index, nil, nil);
    Check('runner.refused.first', (Length(LRows) = 1) and (LRows[0].Status = csRefused)
      and (Pos('inherited instances', LRows[0].Note) > 0) and (TFile.ReadAllText(LPas) = ORIG), Describe(LRows));
    // Owner decision 2 (2026-10-04): an unneeded backup is dropped, as for a skipped book.
    Check('runner.refused.first.drops.backup', (Length(LRows) = 1) and (LRows[0].Backup = '') and (LRows[0].BackupDfm = '')
      and (BackupsLeft(LPas) = 0) and (TFile.ReadAllText(LPas) = ORIG), Describe(LRows) + Format(' | backups left=%d', [BackupsLeft(LPas)]));

    // --- a LATER book is refused: the earlier book's change is rolled back ---
    LPas:= TPath.Combine(Dir, 'F2.pas');
    TFile.WriteAllText(LPas, ORIG, TEncoding.ASCII);
    LRows:= RunConversionUnits([LPas], ['A.rules', 'B.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        if SameText(ExtractFileName(ARulesFile), 'A.rules') then
        begin
          TFile.WriteAllText(AUnitPas, 'CONVERTED-A', TEncoding.ASCII);
          AJson := OK_JSON;
          Result:= 0;
          Exit;
        end;
        AJson := REFUSED_JSON;
        Result:= 1;
      end, Index, nil, nil);
    Check('runner.refused.rolls.back', (Length(LRows) = TWO_ROWS) and (LRows[0].Status = csRolledBack)
      and (Pos('B.rules was refused', LRows[0].Note) > 0) and (LRows[1].Status = csRefused)
      and (TFile.ReadAllText(LPas) = ORIG), Describe(LRows) + ' | pas=' + TFile.ReadAllText(LPas));
    // The restore needed the backup: it is kept and named on the refused row.
    Check('runner.refused.later.keeps.backup', (Length(LRows) = TWO_ROWS) and (LRows[1].Backup <> '') and TFile.Exists(LRows[1].Backup)
      and (BackupsLeft(LPas) = 1) and (TFile.ReadAllText(LPas) = ORIG), Describe(LRows) + Format(' | backups left=%d', [BackupsLeft(LPas)]));

    // --- a refusal that ALSO carries rule_errors is a refusal, not an invalid book:
    // the book stays valid, so the NEXT unit still gets its own apply call ---
    var LPas2: string:= TPath.Combine(Dir, 'F4.pas');
    var LCalls: Integer:= 0;
    LPas:= TPath.Combine(Dir, 'F3.pas');
    TFile.WriteAllText(LPas, ORIG, TEncoding.ASCII);
    TFile.WriteAllText(LPas2, ORIG, TEncoding.ASCII);
    LRows:= RunConversionUnits([LPas, LPas2], ['A.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        Inc(LCalls);
        AJson := REFUSED_ERRS_JSON;
        Result:= 1;
      end, Index, nil, nil);
    Check('runner.refused.with.rule.errors.is.refused', (Length(LRows) = TWO_ROWS) and (LRows[0].Status = csRefused)
      and (LRows[1].Status = csRefused) and (LCalls = TWO_ROWS) and (TFile.ReadAllText(LPas) = ORIG),
      Describe(LRows) + Format(' | calls=%d', [LCalls]));
  end;

  // The half-apply guard (2026-10-06): ok=true + exit 0, the .pas written, the .dfm's
  // edits refused -- the unit must be restored, not kept as converted.
  procedure CheckHalfWritten;
  const
    ORIG_DFM = 'object DmReadings: TDmReadings' + sLineBreak + '  object tblReadings: TTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  var
    LPas : string;
    LDfm : string;
    LRows: TArray<TConvertRow>;
    LSum : TRunTally;
    // Writes the .pas only, as the engine does, and answers with the captured shape.
    LHalf: TApplyFn;
  begin
    LHalf:= function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        TFile.WriteAllText(AUnitPas, 'CONVERTED-PAS-ONLY', TEncoding.ASCII);
        AJson := HALF_OK_JSON + sLineBreak + HALF_DFM_LINE + sLineBreak + HALF_DEFAULTS;
        Result:= 0;
      end;
    // --- the only book half-writes: FAILED -- restored, .pas and .dfm as they were ---
    LPas:= TPath.Combine(Dir, 'H1.pas');
    LDfm:= ChangeFileExt(LPas, '.dfm');
    TFile.WriteAllText(LPas, ORIG, TEncoding.ASCII);
    TFile.WriteAllText(LDfm, ORIG_DFM, TEncoding.ASCII);
    LRows:= RunConversionUnits([LPas], ['A.rules'], LHalf, Index, nil, nil);
    Check('runner.half.failed.restored', (Length(LRows) = 1) and (LRows[0].Status = csFailedRestored)
      and (TFile.ReadAllText(LPas) = ORIG) and (TFile.ReadAllText(LDfm) = ORIG_DFM), Describe(LRows) + ' | pas=' + TFile.ReadAllText(LPas));
    Check('runner.half.note', (Length(LRows) = 1) and (Pos('engine left the unit half-converted (.dfm edits refused: 74 edit(s), overlapping delete ranges)', LRows[0].Note) > 0)
      and (Pos('restored from backup; engine fix pending', LRows[0].Note) > 0), Describe(LRows));
    Check('runner.half.backup.kept', (Length(LRows) = 1) and (LRows[0].Backup <> '') and TFile.Exists(LRows[0].Backup), Describe(LRows));
    LSum:= TallyRows(LRows);
    Check('runner.half.summary.failed', (LSum.Restored = 1) and (LSum.Converted = 0), Format('restored=%d converted=%d', [LSum.Restored, LSum.Converted]));

    // --- an earlier book converted, the next half-writes: both undone ---
    LPas:= TPath.Combine(Dir, 'H2.pas');
    TFile.WriteAllText(LPas, ORIG, TEncoding.ASCII);
    LRows:= RunConversionUnits([LPas], ['A.rules', 'B.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        if not SameText(ExtractFileName(ARulesFile), 'A.rules') then
          Exit(LHalf(AUnitPas, ARulesFile, AJson));
        TFile.WriteAllText(AUnitPas, 'CONVERTED-A', TEncoding.ASCII);
        AJson := OK_JSON;
        Result:= 0;
      end, Index, nil, nil);
    // The unit is back to ORIG first: the .pas the half-apply wrote is gone too.
    Check('runner.half.rolls.back', (TFile.ReadAllText(LPas) = ORIG) and (Length(LRows) = TWO_ROWS)
      and (LRows[1].Status = csFailedRestored) and (LRows[0].Status = csRolledBack)
      and (Pos('B.rules failed', LRows[0].Note) > 0), 'pas=' + TFile.ReadAllText(LPas) + ' | ' + Describe(LRows));

    // --- an ordinary success is unchanged: converted, kept ---
    LPas:= TPath.Combine(Dir, 'H3.pas');
    TFile.WriteAllText(LPas, ORIG, TEncoding.ASCII);
    LRows:= RunConversionUnits([LPas], ['A.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        TFile.WriteAllText(AUnitPas, 'CONVERTED-A', TEncoding.ASCII);
        AJson := HALF_OK_JSON + sLineBreak + HALF_DEFAULTS;
        Result:= 0;
      end, Index, nil, nil);
    Check('runner.half.ordinary.converted', (Length(LRows) = 1) and (LRows[0].Status = csConverted)
      and (TFile.ReadAllText(LPas) = 'CONVERTED-A'), Describe(LRows));
  end;

  // Engine 1.25.1+ edit-set refusals through the runner (apart from CheckHalfWritten
  // so each stays under the complexity limit).
  procedure CheckEditSetRefusedRunner;
  var
    LPas : string;
    LRows: TArray<TConvertRow>;
  begin
    // --- engine 1.25.1+: exit 1, ok=false, nothing written. A unit failure (never a
    // book error), the note says the engine refused it as a defect; the next unit runs ---
    LPas:= TPath.Combine(Dir, 'H4.pas');
    TFile.WriteAllText(LPas, ORIG, TEncoding.ASCII);
    var LPas5: string:= TPath.Combine(Dir, 'H5.pas');
    TFile.WriteAllText(LPas5, ORIG, TEncoding.ASCII);
    var LCalls5: Integer:= 0;
    LRows:= RunConversionUnits([LPas, LPas5], ['A.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        Inc(LCalls5);
        AJson := NEW_REFUSED_JSON + sLineBreak + NEW_REFUSED_LINE + sLineBreak + HALF_DEFAULTS;
        Result:= 1;
      end, Index, nil, nil);
    // Nothing had changed either unit: the csRefused "nothing changed" branch -- no
    // restore, no backup named, the unneeded .BCK<N> dropped (owner decision 2026-10-04).
    Check('runner.editset.new.unit.failure', (Length(LRows) = TWO_ROWS) and (LRows[0].Status = csRefused)
      and (LRows[1].Status = csRefused) and (LCalls5 = TWO_ROWS) and (TFile.ReadAllText(LPas) = ORIG),
      Describe(LRows) + Format(' | calls=%d', [LCalls5]));
    Check('runner.editset.new.note', (Length(LRows) = TWO_ROWS) and (LRows[0].Note = NEW_REFUSED_NOTE), Describe(LRows));
    Check('runner.editset.first.drops.backup', (Length(LRows) = TWO_ROWS) and (LRows[0].Backup = '') and (LRows[0].BackupDfm = '')
      and (BackupsLeft(LPas) = 0) and (BackupsLeft(LPas5) = 0), Describe(LRows) + Format(' | backups left=%d/%d', [BackupsLeft(LPas), BackupsLeft(LPas5)]));

    // --- 1.25.1 shape after an earlier book converted the unit: restore + roll back ---
    LPas:= TPath.Combine(Dir, 'H6.pas');
    TFile.WriteAllText(LPas, ORIG, TEncoding.ASCII);
    LRows:= RunConversionUnits([LPas], ['A.rules', 'B.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        if not SameText(ExtractFileName(ARulesFile), 'A.rules') then
        begin
          AJson := NEW_REFUSED_JSON + sLineBreak + NEW_REFUSED_LINE;
          Exit(1);
        end;
        TFile.WriteAllText(AUnitPas, 'CONVERTED-A', TEncoding.ASCII);
        AJson := OK_JSON;
        Result:= 0;
      end, Index, nil, nil);
    var LRestored: Boolean:= (TFile.ReadAllText(LPas) = ORIG) and (BackupsLeft(LPas) = 1);
    Check('runner.editset.later.restores', LRestored and (Length(LRows) = TWO_ROWS)
      and (LRows[0].Status = csRolledBack) and (LRows[1].Status = csRefused) and (LRows[1].Backup <> ''),
      'pas=' + TFile.ReadAllText(LPas) + ' | ' + Describe(LRows) + Format(' | backups left=%d', [BackupsLeft(LPas)]));
  end;

begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'convrunner-faults-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    Index:= function(out AOutput: string): Integer
      begin
        AOutput:= '';
        Result := 0;
      end;

    // --- a later book fails: the earlier book's row is rolled back ---
    PasR:= TPath.Combine(Dir, 'R.pas');
    TFile.WriteAllText(PasR, ORIG, TEncoding.ASCII);
    Seen:= '';
    Rows:= RunConversionUnits([PasR], ['A.rules', 'B.rules'], ApplyAThenFailB(nil), Index,
      procedure(const ARow: TConvertRow; ADone, ATotal: Integer)
      begin
        Seen:= Seen + ExtractFileName(ARow.Book) + '=' + ConvertStatusText(ARow.Status) + ';';
      end, nil);
    Check('runner.rollback.row', (Length(Rows) = TWO_ROWS) and (Rows[0].Status = csRolledBack) and (Pos('B.rules', Rows[0].Note) > 0)
      and (Rows[1].Status = csFailedRestored) and (TFile.ReadAllText(PasR) = ORIG), Describe(Rows) + ' | pas=' + TFile.ReadAllText(PasR));
    Check('runner.rollback.progress.order', Seen = 'A.rules=rolled back;B.rules=FAILED -- restored;', Seen);

    CheckRefusals;
    CheckHalfWritten;
    CheckEditSetRefusedRunner;

    // --- the backup cannot be taken: the unit is skipped, nothing left behind ---
    PasL:= TPath.Combine(Dir, 'L.pas');
    TFile.WriteAllText(PasL, ORIG, TEncoding.ASCII);
    Calls := 0;
    Raised:= '';
    Rows  := nil;
    Lock:= TFileStream.Create(PasL, fmOpenRead or fmShareExclusive);
    try
      try
        Rows:= RunConversionUnits([PasL], ['A.rules'],
          function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
          begin
            Inc(Calls);
            AJson := OK_JSON;
            Result:= 0;
          end, Index, nil, nil);
      except  // not swallowed: the text lands in Raised and the next Check fails on it
        on E: Exception do
          Raised:= E.ClassName + ': ' + E.Message;
      end; // try
    finally
      Lock.Free;
    end; // try
    var LSkipRow  : Boolean:= (Length(Rows) = 1) and (Rows[0].Status = csUnitSkipped) and (Pos('backup failed', Rows[0].Note) > 0);
    var LNoLeftBck: Boolean:= Length(TDirectory.GetFiles(Dir, 'L.pas.BCK*')) = 0;
    Check('runner.backup.failure', (Raised = '') and LSkipRow and (Calls = 0) and LNoLeftBck, Raised + ' ' + Describe(Rows) + Format(' calls=%d', [Calls]));

    // --- the restore itself fails: say so, keep the backup, do not raise ---
    PasF:= TPath.Combine(Dir, 'F.pas');
    TFile.WriteAllText(PasF, ORIG, TEncoding.ASCII);
    Raised:= '';
    Rows  := nil;
    try
      try
        Rows:= RunConversionUnits([PasF], ['A.rules', 'B.rules'],
          ApplyAThenFailB(procedure(AUnitPas: string) begin FileSetAttr(AUnitPas, faReadOnly); end), Index, nil, nil);
      except  // not swallowed: the text lands in Raised and the next Check fails on it
        on E: Exception do
          Raised:= E.ClassName + ': ' + E.Message;
      end; // try
      Check('runner.restore.failure', (Raised = '') and (Length(Rows) = TWO_ROWS) and (Rows[1].Status = csRestoreFailed)
        and (Pos(PasF + '.BCK1', Rows[1].Note) > 0) and TFile.Exists(PasF + '.BCK1'), Raised + ' ' + Describe(Rows));
    finally
      FileSetAttr(PasF, faNormal);
    end; // try

    // --- the index is refreshed BEFORE the unit's first book, not only after ---
    // convert-apply patches the .dfm at the index's line ranges; a unit edited
    // since the last index would be patched in the wrong place.
    PasI:= TPath.Combine(Dir, 'I.pas');
    TFile.WriteAllText(PasI, ORIG, TEncoding.ASCII);
    Log:= '';
    RunConversionUnits([PasI], ['A.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        Log   := Log + 'apply;';
        AJson := OK_JSON;
        Result:= 0;
      end,
      function(out AOutput: string): Integer
      begin
        Log    := Log + 'index;';
        AOutput:= '';
        Result := 0;
      end, nil, nil);
    Check('runner.reindex.before.first.book', Log = 'index;apply;index;', Log);

    // --- that reindex fails: the unit is skipped untouched, the next one still runs ---
    PasJ:= TPath.Combine(Dir, 'J.pas');
    PasK:= TPath.Combine(Dir, 'K.pas');
    TFile.WriteAllText(PasJ, ORIG, TEncoding.ASCII);
    TFile.WriteAllText(PasK, ORIG, TEncoding.ASCII);
    Calls:= 0;
    Rows:= RunConversionUnits([PasJ, PasK], ['A.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        Inc(Calls);
        AJson := OK_JSON;
        Result:= 0;
      end,
      function(out AOutput: string): Integer
      begin
        AOutput:= 'index-boom';
        Result := 1;
      end, nil, nil);
    var LBothSkipped: Boolean:= (Length(Rows) = TWO_ROWS) and (Rows[0].Status = csUnitSkipped) and (Rows[1].Status = csUnitSkipped)
      and (Pos('reindex before apply failed: index-boom', Rows[0].Note) > 0) and SameText(Rows[1].UnitPas, PasK);
    var LNoBck: Boolean:= Length(TDirectory.GetFiles(Dir, 'J.*.BCK*')) + Length(TDirectory.GetFiles(Dir, 'K.*.BCK*')) = 0;
    Check('runner.reindex.before.failure', LBothSkipped and (Calls = 0) and LNoBck and (TFile.ReadAllText(PasJ) = ORIG),
      Describe(Rows) + Format(' calls=%d', [Calls]));

    // --- one backup NUMBER per unit, shared by .pas and .dfm, named on the rows ---
    PasS:= TPath.Combine(Dir, 'S.pas');
    DfmS:= TPath.Combine(Dir, 'S.dfm');
    TFile.WriteAllText(PasS, ORIG, TEncoding.ASCII);
    TFile.WriteAllText(DfmS, 'object S: TS' + sLineBreak + 'end' + sLineBreak, TEncoding.ASCII);
    TFile.WriteAllText(DfmS + '.BCK2', 'an older .dfm backup', TEncoding.ASCII);
    Rows:= RunConversionUnits([PasS], ['A.rules', 'B.rules'], ApplyAThenFailB(nil), Index, nil, nil);
    Check('runner.backup.shared.n', (Length(Rows) = TWO_ROWS) and SameText(Rows[1].Backup, PasS + '.BCK3') and SameText(Rows[1].BackupDfm, DfmS + '.BCK3')
      and TFile.Exists(PasS + '.BCK3') and TFile.Exists(DfmS + '.BCK3'), Describe(Rows));
    Check('runner.rollback.names.both.backups', (Length(Rows) = TWO_ROWS) and (Pos('S.pas.BCK3', Rows[0].Note) > 0) and (Pos('S.dfm.BCK3', Rows[0].Note) > 0), Describe(Rows));
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end; // procedure

// The live runner fixtures' project file: program Fix, using FixUnit (form FixForm).
procedure WriteFixDpr(const ADpr: string);
begin
  TFile.WriteAllText(ADpr, 'program Fix;' + sLineBreak + sLineBreak + 'uses' + sLineBreak + '  Vcl.Forms,' + sLineBreak +
    '  FixUnit in ''FixUnit.pas'' {FixForm};' + sLineBreak + sLineBreak + 'begin' + sLineBreak + '  Application.Initialize;' + sLineBreak +
    '  Application.Run;' + sLineBreak + 'end.' + sLineBreak, TEncoding.ASCII);
end;

// C16 test helper: 'u<k>/<N>[ b<j>/<M>] <phase>;' for one runner step.
function RunStepCode(const AStep: TRunStep): string;
const
  CODES: array[TRunPhase] of string = ('rb', 'bk', 'ap', 'ra', 'rs', 'ab', 'fr');
begin
  Result:= Format('u%d/%d', [AStep.UnitNo, AStep.UnitCount]);
  if AStep.BookNo > 0 then
    Result:= Result + Format(' b%d/%d', [AStep.BookNo, AStep.BookCount]);
  Result:= Result + ' ' + CODES[AStep.Phase] + ';';
end;

// C16 test helper: a path's file name without extension.
function FileStem(const APath: string): string;
begin
  Result:= ChangeFileExt(ExtractFileName(APath), '');
end;

{ C16: the runner's step callback, with the engine calls faked. Pins the exact
  phase order (2 units x 2 books), a failure plus restore, a failed reindex after
  apply, a refusal that restores nothing, and a cancel; that each unit's rows reach
  AProgress before the next unit's first step; and the elapsed fields' invariants. }
procedure TestRunSteps;
const
  OK_JSON   = '{"schema":"apply/1","ok":true,"error":"","rule_errors":[],"edits_count":1,"converted":[],"todos":[],"reemit_notes":[],"warnings":[]}';
  FAIL_JSON = '{"schema":"apply/1","ok":false,"error":"boom","rule_errors":[],"edits_count":0}';
  REFUSED_JSON = '{"schema":"apply/1","ok":false,"refused":true,"reason":"no","rule_errors":[],"edits_count":0}';
  ORIG      = 'unit U;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + 'end.' + sLineBreak;
var
  Dir, P1, P2, Log: string;
  Steps    : TArray<TRunStep>;
  OkIndex  : TIndexFn;
  OnStep   : TRunStepFn;
  OnRow    : TConvertProgress;
  ApplyOk  : TApplyFn;
  Polls    : Integer;


  function Fresh(const AName: string): string;
  begin
    Result:= TPath.Combine(Dir, AName);
    TFile.WriteAllText(Result, ORIG, TEncoding.ASCII);
  end;

  // Elapsed invariants over Steps: 0 <= unit <= total, total never decreases.
  function ElapsedSane: Boolean;
  var
    LLast: Int64;
  begin
    Result:= True;
    LLast := 0;
    for var LStep: TRunStep in Steps do
    begin
      if (LStep.UnitElapsedMs < 0) or (LStep.UnitElapsedMs > LStep.TotalElapsedMs) or (LStep.TotalElapsedMs < LLast) then
        Exit(False);
      LLast:= LStep.TotalElapsedMs;
    end;
  end;

begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'convrunner-steps-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    OkIndex:= function(out AOutput: string): Integer
      begin
        AOutput:= '';
        Result := 0;
      end;
    OnStep:= procedure(const AStep: TRunStep)
      begin
        Steps:= Steps + [AStep];
        Log  := Log + RunStepCode(AStep);
      end;
    OnRow:= procedure(const ARow: TConvertRow; ADone, ATotal: Integer)
      begin
        Log:= Log + 'row:' + FileStem(ARow.UnitPas) + '/' + FileStem(ARow.Book) + ';';
      end;
    ApplyOk:= function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        AJson := OK_JSON;
        Result:= 0;
      end;

    // --- 2 units x 2 books, all succeed: the exact order; rows per unit, before the next unit ---
    P1:= Fresh('S1.pas');
    P2:= Fresh('S2.pas');
    Log:= '';
    Steps:= nil;
    RunConversionUnitsStepped([P1, P2], ['A.rules', 'B.rules'], ApplyOk, OkIndex, OnRow, nil, OnStep);
    Check('steps.order.2x2', Log = 'u1/2 rb;u1/2 bk;u1/2 b1/2 ap;u1/2 b1/2 ra;u1/2 b2/2 ap;u1/2 b2/2 ra;row:S1/A;row:S1/B;'
      + 'u2/2 rb;u2/2 bk;u2/2 b1/2 ap;u2/2 b1/2 ra;u2/2 b2/2 ap;u2/2 b2/2 ra;row:S2/A;row:S2/B;', Log);
    var LFirstOk: Boolean:= (Length(Steps) > 2) and (Steps[0].UnitPas = P1) and (Steps[0].Book = '') and (Steps[2].Book = 'A.rules');
    Check('steps.names', LFirstOk
      and (Steps[High(Steps)].UnitPas = P2) and (Steps[High(Steps)].Book = 'B.rules'), IntToStr(Length(Steps)));
    Check('steps.elapsed.sane', ElapsedSane, IntToStr(Length(Steps)));

    // --- a later book fails: its apply is followed by the restore ---
    Log:= '';
    Steps:= nil;
    RunConversionUnitsStepped([Fresh('S3.pas')], ['A.rules', 'B.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        AJson := if SameText(ARulesFile, 'A.rules') then OK_JSON else FAIL_JSON;
        Result:= if SameText(ARulesFile, 'A.rules') then 0 else 1;
      end, OkIndex, OnRow, nil, OnStep);
    Check('steps.failure.restore', Log = 'u1/1 rb;u1/1 bk;u1/1 b1/2 ap;u1/1 b1/2 ra;u1/1 b2/2 ap;u1/1 b2/2 rs;row:S3/A;row:S3/B;', Log);

    // --- the reindex after an apply fails: restore after it ---
    Log:= '';
    var LIndexCalls: Integer:= 0;
    RunConversionUnitsStepped([Fresh('S4.pas')], ['A.rules'], ApplyOk,
      function(out AOutput: string): Integer
      begin
        Inc(LIndexCalls);
        AOutput:= 'idx failed';
        Result := if LIndexCalls = 1 then 0 else 1;
      end, OnRow, nil, OnStep);
    Check('steps.reindex.after.fails.restore', Log = 'u1/1 rb;u1/1 bk;u1/1 b1/1 ap;u1/1 b1/1 ra;u1/1 b1/1 rs;row:S4/A;', Log);

    // --- a refusal on a unit nothing changed: no restore step (nothing is restored) ---
    Log:= '';
    RunConversionUnitsStepped([Fresh('S5.pas')], ['A.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        AJson := REFUSED_JSON;
        Result:= 1;
      end, OkIndex, OnRow, nil, OnStep);
    Check('steps.refused.no.restore', Log = 'u1/1 rb;u1/1 bk;u1/1 b1/1 ap;row:S5/A;', Log);

    // --- cancel before the second unit: no step for it ---
    Log  := '';
    Polls:= 0;
    RunConversionUnitsStepped([Fresh('S6.pas'), Fresh('S7.pas')], ['A.rules'], ApplyOk, OkIndex, OnRow,
      function: Boolean
      begin
        Inc(Polls);
        Result:= Polls > 1;
      end, OnStep);
    Check('steps.cancel', Log = 'u1/2 rb;u1/2 bk;u1/2 b1/1 ap;u1/2 b1/1 ra;row:S6/A;', Log);

    // --- nil step callback: the run is unchanged ---
    var LRows: TArray<TConvertRow>:= RunConversionUnitsStepped([Fresh('S8.pas')], ['A.rules'], ApplyOk, OkIndex, nil, nil, nil);
    Check('steps.nil.callback', (Length(LRows) = 1) and (LRows[0].Status = csConverted), IntToStr(Length(LRows)));

    // --- a raising step callback is ignored: the run converts both units, every row arrives ---
    var LStepCalls: Integer:= 0;
    Log:= '';
    LRows:= RunConversionUnitsStepped([Fresh('S9.pas'), Fresh('S10.pas')], ['A.rules'], ApplyOk, OkIndex, OnRow, nil,
      procedure(const AStep: TRunStep)
      begin
        Inc(LStepCalls);
        raise EInvalidOpException.Create('display failed');
      end);
    Check('steps.raising.callback.ignored', (Length(LRows) = 2) and (LRows[0].Status = csConverted) and (LRows[1].Status = csConverted)
      and (Log = 'row:S9/A;row:S10/A;') and (LStepCalls = 1), Format('%d rows, %d step call(s), log=%s', [Length(LRows), LStepCalls, Log]));

    // --- a unit missing on disk: its csUnitSkipped row, and no step at all ---
    Log:= '';
    LRows:= RunConversionUnitsStepped([TPath.Combine(Dir, 'Gone.pas')], ['A.rules'], ApplyOk, OkIndex, OnRow, nil, OnStep);
    Check('steps.missing.unit.no.step', (Length(LRows) = 1) and (LRows[0].Status = csUnitSkipped) and (Log = 'row:Gone/;'), Log);
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end; // procedure

{ C16: the progress line's text. }
procedure TestRunStepText;
const
  MS_42S     = 42000;
  MS_3M10S   = 190000;
  MS_3S      = 3000;
  MS_5S      = 5000;
  MS_59999   = 59999;
  MS_1H2M3S  = 3723000;
  UNITS_5    = 5;
var
  S: TRunStep;
begin
  Check('elapsed.zero', FormatElapsed(0) = '0:00', FormatElapsed(0));
  Check('elapsed.59s', FormatElapsed(MS_59999) = '0:59', FormatElapsed(MS_59999));
  Check('elapsed.negative', FormatElapsed(-1) = '0:00', FormatElapsed(-1));
  Check('elapsed.hours', FormatElapsed(MS_1H2M3S) = '1:02:03', FormatElapsed(MS_1H2M3S));
  S:= Default(TRunStep);
  S.Phase:= rpApply;
  S.UnitNo:= 2;
  S.UnitCount:= UNITS_5;
  S.UnitPas:= 'C:\x\SystemData2.pas';  // dl:ok hardcoded-absolute-path@8a0d -- REVIEWED 2026-10-10 text only: no file is touched
  S.BookNo:= 1;
  S.BookCount:= 2;
  S.Book:= 'C:\r\BDE-to-FireDAC.rules';  // dl:ok hardcoded-absolute-path@5f39 -- REVIEWED 2026-10-10 text only: no file is touched
  S.UnitElapsedMs:= MS_42S;
  S.TotalElapsedMs:= MS_3M10S;
  Check('steptext.apply', RunStepText(S) = 'Unit 2 of 5: SystemData2 -- book 1 of 2 BDE-to-FireDAC: applying (0:42, total 3:10)', RunStepText(S));
  Check('steptext.advance', RunStepText(AdvanceStep(S, MS_5S)) = 'Unit 2 of 5: SystemData2 -- book 1 of 2 BDE-to-FireDAC: applying (0:47, total 3:15)', RunStepText(AdvanceStep(S, MS_5S)));
  S.Phase:= rpReindexAfter;
  Check('steptext.reindex.after', RunStepText(S) = 'Unit 2 of 5: SystemData2 -- book 1 of 2 BDE-to-FireDAC: reindexing after apply (0:42, total 3:10)', RunStepText(S));
  S.Phase:= rpRestore;
  Check('steptext.restore', RunStepText(S) = 'Unit 2 of 5: SystemData2 -- book 1 of 2 BDE-to-FireDAC: restoring from backup (0:42, total 3:10)', RunStepText(S));
  S.Phase:= rpReindexBefore;
  S.BookNo:= 0;
  S.Book:= '';
  S.UnitElapsedMs:= MS_3S;
  Check('steptext.reindex.before', RunStepText(S) = 'Unit 2 of 5: SystemData2: reindexing before apply (0:03, total 3:10)', RunStepText(S));
  S.Phase:= rpBackup;
  Check('steptext.backup', RunStepText(S) = 'Unit 2 of 5: SystemData2: backing up (0:03, total 3:10)', RunStepText(S));
  S:= Default(TRunStep);
  S.Phase:= rpFinalReindex;
  S.TotalElapsedMs:= MS_1H2M3S;
  Check('steptext.final', RunStepText(S) = 'Final reindex (total 1:02:03)', RunStepText(S));
end; // procedure

{ B4: the batch step lines (plan 3.7). }
procedure TestBatchStepText;
const
  MS_42S   = 42000;
  MS_3M10S = 190000;
  UNITS_20 = 20;
  UNITS_5  = 5;
  CHUNK_8  = 8;
var
  S: TRunStep;
begin
  S:= Default(TRunStep);
  S.Phase:= rpApplyBatch;
  S.UnitNo:= 1;
  S.UnitCount:= UNITS_20;
  S.BookNo:= 1;
  S.BookCount:= 2;
  S.Book:= 'C:\r\Fix.rules';  // dl:ok hardcoded-absolute-path@29cd -- REVIEWED 2026-10-23 text only: no file is touched
  S.BatchUnits:= CHUNK_8;
  S.UnitElapsedMs:= MS_42S;
  S.TotalElapsedMs:= MS_3M10S;
  Check('batch.step.text.apply', RunStepText(S) = 'Book 1 of 2 Fix: applying units 1-8 of 20 in one batch (0:42, total 3:10)', RunStepText(S));
  S.Phase:= rpReindexAfter;
  Check('batch.step.text.reindex', RunStepText(S) = 'Book 1 of 2 Fix: reindexing after batch apply, units 1-8 of 20 (0:42, total 3:10)', RunStepText(S));
  S.Phase:= rpReindexBefore;
  S.UnitNo:= 0;
  S.BookNo:= 0;
  S.Book:= '';
  S.BatchUnits:= 0;
  Check('batch.step.text.reindex.before', RunStepText(S) = 'All 20 unit(s): reindexing before apply (0:42, total 3:10)', RunStepText(S));
  // A per-unit step (BatchUnits = 0) keeps today's text, also for rpReindexAfter.
  S:= Default(TRunStep);
  S.Phase:= rpReindexAfter;
  S.UnitNo:= 2;
  S.UnitCount:= UNITS_5;
  S.UnitPas:= 'C:\x\SystemData2.pas';  // dl:ok hardcoded-absolute-path@8a0d -- REVIEWED 2026-10-23 text only: no file is touched
  S.BookNo:= 1;
  S.BookCount:= 2;
  S.Book:= 'C:\r\BDE-to-FireDAC.rules';  // dl:ok hardcoded-absolute-path@5f39 -- REVIEWED 2026-10-23 text only: no file is touched
  S.UnitElapsedMs:= MS_42S;
  S.TotalElapsedMs:= MS_3M10S;
  Check('steps.text.per.unit.unchanged', RunStepText(S) = 'Unit 2 of 5: SystemData2 -- book 1 of 2 BDE-to-FireDAC: reindexing after apply (0:42, total 3:10)', RunStepText(S));
end; // procedure

// B4 test helper: a path as the body of a JSON string.
function BatchJ(const S: string): string;
begin
  Result:= StringReplace(S, '\', '\\', [rfReplaceAll]);
end;

// B4 test helper: one apply/1 object as the engine puts it in units[] (or alone, for one
// --unit). AKind: 'o' ok; 'f' failed, nothing written; 'w' failed after the fake wrote the
// file (the editor's restore must undo it); 'r' refused; 'e' the book's rule_errors; 'c' the
// 1.33.1 configuration stop (refused, exit_code 6).
function BatchTestEntry(const AUnit: string; AKind: Char; const AText: string): string;
begin
  case AKind of
    'o': Result:= '"ok":true,"error":"","rule_errors":[],"edits_count":1,"converted":[],"todos":[],"reemit_notes":[],"warnings":[]';
    'r': Result:= Format('"ok":false,"refused":true,"error":"%s","reason":"%s","rule_errors":[],"edits_count":0', [AText, AText]);
    'e': Result:= '"ok":false,"error":"conversion rules failed validation","rule_errors":[{"line":2,"message":"link ToPath not found"}],"edits_count":0';
    'c': Result:= Format('"ok":false,"refused":true,"error":"%s","reason":"%s","rule_errors":[],"edits_count":0,"exit_code":6', [AText, AText]);
    else Result:= Format('"ok":false,"refused":false,"error":"%s","rule_errors":[],"edits_count":0', [AText]);
  end; // case
  Result:= '{"schema":"apply/1","unit":"' + BatchJ(AUnit) + '",' + Result + '}';
end;

// B4 test helper: the apply-batch/1 document around AEntries (AKinds: one BatchTestEntry kind
// per entry); AExit = the worst unit's code, as the engine computes it.
function BatchTestDoc(const AEntries: TArray<string>; const AKinds: string; out AExit: Integer): string;
var
  LOk, LRef, LFail: Integer;
begin
  LOk  := 0;
  LRef := 0;
  LFail:= 0;
  for var C: Char in AKinds do
    case C of
      'o': Inc(LOk);
      'r', 'c': Inc(LRef);
      else Inc(LFail);
    end; // case
  AExit:= 0;
  if LRef > 0 then
    AExit:= 1;
  if LFail > 0 then
    AExit:= 2;
  if Pos('c', AKinds) > 0 then
    AExit:= ENGINE_EXIT_CONFIG;
  Result:= Format('{"schema":"apply-batch/1","mode":"apply","units_count":%d,"ok":%s,"exit_code":%d,"ok_count":%d,"refused_count":%d,'
    + '"failed_count":%d,"classes_built":2,"units":[%s]}', [Length(AEntries), if AExit = 0 then 'true' else 'false', AExit, LOk, LRef, LFail, string.Join(',', AEntries)]);
end;

// B4 test helper: True when every condition holds (all are evaluated -- keep them safe).
function AllOf(const AConds: array of Boolean): Boolean;
begin
  Result:= True;
  for var LCond: Boolean in AConds do
    Result:= Result and LCond;
end;

// B4 test helper: the fake engine's decision -- AKind for a unit named AStem ('' = any) under
// ABook, 'o' (converted) for everything else.
function BatchKindFor(const AStem, ABook: string; AKind: Char): TFunc<string, string, Char>;
begin
  Result:= function(AUnit, ARulesFile: string): Char
    begin
      Result:= 'o';
      if ((AStem = '') or (FileStem(AUnit) = AStem)) and (ARulesFile = ABook) then
        Result:= AKind;
    end;
end;

{ B4 Task 4: the book-major batch loop (RunConversionBatched) with the engine faked. The
  fake writes '// <book>' into every unit it reports converted (and 'w' units), answers an
  apply-batch/1 whose units[].unit echo the --unit list, and a bare apply/1 for one --unit,
  as the engine does. }
procedure TestBatchRunner;
const
  ORIG       = 'unit U;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + 'end.' + sLineBreak;
  SUMMARY_2  = 'batch: 2 unit(s) -- 2 ok, 0 refused, 0 failed; 2 class(es) built; exit 0';
  UNITS_3    = 3;
  ROWS_4     = 4;
  CHUNKS_4   = 4;
  PREFIX     = 'batch apply not trusted: ';
var
  Root, Dir: string;
  CaseNo   : Integer;
  Log      : string;
  Steps    : TArray<TRunStep>;
  Calls    : TArray<string>;
  Polls    : Integer;
  Decide   : TFunc<string, string, Char>;  // (unit, book) -> a BatchTestEntry kind
  Answer   : TFunc<string, string>;        // nil = the fake's own answer; else replaces it
  ExitOver : Integer;                      // -1 = the answer's own exit code
  IdxCalls : Integer;
  IdxFailAt: Integer;                      // the AIndex call that fails; 0 = none
  Index    : TIndexFn;
  OnStep   : TRunStepFn;
  OnRow    : TConvertProgress;
  Fake     : TApplyBatchFn;
  Counting : TFunc<Boolean>;
  Rows     : TArray<TConvertRow>;
  S1, S2, S3: string;

  function Fresh(const AName: string): string;
  begin
    Result:= TPath.Combine(Dir, AName);
    TFile.WriteAllText(Result, ORIG, TEncoding.ASCII);
  end;

  procedure Reset;
  begin
    Inc(CaseNo);
    Dir:= TPath.Combine(Root, 'c' + IntToStr(CaseNo));
    TDirectory.CreateDirectory(Dir);
    Log      := '';
    Steps    := nil;
    Calls    := nil;
    Polls    := 0;
    Answer   := nil;
    ExitOver := -1;
    IdxCalls := 0;
    IdxFailAt:= 0;
    Decide:= function(AUnit, ABook: string): Char
      begin
        Result:= 'o';
      end;
    S1:= Fresh('S1.pas');
    S2:= Fresh('S2.pas');
    S3:= Fresh('S3.pas');
  end;

  // The row of AUnit x ABook ('' = a unit-level row); Status csConfigError + Note '(none)' when absent.
  function RowOf(const AUnit, ABook: string): TConvertRow;
  begin
    for var LRow: TConvertRow in Rows do
      if SameText(LRow.UnitPas, AUnit) and SameText(LRow.Book, ABook) then
        Exit(LRow);
    Result:= Default(TConvertRow);
    Result.Status:= csConfigError;
    Result.Note  := '(none)';
  end;

  function Untouched(const APas: string): Boolean;
  begin
    Result:= TFile.ReadAllText(APas) = ORIG;
  end;

  function BackupsOf(const APas: string): Integer;
  begin
    Result:= Length(TDirectory.GetFiles(Dir, ExtractFileName(APas) + '.BCK*'));
  end;

  function Describe: string;
  var
    LParts: TArray<string>;
  begin
    LParts:= nil;
    for var LRow: TConvertRow in Rows do
      LParts:= LParts + [Format('[%s/%s %s: %s]', [FileStem(LRow.UnitPas), FileStem(LRow.Book), ConvertStatusText(LRow.Status), LRow.Note])];
    Result:= string.Join('', LParts);
  end;

  // Rows[AIdx], or the absent row of RowOf when there is no such row.
  function RowAt(AIdx: Integer): TConvertRow;
  begin
    Result:= RowOf('', '?');
    if AIdx < Length(Rows) then
      Result:= Rows[AIdx];
  end;

  procedure CheckOrderAndSummary;
  var
    LSumOk : Boolean;
    LSizeOk: Boolean;
  begin
    Reset;
    Rows:= RunConversionBatched([S1, S2], ['A.rules', 'B.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    Check('batch.steps.order.2x2', Log = 'u0/2 rb;u1/2 bk;u2/2 bk;u1/2 b1/2 ab;u1/2 b1/2 ra;u1/2 b2/2 ab;u1/2 b2/2 ra;'
      + 'row:S1/A;row:S1/B;row:S2/A;row:S2/B;', Log);
    Check('batch.calls.one.per.book', string.Join('|', Calls) = 'A:S1,S2|B:S1,S2', string.Join('|', Calls));
    Check('batch.converted.with.backups', AllOf([Length(Rows) = ROWS_4, RowOf(S1, 'B.rules').Status = csConverted,
      RowOf(S2, 'A.rules').Status = csConverted, TFile.Exists(S1 + '.BCK1'), TFile.Exists(S2 + '.BCK1'),
      RowOf(S2, 'B.rules').Backup = S2 + '.BCK1', Pos('// B.rules', TFile.ReadAllText(S2)) > 0]), Describe);
    LSumOk := True;
    LSizeOk:= True;
    for var LStep: TRunStep in Steps do
    begin
      LSumOk := LSumOk and ((LStep.Phase = rpReindexAfter) = (LStep.Summary = SUMMARY_2)) and ((LStep.Phase = rpReindexAfter) or (LStep.Summary = ''));
      LSizeOk:= LSizeOk and ((LStep.Phase in [rpApplyBatch, rpReindexAfter]) = (LStep.BatchUnits = 2));
    end;
    Check('batch.summary.on.reindex.step', LSumOk and (Length(Steps) > 0), Log);
    Check('batch.steps.batch.units', LSizeOk and (Length(Steps) > 0), Log);
  end;

  procedure CheckChunks;
  begin
    Reset;
    Rows:= RunConversionBatched([S1, S2, S3], ['A.rules', 'B.rules'], Fake, Index, OnRow, Counting, OnStep, False, False, 2);
    Check('batch.rows.final.per.unit', Log = 'u0/3 rb;u1/3 bk;u2/3 bk;u3/3 bk;u1/3 b1/2 ab;u1/3 b1/2 ra;u3/3 b1/2 ab;u3/3 b1/2 ra;'
      + 'u1/3 b2/2 ab;u1/3 b2/2 ra;row:S1/A;row:S1/B;row:S2/A;row:S2/B;u3/3 b2/2 ab;u3/3 b2/2 ra;row:S3/A;row:S3/B;', Log);
    Check('batch.chunks.two.calls', string.Join('|', Calls) = 'A:S1,S2|A:S3|B:S1,S2|B:S3', string.Join('|', Calls));
    // The one-unit chunk got a BARE apply/1 (as the engine answers one --unit) and converted.
    Check('batch.single.unit.chunk.converted', (RowOf(S3, 'A.rules').Status = csConverted) and (RowOf(S3, 'B.rules').Status = csConverted), Describe);
    Check('batch.cancel.polled.per.chunk.no.cancel', Polls = CHUNKS_4, IntToStr(Polls));
  end;

  // S1 and S2 through books A and B, one chunk per book; Decide says what S2 meets in ABook.
  procedure RunS2(const ABook: string; AKind: Char);
  begin
    Reset;
    Decide:= BatchKindFor('S2', ABook, AKind);
    Rows:= RunConversionBatched([S1, S2], ['A.rules', 'B.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
  end;

  procedure CheckFailures;
  begin
    // --- S2 fails on book A after the fake wrote it: restored, finished; book B runs on S1 alone ---
    RunS2('A.rules', 'w');
    Check('batch.unit.failed.restored', AllOf([RowOf(S2, 'A.rules').Status = csFailedRestored, RowOf(S2, 'A.rules').Note = 'boom S2',
      Untouched(S2), RowOf(S2, 'B.rules').Note = '(none)', RowOf(S1, 'A.rules').Status = csConverted,
      RowOf(S1, 'B.rules').Status = csConverted, string.Join('|', Calls) = 'A:S1,S2|B:S1', BackupsOf(S2) = 1]),
      Describe + ' ' + string.Join('|', Calls));

    // --- S2 refused on its first book: nothing restored, its backup dropped ---
    RunS2('A.rules', 'r');
    Check('batch.unit.refused.first.drops.backup', AllOf([RowOf(S2, 'A.rules').Status = csRefused, RowOf(S2, 'A.rules').Backup = '',
      BackupsOf(S2) = 0, Untouched(S2), Pos('u2/2 b1/2 rs', Log) = 0, RowOf(S1, 'B.rules').Status = csConverted]), Describe + ' ' + Log);

    // --- S2 refused on book B after A converted it: restored, A's row rolled back ---
    RunS2('B.rules', 'r');
    Check('batch.unit.refused.later.rolls.back', AllOf([RowOf(S2, 'A.rules').Status = csRolledBack, RowOf(S2, 'B.rules').Status = csRefused,
      Untouched(S2), BackupsOf(S2) = 1, Pos('u2/2 b2/2 rs', Log) > 0, RowOf(S1, 'B.rules').Status = csConverted]), Describe + ' ' + Log);

    // --- book A fails validation: ONE book-skipped row, every unit runs book B ---
    Reset;
    Decide:= BatchKindFor('', 'A.rules', 'e');
    Rows:= RunConversionBatched([S1, S2, S3], ['A.rules', 'B.rules'], Fake, Index, OnRow, nil, OnStep, False, False, 2);
    Check('batch.book.invalid.once', AllOf([Length(Rows) = ROWS_4, RowOf(S1, 'A.rules').Status = csBookSkipped,
      RowOf(S2, 'A.rules').Note = '(none)', RowOf(S3, 'B.rules').Status = csConverted,
      string.Join('|', Calls) = 'A:S1,S2|B:S1,S2|B:S3']), Describe + ' ' + string.Join('|', Calls));
    Check('batch.book.invalid.notreached.none', Length(NotReachedUnits(Rows, [S1, S2, S3], ['A.rules', 'B.rules'])) = 0,
      string.Join(',', NotReachedUnits(Rows, [S1, S2, S3], ['A.rules', 'B.rules'])));
  end;

  procedure CheckUntrusted;
  var
    LAll  : Boolean;
    LShort: string;
    LExit : Integer;
  begin
    // --- units[] short: 2 entries for 3 units -- the whole chunk is restored ---
    Reset;
    LShort:= BatchTestDoc([BatchTestEntry(S1, 'o', ''), BatchTestEntry(S2, 'o', '')], 'oo', LExit);
    Answer:= function(AJson: string): string
      begin
        Result:= LShort;
      end;
    Rows:= RunConversionBatched([S1, S2, S3], ['A.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    LAll:= Length(Rows) = UNITS_3;
    for var LRow: TConvertRow in Rows do
      LAll:= LAll and (LRow.Status = csFailedRestored) and LRow.Note.StartsWith(PREFIX);
    Check('batch.untrusted.short.units.restores.chunk', LAll and Untouched(S1) and Untouched(S2) and Untouched(S3), Describe);

    // --- the engine died: no apply-batch/1 at all ---
    Reset;
    ExitOver:= 1;
    Answer:= function(AJson: string): string
      begin
        Result:= 'engine died';
      end;
    Rows:= RunConversionBatched([S1, S2], ['A.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    Check('batch.untrusted.unparseable', AllOf([Length(Rows) = 2, RowAt(0).Status = csFailedRestored, RowAt(1).Status = csFailedRestored,
      Pos(PREFIX, RowAt(0).Note) = 1, Pos('engine died', RowAt(0).Note) > 0, Untouched(S1), Untouched(S2)]), Describe);

    // --- rule_errors on SOME units only (1 of 3): not trusted, the whole chunk restored ---
    Reset;
    LShort:= BatchTestDoc([BatchTestEntry(S1, 'o', ''), BatchTestEntry(S2, 'e', ''), BatchTestEntry(S3, 'o', '')], 'oeo', LExit);
    Answer:= function(AJson: string): string
      begin
        Result:= LShort;
      end;
    Rows:= RunConversionBatched([S1, S2, S3], ['A.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    LAll:= Length(Rows) = UNITS_3;
    for var LRow: TConvertRow in Rows do
      LAll:= LAll and (LRow.Status = csFailedRestored) and LRow.Note.StartsWith(PREFIX + 'rule_errors on 1 of 3 unit(s) only');
    Check('batch.untrusted.partial.rule.errors', LAll and Untouched(S1) and Untouched(S2) and Untouched(S3), Describe);
    // --- exit 0 with failed_count 1: the exit contract is broken ---
    Reset;
    ExitOver:= 0;
    Answer:= function(AJson: string): string
      begin
        Result:= StringReplace(StringReplace(AJson, '"failed_count":0', '"failed_count":1', []), '"ok_count":2', '"ok_count":1', []);
      end;
    Rows:= RunConversionBatched([S1, S2], ['A.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    Check('batch.contract.broken', AllOf([Length(Rows) = 2, RowAt(0).Status = csFailedRestored, RowAt(1).Status = csFailedRestored,
      Pos(PREFIX + 'exit_code 0', RowAt(0).Note) = 1, Untouched(S1), Untouched(S2)]), Describe);

    // --- the reindex after book B's chunk fails (D4): both units restored, A's rows rolled back ---
    Reset;
    IdxFailAt:= UNITS_3; // 1 = before, 2 = after book A, 3 = after book B
    Rows:= RunConversionBatched([S1, S2], ['A.rules', 'B.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    Check('batch.reindex.after.fails.restores.chunk', AllOf([RowOf(S1, 'A.rules').Status = csRolledBack, RowOf(S2, 'A.rules').Status = csRolledBack,
      RowOf(S1, 'B.rules').Status = csFailedRestored, RowOf(S2, 'B.rules').Note = 'reindex after batch apply failed: idx failed',
      Untouched(S1), Untouched(S2)]), Describe);
  end;

  procedure CheckStops;
  var
    LLock   : TFileStream;
    LNotSeen: TArray<string>;
    LPolls  : Integer;
  begin
    // --- exit 6 on the first chunk: every unit of it csConfigError, the run stops ---
    Reset;
    ExitOver:= ENGINE_EXIT_CONFIG;
    Decide:= function(AUnit, ABook: string): Char
      begin
        Result:= 'f';
      end;
    Rows:= RunConversionBatched([S1, S2, S3], ['A.rules', 'B.rules'], Fake, Index, OnRow, nil, OnStep, False, False, 2);
    LNotSeen:= NotReachedUnits(Rows, [S1, S2, S3], ['A.rules', 'B.rules']);
    Check('batch.config.error.stops', AllOf([Length(Rows) = 2, RowAt(0).Status = csConfigError, RowAt(0).StoppedRun,
      RowAt(1).Status = csConfigError, not RowAt(1).StoppedRun, string.Join('|', Calls) = 'A:S1,S2',
      string.Join(',', LNotSeen) = S3, BackupsOf(S1) = 0, Pos(' ra;', Log) = 0]), Describe + ' ' + Log);

    // --- cancel before chunk 2 of book A: chunk 1 keeps book A, no book B call ---
    Reset;
    LPolls:= 0;
    Rows:= RunConversionBatched([S1, S2, S3], ['A.rules', 'B.rules'], Fake, Index, OnRow,
      function: Boolean
      begin
        Inc(LPolls);
        Result:= LPolls >= 2;
      end, OnStep, False, False, 2);
    Polls:= LPolls;
    LNotSeen:= NotReachedUnits(Rows, [S1, S2, S3], ['A.rules', 'B.rules']);
    // Plan 3.6: a unit short of a book is not reached by it -- chunk 1's units miss book B.
    // R4: and it ends UNCHANGED, as on the per-unit path: book A is undone (csRolledBack), the
    // backup that undid it is kept and named.
    Check('batch.cancel.between.chunks.restores', AllOf([Length(Rows) = 2, RowOf(S1, 'A.rules').Status = csRolledBack, RowOf(S2, 'A.rules').Status = csRolledBack,
      Pos('cancelled', RowOf(S1, 'A.rules').Note) > 0, Pos('S1.pas.BCK1', RowOf(S1, 'A.rules').Note) > 0, Untouched(S1), Untouched(S2), BackupsOf(S1) = 1,
      string.Join('|', Calls) = 'A:S1,S2', string.Join(',', LNotSeen) = string.Join(',', [S1, S2, S3]),
      Untouched(S3), BackupsOf(S3) = 0]), Describe + ' notreached=' + string.Join(',', LNotSeen));
    Check('batch.cancel.polled.per.chunk', Polls = 2, IntToStr(Polls)); // 1 chunk attempted + the poll that cancelled

    // --- R4: cancel before book B's second chunk: S1/S2 have every book and stay converted,
    // S3 has book A only and is restored ---
    Reset;
    LPolls:= 0;
    Rows:= RunConversionBatched([S1, S2, S3], ['A.rules', 'B.rules'], Fake, Index, OnRow,
      function: Boolean
      begin
        Inc(LPolls);
        Result:= LPolls >= CHUNKS_4;
      end, OnStep, False, False, 2);
    LNotSeen:= NotReachedUnits(Rows, [S1, S2, S3], ['A.rules', 'B.rules']);
    Check('batch.cancel.keeps.complete.units', AllOf([RowOf(S1, 'B.rules').Status = csConverted, RowOf(S2, 'B.rules').Status = csConverted,
      not Untouched(S1), RowOf(S3, 'A.rules').Status = csRolledBack, Untouched(S3), BackupsOf(S3) = 1,
      string.Join(',', LNotSeen) = S3]), Describe + ' notreached=' + string.Join(',', LNotSeen));

    // --- S1's backup cannot be taken: csUnitSkipped, never in a --unit list ---
    Reset;
    LLock:= TFileStream.Create(S1, fmOpenRead or fmShareExclusive);
    try
      Rows:= RunConversionBatched([S1, S2], ['A.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    finally
      LLock.Free;
    end; // try
    Check('batch.backup.failure.skips.unit', AllOf([RowOf(S1, '').Status = csUnitSkipped, Pos('backup failed', RowOf(S1, '').Note) > 0,
      string.Join('|', Calls) = 'A:S2', RowOf(S2, 'A.rules').Status = csConverted, BackupsOf(S1) = 0]), Describe + ' ' + string.Join('|', Calls));
  end;

  // Engine 25cd99de (merged, not on the pin): a never-indexed --unit is REFUSED in a batch,
  // with per-unit and top-level exit_code. The loop restores nothing on it and keeps the rest.
  procedure CheckUnindexedRefused;
  var
    LJson: string;
    LDoc : TApplyBatch;
  begin
    Reset;
    LJson:= '{"schema":"apply-batch/1","mode":"apply","units_count":2,"ok":false,"exit_code":1,"ok_count":1,"refused_count":1,"failed_count":0,'
      + '"classes_built":1,"units":[{"schema":"apply/1","unit":"' + BatchJ(S1) + '","ok":true,"exit_code":0,"error":"","rule_errors":[],"edits_count":1},'
      + '{"schema":"apply/1","unit":"' + BatchJ(S2) + '","ok":false,"exit_code":1,"refused":true,"error":"' + BatchJ(S2)
      + ' is not covered by any supplied --db -- index it first","reason":"' + BatchJ(S2) + ' is not covered by any supplied --db -- index it first",'
      + '"rule_errors":[],"edits_count":0}]}';
    LDoc:= ParseApplyBatchJson(LJson, APPLY_FEATURES_ALL);
    Check('batch.unindexed.refused.25cd99de.parse', AllOf([LDoc.Valid, LDoc.ExitCode = 1, LDoc.RefusedCount = 1, BatchUnitsMatch(LDoc, [S1, S2]),
      not BatchContractBroken(LDoc)]) and LDoc.Units[1].Refused);
    Decide:= function(AUnit, ABook: string): Char
      begin
        Result:= if FileStem(AUnit) = 'S2' then 'r' else 'o';
      end;
    Answer:= function(AJson: string): string
      begin
        Result:= LJson;
      end;
    Rows:= RunConversionBatched([S1, S2], ['A.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    Check('batch.unindexed.refused.25cd99de', AllOf([RowOf(S1, 'A.rules').Status = csConverted, RowOf(S2, 'A.rules').Status = csRefused,
      Pos('not covered by any supplied --db', RowOf(S2, 'A.rules').Note) > 0, Untouched(S2), BackupsOf(S2) = 0, BackupsOf(S1) = 1]), Describe);
  end;

  // R1 / R5: an exit-6 chunk under the 1.33.1 contract (every entry refused, exit_code 6) is
  // a configuration stop that wrote nothing; an entry of an exit-6 chunk that says it WROTE
  // (an older engine) is restored instead of trusted; an entry's exit_code that contradicts
  // its ok flag distrusts the whole chunk.
  procedure CheckEntryExitCodes;
  const
    CASTLIB = 'castlib C.cast: unknown value keyword Foo';
  var
    LDoc: string;

    function Refused6(const AUnit: string): string;
    begin
      Result:= '{"schema":"apply/1","unit":"' + BatchJ(AUnit) + '","ok":false,"refused":true,"reason":"' + CASTLIB + '","error":"' + CASTLIB
        + '","rule_errors":[],"edits_count":0,"exit_code":6}';
    end;

  begin
    Reset;
    ExitOver:= ENGINE_EXIT_CONFIG;
    Decide:= function(AUnit, ABook: string): Char
      begin
        Result:= 'r';
      end;
    LDoc:= '{"schema":"apply-batch/1","mode":"apply","units_count":2,"ok":false,"exit_code":6,"ok_count":0,"refused_count":2,"failed_count":0,'
      + '"classes_built":0,"units":[' + Refused6(S1) + ',' + Refused6(S2) + ']}';
    Answer:= function(AJson: string): string
      begin
        Result:= LDoc;
      end;
    Rows:= RunConversionBatched([S1, S2], ['A.rules', 'B.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    Check('batch.exit6.contract.refused.is.config.error', AllOf([Length(Rows) = 2, RowOf(S1, 'A.rules').Status = csConfigError,
      RowOf(S2, 'A.rules').Status = csConfigError, RowOf(S1, 'A.rules').Note = CASTLIB, RowOf(S1, 'A.rules').StoppedRun,
      BackupsOf(S1) = 0, BackupsOf(S2) = 0, Untouched(S1), Untouched(S2), string.Join('|', Calls) = 'A:S1,S2']), Describe);

    // An older engine's exit-6 chunk: S1's entry says ok and the fake WROTE it.
    Reset;
    ExitOver:= ENGINE_EXIT_CONFIG;
    Decide:= function(AUnit, ABook: string): Char
      begin
        Result:= if FileStem(AUnit) = 'S1' then 'o' else 'f';
      end;
    Rows:= RunConversionBatched([S1, S2], ['A.rules', 'B.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    Check('batch.exit6.entry.wrote.restored', AllOf([RowOf(S1, 'A.rules').Status = csConfigError, Untouched(S1), BackupsOf(S1) = 1,
      Pos('restored', RowOf(S1, 'A.rules').Note) > 0, RowOf(S2, 'A.rules').Status = csConfigError, BackupsOf(S2) = 0, Untouched(S2)]), Describe);

    // C3.1 (T1, mixed chunk): exit 6 on the chunk, but S1's own entry is an ordinary refusal
    // (exit_code 1, e.g. unindexed) -- it stays csRefused with its own reason, nothing written;
    // S2 (exit_code 6) is the configuration error and carries the stop.
    Reset;
    ExitOver:= ENGINE_EXIT_CONFIG;
    Decide:= function(AUnit, ABook: string): Char
      begin
        Result:= 'r';
      end;
    LDoc:= '{"schema":"apply-batch/1","mode":"apply","units_count":2,"ok":false,"exit_code":6,"ok_count":0,"refused_count":2,"failed_count":0,'
      + '"classes_built":0,"units":[{"schema":"apply/1","unit":"' + BatchJ(S1) + '","ok":false,"refused":true,"reason":"unit is not indexed",'
      + '"error":"unit is not indexed","rule_errors":[],"edits_count":0,"exit_code":1},' + Refused6(S2) + ']}';
    Answer:= function(AJson: string): string
      begin
        Result:= LDoc;
      end;
    Rows:= RunConversionBatched([S1, S2], ['A.rules', 'B.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    Check('batch.exit6.entry.refused.stays.refused', AllOf([Length(Rows) = 2, RowOf(S1, 'A.rules').Status = csRefused,
      Pos('unit is not indexed', RowOf(S1, 'A.rules').Note) = 1, not RowOf(S1, 'A.rules').StoppedRun, RowOf(S2, 'A.rules').Status = csConfigError,
      RowOf(S2, 'A.rules').StoppedRun, BackupsOf(S1) = 0, BackupsOf(S2) = 0, Untouched(S1), Untouched(S2)]), Describe);

    // R5: S1's entry says ok=true with exit_code 2 -- the chunk is not trusted.
    Reset;
    Answer:= function(AJson: string): string
      begin
        Result:= StringReplace(AJson, '"edits_count":1,', '"edits_count":1,"exit_code":2,', []);
      end;
    Rows:= RunConversionBatched([S1, S2], ['A.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    Check('batch.entry.exit.contradicts.restores.chunk', AllOf([Length(Rows) = 2, RowAt(0).Status = csFailedRestored, RowAt(1).Status = csFailedRestored,
      Pos(PREFIX + 'units[0] exit_code 2 contradicts ok=true', RowAt(0).Note) = 1, Untouched(S1), Untouched(S2)]), Describe);

    // R5: S2's refused entry says exit_code 6 under a batch exit_code of 1 -- not trusted.
    Reset;
    Decide:= BatchKindFor('S2', 'A.rules', 'r');
    Answer:= function(AJson: string): string
      begin
        Result:= StringReplace(AJson, '"edits_count":0', '"edits_count":0,"exit_code":6', []);
      end;
    Rows:= RunConversionBatched([S1, S2], ['A.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    Check('batch.entry.exit.exceeds.restores.chunk', AllOf([Length(Rows) = 2, RowAt(0).Status = csFailedRestored, RowAt(1).Status = csFailedRestored,
      Pos(PREFIX + 'units[1] exit_code 6 exceeds the batch exit_code 1', RowAt(0).Note) = 1, Untouched(S1), Untouched(S2)]), Describe);

    // R1 (b): an exit-6 answer that cannot be read per unit -- every unit restored, backups kept.
    Reset;
    ExitOver:= ENGINE_EXIT_CONFIG;
    Answer:= function(AJson: string): string
      begin
        Result:= 'engine died';
      end;
    Rows:= RunConversionBatched([S1, S2], ['A.rules', 'B.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    Check('batch.exit6.unreadable.restores.keeps.backup', AllOf([Length(Rows) = 2, RowOf(S1, 'A.rules').Status = csConfigError,
      RowOf(S2, 'A.rules').Status = csConfigError, Untouched(S1), Untouched(S2), BackupsOf(S1) = 1, BackupsOf(S2) = 1]), Describe);

    // Review round 1: a configuration STOP in book B's first chunk leaves S3 with book A only --
    // restored like a cancel (every book or none).
    Reset;
    Decide:= function(AUnit, ABook: string): Char
      begin
        Result:= if ABook = 'B.rules' then 'c' else 'o';
      end;
    Rows:= RunConversionBatched([S1, S2, S3], ['A.rules', 'B.rules'], Fake, Index, OnRow, nil, OnStep, False, False, 2);
    Check('batch.config.stop.partial.unit.restored', AllOf([RowOf(S1, 'B.rules').Status = csConfigError, RowOf(S1, 'A.rules').Status = csRolledBack,
      RowOf(S3, 'A.rules').Status = csRolledBack, Pos('stopped', RowOf(S3, 'A.rules').Note) > 0, Untouched(S1), Untouched(S3), BackupsOf(S3) = 1,
      string.Join('|', Calls) = 'A:S1,S2|A:S3|B:S1,S2']), Describe + ' calls=' + string.Join('|', Calls));

    // Positive control: consistent per-entry codes are trusted.
    Reset;
    Answer:= function(AJson: string): string
      begin
        Result:= StringReplace(AJson, '"edits_count":1,', '"edits_count":1,"exit_code":0,', [rfReplaceAll]);
      end;
    Rows:= RunConversionBatched([S1, S2], ['A.rules'], Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    Check('batch.entry.exit.consistent.trusted', AllOf([Length(Rows) = 2, RowAt(0).Status = csConverted, RowAt(1).Status = csConverted,
      RowAt(0).Apply.ExitCode = 0]), Describe);
  end;

  // I3: a batched refusal on book B restores its unit (book A rolled back), so the re-run of
  // RerunJob (ALL books, refused units only) applies every book exactly ONCE to the file.
  procedure CheckRefusedRerun;
  var
    LJob : TConvertJob;
    LText: string;

    function Times(const ANeedle: string): Integer;
    begin
      Result:= (Length(LText) - Length(StringReplace(LText, ANeedle, '', [rfReplaceAll]))) div Length(ANeedle);
    end;

  begin
    Reset;
    Decide:= function(AUnit, ABook: string): Char
      begin
        Result:= if (FileStem(AUnit) <> 'S1') and (ABook = 'B.rules') then 'r' else 'o';
      end;
    LJob:= Default(TConvertJob);
    LJob.Units:= [S1, S2, S3];
    LJob.Books:= ['A.rules', 'B.rules'];
    Rows:= RunConversionBatched(LJob.Units, LJob.Books, Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    Check('batch.rerun.first.run.restored', AllOf([RowOf(S2, 'A.rules').Status = csRolledBack, RowOf(S2, 'B.rules').Status = csRefused,
      RowOf(S3, 'A.rules').Status = csRolledBack, Untouched(S2), Untouched(S3), BackupsOf(S2) = 1]), Describe);
    LJob:= RerunJob(LJob, [S2, S3], [S2, S3]);
    Decide:= function(AUnit, ABook: string): Char
      begin
        Result:= 'o';
      end;
    Calls:= nil;
    Rows:= RunConversionBatched(LJob.Units, LJob.Books, Fake, Index, OnRow, nil, OnStep, False, False, BATCH_MAX_UNITS);
    LText:= TFile.ReadAllText(S2);
    Check('batch.rerun.each.book.once', AllOf([string.Join('|', Calls) = 'A:S2,S3|B:S2,S3', Times('// A.rules') = 1, Times('// B.rules') = 1,
      RowOf(S2, 'B.rules').Status = csConverted, RowOf(S3, 'B.rules').Status = csConverted, BackupsOf(S2) = 2]),
      Describe + ' calls=' + string.Join('|', Calls) + ' text=' + LText);
  end;

  procedure CheckNotReachedPure;
  var
    LRows: TArray<TConvertRow>;
  begin
    SetLength(LRows, UNITS_3);
    LRows[0].UnitPas:= 'S1.pas';
    LRows[0].Book   := 'A.rules';
    LRows[0].Status := csConverted;
    LRows[1].UnitPas:= 'S1.pas';
    LRows[1].Book   := 'B.rules';
    LRows[1].Status := csConverted;
    LRows[2].UnitPas:= 'S2.pas';
    LRows[2].Book   := 'A.rules';
    LRows[2].Status := csConverted;
    Check('batch.notreached.pure.short', string.Join(',', NotReachedUnits(LRows, ['S1.pas', 'S2.pas'], ['A.rules', 'B.rules'])) = 'S2.pas');
    LRows[2].Status:= csFailedRestored;
    Check('batch.notreached.pure.terminal', Length(NotReachedUnits(LRows, ['S1.pas', 'S2.pas'], ['A.rules', 'B.rules'])) = 0);
    Check('batch.notreached.pure.no.rows', string.Join(',', NotReachedUnits(nil, ['S1.pas', 'S2.pas'], ['A.rules'])) = 'S1.pas,S2.pas');
    LRows[0].Status:= csBookSkipped;
    LRows[2].Book  := 'B.rules';
    LRows[2].Status:= csConverted;
    Check('batch.notreached.pure.book.skipped.counts', Length(NotReachedUnits(LRows, ['S1.pas', 'S2.pas'], ['A.rules', 'B.rules'])) = 0);
  end;

  // RunConversion dispatches on BatchModeFor: the per-unit loop polls cancel per unit, the
  // batch loop per chunk (none here: both units are missing).
  procedure CheckDispatch;
  var
    LJob: TConvertJob;
    LEng: TEngineAdapter;
    LDispatch: Boolean;
  begin
    LEng:= TEngineAdapter.Create('C:\nowhere\drag-lint.exe', []);  // dl:ok hardcoded-absolute-path@8495 -- REVIEWED 2026-10-23 deliberately non-existent exe: any engine call must fail loudly
    try
      LJob:= Default(TConvertJob);
      LJob.Books:= ['Book.rules'];
      LJob.Units:= ['C:\nowhere\A.pas', 'C:\nowhere\B.pas'];  // dl:ok hardcoded-absolute-path@d6c2 -- REVIEWED 2026-10-23 deliberately non-existent units (missing-unit rows)
      Polls:= 0;
      Rows:= RunConversion(LJob, LEng, nil, Counting, nil);
      LDispatch:= (Length(Rows) = 2) and (Rows[0].Status = csUnitSkipped) and (Pos('not found', Rows[1].Note) > 0);
      Check('batch.dispatch.per.unit.when.off', LDispatch and (Polls = 2), Format('%d row(s), %d poll(s)', [Length(Rows), Polls]));
      LJob.BatchSupported:= True;
      Polls:= 0;
      Rows:= RunConversion(LJob, LEng, nil, Counting, nil);
      LDispatch:= (Length(Rows) = 2) and (Rows[0].Status = csUnitSkipped) and (Pos('not found', Rows[1].Note) > 0);
      Check('batch.dispatch.batch.when.on', LDispatch and (Polls = 0), Format('%d row(s), %d poll(s)', [Length(Rows), Polls]));
      LJob.BatchOverride:= 'OFF';
      Polls:= 0;
      Rows:= RunConversion(LJob, LEng, nil, Counting, nil);
      Check('batch.dispatch.env.off', (Length(Rows) = 2) and (Polls = 2), Format('%d row(s), %d poll(s)', [Length(Rows), Polls]));
    finally
      LEng.Free;
    end; // try
  end;

begin
  Root:= TPath.Combine(TPath.GetTempPath, 'convrunner-batch-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Root);
  CaseNo:= 0;
  try
    Index:= function(out AOutput: string): Integer
      begin
        Inc(IdxCalls);
        AOutput:= if IdxCalls = IdxFailAt then 'idx failed' else '';
        Result := if IdxCalls = IdxFailAt then 1 else 0;
      end;
    OnStep:= procedure(const AStep: TRunStep)
      begin
        Steps:= Steps + [AStep];
        Log  := Log + RunStepCode(AStep);
      end;
    OnRow:= procedure(const ARow: TConvertRow; ADone, ATotal: Integer)
      begin
        Log:= Log + 'row:' + FileStem(ARow.UnitPas) + '/' + FileStem(ARow.Book) + ';';
      end;
    Counting:= function: Boolean
      begin
        Inc(Polls);
        Result:= False;
      end;
    Fake:= function(const AUnits: TArray<string>; const ARulesFile: string; out AJson: string): Integer
      var
        LEntries: TArray<string>;
        LKinds  : TArray<string>;
        LStems  : TArray<string>;
        LKind   : Char;
        LExit   : Integer;
      begin
        LEntries:= nil;
        LKinds  := nil;
        LStems  := nil;
        for var LUnit: string in AUnits do
        begin
          LKind:= Decide(LUnit, ARulesFile);
          if (LKind = 'o') or (LKind = 'w') then
            TFile.AppendAllText(LUnit, '// ' + ARulesFile + sLineBreak, TEncoding.ASCII);
          LEntries:= LEntries + [BatchTestEntry(LUnit, LKind, 'boom ' + FileStem(LUnit))];
          LKinds  := LKinds + [string(LKind)];
          LStems  := LStems + [FileStem(LUnit)];
        end;
        Calls:= Calls + [FileStem(ARulesFile) + ':' + string.Join(',', LStems)];
        AJson:= BatchTestDoc(LEntries, string.Join('', LKinds), LExit);
        if Length(AUnits) = 1 then
          AJson:= LEntries[0]; // the engine answers ONE --unit with a bare apply/1
        if Assigned(Answer) then
          AJson:= Answer(AJson);
        Result:= if ExitOver >= 0 then ExitOver else LExit;
      end;
    CheckOrderAndSummary;
    CheckChunks;
    CheckFailures;
    CheckUntrusted;
    CheckStops;
    CheckUnindexedRefused;
    CheckEntryExitCodes;
    CheckRefusedRerun;
    CheckNotReachedPure;
    CheckDispatch;
  finally
    TDirectory.Delete(Root, True);
  end; // try
end; // procedure

{ C17: Conversion > Reindex project -- the summary-line parser, the refusal and
  the outcome text. }
procedure TestReindexProject;
const
  // `index --all`'s section line: NOT what the editor's direct run prints, and not read.
  SECTION_LINE = '=== Fix -> C:\x\_D-RAG\Fix.sqlite : files=40 symbols=5937 refs=37493 walked=38 attempted=2 up-to-date=36 [1.2s, n/a] ===';
  DIRECT_OUT   = 'Database: C:\x\_D-RAG\Fix.sqlite' + sLineBreak + 'Compile closure: 3 file(s):' + sLineBreak + '  C:\x\A.pas' + sLineBreak
    + 'Done. Files: 4, Symbols: 10, Refs: 20, skipped 3 up-to-date, 0.14s' + sLineBreak;
  DONE_ONLY    = 'Done. Files: 4, Symbols: 10, Refs: 20, 0.14s';
  DB           = 'C:\p\_D-RAG\P.sqlite';  // dl:ok hardcoded-absolute-path@f05e -- REVIEWED 2026-10-10 text only: no file is touched
  PROJ         = 'C:\p\P.dproj';           // dl:ok hardcoded-absolute-path@b439 -- REVIEWED 2026-10-10 text only: no file is touched
  MS_3S        = 3000;
  FILES_4      = 4;
  CLOSURE_3    = 3;
var
  Files, Closure: Integer;
  IsErr        : Boolean;
  Text         : string;
begin
  Check('reindex.parse.section.not.read', not ParseIndexSummary('noise' + sLineBreak + SECTION_LINE + sLineBreak, Files, Closure)
    and (Files = -1) and (Closure = -1), Format('%d/%d', [Files, Closure]));
  Check('reindex.parse.direct', ParseIndexSummary(DIRECT_OUT, Files, Closure) and (Files = FILES_4) and (Closure = CLOSURE_3), Format('%d/%d', [Files, Closure]));
  Check('reindex.parse.done.only', ParseIndexSummary(DONE_ONLY, Files, Closure) and (Files = FILES_4) and (Closure = -1), Format('%d/%d', [Files, Closure]));
  Check('reindex.parse.none', not ParseIndexSummary('FATAL: cannot open', Files, Closure) and (Files = -1) and (Closure = -1), Format('%d/%d', [Files, Closure]));

  Check('reindex.refuse.running', ReindexRefusal(True, DB, PROJ, True) = 'Reindex refused: a conversion is running -- reindex after it finishes.', ReindexRefusal(True, DB, PROJ, True));
  Check('reindex.refuse.missing', ReindexRefusal(False, DB, PROJ, False)
    = 'Reindex refused: the project index C:\p\_D-RAG\P.sqlite has no project file on disk -- expected C:\p\P.dproj.', ReindexRefusal(False, DB, PROJ, False));
  // The SAME text the Convert tab refuses with (NoProjectFileText).
  Check('reindex.refuse.same.as.convert', ReindexRefusal(False, DB, '', False) = 'Reindex refused: ' + NoProjectFileText(DB, '') + '.', ReindexRefusal(False, DB, '', False));
  Check('reindex.refuse.no.file.guess', Pos('<Project>.dproj beside its _D-RAG folder', NoProjectFileText(DB, '')) > 0, NoProjectFileText(DB, ''));
  Check('reindex.refuse.none', ReindexRefusal(False, DB, PROJ, True) = '', ReindexRefusal(False, DB, PROJ, True));

  Text:= ReindexOutcomeText(0, DIRECT_OUT, PROJ, DB, MS_3S, IsErr);
  Check('reindex.outcome.ok', (Text = 'Reindexed P.dproj (P.sqlite): 4 file(s) in the index, compile closure 3 (0:03)') and not IsErr, Text);
  Check('reindex.outcome.no.engine.names', (Pos('files=', Text) = 0) and (Pos('walked', Text) = 0), Text);
  Text:= ReindexOutcomeText(0, DONE_ONLY, PROJ, DB, MS_3S, IsErr);
  Check('reindex.outcome.ok.no.closure', (Text = 'Reindexed P.dproj (P.sqlite): 4 file(s) in the index (0:03)') and not IsErr, Text);
  Text:= ReindexOutcomeText(0, 'nothing useful', PROJ, DB, MS_3S, IsErr);
  Check('reindex.outcome.ok.no.summary', (Text = 'Reindexed P.dproj (P.sqlite) (0:03); the engine printed no summary line.') and not IsErr, Text);
  Text:= ReindexOutcomeText(1, 'ERROR: cannot open db' + sLineBreak + 'more', PROJ, DB, MS_3S, IsErr);
  Check('reindex.outcome.failed', (Text = 'Reindex of P.dproj (P.sqlite) failed (exit 1): ERROR: cannot open db more') and IsErr, Text);
  Text:= ReindexOutcomeText(ENGINE_OUTCOME_CANCELLED, '', PROJ, DB, MS_3S, IsErr);
  Check('reindex.outcome.cancelled', (Text = 'Reindex of P.dproj (P.sqlite) cancelled after 0:03 -- the index may be partly refreshed; run it again.') and not IsErr, Text);
  Text:= ReindexOutcomeText(ENGINE_OUTCOME_TIMEOUT, '', PROJ, DB, MS_3S, IsErr);
  Check('reindex.outcome.timeout', (Text = 'Reindex of P.dproj (P.sqlite) failed: the engine did not finish in time (0:03).') and IsErr, Text);
  Check('reindex.menu.hint.names.db', ReindexMenuHint(DB) = 'Refresh the project index C:\p\_D-RAG\P.sqlite (incremental index --project) -- after IDE edits, or between conversion stages', ReindexMenuHint(DB));
end; // procedure

{ The real engine on a 3-file fixture (one TLabel, a one-#convert book) -- the
  shape measured converting on 2026-09-29 (dry run 106 s; the bad book 93 s).
  Two jobs, one apply each -- the slowest test in the runner:
    1. ONLY an invalid book: a book-skip row, the unit untouched, and NO .BCK
       left behind (the run's own fresh backup is dropped when nothing changed);
    2. the good book: converted in place, .BCK1 for .pas and .dfm, .dfm still text. }
procedure TestConvertRunnerLive;
const
  DFM_HEAD_CHARS = 40;
var
  Exe, Dir, Db, Dpr, Pas, Dfm, Book, Bad, Output: string;
  Eng : TEngineAdapter;
  Job : TConvertJob;
  Rows: TArray<TConvertRow>;
begin
  Exe:= ResolveExe;
  if (Exe = '') or not TFile.Exists(LibWin64) then
  begin
    Skip('runner.live', 'exe or library-Win64 absent');
    Exit;
  end;
  Dir:= TPath.Combine(TPath.GetTempPath, 'convrunner-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    Dpr := TPath.Combine(Dir, 'Fix.dpr');
    Pas := TPath.Combine(Dir, 'FixUnit.pas');
    Dfm := TPath.Combine(Dir, 'FixUnit.dfm');
    Book:= TPath.Combine(Dir, 'Fix.rules');
    Bad := TPath.Combine(Dir, 'Bad.rules');
    Db  := TPath.Combine(Dir, 'Fix.sqlite');
    WriteFixDpr(Dpr);
    TFile.WriteAllText(Pas, 'unit FixUnit;' + sLineBreak + sLineBreak + 'interface' + sLineBreak + sLineBreak + 'uses' + sLineBreak +
      '  Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, System.Classes;' + sLineBreak + sLineBreak + 'type' + sLineBreak +
      '  TFixForm = class(TForm)' + sLineBreak + '    Label1: TLabel;' + sLineBreak + '  end;' + sLineBreak + sLineBreak + 'var' + sLineBreak +
      '  FixForm: TFixForm;' + sLineBreak + sLineBreak + 'implementation' + sLineBreak + sLineBreak + '{$R *.dfm}' + sLineBreak + sLineBreak + 'end.' + sLineBreak, TEncoding.ASCII);
    TFile.WriteAllText(Dfm, 'object FixForm: TFixForm' + sLineBreak + '  Left = 0' + sLineBreak + '  Top = 0' + sLineBreak + '  Caption = ''Fix''' + sLineBreak +
      '  object Label1: TLabel' + sLineBreak + '    Left = 8' + sLineBreak + '    Top = 8' + sLineBreak + '    Caption = ''Hello''' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak, TEncoding.ASCII);
    TFile.WriteAllText(Book, '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls' + sLineBreak + '#link Caption <- Caption' + sLineBreak +
      '#link Left <- Left' + sLineBreak + '#link Top <- Top' + sLineBreak, TEncoding.ASCII);
    TFile.WriteAllText(Bad, '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls' + sLineBreak + '#link NoSuchProp <- AlsoNoSuchProp' + sLineBreak, TEncoding.ASCII);
    Eng:= TEngineAdapter.Create(Exe, [Db, LibWin64]);
    try
      Check('runner.live.index', Eng.IndexProject(Dpr, Db, Output) = 0, Output);
      // The Convert tab's pre-flight source: the files table, by PATH. The
      // fixture unit must be listed; a same-named file elsewhere must not match.
      var LFiles: TArray<string>;
      var LListed: Boolean:= Eng.ListIndexedFiles([Db], LFiles, Output);
      Check('runner.live.indexed.files', LListed and UnitInIndex(Pas, LFiles) and not UnitInIndex(TPath.Combine(TPath.GetTempPath, 'FixUnit.pas'), LFiles),
        Format('listed=%s n=%d %s', [BoolToStr(LListed, True), Length(LFiles), Output]));
      Job:= Default(TConvertJob);
      Job.Units      := [Pas];
      Job.Dbs        := [Db, LibWin64];
      Job.ProjectDb  := Db;
      Job.ProjectFile:= Dpr;

      var LBefore: string:= TFile.ReadAllText(Pas);
      Job.Books:= [Bad];
      Rows:= RunConversion(Job, Eng, nil, nil, nil);
      Check('runner.invalid.book.skipped', (Length(Rows) = 1) and (Rows[0].Status = csBookSkipped) and SameText(Rows[0].Book, Bad), Format('%d rows', [Length(Rows)]));
      Check('runner.invalid.book.unit.untouched', TFile.ReadAllText(Pas) = LBefore);
      Check('runner.invalid.book.no.backup', not TFile.Exists(Pas + '.BCK1') and not TFile.Exists(Dfm + '.BCK1'));

      Job.Books:= [Book];
      Rows:= RunConversion(Job, Eng, nil, nil, nil);
      Check('runner.live.converted', (Length(Rows) = 1) and (Rows[0].Status = csConverted), Format('%d rows', [Length(Rows)]));
      Check('runner.live.pas.changed', Pos('TStaticText', TFile.ReadAllText(Pas)) > 0);
      Check('runner.live.bck1', TFile.Exists(Pas + '.BCK1') and (Pos('TLabel', TFile.ReadAllText(Pas + '.BCK1')) > 0));
      Check('runner.live.dfm.bck1', TFile.Exists(Dfm + '.BCK1'));
      Check('runner.live.dfm.still.text', TFile.ReadAllText(Dfm).StartsWith('object '), Copy(TFile.ReadAllText(Dfm), 1, DFM_HEAD_CHARS));
    finally
      Eng.Free;
    end; // try
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end; // procedure

{ ListUnits answers per DB SET, not per adapter: the picker's project column and
  library column come from separate calls, so a project DB must not surface an
  RTL unit and the library must. Hits the real exe + indexes; Skips without them. }
procedure TestListUnitsPerDb;
const
  ProjectDb = 'C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite';
var
  Exe : string        ;
  eng : TEngineAdapter;
  Proj: TArray<string>;
  Lib : TArray<string>;
  Err : string        ;
begin
  Exe:= ResolveExe;
  if (Exe = '') or not TFile.Exists(LibWin64) or not TFile.Exists(ProjectDb) then
  begin
    Skip('engine.listunits', 'exe, library-Win64 or CLIENT project db absent');
    Exit;
  end;
  // The adapter's own DB set is deliberately BOTH, so a result that ignored the
  // ADbs argument would show up as an RTL unit in the project list.
  eng:= TEngineAdapter.Create(Exe, [LibWin64, ProjectDb]);
  try
    Check('engine.listunits.project.ok', eng.ListUnits([ProjectDb], Proj, Err), Err);
    Check('engine.listunits.library.ok', eng.ListUnits([LibWin64], Lib, Err), Err);
    Check('engine.listunits.project.has.own', Contains(Proj, 'uMain'), IntToStr(Length(Proj)));
    Check('engine.listunits.project.no.rtl', not Contains(Proj, 'System.SysUtils'));
    Check('engine.listunits.library.has.rtl', Contains(Lib, 'System.SysUtils'), IntToStr(Length(Lib)));
  finally
    eng.Free;
  end; // try
end; // procedure

{ PURE: the status line's row count (the red error text must not spill over the
  controls below it: MainForm grows the line by these rows and moves them down). }
procedure TestStatusRows;
const
  ROW = 15;
begin
  Check('status.rows.empty.is.one', StatusRows(0, ROW, STATUS_MAX_ROWS) = 1);
  Check('status.rows.one.line', StatusRows(ROW, ROW, STATUS_MAX_ROWS) = 1);
  Check('status.rows.partial.rounds.up', StatusRows(ROW + 1, ROW, STATUS_MAX_ROWS) = 2);
  Check('status.rows.three', StatusRows(3 * ROW, ROW, STATUS_MAX_ROWS) = 3);
  Check('status.rows.capped', StatusRows(40 * ROW, ROW, STATUS_MAX_ROWS) = STATUS_MAX_ROWS);
  Check('status.rows.bad.rowheight', StatusRows(3 * ROW, 0, STATUS_MAX_ROWS) = 1);
end;

{ PURE: the unit-listing SELECT, plain and with the 1.67 conditional-copy filter
  (project_copies rows are library units copied into a project DB, not its own). }
procedure TestUnitListSql;
const
  PLAIN = 'SELECT DISTINCT name FROM symbols WHERE kind=''unit''';
begin
  Check('engine.unitlistsql.plain', UnitListSql(False) = PLAIN, UnitListSql(False));
  Check('engine.unitlistsql.copies', UnitListSql(True) = PLAIN + ' AND file_id NOT IN (SELECT file_id FROM project_copies)', UnitListSql(True));
  Check('engine.unitlistsql.no.dquote', Pos('"', UnitListSql(True)) = 0);
end;

{ The picker's library column per platform, and the one-platform-only note. }
procedure TestUnitPickPlatform;
var
  W32: TArray<string>;
  W64: TArray<string>;
begin
  Check('unitpick.merge.sorted.unique', string.Join(',', MergeUnitLists(['b', 'A'], ['a', 'C'])) = 'A,b,C', string.Join(',', MergeUnitLists(['b', 'A'], ['a', 'C'])));

  W32:= ['Only32', 'Shared'];
  W64:= ['shared', 'Only64'];
  Check('unitpick.lib.win32', string.Join(',', LibraryUnitsFor(cpWin32, W32, W64)) = 'Only32,Shared');
  Check('unitpick.lib.win64', string.Join(',', LibraryUnitsFor(cpWin64, W32, W64)) = 'shared,Only64');
  Check('unitpick.lib.both', string.Join(',', LibraryUnitsFor(cpBoth, W32, W64)) = 'Only32,Only64,Shared', string.Join(',', LibraryUnitsFor(cpBoth, W32, W64)));

  Check('unitpick.gap.only32', PlatformGapNote('Only32', W32, W64) = 'Only32: not in the Win64 library', PlatformGapNote('Only32', W32, W64));
  Check('unitpick.gap.only64.nocase', PlatformGapNote('only64', W32, W64) = 'only64: not in the Win32 library', PlatformGapNote('only64', W32, W64));
  Check('unitpick.gap.shared.silent', PlatformGapNote('SHARED', W32, W64) = '');
  Check('unitpick.gap.neither.silent', PlatformGapNote('MyProjectUnit', W32, W64) = '');
end; // procedure

{ DeclaringUnitOf hits the real drag-lint exe + library DB, so it Skips (not
  fails) when the exe or the Win64 library index is absent. }
procedure TestDeclaringUnit;
const
  { ORM3's CLIENT project index. It is per-PROJECT and lives in that project's own
    _D-RAG folder: the union DB this used to name (DB\ORM3\drag-lint.sqlite) was
    DELETED in the 2026-08-11 one-DB-per-project migration. A --db that does not
    exist makes the engine exit 2, so every call carrying it fails; resolve with
    `drag-lint resolve-dbs --in <file.pas>` rather than guessing a path. }
  ProjectDb = 'C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite';
var
  Exe: string        ;
  eng: TEngineAdapter;
  U  : string        ;
begin
  Exe:= ResolveExe;
  if (Exe = '') or not TFile.Exists(LibWin64) then
  begin
    Skip('engine.declaringunit', 'exe or library-Win64 db absent');
    Exit;
  end;
  eng:= TEngineAdapter.Create(Exe, [LibWin64, ProjectDb]);
  try
    U:= eng.DeclaringUnitOf('TcxButton');
    if U = '' then
      Skip('engine.declaringunit', 'TcxButton not indexed here')
    else
      Check('engine.declaringunit', SameText(U, 'cxButtons'), U);
  finally
    eng.Free;
  end;
end; // procedure

{ .castlib parse: a well-formed block yields one cast with multi-type accepts, the
  single yield, and the unquoted pas/todo templates. }
procedure TestCastLibParse;
const
  SRC = '# a comment'#13#10 + 'cast AssignGraphic'#13#10 + '  accepts TPicture, TBitmap, TGraphic'#13#10 + '  yields  TdxSmartGlyph'#13#10 +
  '  dfm     keep-bytes-if-compatible'#13#10 + '  pas     ''{dst}.Assign({src});'''#13#10 + '  todo    ''do it by hand'''#13#10 + 'end'#13#10;
var
  d: TArray<TCastDef>;
begin
  d:= LoadCastLibText(SRC);
  Check('castlib.count', Length(d) = 1, IntToStr(Length(d)));
  if Length(d) = 0 then
    Exit;
  Check('castlib.name', d[0].Name = 'AssignGraphic', d[0].Name);
  Check('castlib.accepts.count', Length(d[0].Accepts) = 3, IntToStr(Length(d[0].Accepts)));
  Check('castlib.accepts.bitmap', Contains(d[0].Accepts, 'TBitmap'));
  Check('castlib.yields', (Length(d[0].Yields) = 1) and (d[0].Yields[0] = 'TdxSmartGlyph'));
  Check('castlib.dfm' , d[0].Dfm         = 'keep-bytes-if-compatible', d[0].Dfm        );
  Check('castlib.pas' , d[0].PasTemplate = '{dst}.Assign({src});'    , d[0].PasTemplate);
  Check('castlib.todo', d[0].Todo        = 'do it by hand'           , d[0].Todo       );
end; // procedure

{ Tolerance: blank lines, comments, unknown keys, and a malformed (unclosed) block
  must not stop the good block from parsing. }
procedure TestCastLibTolerant;
const
  SRC = 'cast Broken'#13#10 + // no 'end' -> discarded when the next 'cast' starts
  '  accepts TFoo'#13#10 + 'cast Good'#13#10 + ''#13#10 + '  # inline comment line'#13#10 + '  accepts TA, TB'#13#10 + '  yields  TC'#13#10 +
  '  boguskey whatever here'#13#10 + // unknown key tolerated
  'end'#13#10;
var
  d: TArray<TCastDef>;
begin
  d:= LoadCastLibText(SRC);
  Check('castlib.tolerant.count', Length(d) = 1, IntToStr(Length(d)));
  if Length(d) = 0 then
    Exit;
  Check('castlib.tolerant.name', d[0].Name = 'Good', d[0].Name);
  Check('castlib.tolerant.yields', (Length(d[0].Yields) = 1) and (d[0].Yields[0] = 'TC'));
end;

{ ClassCastFor: matches a pair whose From is accepted AND To is yielded, case-
  insensitively; returns '' for an unbridged pair. }
procedure TestClassCastFor;
var
  d: TArray<TCastDef>;
begin
  d:= LoadCastLibText( 'cast AssignGraphic'#13#10 + '  accepts TPicture, TBitmap, TGraphic'#13#10 + '  yields  TdxSmartGlyph'#13#10 + 'end'#13#10);
  Check('castfor.picture', ClassCastFor(d, 'TPicture', 'TdxSmartGlyph') = 'AssignGraphic');
  Check('castfor.bitmap' , ClassCastFor(d, 'TBitmap' , 'TdxSmartGlyph') = 'AssignGraphic');
  Check('castfor.ci'     , ClassCastFor(d, 'tpicture', 'tdxsmartglyph') = 'AssignGraphic');
  Check('castfor.wrongto'  , ClassCastFor(d, 'TPicture', 'TStrings'     ) = '', 'should be blocked');
  Check('castfor.wrongfrom', ClassCastFor(d, 'TFont'   , 'TdxSmartGlyph') = '', 'should be blocked');
end;

{ The shipped casts.castlib parses and provides AssignGraphic. Skipped (not failed)
  when the file is not found from the test exe (lean checkout). }
procedure TestCastLibFile;
var
  P: string          ;
  d: TArray<TCastDef>;
begin
  // test exe lives at <root>\src\tools\convrules-editor\tests\ -> climb 4 to root.
  P:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..\..\docs\examples\convrules\casts.castlib'));
  if not TFile.Exists(P) then
  begin
    Skip('castlib.file', 'casts.castlib not found: ' + P);
    Exit;
  end;
  d:= LoadCastLib(P);
  Check('castlib.file.nonempty', Length(d) > 0, IntToStr(Length(d)));
  Check('castlib.file.assigngraphic', ClassCastFor(d, 'TPicture', 'TdxSmartGlyph') = 'AssignGraphic', 'AssignGraphic (TPicture->TdxSmartGlyph) not resolved from the shipped file');
end; // procedure

{ A #link with a class-cast NAME suffix (a single identifier) parses into Cast and
  re-emits byte-faithfully -- the existing DSL slot carries library cast names with no
  grammar change. }
procedure TestClassCastLinkRoundTrip;
var
  Book: TRuleBook;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString('#link Glyph <- Glyph : AssignGraphic'#13#10);
    Check('classcast.link.cast'  , Book.Nodes[0].Cast     = 'AssignGraphic'                       , Book.Nodes[0].Cast    );
    Check('classcast.link.from'  , Book.Nodes[0].LinkFrom = 'Glyph'                               , Book.Nodes[0].LinkFrom);
    Check('classcast.link.reemit', Book.Nodes[0].Emit     = '#link Glyph <- Glyph : AssignGraphic', Book.Nodes[0].Emit    );
  finally
    Book.Free;
  end;
end; // procedure

{ Criterion 1a: splitting a .rules text into blocks and rejoining them in order
  reproduces the original byte-for-byte -- including its exact line terminators,
  its blank lines, and a missing final EOL. Tested on synthetic input AND on the
  real shipped sample.rules. }
procedure TestBlockSplitRulesRoundTrip;
const
  SRC = '// preamble comment'#13#10 + ''#13#10 + '#convert A.TFrom -> B.TTo'#13#10 + '#link Text <- Text'#13#10 + '; semicolon comment'#13#10 + ''#13#10 +
  '#convert C.TX -> D.TY, D'#13#10 + '#link Color <- Color'; // NOTE: no trailing EOL on purpose
var
  Blocks: TRuleBlocks;
  P     : string     ;
  Text  : string     ;
begin
  Blocks:= SplitRulesBlocks(SRC);
  Check('blockfile.rules.count', Length(Blocks) = 3, IntToStr(Length(Blocks)));
  Check('blockfile.rules.kind0', Blocks[0].Kind = rbkPreamble, 'block 0 must be the preamble');
  Check('blockfile.rules.kind1', Blocks[1].Kind = rbkConvert , 'block 1 must be a #convert'  );
  Check('blockfile.rules.header1', Blocks[1].Header = '#convert A.TFrom -> B.TTo', Blocks[1].Header);
  Check('blockfile.rules.startline1', Blocks[1].StartLine = 3, IntToStr(Blocks[1].StartLine));
  Check('blockfile.rules.roundtrip', JoinBlocks(Blocks) = SRC, Format('got %d bytes, want %d', [Length(JoinBlocks(Blocks)), Length(SRC)]));

  // Edge cases: LF-only input keeps LF (terminators are carried, never detected or
  // rewritten), and empty input yields no blocks rather than one empty one.
  Blocks:= SplitRulesBlocks('#convert A.T -> B.T'#10 + '#link P <- Q'#10);
  Check('blockfile.rules.lf.roundtrip', JoinBlocks(Blocks) = '#convert A.T -> B.T'#10 + '#link P <- Q'#10, 'an LF-only file must come back LF-only');
  Check('blockfile.rules.lf.eol', BlockEol(Blocks[0]) = #10, 'BlockEol must report LF');
  Check('blockfile.rules.empty', Length(SplitRulesBlocks('')) = 0, 'empty text = no blocks');
  Check('blockfile.rules.empty.join', JoinBlocks(nil) = '', 'joining nothing yields ''''');

  // ...and against the real file (spec section 11: not only synthetic input).
  P:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..\..\convrules\sample.rules'));
  if not TFile.Exists(P) then
  begin
    Skip('blockfile.rules.roundtrip.file', 'sample.rules not found: ' + P);
    Exit;
  end;
  Text:= TFile.ReadAllText(P, TEncoding.ASCII);
  Blocks:= SplitRulesBlocks(Text);
  Check('blockfile.rules.roundtrip.file', JoinBlocks(Blocks) = Text, Format('got %d bytes, want %d', [Length(JoinBlocks(Blocks)), Length(Text)]));
  { Sanity check: the assertion holds for the fixture AS COMMITTED (2 #convert blocks).
    A working-tree-only fixture state hides test failures from clean checkouts. }
  Check('blockfile.rules.roundtrip.file.blocks', Length(Blocks) >= 2, 'sample.rules has at least 2 #convert blocks');
end; // procedure

{ ABlocks[AIndex].RawText, or '' when AIndex is out of range.

  Load-bearing: these helpers are called with indexes that only EXIST once the
  split under test works. Indexing directly cost a whole RED run -- Blocks[1] on
  a one-block array raised EAccessViolation and killed the runner, so every test
  after this one silently never ran. A failing check must fail, not abort. }
function RawTextAt(const ABlocks: TRuleBlocks; AIndex: Integer): string;
begin
  if (AIndex < 0) or (AIndex > High(ABlocks)) then
    Result:= ''
  else
    Result:= ABlocks[AIndex].RawText;
end;

{ Counts lines in ABlocks[AIndex] whose first token is ADirective, case-insensitively.
  Local to the trailing-block test; a block carries raw text, not parsed lines.
  Out-of-range yields 0 -- see RawTextAt. }
function CountDirectiveIn(const ABlocks: TRuleBlocks; AIndex: Integer; const ADirective: string): Integer;
var
  L: TRawLine;
begin
  Result:= 0;
  for L in SplitRawLines(RawTextAt(ABlocks, AIndex)) do
    if SameText(FirstToken(L.Text), ADirective) then
      Inc(Result);
end;

{ ABlocks[AIndex].Kind, or rbkPreamble when out of range -- a value that is never
  what a kind assertion wants, so an out-of-range read reports FAIL, not a crash. }
function KindAt(const ABlocks: TRuleBlocks; AIndex: Integer): TRuleBlockKind;
begin
  if (AIndex < 0) or (AIndex > High(ABlocks)) then
    Result:= rbkPreamble
  else
    Result:= ABlocks[AIndex].Kind;
end;

{ ABlocks[AIndex].StartLine, or -1 when out of range. }
function StartLineAt(const ABlocks: TRuleBlocks; AIndex: Integer): Integer;
begin
  if (AIndex < 0) or (AIndex > High(ABlocks)) then
    Result:= -1
  else
    Result:= ABlocks[AIndex].StartLine;
end;

{ ABlocks[AIndex].Header, or a marker that no real header equals. }
function HeaderAt(const ABlocks: TRuleBlocks; AIndex: Integer): string;
begin
  if (AIndex < 0) or (AIndex > High(ABlocks)) then
    Result:= '(no such block)'
  else
    Result:= ABlocks[AIndex].Header;
end;

{ Criterion 5a: file-scope directives that FOLLOW the last #convert are their OWN
  rbkTrailing block, not part of that rule.

  MEASURED in convrules\BDE-to-FireDAC.rules on 2026-09-09: the last #convert is
  at line 605 and its body ends at '#ignore Transliterate' (631), but 43 #migrate
  lines run from 637 to EOF. Until this split existed all 43 lived inside the
  TBatchMove block's RawText, so composing a selection that excluded that ONE
  block silently dropped every enum and type migration in the book.

  The boundary is a BACKWARD scan from EOF over blank / comment / file-scope
  directive lines, stopping at the first body directive. It is deliberately
  conservative: an UNRECOGNISED directive stops the scan, so unclassified text
  keeps the pre-existing behaviour of attaching to the last block rather than
  being moved. #default is body-scope (convrules\sample.rules:7 sits inside a
  #convert), which the negative controls below pin down. }
procedure TestBlockSplitTrailing;
const
  SRC = '#convert A.TFrom -> B.TTo'#13#10 + '#link Text <- Text'#13#10 + '#ignore Handle'#13#10 + ''#13#10 + '// trailing banner'#13#10 + '#migrate TOld -> TNew, U'#13#10 +
  '#remove Ctl3D'#13#10;
  { Negative control 1: ends on a BODY directive -- no trailing block may appear. }
  SRC_NO_TAIL = '#convert A.TFrom -> B.TTo'#13#10 + '#link Text <- Text'#13#10 + '#ignore Handle'#13#10;
  { Negative control 2: a comment tail with NO file-scope directive in it. Splitting
    here would move text for no benefit and change long-standing behaviour. }
  SRC_COMMENT_TAIL = '#convert A.TFrom -> B.TTo'#13#10 + '#link Text <- Text'#13#10 + ''#13#10 + '// just a closing comment'#13#10;
  { Negative control 3: #default is BODY-scope and must not open a trailing block. }
  SRC_DEFAULT_TAIL = '#convert A.TFrom -> B.TTo'#13#10 + '#link Text <- Text'#13#10 + '#default Charset = 1'#13#10;
var
  Blocks     : TRuleBlocks;
  P          : string     ;
  Text       : string     ;
  i          : Integer    ;
  LastConvert: Integer    ;
  Trailing   : Integer    ;
begin
  Blocks:= SplitRulesBlocks(SRC);
  Check('blockfile.trailing.count', Length(Blocks) = 2, IntToStr(Length(Blocks)));
  Check('blockfile.trailing.kind0', KindAt(Blocks, 0) = rbkConvert , 'block 0 must be the #convert');
  Check('blockfile.trailing.kind1', KindAt(Blocks, 1) = rbkTrailing, 'block 1 must be rbkTrailing' );
  Check('blockfile.trailing.header', HeaderAt(Blocks, 1) = '', 'a trailing block has no header, like a preamble: ' + HeaderAt(Blocks, 1));
  Check('blockfile.trailing.startline', StartLineAt(Blocks, 1) = 4, IntToStr(StartLineAt(Blocks, 1)));
  Check('blockfile.trailing.body.keeps.ignore', CountDirectiveIn(Blocks, 0, '#ignore' ) = 1, 'the #ignore stays with its rule');
  Check('blockfile.trailing.takes.migrate'    , CountDirectiveIn(Blocks, 1, '#migrate') = 1, '#migrate belongs to the tail'   );
  Check('blockfile.trailing.takes.remove'     , CountDirectiveIn(Blocks, 1, '#remove' ) = 1, '#remove is file-scope too'      );
  Check('blockfile.trailing.takes.banner', Pos('// trailing banner', RawTextAt(Blocks, 1)) > 0, 'the banner comment introducing the tail travels with it');
  { The load-bearing invariant of this unit, restated for the new kind. }
  Check('blockfile.trailing.roundtrip', JoinBlocks(Blocks) = SRC, Format('got %d bytes, want %d', [Length(JoinBlocks(Blocks)), Length(SRC)]));

  // Negative controls -- without these, a splitter that ALWAYS emits a trailing
  // block would pass every assertion above.
  Blocks:= SplitRulesBlocks(SRC_NO_TAIL);
  Check('blockfile.trailing.none.body', Length(Blocks) = 1, IntToStr(Length(Blocks)));
  Blocks:= SplitRulesBlocks(SRC_COMMENT_TAIL);
  Check('blockfile.trailing.none.comment', Length(Blocks) = 1, IntToStr(Length(Blocks)));
  Check('blockfile.trailing.none.comment.roundtrip', JoinBlocks(Blocks) = SRC_COMMENT_TAIL, 'a comment-only tail is left where it was');
  Blocks:= SplitRulesBlocks(SRC_DEFAULT_TAIL);
  Check('blockfile.trailing.none.default', Length(Blocks) = 1, '#default is body-scope: ' + IntToStr(Length(Blocks)));

  { And against the REAL book this defect was found in. A synthetic fixture that
    passes proves the rule; only the shipped file proves it fires where it matters. }
  P:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..\..\convrules\BDE-to-FireDAC.rules'));
  if not TFile.Exists(P) then
  begin
    Skip('blockfile.trailing.bde', 'BDE-to-FireDAC.rules not found: ' + P);
    Exit;
  end;
  Text:= TFile.ReadAllText(P, TEncoding.ASCII);
  Blocks:= SplitRulesBlocks(Text);
  Check('blockfile.trailing.bde.roundtrip', JoinBlocks(Blocks) = Text, Format('got %d bytes, want %d', [Length(JoinBlocks(Blocks)), Length(Text)]));

  LastConvert:= -1;
  Trailing   := -1;
  for i:= 0 to High(Blocks) do
  begin
    if Blocks[i].Kind = rbkConvert then
      LastConvert:= i;
    if Blocks[i].Kind = rbkTrailing then
      Trailing:= i;
  end;
  { D2 split 2026-10-27: the 28 Bde.DBTables #migrate lines are file-scope ABOVE the first
    #convert, so the shipped book has a preamble (block 0) and NO trailing block. }
  Check('blockfile.trailing.bde.exists', Trailing = -1, 'the split BDE book ends in its last #convert: ' + IntToStr(Trailing));
  Check('blockfile.trailing.bde.is.last', (Blocks[High(Blocks)].Kind = rbkConvert) and (LastConvert = High(Blocks)), 'the last block is the TBatchMove rule');
  Check(
    'blockfile.trailing.bde.migrate.count', CountDirectiveIn(Blocks, 0, '#migrate') = 27, 'want 27 #migrate in the preamble, got ' + IntToStr(CountDirectiveIn(Blocks, 0, '#migrate'))
  );
  Check(
    'blockfile.trailing.bde.tbatchmove.clean', CountDirectiveIn(Blocks, LastConvert, '#migrate') = 0,
    'TBatchMove must no longer carry the tail: ' + IntToStr(CountDirectiveIn(Blocks, LastConvert, '#migrate')));
  Check(
    'blockfile.trailing.bde.tbatchmove.keeps.ignore', CountDirectiveIn(Blocks, LastConvert, '#ignore') = 9,
    'its own 9 #ignore lines must stay: ' + IntToStr(CountDirectiveIn(Blocks, LastConvert, '#ignore')));
end; // procedure

{ Criterion 1b: the same byte-faithful round-trip for .castlib, whose blocks are
  'cast <Name> ... end' / 'enum <Name> ... end'. Content before the first block is
  a preamble; content BETWEEN blocks attaches to the preceding block so nothing is
  orphaned. }
procedure TestBlockSplitCastLibRoundTrip;
const
  SRC = '# file header'#13#10 + ''#13#10 + 'cast AssignGraphic'#13#10 + '  accepts TPicture, TBitmap'#13#10 + '  yields  TdxSmartGlyph'#13#10 + 'end'#13#10 + ''#13#10 +
  'enum ButtonLayout'#13#10 + '  ablGlyphLeft -> blGlyphLeft'#13#10 + 'end'#13#10;
var
  Blocks: TRuleBlocks;
  P     : string     ;
  Txt   : string     ;
begin
  Blocks:= SplitCastLibBlocks(SRC);
  Check('blockfile.castlib.count', Length(Blocks) = 3, IntToStr(Length(Blocks)));
  Check('blockfile.castlib.kind0', Blocks[0].Kind = rbkPreamble, 'block 0 preamble');
  Check('blockfile.castlib.kind1', Blocks[1].Kind = rbkCast    , 'block 1 cast'    );
  Check('blockfile.castlib.kind2', Blocks[2].Kind = rbkEnum    , 'block 2 enum'    );
  Check('blockfile.castlib.trailing', Blocks[1].RawText.EndsWith('end'#13#10 + ''#13#10), 'the blank line after "end" must attach to the preceding block');
  Check('blockfile.castlib.roundtrip', JoinBlocks(Blocks) = SRC, Format('got %d bytes, want %d', [Length(JoinBlocks(Blocks)), Length(SRC)]));

  P:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..\..\docs\examples\convrules\casts.castlib'));
  if not TFile.Exists(P) then
  begin
    Skip('blockfile.castlib.roundtrip.file', 'casts.castlib not found: ' + P);
    Exit;
  end;
  Txt:= TFile.ReadAllText(P, TEncoding.ASCII);
  Check('blockfile.castlib.roundtrip.file', JoinBlocks(SplitCastLibBlocks(Txt)) = Txt, 'shipped casts.castlib must round-trip');
end; // procedure

{ Criterion 13: WHERE the open file is a .castlib the grid shows cast/enum block
  NAMES in place of #convert type pairs. BlockLabel is what the grid displays. }
procedure TestBlockLabel;
const
  RULES = '#convert Vcl.Graphics.TFont -> Vcl.Graphics.TFont, Vcl.Graphics'#13#10 + '#link Color <- Color'#13#10;
  LIB   = '# header'#13#10 + 'cast AssignGraphic'#13#10 + 'end'#13#10 + 'enum ButtonLayout'#13#10 + 'end'#13#10;
var
  R: TRuleBlocks;
  L: TRuleBlocks;
begin
  R:= SplitRulesBlocks  (RULES);
  L:= SplitCastLibBlocks(LIB  );
  Check('blocklabel.convert' , BlockLabel(R[0]) = 'Vcl.Graphics.TFont -> Vcl.Graphics.TFont, Vcl.Graphics', BlockLabel(R[0]));
  Check('blocklabel.cast'    , BlockLabel(L[1]) = 'AssignGraphic'                                         , BlockLabel(L[1]));
  Check('blocklabel.enum'    , BlockLabel(L[2]) = 'ButtonLayout'                                          , BlockLabel(L[2]));
  Check('blocklabel.preamble', BlockLabel(L[0]) = '(file header)'                                         , BlockLabel(L[0]));
  // extension chosen by file extension, not by sniffing content
  Check('blockfile.byext.castlib', Length(SplitBlocksFor('x.castlib', LIB  )) = 3, 'castlib grammar by extension');
  Check('blockfile.byext.rules'  , Length(SplitBlocksFor('x.rules'  , RULES)) = 1, 'rules grammar by extension'  );
  // Edge case: a file with nothing but a preamble is one preamble block, not zero
  // and not a malformed convert block.
  var Only: TRuleBlocks:= SplitRulesBlocks('// just a header'#13#10 + '; nothing else'#13#10);
  Check('blockfile.preamble.only', Length(Only) = 1, IntToStr(Length(Only)));
  Check('blockfile.preamble.only.kind', Only[0].Kind = rbkPreamble, 'must be a preamble');
  Check('blockfile.preamble.only.roundtrip', JoinBlocks(Only) = '// just a header'#13#10 + '; nothing else'#13#10, 'must round-trip');
end; // procedure

{ Criteria 3 + 4 + 2: split-out REMOVES the selected blocks from the source and
  writes them to the target in their original relative order; a moved block keeps
  its comments, blank lines and unrecognised directives verbatim.

  Copy-out was RETIRED on 2026-09-09: it wrote the selected blocks to a second file
  and left the source intact, which is exactly the duplicate state FindDuplicates
  reports. A rule may be MOVED between books; it may not be COPIED. }
procedure TestBlockOpsSplit;
const
  SRC = '// file header'#13#10 + '#convert A.T1 -> B.T1'#13#10 + '#link P <- P'#13#10 + '#convert A.T2 -> B.T2'#13#10 + '// hand comment inside the moved block'#13#10 +
  '; semicolon comment'#13#10 + ''#13#10 + '#weird unrecognised directive'#13#10 + '#link Q <- Q'#13#10 + '#convert A.T3 -> B.T3'#13#10 + '#link R <- R'#13#10;
var
  Blocks: TRuleBlocks;
  Rem   : TRuleBlocks;
  Moved : TRuleBlocks;
begin
  Blocks:= SplitRulesBlocks(SRC); // [preamble, T1, T2, T3]
  Check('blockops.setup', Length(Blocks) = 4, IntToStr(Length(Blocks)));

  // criterion 3 -- split out blocks 2 and 3 (T2, T3)
  SplitOut(Blocks, [2, 3], Rem, Moved);
  Check('blockops.split.remaining', Length(Rem  ) = 2, IntToStr(Length(Rem  )));
  Check('blockops.split.moved'    , Length(Moved) = 2, IntToStr(Length(Moved)));
  Check('blockops.split.order', (Moved[0].Header = '#convert A.T2 -> B.T2') and (Moved[1].Header = '#convert A.T3 -> B.T3'), 'original relative order');
  Check('blockops.split.source.lost.t2', Pos('A.T2', JoinBlocks(Rem)) = 0, 'T2 must be gone from the source');
  Check('blockops.split.source.kept.t1', Pos('A.T1', JoinBlocks(Rem)) > 0, 'T1 must survive in the source');

  // criterion 2 -- everything inside the moved block survives verbatim
  Check('blockops.split.keeps.slashcomment', Pos('// hand comment inside the moved block', Moved[0].RawText) > 0, 'lost //');
  Check('blockops.split.keeps.semicomment' , Pos('; semicolon comment'                   , Moved[0].RawText) > 0, 'lost ;' );
  Check('blockops.split.keeps.blankline', Pos(#13#10 + #13#10, Moved[0].RawText) > 0, 'lost blank line');
  Check('blockops.split.keeps.unknown', Pos('#weird unrecognised directive', Moved[0].RawText) > 0, 'lost unknown directive');

end; // procedure

{ Criterion 12: WHILE no blocks are selected the Split and Delete commands are
  disabled. CanOperateOn is the single rule the form's enablement uses.

  Task 5d.0 widened it: a HEADERLESS block -- preamble or trailer -- carries
  file-scope content (#mapping / #remove / #unuse / #migrate) that belongs to no
  single rule, so it may not be split out or deleted from the grid either. Before
  rbkTrailing existed this could only reach the preamble; since 0acff42 it could
  delete the 43-line #migrate tail of convrules\BDE-to-FireDAC.rules. }
procedure TestBlockOpsEnablement;
const
  SRC = '// hdr'#13#10 + '#remove X'#13#10 + '#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10 + '#migrate U -> V'#13#10;
var
  B: TRuleBlocks;
begin
  B:= SplitRulesBlocks(SRC);
  { Guard the fixture itself: every assertion below is meaningless if the split
    did not produce [preamble, convert, trailing]. }
  Check(
    'blockops.enable.fixture', (Length(B) = 3) and (B[0].Kind = rbkPreamble) and (B[1].Kind = rbkConvert) and (B[2].Kind = rbkTrailing),
    'want [preamble, convert, trailing], got ' + IntToStr(Length(B)) + ' block(s)');

  Check('blockops.enable.none', not CanOperateOn(B, []), 'empty selection must disable');
  Check('blockops.enable.rule', CanOperateOn(B, [1]), 'one selected rule must enable');
  Check('blockops.enable.preamble', not CanOperateOn(B, [0]), 'a preamble is file-scope and must not be splittable or deletable');
  Check('blockops.enable.trailer' , not CanOperateOn(B, [2]), 'a trailer holds #migrate and must not be splittable or deletable');
  Check('blockops.enable.mixed', not CanOperateOn(B, [0, 1]), 'any headerless block in the selection disables the commands');
  Check('blockops.enable.outofrange', not CanOperateOn(B, [99]), 'an out-of-range index is not a selection');
  { Negative controls: a fix that over-applies -- refusing any selection in a
    file that HAS a preamble, or tripping over a repeated index -- fails here. }
  Check('blockops.enable.rule.dup', CanOperateOn(B, [1, 1]), 'a repeated index is still just one selected rule');
end; // procedure

{ Renders a selection as '[a, b, c]' so a failure message names what came back. }
function IdxStr(const A: TArray<Integer>): string;
var
  i: Integer;
begin
  Result:= '[';
  for i:= 0 to High(A) do
  begin
    if i > 0 then
      Result:= Result + ', ';
    Result:= Result + IntToStr(A[i]);
  end;
  Result:= Result + ']';
end;

function IdxEq(const A, B: TArray<Integer>): Boolean;
var
  i: Integer;
begin
  Result:= Length(A) = Length(B);
  if not Result then
    Exit;
  for i:= 0 to High(A) do
    if A[i] <> B[i] then
      Exit(False);
end;

{ Counts lines of AText whose first token is ADirective. }
function CountDirectiveInText(const AText, ADirective: string): Integer;
var
  L: TRawLine;
begin
  Result:= 0;
  for L in SplitRawLines(AText) do
    if SameText(FirstToken(L.Text), ADirective) then
      Inc(Result);
end;

{ Task 5d.1: a file's contribution to a SELECTIVE compose is every headerless
  block plus the selected rule blocks, in file order.

  This is what replaces atomization (owner ruling 2026-09-09): rules stay in
  multi-rule books and a job picks the ones it needs. The preamble travels
  because an #apply inside a selected block names a #mapping declared there; the
  trailer travels because #migrate is file-scope. }
procedure TestBlockOpsSelection;
const
  SRC = '// hdr'#13#10 + '#remove X'#13#10 + '#convert Bde.DBTables.TAlpha -> B.TBeta'#13#10 + '#link P <- Q'#13#10 + '#convert C.TGamma -> D.TDelta'#13#10 +
  '#link R <- S'#13#10 + '#migrate U -> V'#13#10;
  { A book with neither preamble nor trailer -- it must contribute NOTHING when
    nothing is selected, not "everything" via some all-if-empty shortcut. }
  SRC_BARE = '#convert E.TOne -> F.TTwo'#13#10 + '#link K <- L'#13#10;
var
  B   : TRuleBlocks;
  Bare: TRuleBlocks;
  Got : TRuleBlocks;
begin
  B:= SplitRulesBlocks(SRC);
  Check(
    'select.fixture', (Length(B) = 4) and (B[0].Kind = rbkPreamble) and (B[1].Kind = rbkConvert) and (B[2].Kind = rbkConvert) and (B[3].Kind = rbkTrailing),
    'want [preamble, convert, convert, trailing], got ' + IntToStr(Length(B)));

  Got:= SelectForCompose(B, []);
  Check(
    'select.compose.keeps.headerless', (Length(Got) = 2) and (Got[0].Kind = rbkPreamble) and (Got[1].Kind = rbkTrailing),
    'nothing selected must still yield preamble + trailer, got ' + IntToStr(Length(Got)) + ' block(s)');

  Got:= SelectForCompose(B, [1]);
  Check(
    'select.compose.picks.rule', (Length(Got) = 3) and (Pos('#convert Bde.DBTables.TAlpha', JoinBlocks(Got)) > 0) and (Pos('#convert C.TGamma', JoinBlocks(Got)) = 0),
    'only the selected rule travels');

  { Negative control: an implementation that just returns ABlocks passes this one
    and fails the two above -- which is precisely why it is not the RED. }
  Check('select.compose.all.identity', JoinBlocks(SelectForCompose(B, [1, 2])) = SRC, 'selecting every rule block must reproduce the file byte for byte');

  Check(
    'select.compose.headerless.once', JoinBlocks(SelectForCompose(B, [0, 3])) = JoinBlocks(SelectForCompose(B, [])),
    'naming a headerless block in the selection must not duplicate it');
  Check(
    'select.compose.order', Pos('TAlpha', JoinBlocks(SelectForCompose(B, [2, 1]))) < Pos('TGamma', JoinBlocks(SelectForCompose(B, [2, 1]))),
    'blocks travel in FILE order, not selection order');
  Check('select.compose.outofrange', JoinBlocks(SelectForCompose(B, [99])) = JoinBlocks(SelectForCompose(B, [])), 'a stale index selects nothing');

  Bare:= SplitRulesBlocks(SRC_BARE);
  Check('select.compose.no.preamble.file.none', Length(SelectForCompose(Bare, [])) = 0, 'a file with no headerless blocks contributes nothing when nothing is picked');
  Check('select.compose.no.preamble.file.one', Length(SelectForCompose(Bare, [0])) = 1, 'and exactly its rule when picked');

  Check('select.union', IdxEq(UnionSelections(B, [2, 1], [1, 9]), [1, 2]), IdxStr(UnionSelections(B, [2, 1], [1, 9])));
  Check('select.union.empty', IdxEq(UnionSelections(B, [], []), []), 'union of nothing is nothing');

  Check('select.bytype.hit', IdxEq(BlocksConvertingTypes(B, ['TAlpha']), [1]), IdxStr(BlocksConvertingTypes(B, ['TAlpha'])));
  Check('select.bytype.ci', IdxEq(BlocksConvertingTypes(B, ['talpha']), [1]), 'type matching is case-insensitive, as Pascal is');
  Check('select.bytype.qualified', IdxEq(BlocksConvertingTypes(B, ['Bde.DBTables.TAlpha']), [1]), 'a qualified query matches on the bare name');
  Check('select.bytype.many', IdxEq(BlocksConvertingTypes(B, ['TGamma', 'TAlpha']), [1, 2]), IdxStr(BlocksConvertingTypes(B, ['TGamma', 'TAlpha'])));
  { Negative control: a matcher that returns every rule block passes .hit and
    fails here. }
  Check('select.bytype.miss', IdxEq(BlocksConvertingTypes(B, ['TNothing']), []), IdxStr(BlocksConvertingTypes(B, ['TNothing'])));
  Check('select.bytype.never.headerless', IdxEq(BlocksConvertingTypes(B, ['TAlpha', 'TGamma', 'X', 'U']), [1, 2]), 'a preamble or trailer can never be matched by type');

  Check('select.report.zero', Pos('NO rule blocks', SelectionReportLine('x.rules', B, [])) > 0, SelectionReportLine('x.rules', B, []));
  Check('select.report.some', Pos('1 of 2 rule block(s)', SelectionReportLine('x.rules', B, [1])) > 0, SelectionReportLine('x.rules', B, [1]));
end; // procedure

{ The same, against the real book. A synthetic fixture proves the rule; only the
  shipped corpus proves it fires where the defect actually lives. }
procedure TestBlockOpsSelectionCorpus;
var
  P   : string         ;
  Text: string         ;
  B   : TRuleBlocks    ;
  All : TArray<Integer>;
  i   : Integer        ;
begin
  P:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..\..\convrules\BDE-to-FireDAC.rules'));
  if not TFile.Exists(P) then
  begin
    Skip('select.bde', 'BDE-to-FireDAC.rules not found: ' + P);
    Exit;
  end;
  Text:= TFile.ReadAllText(P, TEncoding.ASCII);
  B:= SplitRulesBlocks(Text);

  Check('select.bde.blocks', Length(B) = 8, IntToStr(Length(B)));
  Check('select.bde.no.trailer', (B[0].Kind = rbkPreamble) and (B[7].Kind = rbkConvert), 'D2 split: preamble + 7 rules, no trailing block');

  { Nothing selected: the preamble only (221 lines, incl. the 28 file-scope #migrate). }
  Check('select.bde.none.lines', Length(SplitRawLines(JoinBlocks(SelectForCompose(B, [])))) = 222, IntToStr(Length(SplitRawLines(JoinBlocks(SelectForCompose(B, []))))));
  Check(
    'select.bde.none.content',
    (CountDirectiveInText(JoinBlocks(SelectForCompose(B, [])), '#convert') = 0) and (CountDirectiveInText(JoinBlocks(SelectForCompose(B, [])), '#migrate') = 27),
    'file-scope only: no rules, all 27 #migrate');

  { TDatabase is the block that carries '#apply BdeTransIsolation' (line 184) --
    NOT TQuery, as the parent plan wrongly said. 221 + 41 = 262. }
  Check('select.bde.tdatabase.lines', Length(SplitRawLines(JoinBlocks(SelectForCompose(B, [2])))) = 263, IntToStr(Length(SplitRawLines(JoinBlocks(SelectForCompose(B, [2]))))));
  Check('select.bde.tdatabase.carries.apply', Pos('#apply BdeTransIsolation', JoinBlocks(SelectForCompose(B, [2]))) > 0, 'the selected rule keeps its #apply');
  Check(
    'select.bde.tdatabase.carries.mapping', Pos('#mapping BdeTransIsolation from', JoinBlocks(SelectForCompose(B, [2]))) > 0,
    'and the preamble brought the declaration that #apply names');
  Check('select.bde.tbatchmove.lines', Length(SplitRawLines(JoinBlocks(SelectForCompose(B, [7])))) = 251, IntToStr(Length(SplitRawLines(JoinBlocks(SelectForCompose(B, [7]))))));

  SetLength(All, 7);
  for i:= 0 to 6 do
    All[i]:= i + 1;
  Check('select.bde.all.identity', JoinBlocks(SelectForCompose(B, All)) = Text, 'selecting all 7 rules must reproduce the book byte for byte');

  Check(
    'select.bde.bytype', IdxEq(BlocksConvertingTypes(B, ['TDatabase', 'TBatchMove', 'TLabel']), [2, 7]), IdxStr(BlocksConvertingTypes(B, ['TDatabase', 'TBatchMove', 'TLabel'])));
end; // procedure

function StrsEq(const A, B: TArray<string>): Boolean;
var
  i: Integer;
begin
  Result:= Length(A) = Length(B);
  if not Result then
    Exit;
  for i:= 0 to High(A) do
    if not SameText(A[i], B[i]) then
      Exit(False);
end;

{ Task 5d.2: every '#apply <Name>' in a COMPOSED text must have its
  '#mapping <Name> from ... to ...' declaration in the same text.

  This is the consumer MappingCatalogFromText and FindDuplicateMappings were
  written for. It runs on the composed output, not on a source book, because a
  composed job book is a GENERATED artifact handed to --rules: a #mapping carried
  into it is not a second authored copy, but an #apply whose declaration stayed
  behind in a book that is not in the working set is one the engine cannot apply. }
procedure TestApplyIntegrity;
const
  DECL  = '#mapping M from E.TEnum to B.TTo'#13#10;
  CONV  = '#convert A.T -> B.T'#13#10;
  APPLY = '#apply M'#13#10;
var
  R: TApplyIntegrity;
begin
  R:= CheckApplyIntegrity(CONV + APPLY);
  Check('apply.check.unsatisfied', StrsEq(R.Unsatisfied, ['M']) and not R.OK, 'an #apply with no declaration must be reported');
  Check('apply.check.summary.names.it', Pos('M', R.Summary) > 0, R.Summary);

  { Negative control: a check that flags every #apply fails here. }
  R:= CheckApplyIntegrity(DECL + CONV + APPLY);
  Check('apply.check.ok', R.OK and (R.Summary = ''), 'a declared mapping satisfies its #apply: ' + R.Summary);

  { A #when/#else CLAUSE repeats the name but is not a declaration -- the model
    marks the declaration with MapFromType <> ''. }
  R:= CheckApplyIntegrity('#mapping M #when X = a -> Y = b'#13#10 + CONV + APPLY);
  Check('apply.check.clause.is.not.decl', StrsEq(R.Unsatisfied, ['M']), 'a clause line is a USE of the name, not a declaration of it');

  R:= CheckApplyIntegrity(DECL + CONV + '#apply m'#13#10);
  Check('apply.check.ci', R.OK, 'names compare case-insensitively, as Pascal does');

  R:= CheckApplyIntegrity(CONV + APPLY + APPLY);
  Check('apply.check.dedup', Length(R.Unsatisfied) = 1, 'one missing name reported once, however often it is applied');

  R:= CheckApplyIntegrity(CONV + '#apply B'#13#10 + '#apply A'#13#10);
  Check('apply.check.order', StrsEq(R.Unsatisfied, ['B', 'A']), 'reported in first-appearance order, not sorted');

  R:= CheckApplyIntegrity(DECL + '#mapping M from E.TEnum to C.TOther'#13#10 + CONV + APPLY);
  Check(
    'apply.check.dup.decl', (Length(R.Unsatisfied) = 0) and (Length(R.DuplicateMappings) = 1) and not R.OK,
    'the #apply is satisfied, but two declarations of one name is still a defect');

  { Negative controls: nothing to check means OK, not "suspicious". }
  R:= CheckApplyIntegrity('');
  Check('apply.check.empty', R.OK, 'empty text is fine');
  R:= CheckApplyIntegrity(CONV + '#link P <- Q'#13#10);
  Check('apply.check.no.apply.no.mapping', R.OK, 'a book with no #apply is fine');
end; // procedure

{ The same against the real book, including the RED the parent plan got wrong. }
procedure TestApplyIntegrityCorpus;
var
  P   : string     ;
  Text: string     ;
  B   : TRuleBlocks;
begin
  P:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..\..\convrules\BDE-to-FireDAC.rules'));
  if not TFile.Exists(P) then
  begin
    Skip('apply.check.bde', 'BDE-to-FireDAC.rules not found: ' + P);
    Exit;
  end;
  Text:= TFile.ReadAllText(P, TEncoding.ASCII);
  B:= SplitRulesBlocks(Text);

  Check('apply.check.bde.whole', CheckApplyIntegrity(Text).OK, 'the shipped book must be self-consistent: ' + CheckApplyIntegrity(Text).Summary);

  { THE RED, corrected. The parent plan said "the TQuery block, #apply
    BdeTransIsolation at line 173, excluding its preamble". Both halves were
    wrong: line 173 is in the TDatabase block (166-204), TQuery (320-421) has no
    #apply at all, and a selection can never exclude the preamble because it
    always travels. Dropping block 0 from the JOIN is how the state is reached. }
  Check(
    'apply.check.bde.no.preamble', StrsEq(CheckApplyIntegrity(JoinBlocks(Copy(B, 1, 11))).Unsatisfied, ['BdeTransIsolation', 'BdeBatchMode']),
    'without the preamble both #apply names are unsatisfied, in line order (173, 609)');

  Check(
    'apply.check.bde.tdatabase.alone', StrsEq(CheckApplyIntegrity(JoinBlocks(Copy(B, 2, 1))).Unsatisfied, ['BdeTransIsolation']),
    'the TDatabase block alone strands the name it applies');

  { And the point of the whole design: with the preamble travelling, a selected
    block IS satisfiable. This makes ruling 3 falsifiable rather than asserted. }
  Check('apply.check.bde.selected.ok', CheckApplyIntegrity(JoinBlocks(SelectForCompose(B, [2]))).OK, 'SelectForCompose carried the declaration that TDatabase applies');
  Check('apply.check.bde.selected.tbatchmove.ok', CheckApplyIntegrity(JoinBlocks(SelectForCompose(B, [10]))).OK, 'and the one TBatchMove applies');
end; // procedure

{ Task 5d.3: the selection lives in the WORKING SET, not in the grid.

  The grid is rebuilt on every file switch, so a selection held there would be
  lost the moment the user looked at another book -- which is exactly the job
  this feature exists to support (pick rules across several books for one
  migration). Indexes are POSITIONAL, so every block-list change resets them. }
procedure TestWorkingSetSelection;
const
  SRC_A = '// hdr'#13#10 + '#remove X'#13#10 + '#convert Bde.DBTables.TAlpha -> B.TBeta'#13#10 + '#link P <- Q'#13#10 + '#convert C.TGamma -> D.TDelta'#13#10 +
  '#link R <- S'#13#10 + '#migrate U -> V'#13#10;
  { No preamble, no trailer: under a selective compose with nothing checked this
    file must contribute NOTHING. }
  SRC_B = '#convert E.TOne -> F.TTwo'#13#10 + '#link K <- L'#13#10;
var
  WS : TWorkingSet   ;
  Rep: TComposeReport;
  t  : string        ;
  W  : string        ;
  n  : Integer       ;
begin
  WS:= TWorkingSet.Create;
  try
    WS.AddText('a.rules', SRC_A);
    WS.AddText('b.rules', SRC_B);
    Check('ws.sel.default.none', not WS.AnySelected, 'a fresh set has no selection');

    WS.SetSelected(0, [1]);
    Check('ws.sel.persists', IdxEq(WS.Selected(0), [1]), IdxStr(WS.Selected(0)));
    Check('ws.sel.any', WS.AnySelected, 'AnySelected must see it');

    WS.SetSelected(0, [0, 1, 3]);
    Check('ws.sel.drops.headerless', IdxEq(WS.Selected(0), [1]), 'preamble and trailer are never selectable: ' + IdxStr(WS.Selected(0)));

    { Positional indexes: any block-list change must clear the selection, or a
      stale index silently points at a different rule. }
    WS.SetSelected(0, [1]);
    WS.SetBlocks(0, SplitRulesBlocks(SRC_A));
    Check('ws.sel.reset.on.setblocks', Length(WS.Selected(0)) = 0, 'SetBlocks must reset the selection');
    WS.SetSelected(0, [1]);
    WS.SyncFromText('a.rules', SRC_A);
    Check('ws.sel.reset.on.sync', Length(WS.Selected(0)) = 0, 'SyncFromText must reset it too');

    { A selection belongs to its FILE, so reordering the set carries it along. }
    WS.SetSelected(1, [0]);
    WS.MoveUp(1);
    Check('ws.sel.follows.moveup', IdxEq(WS.Selected(0), [0]) and (Length(WS.Selected(1)) = 0), 'the selection travels with its file, not with its position');
    WS.MoveDown(0);

    { NEGATIVE CONTROL, and the convention: nothing checked means the whole set,
      which is what Compose did before selections existed. }
    WS.ClearSelection;
    Check('ws.sel.clear', not WS.AnySelected, 'ClearSelection must empty it');
    t:= WS.ComposeSelected(Rep);
    W:= WS.ComposeAll     (Rep);
    Check('ws.compose.selected.none.is.whole', t = W, 'with nothing selected, ComposeSelected IS ComposeAll');

    WS.SetSelected(0, [1]);
    t:= WS.ComposeSelected(Rep);
    Check('ws.compose.selected.picks', (Pos('#convert Bde.DBTables.TAlpha', t) > 0) and (Pos('#convert C.TGamma', t) = 0), 'only the checked rule of a.rules travels');
    Check('ws.compose.selected.headerless.travel', (Pos('#remove X', t) > 0) and (Pos('#migrate U -> V', t) > 0), 'a.rules'' file-scope directives travel with it');
    { b.rules has NO headerless blocks and nothing checked, so it contributes
      nothing at all -- not "everything" via an all-if-empty shortcut. }
    Check('ws.compose.selected.unselected.file.empty', Pos('#convert E.TOne', t) = 0, 'an unselected file with no file-scope content contributes nothing');
    Check('ws.compose.selected.report', Pos('a.rules: 1 of 2 rule block(s)', string.Join(#10, Rep.Lines)) > 0, string.Join(' | ', Rep.Lines));

    WS.ClearSelection;
    n:= WS.SelectByTypes(['TAlpha']);
    Check('ws.sel.bytype', (n = 1) and IdxEq(WS.Selected(0), [1]), Format('n=%d sel=%s', [n, IdxStr(WS.Selected(0))]));
    Check('ws.sel.bytype.idempotent', WS.SelectByTypes(['TAlpha']) = 0, 'selecting the same type again adds nothing');
    { Negative control: a matcher that selects everything passes .bytype. }
    WS.ClearSelection;
    Check('ws.sel.bytype.miss', WS.SelectByTypes(['TNothing']) = 0, 'an unmatched type selects nothing');
    Check('ws.sel.bytype.miss.none', not WS.AnySelected, 'and changes nothing');
  finally
    WS.Free;
  end; // try
end; // procedure

{ 5d.3 against the real book: by-type selection composes a job that is smaller
  than the book and still passes the #apply integrity check. }
procedure TestWorkingSetSelectionCorpus;
var
  WS : TWorkingSet   ;
  Rep: TComposeReport;
  P  : string        ;
  t  : string        ;
  n  : Integer       ;
begin
  P:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..\..\convrules\BDE-to-FireDAC.rules'));
  if not TFile.Exists(P) then
  begin
    Skip('ws.sel.bde', 'BDE-to-FireDAC.rules not found: ' + P);
    Exit;
  end;
  WS:= TWorkingSet.Create;
  try
    WS.AddFile(P);
    n:= WS.SelectByTypes(['TDatabase', 'TSession']);
    Check('ws.sel.bde.bytype', (n = 2) and IdxEq(WS.Selected(0), [1, 2]), Format('n=%d sel=%s', [n, IdxStr(WS.Selected(0))]));

    t:= WS.ComposeSelected(Rep);
    { 221 preamble + 20 TSession + 41 TDatabase. }
    Check('ws.sel.bde.lines', Length(SplitRawLines(t)) = 283, IntToStr(Length(SplitRawLines(t))));
    Check('ws.sel.bde.integrity', CheckApplyIntegrity(t).OK, 'the composed job must be self-consistent: ' + CheckApplyIntegrity(t).Summary);
    Check('ws.sel.bde.smaller', Length(SplitRawLines(t)) < 650, 'and it must actually be a SUBSET of the book');
  finally
    WS.Free;
  end; // try
end; // procedure

{ Task 5b: '#tag <Name>' is a first-class node kind.

  UNBLOCKED 2026-09-09: the engine tolerates and skips #tag (their c856075),
  deployed as build_date 2026-09-09 10:54:29, so a tagged book validates clean
  and the owner's "no tagged file until it is deployed" rule is satisfied.

  A tag labels the ENCLOSING #convert block. It is parsed, not merely carried:
  the round-trip already worked via rnkUnknown/Raw, so a test that only asserted
  the file survives a save would have passed before this change existed. }
procedure TestTagDirective;
var
  Book: TRuleBook;
  SRC : string   ;
begin
  SRC:= '#convert A.TFrom -> B.TTo'#13#10 + '#tag BDEtoFireDAC'#13#10 + '#tag Modernisation2026'#13#10 + '#link P <- Q'#13#10;
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(SRC);
    Check('parse.kind.tag', Book.Nodes[1].Kind = rnkTag, 'a #tag line must parse as rnkTag, not rnkUnknown');
    Check('parse.tag.name', Book.Nodes[1].TagName = 'BDEtoFireDAC', Book.Nodes[1].TagName);
    { One tag per line, so a rule may carry several -- the reason the DSL does
      not take a comma list is that an editor can then append one tag without
      rewriting an existing line, and a diff shows one added line. }
    Check('parse.tag.second', (Book.Nodes[2].Kind = rnkTag) and (Book.Nodes[2].TagName = 'Modernisation2026'), Book.Nodes[2].TagName);
    Check('parse.tag.emit', Book.Nodes[1].Emit = '#tag BDEtoFireDAC', Book.Nodes[1].Emit);
    { The load-bearing guarantee: parsing a tag must not disturb the book. }
    Check('parse.tag.roundtrip', Book.SaveToString = SRC, 'a tagged book must round-trip byte for byte');
    { NEGATIVE CONTROLS: neither a bare '#tag' nor a look-alike may become one. }
    Check('parse.tag.not.other', Book.Nodes[3].Kind = rnkLink, 'the #link after the tags is still a #link');
  finally
    Book.Free;
  end; // try

  Book:= TRuleBook.Create;
  try
    Book.LoadFromString('#convert A.T -> B.T'#13#10 + '#tagged X'#13#10);
    Check('parse.tag.prefix.not.matched', Book.Nodes[1].Kind <> rnkTag, '#tagged is not #tag -- a prefix match would swallow it');
  finally
    Book.Free;
  end;

  Book:= TRuleBook.Create;
  try
    Book.LoadFromString('#convert A.T -> B.T'#13#10 + '#tag'#13#10);
    Check('parse.tag.bare.name.empty', Book.Nodes[1].TagName = '', 'a nameless #tag carries no name; the ENGINE reports it, we do not invent one');
  finally
    Book.Free;
  end;
end; // procedure

{ Task 5c: the catalog carries each rule's tags, and the on-disk index is v2.

  Tags are read FROM the .rules books on every scan -- the index CACHES them, it
  does not own them. A v1 index is refused whole rather than read as "these rules
  have no tags", which would silently under-report and make a tagged rule
  unfindable by the selection that exists to find it. }
procedure TestCatalogTags;
const
  SRC = '#convert A.TAlpha -> B.TBeta'#13#10 + '#tag BDEtoFireDAC'#13#10 + '#tag Modernisation2026'#13#10 + '#link P <- Q'#13#10 + '#convert C.TGamma -> D.TDelta'#13#10 +
  '#link R <- S'#13#10;
var
  Cat: TRuleCatalog;
  Sel: TRuleCatalog;
  Txt: string      ;
begin
  Cat:= CatalogFromText(SRC, 'x.rules');
  Check('catalog.tags.count', Length(Cat) = 2, IntToStr(Length(Cat)));
  Check(
    'catalog.tags.first', (Length(Cat[0].Tags) = 2) and SameText(Cat[0].Tags[0], 'BDEtoFireDAC') and SameText(Cat[0].Tags[1], 'Modernisation2026'),
    'the first rule carries both of its tags');
  { LEAK GUARD: the scan loop reuses one Entry record, so tags from the previous
    rule must not bleed into the next one. This is the defect a naive field-add
    introduces, and it would look like "the second rule is tagged too". }
  Check('catalog.tags.no.leak', Length(Cat[1].Tags) = 0, 'an untagged rule must have NO tags: ' + IntToStr(Length(Cat[1].Tags)));

  { The block-level and working-set wrappers must agree with the catalog, or the
    UI would select a different set from the one the catalog reports. }
  Check('blocks.withtag.hit', IdxEq(BlocksWithTag(SplitRulesBlocks(SRC), 'BDEtoFireDAC'), [0]), IdxStr(BlocksWithTag(SplitRulesBlocks(SRC), 'BDEtoFireDAC')));
  Check('blocks.withtag.miss' , Length(BlocksWithTag(SplitRulesBlocks(SRC), 'Nope')) = 0, 'an unknown tag matches no block'               );
  Check('blocks.withtag.empty', Length(BlocksWithTag(SplitRulesBlocks(SRC), ''    )) = 0, 'an empty tag matches NOTHING, never everything');

  Sel:= SelectByTag(Cat, 'BDEtoFireDAC');
  Check('catalog.tags.select', (Length(Sel) = 1) and SameText(Sel[0].FromType, 'A.TAlpha'), IntToStr(Length(Sel)));
  Check('catalog.tags.select.ci', Length(SelectByTag(Cat, 'bdetofiredac')) = 1, 'tag matching is case-insensitive, as Pascal is');
  { NEGATIVE CONTROL: a selector that returns everything passes .select. }
  Check('catalog.tags.select.miss', Length(SelectByTag(Cat, 'Nope')) = 0, IntToStr(Length(SelectByTag(Cat, 'Nope'))));
  Check('catalog.tags.select.empty', Length(SelectByTag(Cat, '')) = 0, 'an empty tag selects nothing rather than everything');

  { The index round-trips tags, and announces itself as v2. }
  Txt:= CatalogToIndexText(Cat);
  Check('catalog.index.v2.header', Pos('catalog v2', Txt) > 0, Copy(Txt, 1, 40));
  Check(
    'catalog.index.v2.roundtrip', (Length(CatalogFromIndexText(Txt)) = 2) and (Length(CatalogFromIndexText(Txt)[0].Tags) = 2) and (Length(CatalogFromIndexText(Txt)[1].Tags) = 0),
    'tags must survive a write/read of the index');

  { A v1 index is REFUSED WHOLE, not read as untagged. Reading it would report
    every rule as tagless and make by-tag selection silently find nothing. }
  Check(
    'catalog.index.v1.refused', Length(CatalogFromIndexText('# drag-lint convrules catalog v1'#13#10 + 'A.TAlpha'#9'B.TBeta'#9'x.rules'#9'1'#13#10)) = 0,
    'a v1 index must be refused, not partially understood');
end; // procedure

{ Criterion 5: an incoming #link whose target is already linked FROM THE SAME
  source is a duplicate and is skipped. }
procedure TestMergeSkipsDuplicate;
var
  Plan: TMergePlan ;
  t   : TRuleBlocks;
  i   : TRuleBlocks;
begin
  t:= SplitRulesBlocks('#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10);
  i:= SplitRulesBlocks('#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10);
  Plan:= PlanMerge(t, i);
  Check('merge.dup.count', Length(Plan.Items) = 1, IntToStr(Length(Plan.Items)));
  Check('merge.dup.action', Plan.Items[0].Action = maSkipDuplicate, 'must be a skip');
  Check('merge.dup.noconflict', Plan.ConflictCount = 0, 'a duplicate is not a conflict');
end;

{ Criterion 6: an incoming #link whose target is already linked from a DIFFERENT
  source is a conflict; planning reports it and writes nothing -- neither link is
  merged until a resolution is supplied. }
procedure TestMergeReportsConflict;
var
  Plan  : TMergePlan ;
  t     : TRuleBlocks;
  i     : TRuleBlocks;
  k     : Integer    ;
  Merged: Boolean    ;
begin
  t:= SplitRulesBlocks('#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10);
  i:= SplitRulesBlocks('#convert A.T -> B.T'#13#10 + '#link P <- Z'#13#10);
  Plan:= PlanMerge(t, i);
  Check('merge.conflict.count', Plan.ConflictCount = 1, IntToStr(Plan.ConflictCount));
  Check('merge.conflict.to'          , Plan.Items[0].ToPath       = 'P', Plan.Items[0].ToPath      );
  Check('merge.conflict.existingfrom', Plan.Items[0].ExistingFrom = 'Q', Plan.Items[0].ExistingFrom);
  Check('merge.conflict.incomingfrom', Plan.Items[0].IncomingFrom = 'Z', Plan.Items[0].IncomingFrom);
  Merged:= False;
  for k:= 0 to High(Plan.Items) do
    if Plan.Items[k].Action in [maMergeLink, maMergeOther] then
      Merged:= True;
  Check('merge.conflict.nothing.written', not Merged, 'planning a conflict must not queue either link for writing');
  Check('merge.conflict.target.untouched', JoinBlocks(Plan.Target) = '#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10, 'planning must not mutate the target');

  // same target, same source, DIFFERENT cast -> also a conflict (design decision 2)
  t:= SplitRulesBlocks('#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10        );
  i:= SplitRulesBlocks('#convert A.T -> B.T'#13#10 + '#link P <- Q : Round'#13#10);
  Plan:= PlanMerge(t, i);
  Check('merge.conflict.cast', Plan.ConflictCount = 1, 'a differing cast changes the generated assignment, so it is a conflict');
end; // procedure

{ Criterion 7: an already-used SOURCE feeding a NEW target is legal fan-out and is
  merged, not flagged. }
procedure TestMergeAllowsFanOut;
var
  Plan: TMergePlan ;
  t   : TRuleBlocks;
  i   : TRuleBlocks;
begin
  t:= SplitRulesBlocks('#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10);
  i:= SplitRulesBlocks('#convert A.T -> B.T'#13#10 + '#link R <- Q'#13#10);
  Plan:= PlanMerge(t, i);
  Check('merge.fanout.noconflict', Plan.ConflictCount = 0, 'fan-out is never a conflict');
  Check('merge.fanout.count', Length(Plan.Items) = 1, IntToStr(Length(Plan.Items)));
  Check('merge.fanout.action', Plan.Items[0].Action = maMergeLink, 'must be merged');
  Check('merge.fanout.line', Plan.Items[0].Line = '#link R <- Q', Plan.Items[0].Line);
end;

{ Criterion 8: an incoming block whose header has no counterpart in the target is
  appended WHOLE and verbatim. }
procedure TestMergeAppendsUnmatchedBlock;
var
  Plan: TMergePlan ;
  t   : TRuleBlocks;
  i   : TRuleBlocks;
begin
  t:= SplitRulesBlocks('#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10);
  i:= SplitRulesBlocks( '#convert X.T -> Y.T'#13#10 + '// keep me'#13#10 + '#link M <- N'#13#10);
  Plan:= PlanMerge(t, i);
  Check('merge.append.count', Length(Plan.Items) = 1, IntToStr(Length(Plan.Items)));
  Check('merge.append.action', Plan.Items[0].Action = maAppendBlock, 'must append whole');
  Check('merge.append.idx', Plan.Items[0].IncomingBlockIdx = 0, IntToStr(Plan.Items[0].IncomingBlockIdx));
  Check(
    'merge.append.verbatim', Plan.Incoming[Plan.Items[0].IncomingBlockIdx].RawText = '#convert X.T -> Y.T'#13#10 + '// keep me'#13#10 + '#link M <- N'#13#10,
    'the appended block keeps its comment');
  // a header that differs only by its units list does NOT match
  t:= SplitRulesBlocks('#convert A.T -> B.T'#13#10           + '#link P <- Q'#13#10);
  i:= SplitRulesBlocks('#convert A.T -> B.T, SomeUnit'#13#10 + '#link P <- Q'#13#10);
  Plan:= PlanMerge(t, i);
  Check('merge.append.unitsdiffer', Plan.Items[0].Action = maAppendBlock, 'a differing units list is a different rule, so it is appended not merged');
end; // procedure

{ Criterion 9: composing a working set resolves link collisions in favour of the
  EARLIER file and lists every resolved collision in its report. Compose and merge
  share one code path, so this also proves ApplyMerge. }
procedure TestComposePrecedence;
var
  Inputs: TArray<TComposeInput>;
  Report: TComposeReport       ;
  Text  : string               ;
  i     : Integer              ;
  Found : Boolean              ;
begin
  SetLength(Inputs, 2);
  Inputs[0].Path:= 'first.rules';
  Inputs[0].Blocks:= SplitRulesBlocks( '#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10);
  Inputs[1].Path:= 'second.rules';
  Inputs[1].Blocks:= SplitRulesBlocks(
    '#convert A.T -> B.T'#13#10 + '#link P <- Z'#13#10 + // collides with first.rules -> earlier wins
    '#link R <- S'#13#10 + // missing -> merged
    '#convert X.T -> Y.T'#13#10 + // no counterpart -> appended whole
    '#link M <- N'#13#10);

  Text:= Compose(Inputs, Report);

  Check('compose.keeps.earlier', Pos('#link P <- Q', Text) > 0, 'earlier link must survive');
  Check('compose.drops.later', Pos('#link P <- Z', Text) = 0, 'later colliding link must not be written');
  Check('compose.merges.missing', Pos('#link R <- S'       , Text) > 0, 'missing link must be merged'     );
  Check('compose.appends.block' , Pos('#convert X.T -> Y.T', Text) > 0, 'unmatched block must be appended');
  Check('compose.resolved.count', Report.ResolvedCount = 1, IntToStr(Report.ResolvedCount));
  Check('compose.appended.count', Report.AppendedCount = 1, IntToStr(Report.AppendedCount));

  Found:= False;
  for i:= 0 to High(Report.Lines) do
    if (Pos('second.rules', Report.Lines[i]) > 0) and (Pos('P', Report.Lines[i]) > 0)
       and (Pos('Z', Report.Lines[i]) > 0) then Found:= True;
  Check('compose.report.names.collision', Found, 'the report must name the file, the target and the losing source');

  // taking the incoming side REPLACES the existing line in place, verbatim
  var Plan: TMergePlan:= PlanMerge(Inputs[0].Blocks, Inputs[1].Blocks);
  var Merged: string:= JoinBlocks(ApplyMerge(Plan, [mrTakeIncoming])) ;
  Check('merge.apply.takeincoming', (Pos('#link P <- Z', Merged) > 0) and (Pos('#link P <- Q', Merged) = 0), 'mrTakeIncoming must replace the existing link');

  // Edge cases: composing nothing yields nothing; composing ONE file is a no-op that
  // returns it byte-for-byte (there is no second file to merge, so nothing is touched).
  var Empty: TComposeReport;
  Check('compose.empty', Compose(nil, Empty) = '', 'an empty working set composes to ''''');
  var One: TArray<TComposeInput>;
  SetLength(One, 1);
  One[0].Path:= 'solo.rules';
  One[0].Blocks:= SplitRulesBlocks('#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10);
  Check('compose.single.identity', Compose(One, Empty) = '#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10, 'composing one file must return it unchanged');
  Check('compose.single.noreport', Length(Empty.Lines) = 0, 'a single file reports nothing');
end; // procedure

{ Criterion 11: a write makes a rotating backup first and never overwrites one. }
procedure TestBackupRotation;
var
  Dir: string;
  P  : string;
  B1 : string;
  B2 : string;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'convrules-curation-' + IntToStr(GetCurrentProcessId));
  TDirectory.CreateDirectory(Dir);
  try
    P:= TPath.Combine(Dir, 'book.rules');
    TFile.WriteAllText(P, 'v1'#13#10, TEncoding.ASCII);

    WriteTextWithBackup(P, 'v2'#13#10, B1);
    Check('backup.first.name', B1 = P + '.bak', B1);
    Check('backup.first.content', TFile.ReadAllText(B1) = 'v1'#13#10, 'backup must hold v1');
    Check('backup.first.written', TFile.ReadAllText(P ) = 'v2'#13#10, 'file must hold v2'  );

    WriteTextWithBackup(P, 'v3'#13#10, B2);
    Check('backup.second.name', B2 = P + '.bak.2', B2);
    Check('backup.second.content' , TFile.ReadAllText(B2) = 'v2'#13#10, 'second backup holds v2'                  );
    Check('backup.first.preserved', TFile.ReadAllText(B1) = 'v1'#13#10, 'the first backup must NOT be overwritten');
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end; // procedure

{ Criterion 14: IF the backup cannot be written THEN the operation aborts and every
  file is left unmodified. An exclusive read lock on the source makes TFile.Copy
  fail deterministically. }
procedure TestBackupFailureAborts;
var
  Dir   : string     ;
  P     : string     ;
  Lock  : TFileStream;
  Bak   : string     ;
  Raised: Boolean    ;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'convrules-curation-fail-' + IntToStr(GetCurrentProcessId));
  TDirectory.CreateDirectory(Dir);
  try
    P:= TPath.Combine(Dir, 'book.rules');
    TFile.WriteAllText(P, 'original'#13#10, TEncoding.ASCII);
    Raised:= False;
    Lock:= TFileStream.Create(P, fmOpenRead or fmShareExclusive);
    try
      try
        WriteTextWithBackup(P, 'replacement'#13#10, Bak);
      except
        on E: Exception do Raised:= True;
      end;
    finally
      Lock.Free;
    end;
    Check('backup.fail.raises', Raised, 'a failed backup must raise, not write');
    Check('backup.fail.file.unmodified', TFile.ReadAllText(P) = 'original'#13#10, 'the target file must be untouched');
    Check('backup.fail.no.backup', not TFile.Exists(P + '.bak'), 'no backup file may be left behind');
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end; // procedure

{ Criterion 10: the composed output is a valid .rules file -- compose two books,
  hand the text to convert-validate and require OK. Skips (does not fail) when the
  drag-lint exe is absent, matching the suite's environment policy. }
procedure TestComposedFileValidates;
var
  Exe  : string         ;
  WS   : TWorkingSet    ;
  Rep  : TComposeReport ;
  Text : string         ;
  eng  : TEngineAdapter ;
  Res  : TValidateResult;
begin
  Exe:= ResolveExe;
  if Exe = '' then
  begin
    Skip('compose.validates', 'drag-lint.exe not found');
    Exit;
  end;
  WS:= TWorkingSet.Create;
  try
    WS.AddText('first.rules', '#convert Vcl.Graphics.TFont -> Vcl.Graphics.TFont'#13#10 + '#link Color <- Color'#13#10 + '#link Height <- Height'#13#10);
    WS.AddText('second.rules', '#convert Vcl.Graphics.TFont -> Vcl.Graphics.TFont'#13#10 + '#link Color <- Name'#13#10 + // collides -> earlier wins
      '#link Size <- Size'#13#10 + // merged
      '#convert Vcl.StdCtrls.TEdit -> Vcl.StdCtrls.TMemo'#13#10 + '#link Text <- Text'#13#10); // appended whole
    Text:= WS.ComposeAll(Rep);
    Check('compose.validates.resolved', Rep.ResolvedCount = 1, IntToStr(Rep.ResolvedCount));

    eng:= TEngineAdapter.Create(Exe, []);
    try
      Res:= eng.ValidateText(Text, '', '');
      Check('compose.validates', Res.OK, 'convert-validate rejected the composed file: ' + Res.FirstError + ' | text=' + StringReplace(Text, #13#10, '\n', [rfReplaceAll]));
    finally
      eng.Free;
    end;
  finally
    WS.Free;
  end; // try
end; // procedure

{ Criterion 5 (the maMergeOther half, previously untested): within a matched block,
  a non-#link incoming line new to the target is merged verbatim (maMergeOther); one
  already present -- an EXACT match after trimming -- is not re-added; the header
  line itself is never treated as "other" content; and the dedup is case-SENSITIVE,
  so a duplicate that differs only in case is genuinely new content and must be
  kept, not silently dropped (design decision: "identical" means exact, not
  case-folded -- non-#link content is never dropped). }
procedure TestMergeOtherLines;
var
  Plan         : TMergePlan ;
  t            : TRuleBlocks;
  i            : TRuleBlocks;
  k            : Integer    ;
  OtherCount   : Integer    ;
  SawKeepMeCase: Boolean    ;
  SawDefault   : Boolean    ;
  SawExactDup  : Boolean    ;
begin
  t:= SplitRulesBlocks( '#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10 + '// Keep me'#13#10);
  i:= SplitRulesBlocks( '#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10 + '// Keep me'#13#10 + '// KEEP ME'#13#10 + '#default X = 1'#13#10);
  Plan:= PlanMerge(t, i);

  Check('merge.other.itemcount', Length(Plan.Items) = 3, IntToStr(Length(Plan.Items)));

  OtherCount   := 0;
  SawKeepMeCase:= False;
  SawDefault   := False;
  SawExactDup  := False;
  for k:= 0 to High(Plan.Items) do
    if Plan.Items[k].Action = maMergeOther then
    begin
      Inc(OtherCount);
      if Plan.Items[k].Line = '// KEEP ME' then
        SawKeepMeCase:= True;
      if Plan.Items[k].Line = '#default X = 1' then
        SawDefault:= True;
      if Plan.Items[k].Line = '// Keep me' then
        SawExactDup:= True;
    end;

  Check('merge.other.count', OtherCount = 2, IntToStr(OtherCount));
  Check('merge.other.default.verbatim', SawDefault, 'a #default line new to the target must merge verbatim');
  Check('merge.other.casediff.kept', SawKeepMeCase, 'a duplicate differing only in case is not identical -- it must be kept, not deduped');
  Check('merge.other.exactdup.skipped', not SawExactDup, 'an exact (post-trim) duplicate already in the target must not be re-added');

  // The incoming block's header line must never itself be treated as "other"
  // content. Proven with a header differing only by case from the target's, so a
  // regression that stopped skipping the header line (the i0 index in
  // BlockOtherLines) would surface as a spurious extra item, not silently pass by
  // matching case-insensitively.
  t:= SplitRulesBlocks('#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10);
  i:= SplitRulesBlocks('#CONVERT A.T -> B.T'#13#10 + '#link P <- Q'#13#10);
  Plan:= PlanMerge(t, i);
  Check('merge.other.header.excluded', Length(Plan.Items) = 1, IntToStr(Length(Plan.Items)));
  Check('merge.other.header.excluded.action', Plan.Items[0].Action = maSkipDuplicate, 'only the identical #link should appear; the header must never become a maMergeOther item');
end; // procedure

{ ConcatBlocks is documented PURE, so it must not write through to the array it was
  handed. Delphi dynamic arrays are REFERENCES and an element write does NOT
  copy-on-write -- only SetLength uniquifies -- so 'Result := AFirst' followed by
  'Result[High(Result)] := ...' edits the caller's array too. TWorkingSet.Item hands
  out a record whose Blocks field shares the list's array, so the mutation would land
  on the loaded file itself. }
procedure TestConcatBlocksPure;
var
  A     : TRuleBlocks;
  B     : TRuleBlocks;
  Before: string     ;
  WS    : TWorkingSet;
begin
  // A's last block is deliberately UNTERMINATED -- that is what ConcatBlocks fixes up
  A:= SplitRulesBlocks('#convert A.T -> B.T'#13#10 + '#link P <- Q'      );
  B:= SplitRulesBlocks('#convert X.T -> Y.T'#13#10 + '#link M <- N'#13#10);
  Before:= JoinBlocks(A);

  Check(
    'concat.joins', JoinBlocks(ConcatBlocks(A, B)) = '#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10 + '#convert X.T -> Y.T'#13#10 + '#link M <- N'#13#10,
    StringReplace(JoinBlocks(ConcatBlocks(A, B)), #13#10, '\n', [rfReplaceAll]));
  Check('concat.input.unmutated', JoinBlocks(A) = Before, 'ConcatBlocks must not terminate the CALLER''s last block: ' + StringReplace(JoinBlocks(A), #13#10, '\n', [rfReplaceAll]));

  // and through a working set: the stored blocks must survive a concat unchanged
  WS:= TWorkingSet.Create;
  try
    WS.AddText('book.rules', '#convert A.T -> B.T'#13#10 + '#link P <- Q');
    ConcatBlocks(WS.Item(0).Blocks, B);
    Check(
      'concat.workingset.unmutated', JoinBlocks(WS.Item(0).Blocks) = '#convert A.T -> B.T'#13#10 + '#link P <- Q',
      'ConcatBlocks must not edit the working set''s stored blocks: ' + StringReplace(JoinBlocks(WS.Item(0).Blocks), #13#10, '\n', [rfReplaceAll]));
  finally
    WS.Free;
  end;
end; // procedure

{ Three counters must agree that "row i of the resolution dialog is the i-th
  maConflict item in PLAN ORDER": ApplyMerge's conflict ordinal, MergeReportLines'
  conflict ordinal, and the dialog's row order. A mismatch would apply the user's
  choice to a DIFFERENT conflict and report a third -- silently wrong data, no
  exception. Every other merge test has at most ONE conflict, where any mismatch is
  invisible; TWO conflicts with DIFFERENT resolutions pin the mapping down. }
procedure TestMergeConflictOrdinals;
var
  t      : TRuleBlocks   ;
  i      : TRuleBlocks   ;
  Plan   : TMergePlan    ;
  Merged : string        ;
  Rep    : TArray<string>;
  Ords   : TArray<string>;
  k      : Integer       ;
  n      : Integer       ;
  SawKept: Boolean       ;
  SawTook: Boolean       ;
begin
  t:= SplitRulesBlocks( '#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10 + '#link R <- S'#13#10);
  i:= SplitRulesBlocks(
    '#convert A.T -> B.T'#13#10 + '#link P <- Q2'#13#10 + // conflict ordinal 0
    '#link R <- S2'#13#10); // conflict ordinal 1
  Plan:= PlanMerge(t, i);
  Check('merge.ord.count', Plan.ConflictCount = 2, IntToStr(Plan.ConflictCount));

  // the dialog builds one row per maConflict item in plan order, so a row's
  // position IS its ordinal -- that order is asserted here
  SetLength(Ords, Plan.ConflictCount);
  n:= 0;
  for k:= 0 to High(Plan.Items) do
    if Plan.Items[k].Action = maConflict then
    begin
      Ords[n]:= Plan.Items[k].ToPath;
      Inc(n);
    end;
  Check('merge.ord.order', (Length(Ords) = 2) and (Ords[0] = 'P') and (Ords[1] = 'R'), 'conflict 0 must be P and conflict 1 must be R');

  // ordinal 0 -> keep existing, ordinal 1 -> take incoming
  Merged:= JoinBlocks(ApplyMerge(Plan, [mrKeepExisting, mrTakeIncoming]));
  Check(
    'merge.ord.0.kept', (Pos('#link P <- Q'#13#10, Merged) > 0) and (Pos('#link P <- Q2', Merged) = 0),
    'conflict 0 was mrKeepExisting, so P must still come from Q: ' + StringReplace(Merged, #13#10, '\n', [rfReplaceAll]));
  Check(
    'merge.ord.1.took', (Pos('#link R <- S2', Merged) > 0) and (Pos('#link R <- S'#13#10, Merged) = 0),
    'conflict 1 was mrTakeIncoming, so R must now come from S2: ' + StringReplace(Merged, #13#10, '\n', [rfReplaceAll]));

  // the report must describe the SAME two decisions, not a third pairing
  Rep:= MergeReportLines(Plan, [mrKeepExisting, mrTakeIncoming], 'inc.rules');
  SawKept:= False;
  SawTook:= False;
  for k:= 0 to High(Rep) do
  begin
    if (Pos('conflict on P', Rep[k]) > 0) and (Pos('kept earlier', Rep[k]) > 0) then
      SawKept:= True;
    if (Pos('conflict on R', Rep[k]) > 0) and (Pos('took incoming', Rep[k]) > 0) then
      SawTook:= True;
  end;
  Check('merge.ord.report.0', SawKept, 'the report must say conflict 0 (P) kept the existing link');
  Check('merge.ord.report.1', SawTook, 'the report must say conflict 1 (R) took the incoming link');
end; // procedure

{ TWorkingSet's header justifies being VCL-free with "so the ordering and composition
  logic is unit-tested headlessly", but only the free file helpers were covered. This
  exercises the class: add/count/item, IndexOfPath (including two SPELLINGS of one
  file), the ordering commands as COMPOSITION PRECEDENCE (criterion 9's user control
  -- moving a file must change which link wins), SetBlocks actually persisting through
  the TList<record> read-modify-write, and Remove. }
procedure TestWorkingSetOps;
var
  WS  : TWorkingSet   ;
  Rep : TComposeReport;
  Text: string        ;
begin
  WS:= TWorkingSet.Create;
  try
    WS.AddText('C:\books\first.rules' , '#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10);
    WS.AddText('C:\books\second.rules', '#convert A.T -> B.T'#13#10 + '#link P <- Z'#13#10);

    Check('ws.count', WS.Count = 2, IntToStr(WS.Count));
    Check('ws.item.path', WS.Item(1).Path = 'C:\books\second.rules', WS.Item(1).Path);
    Check('ws.item.blocks', Length(WS.Item(0).Blocks) = 1, IntToStr(Length(WS.Item(0).Blocks)));

    Check('ws.indexof', WS.IndexOfPath('C:\books\second.rules') = 1, IntToStr(WS.IndexOfPath('C:\books\second.rules')));
    Check('ws.indexof.case', WS.IndexOfPath('c:\BOOKS\SECOND.RULES') = 1, 'path comparison is case-insensitive on Windows');
    Check(
      'ws.indexof.spelling', WS.IndexOfPath('C:\books\sub\..\second.rules') = 1,
      'two spellings of ONE file must resolve to the same entry, or the duplicate-add ' + 'check, the split-target guard and the write-back sync all miss it');
    Check('ws.indexof.missing', WS.IndexOfPath('C:\books\other.rules') = -1, 'an unloaded path is not in the set');

    // order IS precedence: the EARLIER file wins the P collision
    Text:= WS.ComposeAll(Rep);
    Check(
      'ws.compose.precedence', (Pos('#link P <- Q', Text) > 0) and (Pos('#link P <- Z', Text) = 0),
      'the file nearest the top must win: ' + StringReplace(Text, #13#10, '\n', [rfReplaceAll]));

    WS.MoveUp(1);
    Check('ws.moveup.order', WS.Item(0).Path = 'C:\books\second.rules', WS.Item(0).Path);
    Text:= WS.ComposeAll(Rep);
    Check(
      'ws.compose.after.moveup', (Pos('#link P <- Z', Text) > 0) and (Pos('#link P <- Q', Text) = 0),
      'moving a file up must promote ITS choices -- that is what the button is for: ' + StringReplace(Text, #13#10, '\n', [rfReplaceAll]));

    WS.MoveDown(0);
    Check('ws.movedown.order', WS.Item(0).Path = 'C:\books\first.rules', WS.Item(0).Path);
    WS.MoveUp(0); // already at the top
    WS.MoveDown(WS.Count - 1); // already at the bottom
    Check('ws.move.edges.noop', (WS.Count = 2) and (WS.Item(0).Path = 'C:\books\first.rules'), 'moving past either end must be a no-op, not a swap or a crash');

    // SetBlocks must really persist: TList<record> hands out a COPY, so editing
    // Item(i).Blocks in place would be silently lost
    WS.SetBlocks(0, DeleteBlocks(WS.Item(0).Blocks, [0]));
    Check('ws.setblocks.persists', Length(WS.Item(0).Blocks) = 0, IntToStr(Length(WS.Item(0).Blocks)));

    WS.Remove(0);
    Check('ws.remove.count', WS.Count = 1, IntToStr(WS.Count));
    Check('ws.remove.kept', WS.Item(0).Path = 'C:\books\second.rules', WS.Item(0).Path);
    WS.Remove(99);
    Check('ws.remove.oob.noop', WS.Count = 1, 'an out-of-range Remove is a no-op');
  finally
    WS.Free;
  end; // try
end; // procedure

{ A split/copy/compose that writes to a file which is ALSO in the working set used to
  leave that file's in-memory blocks STALE: the grid hid the moved block, Compose
  folded the stale model (so the file handed to --rules silently omitted the moved
  rule), and the next Delete/Merge on that member saved the stale model back over it.
  SyncFromText is the write-back -- after a successful write the owning entry
  re-splits the EXACT text written, so model and disk agree. }
procedure TestWorkingSetSyncFromText;
var
  WS     : TWorkingSet   ;
  Rem    : TRuleBlocks   ;
  Moved  : TRuleBlocks   ;
  NewText: string        ;
  Rep    : TComposeReport;
begin
  WS:= TWorkingSet.Create;
  try
    WS.AddText('C:\books\book1.rules', '#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10 + '#convert X.T -> Y.T'#13#10 + '#link M <- N'#13#10);
    WS.AddText('C:\books\book2.rules', '#convert C.T -> D.T'#13#10 + '#link R <- S'#13#10);

    // split block 1 of book1 OUT into book2 -- both are in the set
    SplitOut(WS.Item(0).Blocks, [1], Rem, Moved);
    NewText:= JoinBlocks(ConcatBlocks(WS.Item(1).Blocks, Moved)); // what gets written

    Check('ws.sync.notinset', WS.SyncFromText('C:\books\elsewhere.rules', NewText) = -1, 'a path outside the set must not be synced onto any entry');
    Check('ws.sync.index', WS.SyncFromText('C:\books\SUB\..\book2.rules', NewText) = 1, 'the write-back must find the entry whatever the path was spelled like');
    WS.SetBlocks(0, Rem);

    Check('ws.sync.blocks', Length(WS.Item(1).Blocks) = 2, IntToStr(Length(WS.Item(1).Blocks)));
    Check('ws.sync.model.matches.disk', JoinBlocks(WS.Item(1).Blocks) = NewText, 'the in-memory model must equal the text that was written');
    Check('ws.sync.compose.has.moved', Pos('#convert X.T -> Y.T', WS.ComposeAll(Rep)) > 0, 'the moved block must survive composition -- a stale model dropped it silently');
  finally
    WS.Free;
  end; // try
end; // procedure

{ A .castlib and a .rules file are BOTH accepted into the working set (criterion 13
  needs the catalog there so the grid can show cast/enum names), but the merger and
  the composer only speak the .rules grammar. Until they are catalog-aware, a
  cross-grammar merge and a mixed-grammar compose are REFUSED, so the guard is what
  is under test here. }
procedure TestGrammarGuard;
var
  WS: TWorkingSet;
begin
  Check('grammar.rules', GrammarOf('C:\x\book.rules') = rgRules, 'the DSL grammar');
  Check('grammar.castlib', GrammarOf('casts.castlib') = rgCastLib, 'the catalog grammar');
  Check('grammar.castlib.case', GrammarOf('C:\x\CASTS.CASTLIB') = rgCastLib, 'the extension test is case-insensitive, exactly as SplitBlocksFor does it');
  Check('grammar.refind', GrammarOf('C:\x\refind.txt') = rgRules, 'SplitBlocksFor reads everything that is not .castlib with the DSL grammar');
  Check('grammar.name.differ', GrammarName(rgRules) <> GrammarName(rgCastLib), 'a refusal message has to be able to name both sides');

  WS:= TWorkingSet.Create;
  try
    Check('ws.mixed.empty', not WS.MixedGrammars, 'an empty set is not mixed');
    WS.AddText('a.rules', '#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10);
    Check('ws.mixed.single', not WS.MixedGrammars, 'one file is never mixed');
    WS.AddText('b.rules', '#convert C.T -> D.T'#13#10 + '#link R <- S'#13#10);
    Check('ws.mixed.homogeneous', not WS.MixedGrammars, 'two .rules files compose fine');
    WS.AddText('c.castlib', 'cast Foo'#13#10 + '  accepts TIcon'#13#10 + 'end'#13#10);
    Check('ws.mixed.detected', WS.MixedGrammars, 'a catalog among .rules files must block Compose, not be emitted as ' + '''cast ... end'' into a file meant for --rules');
  finally
    WS.Free;
  end; // try
end; // procedure

{ The cross-grammar guard above cannot catch a .castlib merged into a .castlib --
  both sides are the SAME grammar -- yet that is exactly the corruption: a cast/enum
  block's RawText INCLUDES its closing 'end' line, and AppendLinesToBlock appends at
  the very end of RawText, so an incoming body line lands AFTER 'end'. The second
  half of this test PINS that broken behaviour, so the guard cannot later be dropped
  as unnecessary; the first half is the guard itself. }
procedure TestCastLibMergeRefused;
var
  t     : TRuleBlocks;
  i     : TRuleBlocks;
  Plan  : TMergePlan ;
  Merged: string     ;
  pEnd  : Integer    ;
  pNew  : Integer    ;
begin
  Check('grammar.merge.rules', GrammarAcceptsMerge(rgRules), 'a #convert block has no terminator line, so the merger can append into it');
  Check('grammar.merge.castlib', not GrammarAcceptsMerge(rgCastLib), 'a cast/enum block carries its own ''end'' line, so an append lands outside the body');

  t:= SplitCastLibBlocks('cast Foo'#13#10 + '  accepts TBitmap'#13#10 + 'end'#13#10);
  i:= SplitCastLibBlocks('cast Foo'#13#10 + '  accepts TIcon'#13#10   + 'end'#13#10);
  Plan:= PlanMerge(t, i);
  Check('castlib.merge.plans.silently', Plan.ConflictCount = 0, 'nothing warns the user: the incoming body line is planned as ordinary content');

  Merged:= JoinBlocks(ApplyMerge(Plan, nil));
  pEnd:= Pos('end'#13#10    , Merged);
  pNew:= Pos('accepts TIcon', Merged);
  Check(
    'castlib.merge.corrupts', (pEnd > 0) and (pNew > pEnd),
    'the incoming body line lands AFTER ''end'', outside the cast block -- this is '
      + 'why a catalog TARGET is refused outright rather than merged: '
      + StringReplace(Merged, #13#10, '\n', [rfReplaceAll])
  );
end; // procedure

{ The split/copy target dialog deliberately has NO overwrite prompt (a backup is
  written instead of clobbering), so an append into an existing book gives the user
  no other signal. The status line says "appended", and appending a #convert header
  the target ALREADY has leaves two blocks for one rule -- dead weight worth warning
  about. DuplicateHeaders is what that warning is built from. }
procedure TestDuplicateHeaders;
var
  Existing: TRuleBlocks;
begin
  Existing:= SplitRulesBlocks( '// file header'#13#10 + '#convert A.T -> B.T'#13#10 + '#link P <- Q'#13#10);

  var Dup: TArray<string>:= DuplicateHeaders(Existing, SplitRulesBlocks( '#convert a.t -> b.t'#13#10 + '#link P <- Z'#13#10 + '#convert X.T -> Y.T'#13#10 + '#link M <- N'#13#10));
  Check('dup.count', Length(Dup) = 1, IntToStr(Length(Dup)));
  Check('dup.header.reported', (Length(Dup) = 1) and (Pos('a.t -> b.t', Dup[0]) > 0), 'the duplicated header is named so the warning is actionable');

  Check('dup.none', Length(DuplicateHeaders(Existing, SplitRulesBlocks('#convert Z.T -> W.T'#13#10 + '#link P <- Q'#13#10))) = 0, 'a genuinely new header is not a duplicate');
  Check('dup.preamble.ignored', Length(DuplicateHeaders(Existing, SplitRulesBlocks('// file header'#13#10))) = 0, 'a preamble has no header, so it can never be a duplicate');
end;

{ Criteria 1-6: the DFM scanner records the assignments of blocks whose class is the
  From class, at that block's immediate level only, skipping binary blobs and nested
  components -- but descending into nested blocks to find further instances. }
procedure TestScanDfm;
const
  SRC = 'object Form1: TForm1'#13#10 + '  Caption = ''ignored -- wrong class'''#13#10 + '  object btnA: TabcToggleBtn'#13#10 + '    Left = 4'#13#10 + '    Top = 175'#13#10 +
  '    Caption = ''Ac'''#13#10 + '    Layout = ablGlyphCenter'#13#10 + '    Picture.Data = {'#13#10 + '      07544269746D617076080000424D7606'#13#10 +
  '      Width = 999'#13#10 + // inside the blob: must NOT be recorded
  '      0000200000000100040000000000}'#13#10 + '    Columns = <'#13#10 + '      item'#13#10 + '        Height = 888'#13#10 + // inside the item list: must NOT be recorded
  '      end>'#13#10 + '    object lblChild: TLabel'#13#10 + '      Alignment = taLeftJustify'#13#10 + // child component: NOT the From class
  '    end'#13#10 + '  end'#13#10 + '  object btnB: TabcToggleBtn'#13#10 + '    Hint = ''second instance'''#13#10 + '  end'#13#10 + 'end'#13#10;

  function Has(const A: TArray<string>; const S: string): Boolean;
  var
    x: string;
  begin
    for x in A do
      if SameText(x, S) then
        Exit(True);
    Result:= False;
  end;

var
  U: TArray<string>;
begin
  U:= ScanDfmText(SRC, 'TabcToggleBtn');
  Check('usage.dfm.left'   , Has(U, 'Left'        ), 'plain assignment'                 );
  Check('usage.dfm.caption', Has(U, 'Caption'     ), 'plain assignment'                 );
  Check('usage.dfm.layout' , Has(U, 'Layout'      ), 'plain assignment'                 );
  Check('usage.dfm.dotted' , Has(U, 'Picture.Data'), 'dotted path recorded whole'       );
  Check('usage.dfm.dotroot', Has(U, 'Picture'     ), 'dotted path also records its root');
  Check('usage.dfm.blob'    , not Has(U, 'Width'    ), 'a line inside a { } blob is not an assignment'     );
  Check('usage.dfm.itemlist', not Has(U, 'Height'   ), 'a line inside a < > item list is not an assignment');
  Check('usage.dfm.child'   , not Has(U, 'Alignment'), 'a nested component is not the From class'          );
  Check('usage.dfm.sibling', Has(U, 'Hint'), 'a second instance of the From class is scanned');
  Check('usage.dfm.wrongclass', not Has(U, 'ignored'), 'the outer TForm1 block is not scanned');
  Check('usage.dfm.none', Length(ScanDfmText(SRC, 'TNotPresent')) = 0, 'no block of the From class yields an empty set');
end; // begin

{ Criteria 7-10: loose '.PropName' matching in a .pas, candidate derivation from the
  From tree, the row test, and case-insensitive de-duplication across files. }
procedure TestScanPasAndMatch;
const
  Pas = 'procedure TForm1.Go;'#13#10 + 'begin'#13#10 + '  btnA.Caption := ''x'';'#13#10 + '  with btnA do Layout := ablGlyphLeft;'#13#10 + // no dot: NOT matched, by design
  '  Self.CaptionExtra := 1;'#13#10 + // must not mark Caption used
  '  lbl.Font.Size := 9;'#13#10 + 'end;'#13#10;

  function Has(const A: TArray<string>; const S: string): Boolean;
  var
    x: string;
  begin
    for x in A do
      if SameText(x, S) then
        Exit(True);
    Result:= False;
  end;

var
  Cand: TArray<string>;
  U   : TArray<string>;
  M   : TArray<string>;
begin
  Cand:= CandidatesFor(['Caption', 'Layout', 'Font.Size', 'Hint']);
  Check('usage.cand.leaf' , Has(Cand, 'Size'     ), 'last segment of a dotted path is a candidate');
  Check('usage.cand.full' , Has(Cand, 'Font.Size'), 'the full dotted path is a candidate'         );
  Check('usage.cand.plain', Has(Cand, 'Caption'  ), 'plain names are candidates'                  );

  U:= ScanPasText(Pas, Cand);
  Check('usage.pas.hit', Has(U, 'Caption'), '.Caption is used');
  Check('usage.pas.boundary', not Has(U, 'Hint'), 'Hint never appears');
  Check('usage.pas.suffix', Has(U, 'Caption'), 'CaptionExtra must not be the only reason');
  Check('usage.pas.nested', Has(U, 'Size'   ), '.Size matches through lbl.Font.Size'     );
  Check('usage.pas.nodot', not Has(U, 'Layout'), 'a with-block assignment has no dot, so the loose match cannot see it');

  // criterion 8 in isolation: a longer identifier must not mark the shorter one used
  Check('usage.pas.notprefix', not Has(ScanPasText('  x.CaptionExtra := 1;'#13#10, ['Caption']), 'Caption'), '.CaptionExtra must not mark Caption used');

  // criterion 9: the row test
  Check('usage.row.exact', IsRowUsed('Caption'  , ['caption'  ]), 'case-insensitive exact path');
  Check('usage.row.leaf' , IsRowUsed('Font.Size', ['Size'     ]), 'last segment matches'       );
  Check('usage.row.full' , IsRowUsed('Font.Size', ['Font.Size']), 'full path matches'          );
  Check('usage.row.miss', not IsRowUsed('Font.Size', ['Color']), 'unrelated name does not match');

  // criterion 10: merge de-duplicates case-insensitively
  M:= MergeUsage([TArray<string>.Create('Caption', 'Left'), TArray<string>.Create('caption', 'Top')]);
  Check('usage.merge.count', Length(M) = 3, IntToStr(Length(M)));
end; // begin

{ Criterion 11 plus the orchestration: ComputeUsage merges both sources, counts files, and
  reports used names with no From-tree leaf. Also pins criterion 1 against the REAL block
  shape from ORM3\CLIENT\VARINSP.dfm (an ABC5 TabcToggleBtn with a Picture.Data blob),
  copied here as a fixture so the suite never depends on a path outside the repo. }
procedure TestComputeUsage;
const
  REAL_DFM = '            object btnEWAcAQL: TabcToggleBtn'#13#10 + '              Left = 4'#13#10 + '              Top = 175'#13#10 + '              Width = 44'#13#10 +
  '              Height = 39'#13#10 + '              GroupIndex = 58114708'#13#10 + '              Caption = ''Ac'''#13#10 + '              Images = imlGlyphList'#13#10 +
  '              Layout = ablGlyphCenter'#13#10 + '              Picture.Data = {'#13#10 +
  '                07544269746D617076080000424D760800000000000076000000280000008000'#13#10 +
  '                0000200000000100040000000000000800000000000000000000100000000000}'#13#10 + '            end'#13#10;
  Pas = '  btnEWAcAQL.Enabled := True;'#13#10;

  function Has(const A: TArray<string>; const S: string): Boolean;
  var
    x: string;
  begin
    for x in A do
      if SameText(x, S) then
        Exit(True);
    Result:= False;
  end;

var
  U: TUsageSet;
begin
  U:= ComputeUsage(
    [REAL_DFM], [Pas], 'TabcToggleBtn', ['Left', 'Top', 'Width', 'Height', 'GroupIndex', 'Caption', 'Images', 'Layout', 'Picture', 'Picture.Data', 'Enabled', 'Hint']);

  Check('usage.compute.dfmcount', U.DfmCount = 1, IntToStr(U.DfmCount));
  Check('usage.compute.pascount', U.PasCount = 1, IntToStr(U.PasCount));
  Check('usage.compute.dfm', Has(U.Names, 'GroupIndex'), 'from the DFM');
  Check('usage.compute.pas', Has(U.Names, 'Enabled'   ), 'from the PAS');
  Check('usage.compute.blob', not Has(U.Names, '07544269746D617076080000424D760800000000000076000000280000008000'), 'hex blob lines are not names');
  Check('usage.compute.unused', not Has(U.Names, 'Hint'), 'Hint is used nowhere');
  Check('usage.compute.nomissing', Length(U.Missing) = 0, 'every used name has a From-tree leaf here');

  // THE VARINSP DEFECT, end to end at the level the grid calls. Before the receiver
  // filter this returned 'Popup' in Names -- the green mark the user could not explain,
  // because F7Actions is a TdxBarPopupMenu and no TabcToggleBtn on the form sets Popup.
  // ComputeUsage must derive the receivers ('btnEWAcAQL') from the .dfm it was handed.
  U:= ComputeUsage([REAL_DFM], ['  F7Actions.Popup(400,300);'#13#10], 'TabcToggleBtn', ['Caption', 'Popup']);
  Check('usage.compute.rcv.foreign', not Has(U.Names, 'Popup'), 'another class''s .Popup is not a use of ours');
  Check('usage.compute.rcv.loose', Has(U.Loose, 'Popup'), 'and it is reported as loose, not silently dropped');
  Check('usage.compute.rcv.control', Has(ComputeUsage([REAL_DFM], ['  btnEWAcAQL.Popup(400,300);'#13#10], 'TabcToggleBtn', ['Caption', 'Popup']).Names, 'Popup'),
    'POSITIVE CONTROL: the SAME call on one of OUR instances IS a use');
  Check('usage.compute.rcv.dfmwins', not Has(ComputeUsage([REAL_DFM], ['  Other.Caption := ''x'';'#13#10], 'TabcToggleBtn', ['Caption']).Loose, 'Caption'),
    'a name the .dfm confirmed is never also reported as loose');

  // criterion 11: a used name with no From-tree leaf is reported
  U:= ComputeUsage([REAL_DFM], [], 'TabcToggleBtn', ['Caption']);
  Check('usage.compute.missing', Has(U.Missing, 'GroupIndex'), 'GroupIndex is assigned in the DFM but absent from the From tree');
  Check('usage.compute.missing.notused', not Has(U.Missing, 'Caption'), 'a name WITH a leaf is not Missing');
end; // begin

{ The receiver-blindness defect, MEASURED on ORM3\CLIENT\VARINSP (2026-09-15): the grid
  marked 'Popup' used on TabcToggleBtn although no TabcToggleBtn on that form sets it. The
  two hits were 'F7Actions.Popup(400,300)' -- a TdxBarPopupMenu at VARINSP.PAS:16903, a
  different class entirely -- and a COMMENTED-OUT line at :11103.

  EVERY negative case below is paired with a POSITIVE CONTROL over the same fixture. A
  case that asserts only "the false hit is gone" also passes when the scan finds nothing
  at all -- including when it is switched off entirely -- so on its own it would be
  incapable of failing for the reason it names. The control proves the fixture can still
  produce the hit, which makes the negative a statement about the RULE. }
procedure TestScanPasReceiverAndComments;
var
  Loose: TArray<string>;
  U    : TArray<string>;
begin
  // --- comments are not code ---
  U:= ScanPasText('  // btnA.Popup := 1;'#13#10, ['Popup'], ['btnA'], Loose);
  Check('usage.pas.rcv.linecomment', not Contains(U, 'Popup'), 'a // line comment is not a use');
  U:= ScanPasText('  btnA.Popup := 1;'#13#10, ['Popup'], ['btnA'], Loose);
  Check('usage.pas.rcv.linecomment.control', Contains(U, 'Popup'), 'POSITIVE CONTROL: the same line uncommented IS a use');

  U:= ScanPasText('  { btnA.Popup := 1; }'#13#10, ['Popup'], ['btnA'], Loose);
  Check('usage.pas.rcv.bracecomment', not Contains(U, 'Popup'), 'a brace comment is not a use');
  U:= ScanPasText('  (* btnA.Popup := 1; *)'#13#10, ['Popup'], ['btnA'], Loose);
  Check('usage.pas.rcv.parencomment', not Contains(U, 'Popup'), 'a (* *) comment is not a use');

  // --- a string literal is not code either ---
  U:= ScanPasText('  S := ''btnA.Popup'';'#13#10, ['Popup'], ['btnA'], Loose);
  Check('usage.pas.rcv.stringlit', not Contains(U, 'Popup'), 'a name inside a string literal is not a use');
  U:= ScanPasText('  S := btnA.Popup;'#13#10, ['Popup'], ['btnA'], Loose);
  Check('usage.pas.rcv.stringlit.control', Contains(U, 'Popup'), 'POSITIVE CONTROL: the same line unquoted IS a use');

  // --- the receiver decides, and the rejected name is REPORTED, not discarded ---
  U:= ScanPasText('  F7Actions.Popup(400,300);'#13#10, ['Popup'], ['btnA'], Loose);
  Check('usage.pas.rcv.wrongreceiver', not Contains(U, 'Popup'), 'another class''s .Popup is not a use of ours');
  Check('usage.pas.rcv.wrongreceiver.loose', Contains(Loose, 'Popup'), 'and it is reported as loose rather than silently dropped');
  U:= ScanPasText('  F7Actions.Popup(400,300);'#13#10, ['Popup'], ['F7Actions'], Loose);
  Check('usage.pas.rcv.wrongreceiver.control', Contains(U, 'Popup'), 'POSITIVE CONTROL: the SAME text hits when that receiver is ours');

  // --- receiver forms that must still be credited ---
  U:= ScanPasText('  Self.btnA.Popup := 1;'#13#10, ['Popup'], ['btnA'], Loose);
  Check('usage.pas.rcv.chain', Contains(U, 'Popup'), 'the last link of a chain is the receiver');
  U:= ScanPasText('  TabcToggleBtn(Sender).Popup := 1;'#13#10, ['Popup'], ['btnA', 'TabcToggleBtn'], Loose);
  Check('usage.pas.rcv.cast', Contains(U, 'Popup'), 'a cast to the From class is a known receiver');

  // --- no receivers known: the filter is OFF, and says so by leaving Loose empty ---
  U:= ScanPasText('  F7Actions.Popup(400,300);'#13#10, ['Popup'], [], Loose);
  Check('usage.pas.rcv.nofilter', Contains(U, 'Popup'), 'with no known instance names every hit is confirmed');
  Check('usage.pas.rcv.nofilter.noloose', Length(Loose) = 0, 'and nothing is held back as loose');

  // --- unchanged by design: a with-block assignment has no dot to find ---
  U:= ScanPasText('  with btnA do Popup := 1;'#13#10, ['Popup'], ['btnA'], Loose);
  Check('usage.pas.rcv.withblock', not Contains(U, 'Popup'), 'a with-block still has no dot, unchanged and by design');
end; // begin

{ The instance names a .dfm declares for one class -- the receivers the .pas scan trusts. }
procedure TestScanDfmInstanceNames;
const
  SRC = 'object Form1: TForm1'#13#10 + '  object btnA: TabcToggleBtn'#13#10 + '    Caption = ''A'''#13#10 + '  end'#13#10 + '  object pnl: TPanel'#13#10 +
  '    object btnB: TabcToggleBtn'#13#10 + '      Caption = ''B'''#13#10 + '    end'#13#10 + '  end'#13#10 + 'end'#13#10;
var
  N: TArray<string>;
begin
  N:= ScanDfmInstanceNames(SRC, 'TabcToggleBtn');
  Check('usage.dfm.inst.count', Length(N) = 2, IntToStr(Length(N)));
  Check('usage.dfm.inst.top'   , Contains(N, 'btnA'), 'a top-level instance is found'         );
  Check('usage.dfm.inst.nested', Contains(N, 'btnB'), 'a nested instance is found too'        );
  Check('usage.dfm.inst.other' , not Contains(N, 'pnl'), 'an instance of another class is not');
  Check('usage.dfm.inst.none', Length(ScanDfmInstanceNames(SRC, 'TNotPresent')) = 0, 'a class with no block yields nothing');
end; // begin

{ Harvesting the units a form actually uses is what turns the Unit Rules tab from a blank
  page into a work list. Both clauses count; a unit used only in the implementation still
  has to be converted. }
procedure TestScanUsesClauses;
const
  SRC = 'unit Foo;'#13#10 + 'interface'#13#10 + 'uses'#13#10 + '  Winapi.Windows, FLDRDEF,'#13#10 + '  DBTables;'#13#10 + 'implementation'#13#10 +
  'uses BDEConst, Vcl.Forms;'#13#10 + 'end.'#13#10;
var
  U: TArray<string>                     ;
  function Has(const n: string): Boolean;
  var
    S: string;
  begin
    for S in U do if SameText(S, n) then Exit(True);
    Result:= False;
  end;
begin
  U:= ScanUsesClauses(SRC);
  Check('uses.interface.harvested'     , Has('FLDRDEF'       ), 'FLDRDEF'                             );
  Check('uses.multiline.harvested'     , Has('DBTables'      ), 'DBTables (second line of the clause)');
  Check('uses.implementation.harvested', Has('BDEConst'      ), 'BDEConst'                            );
  Check('uses.dotted.kept.whole'       , Has('Winapi.Windows'), 'a dotted unit is ONE name'           );
  Check('uses.count', Length(U) = 5, IntToStr(Length(U)));

  // 'uses' inside a comment or a string must not create phantom units.
  Check('uses.in.comment.ignored', Length(ScanUsesClauses('// uses Ghost;'#13#10'implementation'#13#10)) = 0, 'comment');
end; // begin

{ Pins the exact edges ScanUsesClauses's DocInsight claims -- both the things it DOES
  handle (the three Delphi comment forms, string literals, identifiers that merely
  CONTAIN 'uses', a qualified '.Uses' member, the .dpr 'unit in file' form,
  case-insensitive de-duplication) and the two things it deliberately does NOT: brace
  comments do not nest (which is Delphi's own rule, not a bug), and no IFDEF arm is
  ever evaluated, so a disabled arm's units are harvested too. Making a known-imperfect
  behaviour visible in the suite is the point: it cannot then change unnoticed. }
procedure TestScanUsesClausesLimits;

  function Names(const ASrc: string): string;
  begin
    Result:= string.Join(',', ScanUsesClauses(ASrc));
  end;

begin
  Check('uses.brace.comment.ignored', Names('{ uses Ghost; }'#13#10      ) = '', Names('{ uses Ghost; }'      ));
  Check('uses.starcomment.ignored'  , Names('(* uses Ghost; *)'#13#10    ) = '', Names('(* uses Ghost; *)'    ));
  Check('uses.string.ignored'       , Names('S := ''uses Ghost;'';'#13#10) = '', Names('S := ''uses Ghost;'';'));
  // Also written to DISCRIMINATE: a scanner matching 'uses' as a prefix/substring of a
  // token harvests 'Ghost' from the argument list behind the bogus keyword. The obvious
  // 'MyUses := 1;' form would have passed either way (':= 1' harvests nothing).
  Check('uses.prefixed.identifier.ignored', Names('procedure UsesFoo(A, Ghost: Integer);'#13#10) = '', Names('procedure UsesFoo(A, Ghost: Integer);'));
  Check('uses.suffixed.identifier.ignored', Names('MyUses(A, Ghost);'#13#10) = '', Names('MyUses(A, Ghost);'));
  // Written so it DISCRIMINATES: drop the '.'-guard and this harvests a phantom 'Ghost'
  // (the clause after the bogus keyword runs to the ';'). 'X.Uses := 1;' would have
  // passed either way, because ':= 1' has no leading identifier to harvest.
  Check('uses.qualified.member.ignored', Names('Call(A.Uses, Ghost);'#13#10         ) = ''       , Names('Call(A.Uses, Ghost);'         ));
  Check('uses.dpr.in.file.form'        , Names('uses Foo in ''Foo.pas'', Bar;'#13#10) = 'Foo,Bar', Names('uses Foo in ''Foo.pas'', Bar;'));
  Check(
    'uses.dedup.case.insensitive', Names('uses Foo;'#13#10'implementation'#13#10'uses FOO, Bar;'#13#10) = 'Foo,Bar', Names('uses Foo;'#13#10'implementation'#13#10'uses FOO, Bar;')
  );

  // LIMITATION (and Delphi's own rule): '{' comments do not nest, so the FIRST '}'
  // closes the comment and what follows it is real code.
  Check('uses.brace.comments.do.not.nest', Names('{ outer { inner } uses Ghost; }'#13#10) = 'Ghost', Names('{ outer { inner } uses Ghost; }'));

  // LIMITATION: no conditional compilation is evaluated -- a disabled arm still
  // contributes its units. For a candidate work list that over-reports on purpose.
  Check('uses.ifdef.arm.still.harvested', Names('{$IFDEF NEVER}'#13#10'uses Ghost;'#13#10'{$ENDIF}'#13#10) = 'Ghost', Names('{$IFDEF NEVER}'#13#10'uses Ghost;'#13#10'{$ENDIF}'));
end; // begin

{ The Unit Rules tab marks each used unit with the clause it was written in, so the
  scan has to carry a section. ScanUsesClauses is now a FLATTEN over the sectioned
  scan -- one scanner, two consumers -- so the last check here is a positive control
  on that refactor: it fails if the delegation changed order or contents. }
procedure TestScanUsesClausesSections;

  function Sections(const ASrc: string): string;
  var
    R  : TUsedUnitRef ;
    Acc: TArray<string>;
  begin
    Acc:= nil;
    for R in ScanUsesClausesSectioned(ASrc) do
      Acc:= Acc + [R.UnitName + '=' + R.Section];
    Result:= string.Join(',', Acc);
  end;

const
  SRC = 'unit U;'#13#10 + 'interface'#13#10 + 'uses Alpha, Beta;'#13#10 + 'implementation'#13#10 + 'uses Gamma;'#13#10 + 'end.'#13#10;
  BOTH = 'uses Foo;'#13#10 + 'implementation'#13#10 + 'uses FOO, Bar;'#13#10;
  QUAL = 'uses Alpha;'#13#10 + 'X := A.Implementation;'#13#10 + 'uses Beta;'#13#10;
  CMNT = 'uses Alpha;'#13#10 + '{ implementation }'#13#10 + 'uses Beta;'#13#10;
begin
  Check('uses.section.both.clauses', Sections(SRC) = 'Alpha=interface,Beta=interface,Gamma=implementation', Sections(SRC));

  { First occurrence wins, so a unit in BOTH clauses keeps 'interface'. Written to
    DISCRIMINATE: a scan that appended unconditionally would emit a SECOND row,
    'Foo=implementation', and the tab would show the same unit twice. }
  Check('uses.section.first.wins', Sections(BOTH) = 'Foo=interface,Bar=implementation', Sections(BOTH));

  { The latch is keyword-only. Both of these would flip the section on a scanner that
    matched the token without the '.'-guard / without SkipNonCode, and every unit
    after them would be mislabelled 'implementation'. }
  Check('uses.section.qualified.implementation.ignored', Sections(QUAL) = 'Alpha=interface,Beta=interface', Sections(QUAL));
  Check('uses.section.commented.implementation.ignored', Sections(CMNT) = 'Alpha=interface,Beta=interface', Sections(CMNT));

  // POSITIVE CONTROL on the refactor: the flat scan must answer exactly as before.
  Check('uses.flat.delegation.unchanged', string.Join(',', ScanUsesClauses(SRC)) = 'Alpha,Beta,Gamma', string.Join(',', ScanUsesClauses(SRC)));
end; // begin

{ ScanClassesDeclared shipped in 6cfaa158 with NO test and returned [] for EVERY
  input: the backtrack to the '=' started at the last letter of the keyword just
  read, never at the character before it. Measured 2026-09-17 on the real file
  (VARINSP.PAS, 'TVarInspDlg = class(TForm)') and on 'type TDlg = class(TForm) end;'
  alike -- both 0. The first case here is that minimal shape; the VARINSP case
  keeps the file's own tabs, and the enum + const declared BEFORE the class, so a
  scanner that is thrown by an earlier '=' is caught. }
procedure TestScanClassesDeclared;

  function Names(const ASrc: string): string;
  begin
    Result:= string.Join(',', ScanClassesDeclared(ASrc));
  end;

const
  MINIMAL = 'type'#13#10 + '  TDlg = class(TForm)'#13#10 + '  end;'#13#10;
  VARINSP = 'unit VARINSP;'#13#10 + 'interface'#13#10 + 'type'#13#10 + #9'TMachineState = (msON, msOFF, msNone);'#13#10 + 'const'#13#10
    + #9'MAXREADINGS = 8000;'#13#10 + 'type'#13#10 + #9'TRectangleAround = record'#13#10 + #9#9'Box: Integer;'#13#10 + #9'end;'#13#10 + 'type'#13#10
    + #9'TsgDXFImageAccess = class(TsgCADImage);'#13#10 + 'type'#13#10 + #9'TVarInspDlg = class(TForm)'#13#10 + #9#9'Timer1: TTimer;'#13#10 + #9'end;'#13#10
    + 'implementation'#13#10 + 'end.'#13#10;
  KINDS   = 'type'#13#10 + '  IFoo = interface'#13#10 + '  end;'#13#10 + '  TRec = record'#13#10 + '  end;'#13#10 + '  TGen<T> = class'#13#10 + '  end;'#13#10;
  GUARDED = 'type'#13#10 + '  TA = class'#13#10 + '  end;'#13#10 + 'var X: TObject;'#13#10 + 'begin X := Y.class; end;'#13#10;
begin
  Check('classes.minimal', Names(MINIMAL) = 'TDlg', Names(MINIMAL));
  Check('classes.varinsp.shape', Names(VARINSP) = 'TRectangleAround,TsgDXFImageAccess,TVarInspDlg', Names(VARINSP));
  Check('classes.kinds.and.generic.stripped', Names(KINDS) = 'IFoo,TRec,TGen', Names(KINDS));
  Check('classes.qualified.class.ignored', Names(GUARDED) = 'TA', Names(GUARDED));
  // POSITIVE CONTROL: an enum is not a class, and text with no type keyword yields [].
  Check('classes.none', Names('type TMode = (a, b);'#13#10) = '', Names('type TMode = (a, b);'#13#10));
end; // begin

{ Review fix (Important 1 + 2): a terminator character sitting inside a QUOTED literal
  inside a <...> or (...) container must not be mistaken for the container's real
  terminator. For <...> this used to pop the block stack early on a mid-list item's own
  bare 'end', silently dropping every property recorded after the list (criterion the
  reviewer traced: 'Y > Z' inside an item clears SkipTo, 'end' then pops the From-class
  block, 'GroupIndex' after the list is never seen). For (...) -- previously untested at
  all -- the same early clear instead lets a line INSIDE the still-open value be read as
  a real property. Both are fixed by StripQuoted: the terminator search runs over a copy
  of the line with quoted content removed. }
procedure TestScanDfmSkipRobustness;
const
  ANGLE_SRC = 'object btnA: TabcToggleBtn'#13#10 + '  Columns = <'#13#10 + '    item'#13#10 + '      Caption = ''Y > Z'''#13#10 + // '>' inside quotes must not close the list
  '    end'#13#10 + '    item'#13#10 + '      Caption = ''B'''#13#10 + '    end>'#13#10 + '  GroupIndex = 5'#13#10 + // must still be recorded
  'end'#13#10;

  PAREN_SRC = 'object btnA: TabcToggleBtn'#13#10 + '  Extra = ('#13#10 + '    ''A) B'''#13#10 + // ')' inside quotes must not close the value
  '    BogusInner = 1'#13#10 + // looks like an assignment; must NOT be recorded
  '    ''C'')'#13#10 + '  Hint = ''after'''#13#10 + // must still be recorded
  'end'#13#10;

  { Confirms the same-line case is unaffected by the fix: a value that opens AND
    closes its container on one line must not itself trip skip mode. }
  SAMELINE_SRC = 'object btnA: TabcToggleBtn'#13#10 + '  Columns = <>'#13#10 + '  Blob = {}'#13#10 + '  Hint = ''x'''#13#10 + 'end'#13#10;

  function Has(const A: TArray<string>; const S: string): Boolean;
  var
    x: string;
  begin
    for x in A do
      if SameText(x, S) then
        Exit(True);
    Result:= False;
  end;

var
  U: TArray<string>;
begin
  U:= ScanDfmText(ANGLE_SRC, 'TabcToggleBtn');
  Check('usage.dfm.skip.angle.quote-defeat', Has(U, 'GroupIndex'), 'a > inside a quoted item value must not close the <...> list early');
  Check('usage.dfm.skip.angle.inner-not-recorded', not Has(U, 'Caption'), 'assignments inside <...> items are never recorded');

  U:= ScanDfmText(PAREN_SRC, 'TabcToggleBtn');
  Check('usage.dfm.skip.paren.quote-defeat', not Has(U, 'BogusInner'), 'a ) inside a quoted list value must not close the (...) value early');
  Check('usage.dfm.skip.paren.after-recorded', Has(U, 'Hint'), 'the immediate-level property after the list still gets recorded');

  U:= ScanDfmText(SAMELINE_SRC, 'TabcToggleBtn');
  Check('usage.dfm.skip.sameline.angle-empty', Has(U, 'Blob'), 'Columns = <> must not itself enter skip mode');
  Check('usage.dfm.skip.sameline.brace-empty', Has(U, 'Hint'), 'Blob = {} must not itself enter skip mode'   );
end; // begin

{ Review fix (Important 3): ScanPasText was reworked from an O(candidates x textlength)
  per-candidate scan into a single O(textlength) harvest of every '.Identifier' token
  followed by an O(candidates) membership filter. This pins the boundary case that
  inversion is most likely to get wrong: a '.' as the very last character of the text
  (nothing follows it to harvest) must not raise or hang, and an empty candidate list
  or empty text must still return an empty result. }
procedure TestScanPasEndOfTextSafety;
begin
  Check('usage.pas.eot.trailingdot', Length(ScanPasText('x.', ['x'])) = 0, 'a trailing dot with nothing after it harvests nothing');
  Check('usage.pas.eot.emptytext', Length(ScanPasText('', ['Caption'])) = 0, 'empty text yields an empty result');
  Check('usage.pas.eot.emptycandidates', Length(ScanPasText('a.Caption := 1;', [])) = 0, 'no candidates yields an empty result');
  Check(
    'usage.pas.eot.dotatend.stillfindsearlier', Contains(ScanPasText('a.Caption := 1; b.', ['Caption']), 'Caption'),
    'a trailing dot must not stop an earlier real match from being found');
end;

{ Go to definition: the PURE parse behind `query --name <T> --json`.

  Every fixture below is VERBATIM stdout of the shipped exe against
  C:\Projects\.drag-lint\library-Win64-D13.sqlite, captured 2026-07-30. Three facts
  about that contract are load-bearing, and each has its own case, because each
  fails SILENTLY -- a wrong reading yields "not found", or worse a confident jump
  to the wrong file:
    * the payload is a BARE top-level array. There is no "results" envelope object
      wrapped around it.
    * the line field is "start_line". There is no "line".
    * --name is a SUBSTRING match. `--name TNotifyEvent` returns local variables
      called ANotifyEvent and nothing named TNotifyEvent at all; `--name TThread`
      returns an unrelated FIELD called TThread before System.Classes.TThread.
      Taking "the first hit" therefore navigates to the wrong symbol, which is why
      the parser filters on an exact name and ranks type-like kinds first. }
procedure TestQueryLocationParse;
const { `query --name TAlignment` -- three exact-name rows, two of them enums. The
    wanted answer is the first TYPE-LIKE row: System.Classes.pas:176. }
  QJ_ALIGNMENT = '['#13#10 + '  {'#13#10 + '    "id": 1308682,'#13#10 + '    "kind": "enum",'#13#10 + '    "name": "TAlignment",'#13#10 +
  '    "qualified_name": "System.Classes.TAlignment",'#13#10 + '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 +
  '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4644,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\source\\rtl\\common\\System.Classes.pas",'#13#10 + '    "start_line": 176,'#13#10 +
  '    "start_col": 3,'#13#10 + '    "end_line": 176,'#13#10 + '    "end_col": 58,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  },'#13#10 +
  '  {'#13#10 + '    "id": 661597,'#13#10 + '    "kind": "record",'#13#10 + '    "name": "TAlignment",'#13#10 +
  '    "qualified_name": "dxRichEdit.Dialogs.TableStyle.TdxRichEditTableStyleDialogForm.TAlignment",'#13#10 + '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 +
  '    "section": "interface",'#13#10 + '    "usable_from_other_units": true,'#13#10 + '    "file_id": 2715,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\DevExpress\\VCL\\ExpressRichEdit Control\\Sources\\dxRichEdit.Dialogs.TableStyle.pas",'#13#10 + '    "start_line": 245,'#13#10 +
  '    "start_col": 7,'#13#10 + '    "end_line": 249,'#13#10 + '    "end_col": 11,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  },'#13#10 +
  '  {'#13#10 + '    "id": 795949,'#13#10 + '    "kind": "enum",'#13#10 + '    "name": "TAlignment",'#13#10 +
  '    "qualified_name": "dxSplashForms.TdxSplashFormBase.TAlignment",'#13#10 + '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 +
  '    "usable_from_other_units": true,'#13#10 + '    "file_id": 3238,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\DevExpress\\VCL\\ExpressSplashForms\\Sources\\dxSplashForms.pas",'#13#10 + '    "start_line": 131,'#13#10 + '    "start_col": 5,'#13#10 +
  '    "end_line": 131,'#13#10 + '    "end_col": 38,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  }'#13#10 + ']'#13#10;

  { `query --name TThread` -- the exe returns an unrelated FIELD named TThread
    BEFORE System.Classes.TThread. "First hit" would open EAppMultiThreaded.pas:67. }
  QJ_THREAD = '['#13#10 + '  {'#13#10 + '    "id": 2119103,'#13#10 + '    "kind": "field",'#13#10 + '    "name": "TThread",'#13#10 +
  '    "qualified_name": "EAppMultiThreaded.THookedThread.TThread",'#13#10 + '    "signature": "TClass",'#13#10 + '    "modifiers": "public",'#13#10 +
  '    "section": "implementation",'#13#10 + '    "usable_from_other_units": false,'#13#10 + '    "file_id": 6707,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Neos Eureka S.r.l\\EurekaLog 7\\Source\\EAppMultiThreaded.pas",'#13#10 + '    "start_line": 67,'#13#10 + '    "start_col": 5,'#13#10 +
  '    "end_line": 67,'#13#10 + '    "end_col": 21,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  },'#13#10 + '  {'#13#10 +
  '    "id": 1310582,'#13#10 + '    "kind": "class",'#13#10 + '    "name": "TThread",'#13#10 + '    "qualified_name": "System.Classes.TThread",'#13#10 +
  '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 + '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4644,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\source\\rtl\\common\\System.Classes.pas",'#13#10 + '    "start_line": 1822,'#13#10 +
  '    "start_col": 3,'#13#10 + '    "end_line": 2021,'#13#10 + '    "end_col": 7,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  }'#13#10 +
  ']'#13#10;

  { `query --name TNotifyEvent` -- first two of ten rows. NOT ONE of them is named
    TNotifyEvent: the type is a method pointer and the index does not carry it, so
    every hit is the substring ANotifyEvent. This must resolve to nothing. }
  QJ_NOTIFYEVENT_SUBSTRINGONLY = '['#13#10 + '  {'#13#10 + '    "id": 965744,'#13#10 + '    "kind": "local_var",'#13#10 + '    "name": "ANotifyEvent",'#13#10 +
  '    "qualified_name": "Abcapp.TabcApplicationEvents.AppOnActivate.ANotifyEvent",'#13#10 + '    "signature": "TNotifyEvent",'#13#10 + '    "modifiers": "",'#13#10 +
  '    "section": "implementation",'#13#10 + '    "usable_from_other_units": false,'#13#10 + '    "file_id": 4051,'#13#10 +
  '    "file": "C:\\Projects\\ABC5\\ABC5\\Source\\Abcapp.pas",'#13#10 + '    "start_line": 322,'#13#10 + '    "start_col": 3,'#13#10 + '    "end_line": 322,'#13#10 +
  '    "end_col": 15,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  },'#13#10 + '  {'#13#10 + '    "id": 965746,'#13#10 +
  '    "kind": "local_var",'#13#10 + '    "name": "ANotifyEvent",'#13#10 + '    "qualified_name": "Abcapp.TabcApplicationEvents.AppOnDeactivate.ANotifyEvent",'#13#10 +
  '    "signature": "TNotifyEvent",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "implementation",'#13#10 + '    "usable_from_other_units": false,'#13#10 +
  '    "file_id": 4051,'#13#10 + '    "file": "C:\\Projects\\ABC5\\ABC5\\Source\\Abcapp.pas",'#13#10 + '    "start_line": 335,'#13#10 + '    "start_col": 3,'#13#10 +
  '    "end_line": 335,'#13#10 + '    "end_col": 15,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  }'#13#10 + ']'#13#10;

  { `query --name TabcButtonStyle` -- one enum row, the ABC5 type the editor's
    grid actually shows as `Style : TabcButtonStyle`. }
  QJ_ABCBUTTONSTYLE = '['#13#10 + '  {'#13#10 + '    "id": 967081,'#13#10 + '    "kind": "enum",'#13#10 + '    "name": "TabcButtonStyle",'#13#10 +
  '    "qualified_name": "Abcbtn.TabcButtonStyle",'#13#10 + '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 +
  '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4055,'#13#10 + '    "file": "C:\\Projects\\ABC5\\ABC5\\Source\\Abcbtn.pas",'#13#10 +
  '    "start_line": 33,'#13#10 + '    "start_col": 3,'#13#10 + '    "end_line": 39,'#13#10 + '    "end_col": 71,'#13#10 + '    "impl_start_line": 0,'#13#10 +
  '    "impl_end_line": 0'#13#10 + '  }'#13#10 + ']'#13#10;

  { The two REAL rows `query --name TFontPitch` returns -- the enum in
    System.UITypes and the Vcl.Graphics ALIAS pointing at it -- written here with the
    alias FIRST. The engine happens to emit the enum first today, but that order is
    an artefact of indexing order, not a contract, and only the enum row can yield
    members. So the ranking, not the order, must decide. }
  QJ_FONTPITCH_ALIAS_FIRST = '['#13#10 + '  {'#13#10 + '    "id": 1269016,'#13#10 + '    "kind": "type",'#13#10 + '    "name": "TFontPitch",'#13#10 +
  '    "qualified_name": "Vcl.Graphics.TFontPitch",'#13#10 + '    "signature": "System.UITypes.TFontPitch",'#13#10 + '    "modifiers": "",'#13#10 +
  '    "section": "interface",'#13#10 + '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4558,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\SOURCE\\VCL\\Vcl.Graphics.pas",'#13#10 + '    "start_line": 390,'#13#10 + '    "start_col": 3,'#13#10 +
  '    "end_line": 390,'#13#10 + '    "end_col": 42,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  },'#13#10 + '  {'#13#10 +
  '    "id": 1348320,'#13#10 + '    "kind": "enum",'#13#10 + '    "name": "TFontPitch",'#13#10 + '    "qualified_name": "System.UITypes.TFontPitch",'#13#10 +
  '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 + '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4705,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\source\\rtl\\common\\System.UITypes.pas",'#13#10 + '    "start_line": 74,'#13#10 + '    "start_col": 3,'#13#10 +
  '    "end_line": 74,'#13#10 + '    "end_col": 49,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  }'#13#10 + ']'#13#10;

  { Real zero-hit stdout. The process ALSO exits 1 -- "no hits", not a failure. }
  QJ_NOHITS = '['#13#10 + ']'#13#10;
  { RunCapture merges the child's stderr into stdout, and the exe writes this
    note to stderr on every call. The parser must survive it. }
  PREAMBLE = '(loaded defaults from C:\Projects\.drag-lint.json)'#13#10;

  { The real System.Classes.TAlignment row with its "start_line" field DELETED.
    The exe has never been observed to emit a row without one, so this is not a
    captured shape -- it exists to pin the DEFENSIVE branch the DocInsight on
    ParseQueryLocation promises: a chosen row with no usable line still resolves,
    to line 1 of the right file, never to line 0. }
  QJ_ALIGNMENT_NO_START_LINE = '['#13#10 + '  {'#13#10 + '    "id": 1308682,'#13#10 + '    "kind": "enum",'#13#10 + '    "name": "TAlignment",'#13#10 +
  '    "qualified_name": "System.Classes.TAlignment",'#13#10 + '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 +
  '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4644,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\source\\rtl\\common\\System.Classes.pas",'#13#10 + '    "start_col": 3,'#13#10 + '    "end_line": 176,'#13#10 +
  '    "end_col": 58,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  }'#13#10 + ']'#13#10;
var
  f  : string ;
  Ln : Integer;
  Amb: Integer;
begin
  Check('queryloc.parses.bare.toplevel.array', ParseQueryLocation(QJ_ALIGNMENT, 'TAlignment', f, Ln, Amb) and SameText(ExtractFileName(f), 'System.Classes.pas'), f);
  Check('queryloc.reads.start_line.not.line', ParseQueryLocation(QJ_ALIGNMENT, 'TAlignment', f, Ln, Amb) and (Ln = 176), 'expected 176, got ' + IntToStr(Ln));
  Check(
    'queryloc.prefers.type.over.field', ParseQueryLocation(QJ_THREAD, 'TThread', f, Ln, Amb) and SameText(ExtractFileName(f), 'System.Classes.pas') and (Ln = 1822),
    'first hit is an unrelated field; got ' + f + ':' + IntToStr(Ln));
  Check(
    'queryloc.prefers.concrete.over.alias',
    ParseQueryLocation(QJ_FONTPITCH_ALIAS_FIRST, 'TFontPitch', f, Ln, Amb) and SameText(ExtractFileName(f), 'System.UITypes.pas') and (Ln = 74),
    'the enum, not the Vcl.Graphics alias to it; got ' + f + ':' + IntToStr(Ln));

  { Ranking settles KIND, never a tie WITHIN a kind tier -- and ties are ordinary.
    All three TAlignment rows are tier 0 (two enums and a record), all are
    section=interface with usable_from_other_units=true, so nothing on the rows can
    separate them; System.Classes wins only because it was indexed first. The count
    is what lets the caller say so instead of presenting a coin-flip as the answer. }
  Check('queryloc.reports.tied.candidates', ParseQueryLocation(QJ_ALIGNMENT, 'TAlignment', f, Ln, Amb) and (Amb = 3), 'three tier-0 rows named TAlignment; got ' + IntToStr(Amb));
  Check(
    'queryloc.unambiguous.reports.one', ParseQueryLocation(QJ_THREAD, 'TThread', f, Ln, Amb) and (Amb = 1),
    'only the class is tier 0, so the answer was forced; got ' + IntToStr(Amb));
  Check(
    'queryloc.missing.start_line.clamps.to.one',
    ParseQueryLocation(QJ_ALIGNMENT_NO_START_LINE, 'TAlignment', f, Ln, Amb) and SameText(ExtractFileName(f), 'System.Classes.pas') and (Ln = 1),
    'the wire contract treats a missing line as 1, never 0; got ' + IntToStr(Ln));

  Check(
    'queryloc.substring.only.hits.fail', not ParseQueryLocation(QJ_NOTIFYEVENT_SUBSTRINGONLY, 'TNotifyEvent', f, Ln, Amb) and (Amb = 0),
    'ANotifyEvent is a substring hit, not TNotifyEvent');
  Check('queryloc.accepts.qualified.name', ParseQueryLocation(QJ_ABCBUTTONSTYLE, 'Abcbtn.TabcButtonStyle', f, Ln, Amb) and (Ln = 33), IntToStr(Ln));
  Check(
    'queryloc.tolerates.stderr.preamble', ParseQueryLocation(PREAMBLE + QJ_ABCBUTTONSTYLE, 'TabcButtonStyle', f, Ln, Amb) and (Ln = 33),
    'the loaded-defaults note must not break the parse');
  Check('queryloc.empty.array.fails', not ParseQueryLocation(QJ_NOHITS , 'TAlignment', f, Ln, Amb), 'zero hits must not report success');
  Check('queryloc.garbage.fails'    , not ParseQueryLocation('not json', 'TAlignment', f, Ln, Amb), 'garbage must not report success'  );
end; // begin

{ VCL-PREFERRED TIE-BREAK: which of several EQUALLY-RANKED declarations wins.

  TypeKindTier settles concrete-vs-alias and nothing else, so a bare `TEdit` still
  arrived at two class rows and took whichever the engine happened to list first --
  FMX.Edit.TEdit. This is a VCL tool: an FMX property tree for a VCL form is a wrong
  answer, not a taste. Measured against library-Win64.sqlite on 2026-08-02, 298 names
  resolved FMX-first, TEdit / TButton / TLabel / TForm / TPanel among them.

  The tie-break is a strict ORDER, applied ONLY among rows already tied at the winning
  kind tier, first difference wins, and an exhausted order keeps the first row:
    1. not FireMonkey, before FMX.*
    2. top-level, before a type nested inside another type
    3. System.* then Vcl.* then everything else
  One fixture per step below, so no step can be dropped without a FAIL.

  Fixtures are REAL `drag-lint query --name ... --json` output captured from
  C:\Projects\.drag-lint\library-Win64-D13.sqlite on 2026-08-02, reduced to the exact-name
  rows (SelectQuerySymbol drops the substring rows before ranking, so they change
  nothing here). Two are re-ordered, which is stated on the fixture: engine row order
  is not contractual, and a rule that only works in one listing order is not a rule. }
procedure TestQuerySymbolTieBreak;
const
  QJ_TEDIT = '['#13#10 + '  {'#13#10 + '    "id": 1931967,'#13#10 + '    "kind": "class",'#13#10 + '    "name": "TEdit",'#13#10 +
  '    "qualified_name": "FMX.Edit.TEdit",'#13#10 + '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 +
  '    "usable_from_other_units": true,'#13#10 + '    "file_id": 5755,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\source\\fmx\\FMX.Edit.pas",'#13#10 + '    "start_line": 650,'#13#10 + '    "start_col": 3,'#13#10 +
  '    "end_line": 743,'#13#10 + '    "end_col": 7,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  },'#13#10 + '  {'#13#10 +
  '    "id": 1286269,'#13#10 + '    "kind": "class",'#13#10 + '    "name": "TEdit",'#13#10 + '    "qualified_name": "Vcl.StdCtrls.TEdit",'#13#10 + '    "signature": "",'#13#10 +
  '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 + '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4597,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\SOURCE\\VCL\\Vcl.StdCtrls.pas",'#13#10 + '    "start_line": 368,'#13#10 + '    "start_col": 3,'#13#10 +
  '    "end_line": 443,'#13#10 + '    "end_col": 7,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  }'#13#10 + ']'#13#10;

  QJ_TCOLOR = '['#13#10 + '  {'#13#10 + '    "id": 176146,'#13#10 + '    "kind": "type",'#13#10 + '    "name": "TColor",'#13#10 +
  '    "qualified_name": "Spring.Logging.TColor",'#13#10 + '    "signature": "Graphics.TColor",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 +
  '    "usable_from_other_units": true,'#13#10 + '    "file_id": 1045,'#13#10 + '    "file": "C:\\Projects\\spring4d\\Source\\Base\\Logging\\Spring.Logging.pas",'#13#10 +
  '    "start_line": 50,'#13#10 + '    "start_col": 3,'#13#10 + '    "end_line": 50,'#13#10 + '    "end_col": 28,'#13#10 + '    "impl_start_line": 0,'#13#10 +
  '    "impl_end_line": 0'#13#10 + '  },'#13#10 + '  {'#13#10 + '    "id": 1268754,'#13#10 + '    "kind": "type",'#13#10 + '    "name": "TColor",'#13#10 +
  '    "qualified_name": "Vcl.Graphics.TColor",'#13#10 + '    "signature": "System.UITypes.TColor",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 +
  '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4558,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\SOURCE\\VCL\\Vcl.Graphics.pas",'#13#10 + '    "start_line": 37,'#13#10 + '    "start_col": 3,'#13#10 +
  '    "end_line": 37,'#13#10 + '    "end_col": 34,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  }'#13#10 + ']'#13#10;

  QJ_TGLYPH = '['#13#10 + '  {'#13#10 + '    "id": 1945956,'#13#10 + '    "kind": "class",'#13#10 + '    "name": "TGlyph",'#13#10 +
  '    "qualified_name": "FMX.ImgList.TGlyph",'#13#10 + '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 +
  '    "usable_from_other_units": true,'#13#10 + '    "file_id": 5788,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\source\\fmx\\FMX.ImgList.pas",'#13#10 + '    "start_line": 435,'#13#10 + '    "start_col": 3,'#13#10 +
  '    "end_line": 532,'#13#10 + '    "end_col": 7,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  },'#13#10 + '  {'#13#10 +
  '    "id": 1262675,'#13#10 + '    "kind": "class",'#13#10 + '    "name": "TGlyph",'#13#10 + '    "qualified_name": "Vcl.ExtCtrls.TEditButton.TGlyph",'#13#10 +
  '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 + '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4553,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\SOURCE\\VCL\\Vcl.ExtCtrls.pas",'#13#10 + '    "start_line": 1544,'#13#10 + '    "start_col": 7,'#13#10 +
  '    "end_line": 1555,'#13#10 + '    "end_col": 11,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  }'#13#10 + ']'#13#10;

  QJ_TMENUBARITEM = '['#13#10 + '  {'#13#10 + '    "id": 1267121,'#13#10 + '    "kind": "record",'#13#10 + '    "name": "TMenuBarItem",'#13#10 +
  '    "qualified_name": "Vcl.Forms.TFormStyleHook.TMainMenuBarStyleHook.TMenuBarItem",'#13#10 + '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 +
  '    "section": "interface",'#13#10 + '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4556,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\SOURCE\\VCL\\Vcl.Forms.pas",'#13#10 + '    "start_line": 2173,'#13#10 + '    "start_col": 7,'#13#10 +
  '    "end_line": 2178,'#13#10 + '    "end_col": 11,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  },'#13#10 + '  {'#13#10 +
  '    "id": 1662704,'#13#10 + '    "kind": "class",'#13#10 + '    "name": "TMenuBarItem",'#13#10 +
  '    "qualified_name": "Winapi.Microsoft.UI.Xaml.ControlsRT.TMenuBarItem",'#13#10 + '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 +
  '    "section": "interface",'#13#10 + '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4946,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\source\\rtl\\win\\winrt\\Winapi.Microsoft.UI.Xaml.ControlsRT.pas",'#13#10 + '    "start_line": 25327,'#13#10 +
  '    "start_col": 3,'#13#10 + '    "end_line": 25338,'#13#10 + '    "end_col": 6,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  },'#13#10 +
  '  {'#13#10 + '    "id": 1723961,'#13#10 + '    "kind": "class",'#13#10 + '    "name": "TMenuBarItem",'#13#10 +
  '    "qualified_name": "Winapi.UI.Xaml.ControlsRT.TMenuBarItem",'#13#10 + '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 +
  '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4976,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\source\\rtl\\win\\winrt\\Winapi.UI.Xaml.ControlsRT.pas",'#13#10 + '    "start_line": 28377,'#13#10 +
  '    "start_col": 3,'#13#10 + '    "end_line": 28388,'#13#10 + '    "end_col": 6,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  }'#13#10 +
  ']'#13#10;

  QJ_EOLEERROR_VCL_FIRST = '['#13#10 + '  {'#13#10 + '    "id": 1279619,'#13#10 + '    "kind": "class",'#13#10 + '    "name": "EOleError",'#13#10 +
  '    "qualified_name": "Vcl.OleAuto.EOleError",'#13#10 + '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 +
  '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4577,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\SOURCE\\VCL\\Vcl.OleAuto.pas",'#13#10 + '    "start_line": 180,'#13#10 + '    "start_col": 3,'#13#10 +
  '    "end_line": 180,'#13#10 + '    "end_col": 32,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  },'#13#10 + '  {'#13#10 +
  '    "id": 1350850,'#13#10 + '    "kind": "class",'#13#10 + '    "name": "EOleError",'#13#10 + '    "qualified_name": "System.Win.ComObj.EOleError",'#13#10 +
  '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 + '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4712,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\source\\rtl\\common\\System.Win.ComObj.pas",'#13#10 + '    "start_line": 405,'#13#10 +
  '    "start_col": 3,'#13#10 + '    "end_line": 405,'#13#10 + '    "end_col": 32,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  }'#13#10 +
  ']'#13#10;

  QJ_TDRAGTARGET = '['#13#10 + '  {'#13#10 + '    "id": 1750749,'#13#10 + '    "kind": "class",'#13#10 + '    "name": "TDragTarget",'#13#10 +
  '    "qualified_name": "DesignIntf.TDragTarget",'#13#10 + '    "signature": "",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 +
  '    "usable_from_other_units": true,'#13#10 + '    "file_id": 4995,'#13#10 +
  '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\source\\ToolsAPI\\DesignIntf.pas",'#13#10 + '    "start_line": 1310,'#13#10 + '    "start_col": 3,'#13#10 +
  '    "end_line": 1319,'#13#10 + '    "end_col": 7,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  },'#13#10 + '  {'#13#10 +
  '    "id": 1253915,'#13#10 + '    "kind": "type",'#13#10 + '    "name": "TDragTarget",'#13#10 + '    "qualified_name": "Vcl.Controls.TDragTarget",'#13#10 +
  '    "signature": "Pointer",'#13#10 + '    "modifiers": "",'#13#10 + '    "section": "interface",'#13#10 + '    "usable_from_other_units": true,'#13#10 +
  '    "file_id": 4545,'#13#10 + '    "file": "C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\SOURCE\\VCL\\Vcl.Controls.pas",'#13#10 + '    "start_line": 869,'#13#10 +
  '    "start_col": 5,'#13#10 + '    "end_line": 869,'#13#10 + '    "end_col": 27,'#13#10 + '    "impl_start_line": 0,'#13#10 + '    "impl_end_line": 0'#13#10 + '  }'#13#10 +
  ']'#13#10;

var
  Sym: TQuerySymbol;
  Amb: Integer     ;
begin
  { Step 1. Both rows are tier-0 classes; FMX is listed FIRST by the real engine. }
  Check(
    'tiebreak.vcl.beats.fmx', SelectQuerySymbol(ParseQuerySymbols(QJ_TEDIT), 'TEdit', Sym, Amb) and SameText(Sym.QualifiedName, 'Vcl.StdCtrls.TEdit'),
    'a VCL tool must not answer TEdit with FireMonkey; got ' + Sym.QualifiedName);
  { The tie-break picks a side; it does NOT make the ambiguity go away. The count is
    still what the editor shows the user, unchanged from before this rule existed. }
  Check(
    'tiebreak.still.reports.the.tie', SelectQuerySymbol(ParseQuerySymbols(QJ_TEDIT), 'TEdit', Sym, Amb) and (Amb = 2),
    'two class rows are still two class rows; got ' + IntToStr(Amb));
  { And asking for FMX BY NAME still gets FMX -- the preference is for the BARE name
    only, never a veto on what the caller explicitly requested. }
  Check(
    'tiebreak.qualified.request.wins', SelectQuerySymbol(ParseQuerySymbols(QJ_TEDIT), 'FMX.Edit.TEdit', Sym, Amb) and SameText(Sym.QualifiedName, 'FMX.Edit.TEdit') and (Amb = 1),
    'an explicit qualified request is not a tie; got ' + Sym.QualifiedName);

  { Step 3, third-party arm. The plan's own case: TColor came back Spring.Logging. }
  Check(
    'tiebreak.vcl.beats.thirdparty', SelectQuerySymbol(ParseQuerySymbols(QJ_TCOLOR), 'TColor', Sym, Amb) and SameText(Sym.QualifiedName, 'Vcl.Graphics.TColor') and (Amb = 2),
    'TColor in a VCL form is Vcl.Graphics.TColor; got ' + Sym.QualifiedName);

  { Step 1 ABOVE step 2: FMX loses even to a type nested inside a VCL class. Both
    answers are poor, but only one of them is reachable from a VCL form at all. }
  Check(
    'tiebreak.fmx.loses.even.to.a.nested.decl',
    SelectQuerySymbol(ParseQuerySymbols(QJ_TGLYPH), 'TGlyph', Sym, Amb) and SameText(Sym.QualifiedName, 'Vcl.ExtCtrls.TEditButton.TGlyph'),
    'FMX ranks last, below a nested non-FMX row; got ' + Sym.QualifiedName);

  { Step 2 ABOVE step 3: a top-level Winapi class beats a record nested in a VCL
    style hook. Ordering the library preference FIRST instead would pick the nested
    Vcl row here -- measured on the real index, that ordering promotes a nested type
    over a top-level one for 10 names, which is the only way this change was measured
    to make any answer worse. Hence nesting outranks the library preference. }
  Check(
    'tiebreak.toplevel.beats.nested.vcl',
    SelectQuerySymbol(ParseQuerySymbols(QJ_TMENUBARITEM), 'TMenuBarItem', Sym, Amb) and SameText(Sym.QualifiedName, 'Winapi.Microsoft.UI.Xaml.ControlsRT.TMenuBarItem'),
    'a nested type is rarely what a bare name means; got ' + Sym.QualifiedName);

  { Step 3, RTL arm. Vcl.OleAuto.EOleError is a re-export of the System.Win.ComObj
    class; both rows are section=interface with usable_from_other_units=true, so no
    row attribute separates them. Measured: in ALL 35 names where a System.* and a
    Vcl.* declaration tie at the same kind tier, the Vcl row is the re-export or a
    unit-local copy -- so System.* outranks Vcl.*. Vcl.* is listed FIRST here. }
  Check(
    'tiebreak.system.beats.vcl.reexport',
    SelectQuerySymbol(ParseQuerySymbols(QJ_EOLEERROR_VCL_FIRST), 'EOleError', Sym, Amb) and SameText(Sym.QualifiedName, 'System.Win.ComObj.EOleError'),
    'the RTL declares it; Vcl.OleAuto re-exports it; got ' + Sym.QualifiedName);

  { The tie-break is INSIDE a tier and can never reach across one. Vcl.Controls
    declares TDragTarget as an alias (kind=type, tier 1) while DesignIntf declares the
    class (tier 0), so the class wins although the library preference points the other
    way. Without this, "prefer Vcl" would start beating "a real declaration outranks
    an alias to it" -- and only the concrete row can yield enum members. }
  Check(
    'tiebreak.kind.tier.still.outranks.it',
    SelectQuerySymbol(ParseQuerySymbols(QJ_TDRAGTARGET), 'TDragTarget', Sym, Amb) and SameText(Sym.QualifiedName, 'DesignIntf.TDragTarget') and (Amb = 1),
    'tiering comes first and is untouched; got ' + Sym.QualifiedName);
end; // begin

{ Enum members: the PURE parse of an enum's DECLARATION SOURCE.

  There is no members list in the index and no children query -- an enum row
  carries only kind='enum' plus file + start_line..end_line, and `surface --qname`
  refuses a non-class. So the members come from the declaration text itself, and
  this is the function that reads it. Fixtures are the real source lines the index
  points at. }
procedure TestEnumMembersParse;
const { System.Classes.pas:176 -- the ordinary one-line case. }
  ED_SIMPLE = '  TAlignment = (taLeftJustify, taRightJustify, taCenter);'#13#10;
  { Abcbtn.pas:33-39 -- 19 members over seven lines. }
  ED_MULTILINE = '  TabcButtonStyle = (absAutoDetect, absNew, absWin31, absThin, absThinBlack,'#13#10 + '                     absThinGray,'#13#10 +
  '                     absThinHighlight, absMidHighlight, absThickHighlight,'#13#10 + '                     absFramed, absFramedBlack, absFramedRaised,'#13#10 +
  '                     absFramedHighlight, absFramedBlackHighlight,'#13#10 + '                     absRecessed, absRecessedBlack, absRecessedRaised,'#13#10 +
  '                     absRecessedHighlight, absRecessedBlackHighlight);'#13#10;
  { CSIdWinsock2.pas:2639-2648 -- the hard real case, all in one declaration:
    explicit "= N" values, compiler directives, a // comment, and the SAME member
    appearing in both arms of the $IFDEF. }
  ED_CONDITIONAL = '  _RIO_NOTIFICATION_COMPLETION_TYPE = ('#13#10 + '    {$IFDEF HAS_ENUM_ELEMENT_VALUES}'#13#10 + '    RIO_EVENT_COMPLETION      = 1,'#13#10 +
  '    RIO_IOCP_COMPLETION       = 2'#13#10 + '    {$ELSE}'#13#10 + '    rnctUnused,   // do not use'#13#10 + '    RIO_EVENT_COMPLETION,'#13#10 + '    RIO_IOCP_COMPLETION'#13#10 +
  '    {$ENDIF}'#13#10 + '  );'#13#10;
  { Abcbtn.pas:68 -- a class. It has '=' and '(' too, so a naive scan would
    happily report TButton as a "member". }
  ED_CLASS = '  TabcPicBtn = class(TButton)'#13#10;
var
  M: TArray<string>;
begin
  { Every case re-parses. Asserting against whatever M was left holding by the
    PREVIOUS Check couples the cases together and, worse, makes the negative ones
    ("no directive is a member") pass for free whenever M happens to be empty. }
  Check('enum.members.simple.count', ParseEnumMembers(ED_SIMPLE, M) and (Length(M) = 3), IntToStr(Length(M)));
  Check('enum.members.simple.order', ParseEnumMembers(ED_SIMPLE, M) and (Length(M) = 3) and (M[0] = 'taLeftJustify') and (M[2] = 'taCenter'), 'declaration order must be preserved');
  Check('enum.members.multiline.count', ParseEnumMembers(ED_MULTILINE, M) and (Length(M) = 19), IntToStr(Length(M)));
  Check(
    'enum.members.multiline.ends', ParseEnumMembers(ED_MULTILINE, M) and (Length(M) = 19) and (M[0] = 'absAutoDetect') and (M[18] = 'absRecessedBlackHighlight'),
    'first/last member');
  Check(
    'enum.members.strips.explicit.values', ParseEnumMembers(ED_CONDITIONAL, M) and Contains(M, 'RIO_EVENT_COMPLETION') and not Contains(M, '1'), 'a "= 1" is a value, not a member'
  );
  { The non-empty guard is the point: without it this passes for free on an empty M. }
  Check(
    'enum.members.skips.directives.and.comments',
    ParseEnumMembers(ED_CONDITIONAL, M) and (Length(M) > 0) and not Contains(M, 'IFDEF') and not Contains(M, 'ELSE') and not Contains(M, 'do'),
    'compiler directives and // comments are not members');
  Check(
    'enum.members.dedupes.ifdef.arms', ParseEnumMembers(ED_CONDITIONAL, M) and (CountOf(M, 'RIO_EVENT_COMPLETION') = 1) and Contains(M, 'rnctUnused'),
    'both arms contribute, but a member named in both is listed once');
  Check('enum.nonenum.yields.none'   , not ParseEnumMembers(ED_CLASS, M) and (Length(M) = 0), 'a class has no enum members');
  Check('enum.empty.text.yields.none', not ParseEnumMembers(''      , M) and (Length(M) = 0), 'empty text has no members'  );
end; // procedure

{ End-to-end against the REAL exe and the REAL library index: the two adapter
  verbs the context menu calls. The parse cases above pin the shapes; this pins
  that the arguments, exit codes and source-range read are right too. }
procedure TestGoToDefinitionLive;
var
  Exe    : string        ;
  f      : string        ;
  Err    : string        ;
  Ln     : Integer       ;
  Adapter: TEngineAdapter;
  M      : TArray<string>;
begin
  Exe:= ResolveExe;
  if (Exe = '') or not TFile.Exists(LibWin64) then
  begin
    Skip('gotodef.live', 'drag-lint.exe or library-Win64 index not found');
    Exit;
  end;
  Adapter:= TEngineAdapter.Create(Exe, [LibWin64]);
  try
    Check(
      'gotodef.live.resolves.enum', Adapter.ResolveTypeLocation('TAlignment', f, Ln, Err) and SameText(ExtractFileName(f), 'System.Classes.pas') and (Ln = 176),
      f + ':' + IntToStr(Ln) + ' ' + Err);
    { Exit code 1 means "no hits", not "the engine broke" -- either way the caller
      must be told, never left with a stale or blank location. }
    Check('gotodef.live.unindexed.reports.reason', not Adapter.ResolveTypeLocation('TZzzNotARealTypeXyz', f, Ln, Err) and (Err <> ''), 'an unindexed type must fail WITH a reason');
    if Adapter.ResolveTypeLocation('TAlignment', f, Ln, Err) and TFile.Exists(f) then
      Check('gotodef.live.enum.members', Adapter.EnumMembersOf('TAlignment', M, Err) and (Length(M) = 3) and SameText(M[0], 'taLeftJustify'), Err + ' n=' + IntToStr(Length(M)))
    else
      Skip('gotodef.live.enum.members', 'RTL source not on disk');
    { Err too, not just the False: a silent failure would otherwise pass here, and
      the status bar has nothing to show the user when Err is empty. }
    Check(
      'gotodef.live.class.has.no.members', not Adapter.EnumMembersOf('TThread', M, Err) and (Err <> '') and (Length(M) = 0), 'a class is not an enum, and must say so: Err=' + Err);

    { LIVE corroboration of the VCL-preferred tie-break -- the fixture tests in
      TestQuerySymbolTieBreak are the specification; these two prove the real index
      and the real exe behave the way the fixtures say. Before the tie-break, both
      of these answered FireMonkey. }
    Check(
      'gotodef.live.vcl.beats.fmx', Adapter.ResolveTypeLocation('TEdit', f, Ln, Err) and SameText(ExtractFileName(f), 'Vcl.StdCtrls.pas'),
      'a bare TEdit must land in the VCL; got ' + f + ' ' + Err);
    { DeclaringUnitOf goes through ResolveClassQName, which is the OTHER caller of
      SelectQuerySymbol -- so this is what proves the qualification path (and with it
      all eight GetProptree call sites) inherits the same preference. }
    Check(
      'declaringunit.live.vcl.beats.fmx', SameText(Adapter.DeclaringUnitOf('TButton'), 'Vcl.StdCtrls'),
      'ResolveClassQName must inherit the tie-break; got ' + Adapter.DeclaringUnitOf('TButton'));
    Check(
      'declaringunit.live.tlabel', SameText(Adapter.DeclaringUnitOf('TLabel'), 'Vcl.StdCtrls'),
      'TLabel answered FMX.StdCtrls before the tie-break; got ' + Adapter.DeclaringUnitOf('TLabel'));
    { TColor is the third-party arm, live: every row is kind='type' (one tier), so
      only the family rank separates them, and the first one the engine lists is
      Spring.Logging.TColor.

      REVISED 2026-08-03, after the schema-v19 --force-reparse rebuilt the library
      indexes. That rebuild added a THIRD row this assertion had never seen:

        type  TColor  Spring.Logging.TColor : Graphics.TColor
        type  TColor  System.UITypes.TColor : -$7FFFFFFF-1..$7FFFFFFF
        type  TColor  Vcl.Graphics.TColor   : System.UITypes.TColor

      With only Spring.Logging and Vcl.Graphics present, FAM_VCL beat FAM_OTHER and
      the answer was Vcl.Graphics. Now that the real declaration is indexed,
      FAM_SYSTEM (0) outranks FAM_VCL (1) -- which is exactly what UnitFamilyRank's
      header specifies, and for exactly the reason it gives: Vcl.Graphics.TColor is
      an ALIAS of System.UITypes.TColor, and a real declaration outranks an alias to
      it. So the ranking did not change; the index stopped under-reporting. Do NOT
      "fix" this by moving FAM_VCL ahead of FAM_SYSTEM -- that would reverse the
      documented decision for every RTL type the VCL re-exports (PColor, INT32, ...),
      not just this one.

      The two assertions above still pin the VCL-over-FMX preference, which is the
      one this tool actually depends on: TEdit and TLabel have no System.* row. }
    Check(
      'gotodef.live.tcolor.is.system', Adapter.ResolveTypeLocation('TColor', f, Ln, Err) and SameText(ExtractFileName(f), 'System.UITypes.pas'),
      'TColor resolves to its real declaration, System.UITypes.TColor -- ' + 'Vcl.Graphics.TColor is an alias of it; got ' + f + ' ' + Err);
  finally
    Adapter.Free;
  end; // try
end; // procedure

{ #mapping declares a reusable enum -> property-value mapping ONCE, narrowed to a source
  enum and one or more target classes; #apply pulls it into a #convert block. One node per
  line -- the model is flat and must stay flat. #apply is NOT #use: #use already means
  "add a unit to the uses clause". }
procedure TestMappingRules;
var
  B: TRuleBook;
  n: TRuleNode;
begin
  B:= TRuleBook.Create;
  try
    n:= B.ParseLine('#mapping XYZStyle from XYZ.TXYZButtonStyle to cxButtons.TcxButton, cxButtons.TcxBigButton');
    Check('mapping.kind', n.Kind = rnkMapping);
    Check('mapping.name'    , n.MapName     = 'XYZStyle'           , n.MapName    );
    Check('mapping.fromtype', n.MapFromType = 'XYZ.TXYZButtonStyle', n.MapFromType);
    Check('mapping.totypes.count', Length(n.MapToTypes) = 2, IntToStr(Length(n.MapToTypes)));
    Check('mapping.totypes.second', n.MapToTypes[1] = 'cxButtons.TcxBigButton', n.MapToTypes[1]);

    n:= B.ParseLine('#mapping XYZStyle #when Style = stOK -> Default = True, ModalResult = mrOk');
    Check('when.kind', n.Kind = rnkMapping);
    Check('when.name' , n.MapName   = 'XYZStyle', n.MapName  );
    Check('when.from' , n.WhenFrom  = 'Style'   , n.WhenFrom );
    Check('when.value', n.WhenValue = 'stOK'    , n.WhenValue);
    Check('when.not.else', not n.IsElse);
    Check('when.sets.count', Length(n.Sets) = 2, IntToStr(Length(n.Sets)));
    Check('when.sets.0.path' , n.Sets[0].ToPath = 'Default'    , n.Sets[0].ToPath);
    Check('when.sets.0.value', n.Sets[0].Value  = 'True'       , n.Sets[0].Value );
    Check('when.sets.1.path' , n.Sets[1].ToPath = 'ModalResult', n.Sets[1].ToPath);

    // Multi-level target paths must survive -- the whole point of the path model.
    n:= B.ParseLine('#mapping XYZStyle #when Style = stOK -> Style.ModalResult.Default = True');
    Check('when.nested.path', n.Sets[0].ToPath = 'Style.ModalResult.Default', n.Sets[0].ToPath);

    n:= B.ParseLine('#mapping XYZStyle #else -> ModalResult = mrNone');
    Check('else.is.else', n.IsElse);
    Check('else.sets', (Length(n.Sets) = 1) and (n.Sets[0].Value = 'mrNone'));

    n:= B.ParseLine('#apply XYZStyle');
    Check('apply.kind', n.Kind = rnkApply);
    Check('apply.name', n.ApplyName = 'XYZStyle', n.ApplyName);

    // #use must NOT be mistaken for #apply.
    n:= B.ParseLine('#use FireDAC.Comp.Client');
    Check('use.still.means.unit', n.Kind = rnkUse, 'use must stay a uses-clause directive');
  finally
    B.Free;
  end; // try
end; // procedure

{ An unedited line must come back byte-for-byte; a rule book that rewrites lines it did not
  change makes every diff unreadable. }
procedure TestMappingRoundTrip;
const
  SRC = '#mapping XYZStyle from XYZ.TXYZButtonStyle to cxButtons.TcxButton'#13#10 + '#mapping XYZStyle #when Style = stOK -> Default = True, ModalResult = mrOk'#13#10 +
  '#mapping XYZStyle #else -> ModalResult = mrNone'#13#10 + '#convert XYZ.TXYZToggleButton -> cxButtons.TcxButton'#13#10 + '  #apply XYZStyle'#13#10;
var
  B: TRuleBook;
begin
  B:= TRuleBook.Create;
  try
    B.LoadFromString(SRC);
    Check('mapping.roundtrip.exact', B.SaveToString = SRC, 'round-trip altered the text');
  finally
    B.Free;
  end;
end;

{ A '#when' with no '-> sets' must still keep its condition. This is not a
  hypothetical: SplitBareArrow takes out-mode strings, and Delphi finalizes an
  out-mode managed argument to '' BEFORE the callee runs -- so seeding the argument
  with "the original text" and relying on the callee to leave it alone silently
  yields an EMPTY condition. Only a test that omits the arrow can catch that. }
procedure TestMappingWhenWithoutSets;
var
  B: TRuleBook;
  n: TRuleNode;
begin
  B:= TRuleBook.Create;
  try
    n:= B.ParseLine('#mapping XYZStyle #when Style = stOK');
    Check('when.noarrow.kind', n.Kind = rnkMapping);
    Check('when.noarrow.name', n.MapName = 'XYZStyle', n.MapName);
    Check('when.noarrow.from' , n.WhenFrom  = 'Style', '[' + n.WhenFrom  + ']');
    Check('when.noarrow.value', n.WhenValue = 'stOK' , '[' + n.WhenValue + ']');
    Check('when.noarrow.nosets', Length(n.Sets) = 0, IntToStr(Length(n.Sets)));
    { A condition with no '=' either: the path must survive rather than vanish. }
    n:= B.ParseLine('#mapping XYZStyle #when Style');
    Check('when.noeq.from', n.WhenFrom = 'Style', '[' + n.WhenFrom + ']');
  finally
    B.Free;
  end; // try
end; // procedure

{ Emit's #mapping/#apply branches only run for an EDITED (Dirty) node -- an untouched
  line returns Raw -- so the round-trip test alone would pass even against a parser
  that never recognised #mapping. This drives Emit directly and pins the canonical
  text of all three #mapping forms plus #apply in the suite, permanently. }
procedure TestMappingEmit;
var
  n   : TRuleNode       ;
  B   : TRuleBook       ;
  Sets: TArray<TSetPair>;

  { Parse a line, mark it edited, and re-emit: the canonical serialization must be a
    FIXPOINT of the canonical source text, or editing one field of an untouched line
    silently reformats it. }
  function ReEmit(const ALine: string): string;
  var
    Nd: TRuleNode;
  begin
    Nd:= B.ParseLine(ALine);
    try
      Nd.Dirty:= True;
      Result:= Nd.Emit;
    finally
      Nd.Free;
    end;
  end;

begin
  n:= TRuleNode.Create;
  try
    n.Kind       := rnkMapping;
    n.Dirty      := True;
    n.MapName    := 'XYZStyle';
    n.MapFromType:= 'XYZ.TXYZButtonStyle';
    n.MapToTypes:= TArray<string>.Create('cxButtons.TcxButton', 'cxButtons.TcxBigButton');
    Check('emit.decl', n.Emit = '#mapping XYZStyle from XYZ.TXYZButtonStyle to cxButtons.TcxButton, cxButtons.TcxBigButton', n.Emit);
  finally
    n.Free;
  end;

  SetLength(Sets, 2);
  Sets[0].ToPath:= 'Default'    ; Sets[0].Value:= 'True';
  Sets[1].ToPath:= 'ModalResult'; Sets[1].Value:= 'mrOk';

  n:= TRuleNode.Create;
  try
    n.Kind     := rnkMapping;
    n.Dirty    := True;
    n.MapName  := 'XYZStyle';
    n.WhenFrom := 'Style';
    n.WhenValue:= 'stOK';
    n.Sets     := Sets;
    Check('emit.when', n.Emit = '#mapping XYZStyle #when Style = stOK -> Default = True, ModalResult = mrOk', n.Emit);
  finally
    n.Free;
  end; // try

  n:= TRuleNode.Create;
  try
    n.Kind   := rnkMapping;
    n.Dirty  := True;
    n.MapName:= 'XYZStyle';
    n.IsElse := True;
    n.Sets:= Copy(Sets, 1, 1); // ModalResult = mrOk
    Check('emit.else', n.Emit = '#mapping XYZStyle #else -> ModalResult = mrOk', n.Emit);
  finally
    n.Free;
  end;

  n:= TRuleNode.Create;
  try
    n.Kind     := rnkApply;
    n.Dirty    := True;
    n.ApplyName:= 'XYZStyle';
    Check('emit.apply', n.Emit = '#apply XYZStyle', n.Emit);
  finally
    n.Free;
  end;

  { parse -> edit -> emit must be a fixpoint for every form. }
  B:= TRuleBook.Create;
  try
    Check(
      'emit.fixpoint.decl', ReEmit('#mapping XYZStyle from XYZ.TXYZButtonStyle to cxButtons.TcxButton') = '#mapping XYZStyle from XYZ.TXYZButtonStyle to cxButtons.TcxButton',
      ReEmit('#mapping XYZStyle from XYZ.TXYZButtonStyle to cxButtons.TcxButton'));
    Check(
      'emit.fixpoint.when',
      ReEmit('#mapping XYZStyle #when Style = stOK -> Default = True, ModalResult = mrOk') = '#mapping XYZStyle #when Style = stOK -> Default = True, ModalResult = mrOk',
      ReEmit('#mapping XYZStyle #when Style = stOK -> Default = True, ModalResult = mrOk'));
    Check(
      'emit.fixpoint.else', ReEmit('#mapping XYZStyle #else -> ModalResult = mrNone') = '#mapping XYZStyle #else -> ModalResult = mrNone',
      ReEmit('#mapping XYZStyle #else -> ModalResult = mrNone'));
    Check('emit.fixpoint.apply', ReEmit('#apply XYZStyle') = '#apply XYZStyle', ReEmit('#apply XYZStyle'));
  finally
    B.Free;
  end; // try
end; // begin

{ A #convert block whose entire body is '#apply' MAPS something -- it pulls in a whole
  #mapping. SaveCompleteToString used to drop any block with no #link, so such a block
  was written to disk as zero bytes and reported as an "empty rule": silent data loss
  in exactly the shape #apply exists to create. A #note-only block is still scratch. }
procedure TestSaveCompleteKeepsApplyOnly;
var
  Book   : TRuleBook;
  dropped: Integer  ;
  outp   : string   ;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(
      '#mapping XYZStyle from XYZ.TXYZButtonStyle to cxButtons.TcxButton'#13#10 + '#convert XYZ.TXYZToggleButton -> cxButtons.TcxButton'#13#10 + // #apply only: KEEP
      '  #apply XYZStyle'#13#10 + '#convert C.TFoo -> D.TBar'#13#10 + // #note only: DROP
      '#note nothing mapped yet'#13#10);
    outp:= Book.SaveCompleteToString(dropped);
    Check('savecomplete.apply.dropcount', dropped = 1, IntToStr(dropped));
    Check('savecomplete.apply.keeps.header', Pos('#convert XYZ.TXYZToggleButton -> cxButtons.TcxButton', outp) > 0, 'an #apply-only block was dropped as if empty');
    Check('savecomplete.apply.keeps.body', Pos('#apply XYZStyle', outp) > 0, outp);
    Check('savecomplete.apply.keeps.mapping', Pos('#mapping XYZStyle from', outp) > 0, 'the #mapping declaration was lost');
    Check('savecomplete.apply.still.drops.note', Pos('C.TFoo', outp) = 0, 'a #note-only block is still scratch');
  finally
    Book.Free;
  end; // try
end; // procedure

{ "Does this block map anything" had TWO answers on this branch: SaveCompleteToString
  rescued [rnkLink, rnkApply] while the rules list's completeness percentage counted
  [rnkLink, rnkIgnore]. An #apply-only block therefore read as 0 % while being a finished
  rule, and an #ignore-only block read as 100 % and was then dropped on save as "empty".
  TRuleBook.BlockMapsSomething is now the single answer, and this pins its membership:
  #link, #apply and #ignore each DECIDE the fate of a source property; #note (and a bare
  block) decide nothing. A #mapping is deliberately NOT a member -- it is a declaration
  and maps nothing until an #apply names it. }
procedure TestBlockMapsSomething;
var
  Book: TRuleBook      ;
  Hdrs: TArray<Integer>;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(
      '#convert A.T1 -> B.T1'#13#10 + '#link X <- Y'#13#10 + '#convert A.T2 -> B.T2'#13#10 + '#apply M'#13#10 + '#convert A.T3 -> B.T3'#13#10 + '#ignore Foo'#13#10 +
      '#convert A.T4 -> B.T4'#13#10 + '#note nothing mapped yet'#13#10 + '#convert A.T5 -> B.T5'#13#10 + '#mapping M from E to B.T5'#13#10);
    Hdrs:= Book.ConvertHeaders;
    Check('blockmaps.headers', Length(Hdrs) = 5, IntToStr(Length(Hdrs)));
    // Every index below is guarded by the SAME length test in the same expression: an
    // unguarded index would abort the runner with exit 2 and no summary line.
    Check('blockmaps.link', (Length(Hdrs) = 5) and TRuleBook.BlockMapsSomething(Book.NodesInBlock(Hdrs[0])));
    Check('blockmaps.apply', (Length(Hdrs) = 5) and TRuleBook.BlockMapsSomething(Book.NodesInBlock(Hdrs[1])), 'an #apply-only block maps something');
    Check('blockmaps.ignore', (Length(Hdrs) = 5) and TRuleBook.BlockMapsSomething(Book.NodesInBlock(Hdrs[2])), 'an #ignore is an authored decision about a source property');
    Check('blockmaps.note', (Length(Hdrs) = 5) and not TRuleBook.BlockMapsSomething(Book.NodesInBlock(Hdrs[3])), 'a #note-only block is annotation, not a rule');
    Check(
      'blockmaps.mappingonly', (Length(Hdrs) = 5) and not TRuleBook.BlockMapsSomething(Book.NodesInBlock(Hdrs[4])), 'a #mapping DECLARATION maps nothing until an #apply names it');
    Check('blockmaps.emptyarray', not TRuleBook.BlockMapsSomething(nil));
  finally
    Book.Free;
  end; // try
end; // procedure

{ The other half of the same disagreement: an #ignore-only block used to show 100 %
  complete in the rules list and then be silently dropped on save as an empty rule.
  Now that both sides read BlockMapsSomething it is KEPT. The #note-only block in the
  same fixture is still scratch, so this does not simply rescue everything. }
procedure TestSaveCompleteKeepsIgnoreOnly;
var
  Book   : TRuleBook;
  dropped: Integer  ;
  outp   : string   ;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(
      '#convert A.TFrom -> B.TTo'#13#10 + // #ignore only: KEEP
      '#ignore Caption'#13#10 + '#convert C.TFoo -> D.TBar'#13#10 + // #note only: DROP
      '#note nothing mapped yet'#13#10);
    outp:= Book.SaveCompleteToString(dropped);
    Check('savecomplete.ignore.dropcount', dropped = 1, IntToStr(dropped));
    Check('savecomplete.ignore.keeps.header', Pos('#convert A.TFrom -> B.TTo', outp) > 0, 'an #ignore-only block was dropped as if empty');
    Check('savecomplete.ignore.keeps.body'  , Pos('#ignore Caption'          , outp) > 0, outp                                           );
    Check('savecomplete.ignore.still.drops.note', Pos('C.TFoo', outp) = 0, 'a #note-only block is still scratch');
  finally
    Book.Free;
  end; // try
end; // procedure

{ The mapping splice used to be index arithmetic in the VCL layer -- collect indices,
  delete descending, insert at Idx[0] -- which the console suite cannot link, and BOTH
  data-loss bugs this feature shipped with were in that seam. It now lives in
  TRuleBook.ReplaceMapping, so it can be pinned:
    * a mapping that already exists is replaced IN PLACE, so one written inside a
      #convert block stays inside that block;
    * a name not yet present goes ABOVE the first #convert -- file scope;
    * a book with no #convert at all takes it at the top;
    * [] deletes the mapping outright.
  Ownership: ParseLine hands out unowned nodes and ReplaceMapping takes them, so nothing
  here is freed twice and nothing leaks. }
procedure TestReplaceMapping;
var
  Book : TRuleBook        ;
  Nodes: TArray<TRuleNode>;
  Body : TArray<TRuleNode>;
  outp : string           ;
begin
  { --- existing mapping, inside a block: replaced in place --- }
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString( '#convert A.TFrom -> B.TTo'#13#10 + '#link X <- Y'#13#10 + '#mapping M from E.TOld to B.TTo'#13#10 + '#mapping M #when a -> P = 1'#13#10 + '#apply M'#13#10);
    Nodes:= Book.MappingNodesNamed('M');
    Check('replacemapping.found.before', Length(Nodes) = 2, IntToStr(Length(Nodes)));
    Check('replacemapping.found.other', Length(Book.MappingNodesNamed('Nope')) = 0);
    Check('replacemapping.found.blank', Length(Book.MappingNodesNamed(''    )) = 0);

    // TWO replacement lines, because a real mapping is always a declaration plus its
    // clauses -- and their ORDER is load-bearing: a clause emitted before its
    // declaration is not the same mapping.
    Book.ReplaceMapping('M', [Book.ParseLine('#mapping M from E.TNew to B.TTo'), Book.ParseLine('#mapping M #when b -> P = 2')]);
    outp:= Book.SaveToString;
    Check('replacemapping.new.written', Pos('#mapping M from E.TNew to B.TTo', outp) > 0, outp);
    Check('replacemapping.old.gone'   , Pos('E.TOld' , outp) = 0, 'the old line survived'                                                 );
    Check('replacemapping.clause.gone', Pos('#when a', outp) = 0, 'the mapping is rewritten as ONE unit -- stale clauses must not survive');
    Check('replacemapping.count.after', Length(Book.MappingNodesNamed('M')) = 2, IntToStr(Length(Book.MappingNodesNamed('M'))));
    Check(
      'replacemapping.order.preserved', (Pos('E.TNew', outp) > 0) and (Pos('#when b', outp) > 0) and (Pos('E.TNew', outp) < Pos('#when b', outp)),
      'the replacement lines were inserted out of order');

    // In place: it went back where the old lines were, which is INSIDE the block, and
    // the block's other nodes kept their order (#link before it, #apply after).
    Body:= Book.NodesInBlock(0);
    Check('replacemapping.inblock.len', Length(Body) = 4, IntToStr(Length(Body)));
    Check(
      'replacemapping.inblock.order', (Length(Body) = 4) and (Body[0].Kind = rnkLink) and (Body[1].Kind = rnkMapping) and (Body[2].Kind = rnkMapping) and (Body[3].Kind = rnkApply),
      'the splice reordered the block');

    // [] deletes the mapping outright, leaving the rest of the block untouched.
    Book.ReplaceMapping('M', []);
    Check('replacemapping.delete', Length(Book.MappingNodesNamed('M')) = 0);
    Check('replacemapping.delete.keeps.link', Pos('#link X <- Y', Book.SaveToString) > 0);
    Check('replacemapping.delete.keeps.apply', Pos('#apply M', Book.SaveToString) > 0, 'deleting the declaration must not delete the #apply that names it');
  finally
    Book.Free;
  end; // try

  { --- name not present: lands above the FIRST #convert, i.e. at file scope --- }
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString( '// lead comment'#13#10 + '#convert A.TFrom -> B.TTo'#13#10 + '#link X <- Y'#13#10);
    Book.ReplaceMapping('N', [Book.ParseLine('#mapping N from E.T to B.TTo')]);
    Check('replacemapping.new.name.count', Length(Book.MappingNodesNamed('N')) = 1);
    Check(
      'replacemapping.new.name.pos', (Book.Nodes.Count > 2) and (Book.Nodes[1].Kind = rnkMapping) and (Book.Nodes[2].Kind = rnkConvert),
      'a brand-new mapping must sit ABOVE the first #convert, not inside a block');
    // Header sits at index 2 now (comment, mapping, convert, link).
    Body:= Book.NodesInBlock(2);
    Check('replacemapping.new.name.notinblock', (Length(Body) = 1) and (Body[0].Kind = rnkLink), 'the block body must still be just its #link');
  finally
    Book.Free;
  end; // try

  { --- no #convert anywhere: the top of the file is the only file scope --- }
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString('// only a comment'#13#10);
    Book.ReplaceMapping('N', [Book.ParseLine('#mapping N from E.T to B.T')]);
    Check('replacemapping.noconvert.pos', (Book.Nodes.Count > 0) and (Book.Nodes[0].Kind = rnkMapping), 'with no #convert header the mapping goes to the top');
    Check('replacemapping.noconvert.comment.kept', Pos('// only a comment', Book.SaveToString) > 0);
  finally
    Book.Free;
  end;
end; // procedure

{ One flattened property-tree leaf. Mapping validation only reads Path and IsWritable,
  so those are what the fixture pins; the rest is filled in plausibly so the record is
  never half-initialised. }
function MakeLeaf(const APath, ATypeName: string; AWritable: Boolean): TPropLeaf;
begin
  Result:= Default(TPropLeaf);
  Result.Path      := APath;
  Result.TypeName  := ATypeName;
  Result.Kind      := 'scalar';
  Result.IsWritable:= AWritable;
  Result.Visibility:= 'published';
  Result.MemberKind:= 'property';
end;

{ A TProptree standing in for a real `drag-lint proptree` result, so mapping validation
  is testable with no index, no exe and no process spawn. }
function MakeTreeFixture(const ALeaves: TArray<TPropLeaf>): TProptree;
begin
  Result:= Default(TProptree);
  Result.Qname   := 'cxButtons.TcxButton';
  Result.RootType:= 'cxButtons.TcxButton';
  Result.Leaves  := ALeaves;
end;

{ Parse a rule-book fragment into the flat node array a validator consumes. The nodes
  belong to GParseBook (program lifetime), never to the caller. }
function ParseAll(const ALines: TArray<string>): TArray<TRuleNode>;
var
  i: Integer;
begin
  if GParseBook = nil then
    GParseBook:= TRuleBook.Create;
  SetLength(Result, Length(ALines));
  for i:= 0 to High(ALines) do
    Result[i]:= GParseBook.Add(GParseBook.ParseLine(ALines[i]));
end;

{ Validation is what makes the mapping trustworthy: an unwritable or absent target is a rule
  that will silently do nothing at apply time. Non-exhaustive is a WARNING, not an error --
  leaving a member unmapped is a legitimate choice. }
procedure TestMappingValidation;
var
  Tree  : TProptree            ;
  Nodes : TArray<TRuleNode>    ;
  Issues: TArray<TMappingIssue>;

  function HasKind(const A: TArray<TMappingIssue>; k: TMappingIssueKind): Boolean;
  var
    it: TMappingIssue;
  begin
    for it in A do if it.Kind = k then Exit(True);
    Result:= False;
  end;
begin
  Tree:= MakeTreeFixture([
      MakeLeaf('Default', 'Boolean', True), MakeLeaf('ModalResult', 'TModalResult', True), MakeLeaf('Handle', 'HWND', False) // read-only
    ]);

  Nodes:= ParseAll([ '#mapping M from X.TStyle to cxButtons.TcxButton', '#mapping M #when Style = stOK -> Default = True' ]);
  Issues:= ValidateMappings(Nodes, Tree, ['stOK'], 'cxButtons.TcxButton');
  Check('validate.clean', Length(Issues) = 0, 'a valid mapping reported issues');

  Nodes:= ParseAll([ '#mapping M from X.TStyle to cxButtons.TcxButton', '#mapping M #when Style = stOK -> Nope = True' ]);
  Check('validate.missing.target', HasKind(ValidateMappings(Nodes, Tree, ['stOK'], 'cxButtons.TcxButton'), mikTargetMissing));

  Nodes:= ParseAll([ '#mapping M from X.TStyle to cxButtons.TcxButton', '#mapping M #when Style = stOK -> Handle = 1' ]);
  Check('validate.readonly.target', HasKind(ValidateMappings(Nodes, Tree, ['stOK'], 'cxButtons.TcxButton'), mikTargetReadOnly));

  // Applying to a class the mapping never declared.
  Nodes:= ParseAll([ '#mapping M from X.TStyle to cxButtons.TcxButton', '#mapping M #when Style = stOK -> Default = True' ]);
  Check('validate.totype.not.declared', HasKind(ValidateMappings(Nodes, Tree, ['stOK'], 'Vcl.StdCtrls.TButton'), mikToTypeNotDeclared));

  // Two members, one #when, no #else -> WARN, and it must NOT be reported as an error kind.
  Nodes:= ParseAll([ '#mapping M from X.TStyle to cxButtons.TcxButton', '#mapping M #when Style = stOK -> Default = True' ]);
  Issues:= ValidateMappings(Nodes, Tree, ['stOK', 'stCancel'], 'cxButtons.TcxButton');
  Check('validate.nonexhaustive.warns', HasKind(Issues, mikNonExhaustive));
  Check('validate.nonexhaustive.not.fatal', not HasKind(Issues, mikTargetMissing), 'a gap must not masquerade as a missing target');

  // An #else closes the gap.
  Nodes:= ParseAll([ '#mapping M from X.TStyle to cxButtons.TcxButton', '#mapping M #when Style = stOK -> Default = True', '#mapping M #else -> ModalResult = mrNone' ]);
  Check('validate.else.closes.gap', not HasKind(ValidateMappings(Nodes, Tree, ['stOK','stCancel'], 'cxButtons.TcxButton'), mikNonExhaustive));

  Check('validate.apply.undefined', HasKind(ValidateMappings(ParseAll(['#apply Ghost']), Tree, [], 'cxButtons.TcxButton'), mikUndefined));
end; // begin

{ File-level twin of the nested HasKind inside TestMappingValidation. That procedure is
  plan-mandated text and is kept verbatim, so its private helper is not hoisted out of it;
  the tests below get their own. }
function HasIssueKind(const A: TArray<TMappingIssue>; k: TMappingIssueKind): Boolean;
var
  it: TMappingIssue;
begin
  for it in A do
    if it.Kind = k then
      Exit(True);
  Result:= False;
end;

{ mikBadLiteral is the one kind TestMappingValidation never asserts, so without this the
  whole "is this #when value actually a member of the source enum" check could be inverted
  or deleted and the suite would stay green. A #when on a value the enum does not have is a
  clause that can never fire -- dead rule, silently. }
procedure TestMappingBadLiteral;
var
  Tree  : TProptree            ;
  Issues: TArray<TMappingIssue>;
begin
  Tree:= MakeTreeFixture([MakeLeaf('Default', 'Boolean', True)]);

  Issues:= ValidateMappings(
    ParseAll([ '#mapping M from X.TStyle to cxButtons.TcxButton', '#mapping M #when Style = stBogus -> Default = True' ]), Tree, ['stOK'], 'cxButtons.TcxButton');
  Check('validate.bad.literal', HasIssueKind(Issues, mikBadLiteral), 'a #when on a non-member fired no mikBadLiteral');
  // Detected AND advisory -- both halves pinned together so neither can be dropped on its
  // own. The member list this was judged against comes from an index that often cannot
  // see the enum, so the CHECK may be the thing that is wrong; an editor must show this
  // and still allow the save. Reported always, blocking never.
  Check('validate.bad.literal.is.advisory', HasIssueKind(Issues, mikBadLiteral) and MappingIssueIsWarning(mikBadLiteral), 'a bad literal must be REPORTED and left NON-BLOCKING');

  // A value that IS a member must not be flagged -- the check must discriminate.
  Issues:= ValidateMappings(
    ParseAll([ '#mapping M from X.TStyle to cxButtons.TcxButton', '#mapping M #when Style = stOK -> Default = True' ]), Tree, ['stOK'], 'cxButtons.TcxButton');
  Check('validate.good.literal.not.flagged', not HasIssueKind(Issues, mikBadLiteral), 'a legitimate enum member was reported as a bad literal');

  // Members unknown (empty list) -> the question is unanswerable, so stay silent rather
  // than flag every literal. This is the guard the doc-comment promises.
  Issues:= ValidateMappings(ParseAll([ '#mapping M from X.TStyle to cxButtons.TcxButton', '#mapping M #when Style = stBogus -> Default = True' ]), Tree, [], 'cxButtons.TcxButton');
  Check('validate.literal.unknown.members.silent', not HasIssueKind(Issues, mikBadLiteral), 'an unknown member list must not manufacture bad-literal issues');

  // An '#else' has no literal at all and must never be judged against the member list.
  Issues:= ValidateMappings(ParseAll([ '#mapping M from X.TStyle to cxButtons.TcxButton', '#mapping M #else -> Default = True' ]), Tree, ['stOK'], 'cxButtons.TcxButton');
  Check('validate.else.has.no.literal', not HasIssueKind(Issues, mikBadLiteral), 'an #else was judged as if it carried an enum literal');
end; // procedure

{ The warning/error split must live in ONE place, or Task 7's OK-button gate re-derives it
  and the two copies eventually disagree. The expected table is indexed BY THE ENUM, so
  adding a kind without classifying it fails to COMPILE (E2072) rather than silently
  defaulting to "error". }
procedure TestMappingIssueSeverity;
const
  EXPECTED: array[TMappingIssueKind] of Boolean = (
    False, // mikUndefined         -- #apply names a mapping that does not exist
    False, // mikTargetMissing     -- assignment to a property the class has not got
    False, // mikTargetReadOnly    -- assignment that cannot happen
    True, // mikBadLiteral        -- WARNING: the member list this was judged against
    //                         comes from an index that often cannot see the enum
    //                         (method-pointer types are not indexed at all,
    //                         TColor resolves ambiguously), so a correct literal
    //                         can be flagged. Report it; never block a save on it.
    False, // mikToTypeNotDeclared -- applied outside the mapping's declared contract
    True // mikNonExhaustive     -- WARNING: an unmapped member is an authoring choice
  );
  Names: array[TMappingIssueKind] of string = ( 'mikUndefined', 'mikTargetMissing', 'mikTargetReadOnly', 'mikBadLiteral', 'mikToTypeNotDeclared', 'mikNonExhaustive' );
var
  k       : TMappingIssueKind;
  Warnings: Integer          ;
begin
  Warnings:= 0;
  for k:= Low(TMappingIssueKind) to High(TMappingIssueKind) do
  begin
    Check(
      'severity.' + Names[k], MappingIssueIsWarning(k) = EXPECTED[k],
      Names[k] + ' is classified as ' + (if MappingIssueIsWarning(k) then 'a warning' else 'an error') + ', expected the opposite');
    if MappingIssueIsWarning(k) then
      Inc(Warnings);
  end;
  // Counted from the ACTUAL classifier, not the table: a classifier that answers False
  // (or True) for everything fails here as well as above.
  Check('severity.exactly.two.warnings', Warnings = 2, 'expected exactly 2 warning kinds, got ' + IntToStr(Warnings));
end; // procedure

{ BuildMappingNodes hands OWNERSHIP to the caller (unlike ParseAll, whose nodes belong to
  GParseBook), so a test that builds must free. }
procedure FreeNodes(const ANodes: TArray<TRuleNode>);
var
  n: TRuleNode;
begin
  for n in ANodes do
    n.Free;
end;

{ The fold/unfold pair is what keeps the mapping EDITOR a thin window: one case per enum
  member to show, one node per physical line to store. Anything the fold drops -- a #when
  on a literal the enum has not got, a member with no assignments -- is either a rule the
  author would never see again or a line that should never have been written. }
procedure TestMappingFold;
var
  Nodes  : TArray<TRuleNode>   ;
  Cases  : TArray<TMappingCase>;
  Built  : TArray<TRuleNode>   ;
  Emitted: string              ;
  n      : TRuleNode           ;

  function CaseFor(const AMember: string): Integer;
  var
    i: Integer;
  begin
    Result:= -1;
    for i:= 0 to High(Cases) do
      if (not Cases[i].IsElse) and SameText(Cases[i].Member, AMember) then
        Exit(i);
  end;

begin
  Nodes:= ParseAll([
      '#mapping M from X.TStyle to cxButtons.TcxButton, cxButtons.TcxBigButton', '#mapping M #when Style = stOK -> Default = True, ModalResult = mrOk',
      '#mapping M #when Style = stGhost -> Cancel = True', '#mapping M #else -> ModalResult = mrNone']);

  Check('fold.names', (Length(MappingNames(Nodes)) = 1) and (MappingNames(Nodes)[0] = 'M'), 'one mapping is declared here');
  Check('fold.decl.found', MappingDeclaration(Nodes, 'm') <> nil, 'the name match is case-insensitive, like the rest of the DSL');
  Check('fold.whenfrom', MappingWhenFrom(Nodes, 'M') = 'Style', MappingWhenFrom(Nodes, 'M'));
  Check('fold.whenvalues', string.Join(',', MappingWhenValues(Nodes, 'M')) = 'stOK,stGhost', string.Join(',', MappingWhenValues(Nodes, 'M')));

  Cases:= MappingCasesOf(Nodes, 'M', ['stOK', 'stCancel']);
  // Every index below is guarded IN THE SAME EXPRESSION, because Check reports and
  // returns -- it does not abort. An unguarded Cases[3] after a length check that merely
  // FAILED would take the whole runner down with exit 2 and no summary line, turning one
  // regression into no results at all.
  Check('fold.case.count', Length(Cases) = 4, '2 enum members + the off-list stGhost + the #else, got ' + IntToStr(Length(Cases)));
  Check('fold.member.order', (Length(Cases) > 1) and (Cases[0].Member = 'stOK') and (Cases[1].Member = 'stCancel'), 'cases follow the ENUM declaration order, not the file order');
  Check('fold.sets', (Length(Cases) > 0) and (Length(Cases[0].Sets) = 2), 'stOK maps two targets');
  Check('fold.unmapped.member.empty', (Length(Cases) > 1) and (Length(Cases[1].Sets) = 0), 'stCancel has no #when, so its case must come back empty');
  Check('fold.offlist.kept', CaseFor('stGhost') = 2, 'a #when on a value the enum has not got was dropped instead of shown');
  Check('fold.else.last', (Length(Cases) > 0) and Cases[High(Cases)].IsElse, 'the #else pseudo-member must sit at the END of the member list');
  Check('fold.else.sets', (Length(Cases) > 3) and (Length(Cases[3].Sets) = 1) and (Cases[3].Sets[0].ToPath = 'ModalResult'), 'the #else carries its own assignments');
  Check(
    'fold.whenfrom.blank.when.primary', (Length(Cases) > 0) and (Cases[0].WhenFrom = ''),
    'a case reading the mapping''s own source property must not pin it, or renaming that ' + 'property in one field stops working');

  Built:= BuildMappingNodes('M', 'X.TStyle', ['cxButtons.TcxButton', 'cxButtons.TcxBigButton'], 'Style', Cases);
  try
    Emitted:= '';
    for n in Built do
      Emitted:= Emitted + n.Emit + #13#10;
    Check('unfold.count', Length(Built) = 4, IntToStr(Length(Built)) + ': ' + Emitted);
    Check('unfold.decl.first', (Length(Built) > 0) and (Built[0].Emit = '#mapping M from X.TStyle to cxButtons.TcxButton, cxButtons.TcxBigButton'), Emitted);
    Check('unfold.when', Pos('#mapping M #when Style = stOK -> Default = True, ModalResult = mrOk', Emitted) > 0, Emitted);
    Check('unfold.skips.unmapped', Pos('stCancel', Emitted) = 0, 'a member with no assignments must emit no clause at all');
    Check('unfold.else.last', (Length(Built) > 3) and (Built[3].Emit = '#mapping M #else -> ModalResult = mrNone'), Emitted);
  finally
    FreeNodes(Built);
  end; // try

  // No source type -> NO declaration line, and the target classes go with it. MapFromType
  // is the only thing that marks a node as a declaration (IsDeclaration tests exactly
  // that, and Emit branches on it), so a node holding target classes but no source type
  // would be re-read as a CLAUSE and emitted as '#mapping M #when  =  -> ' -- a line the
  // grammar has not got. The guard belongs here, not in whatever UI happens to call this.
  Built:= BuildMappingNodes('M', '', nil, 'Style', Cases);
  try
    Check('unfold.no.decl.without.fromtype', (Length(Built) = 3) and (Built[0].WhenValue = 'stOK'), IntToStr(Length(Built)));
  finally
    FreeNodes(Built);
  end;

  // ... and target classes ALONE must not conjure one either: that was the shape that
  // emitted the malformed line.
  Built:= BuildMappingNodes('M', '', ['cxButtons.TcxButton'], 'Style', Cases);
  try
    Emitted:= '';
    for n in Built do
      Emitted:= Emitted + n.Emit + #13#10;
    Check('unfold.totypes.alone.emit.no.decl', Length(Built) = 3, IntToStr(Length(Built)) + ': ' + Emitted);
    Check('unfold.no.malformed.when', Pos('#when  =', Emitted) = 0, 'a target-classes-only node was emitted through the #when branch: ' + Emitted);
  finally
    FreeNodes(Built);
  end;
end; // begin

{ A mapping may test more than one source property -- the model allows a WhenFrom per
  clause, and ConditionalFromPaths already reports a path per clause. Folding on the VALUE
  alone made '#when Style = stOK' and '#when Kind = stOK' collide: one round-tripped line
  reading Style, the second condition destroyed and its assignments silently re-homed onto
  the first. Nothing warned; the file just came back wrong. }
procedure TestMappingDivergentWhenFrom;
var
  Nodes  : TArray<TRuleNode>   ;
  Cases  : TArray<TMappingCase>;
  Built  : TArray<TRuleNode>   ;
  Emitted: string              ;
  n      : TRuleNode           ;
begin
  Nodes:= ParseAll([ '#mapping D from X.TStyle to C.TBtn', '#mapping D #when Style = stOK -> Default = True', '#mapping D #when Kind = stOK -> Cancel = True' ]);

  Check('divergent.primary', MappingWhenFrom(Nodes, 'D') = 'Style', 'the FIRST clause names the primary property, got ' + MappingWhenFrom(Nodes, 'D'));

  Cases:= MappingCasesOf(Nodes, 'D', ['stOK']);
  // one member case (Style/stOK) + the divergent Kind/stOK + the #else
  Check('divergent.case.count', Length(Cases) = 3, 'the two clauses collapsed into one case, got ' + IntToStr(Length(Cases)));
  Check(
    'divergent.primary.case.unpinned', (Length(Cases) > 0) and (Cases[0].WhenFrom = '') and (Length(Cases[0].Sets) = 1) and (Cases[0].Sets[0].ToPath = 'Default'),
    'the primary case must hold ONLY its own clause''s assignments');
  Check(
    'divergent.case.pins.its.property',
    (Length(Cases) > 1) and (Cases[1].Member = 'stOK') and (Cases[1].WhenFrom = 'Kind') and (Length(Cases[1].Sets) = 1) and (Cases[1].Sets[0].ToPath = 'Cancel'),
    'the clause on a different source property must keep it, and keep its own sets');

  Built:= BuildMappingNodes('D', 'X.TStyle', ['C.TBtn'], 'Style', Cases);
  try
    Emitted:= '';
    for n in Built do
      Emitted:= Emitted + n.Emit + #13#10;
    Check('divergent.roundtrip.style', Pos('#mapping D #when Style = stOK -> Default = True', Emitted) > 0, Emitted);
    Check('divergent.roundtrip.kind', Pos('#mapping D #when Kind = stOK -> Cancel = True', Emitted) > 0, 'the second condition was lost: ' + Emitted);
    Check('divergent.no.merge', Pos('Default = True, Cancel = True', Emitted) = 0, 'the two clauses'' assignments were merged onto one line: ' + Emitted);
  finally
    FreeNodes(Built);
  end;

  // The uniform case still follows the caller's AWhenFrom, or renaming the source
  // property in one field would stop reaching the clauses.
  Nodes:= ParseAll([ '#mapping U from X.TStyle to C.TBtn', '#mapping U #when Style = stOK -> Default = True' ]);
  Cases:= MappingCasesOf(Nodes, 'U', ['stOK']);
  Built:= BuildMappingNodes('U', 'X.TStyle', ['C.TBtn'], 'Kind', Cases);
  try
    Emitted:= '';
    for n in Built do
      Emitted:= Emitted + n.Emit + #13#10;
    Check('uniform.follows.rename', Pos('#mapping U #when Kind = stOK -> Default = True', Emitted) > 0, Emitted);
  finally
    FreeNodes(Built);
  end;
end; // procedure

{ What the mapping grid, the To pool and Auto-Match have to agree on: a From leaf an
  applied #mapping decides is NOT unassigned, and the targets that mapping sets are NOT
  free. Three call sites, one answer, so they cannot drift apart. }
{ ConvRules.FormTypes -- the form-types panel's harvest and its pure filter
  predicates. Shapes are taken from ORM3 CLIENT\VARINSP.dfm: nested objects, an
  'inherited' frame header, a collection item carrying a '[0]' index, and a
  Caption whose LITERAL contains something that looks like an object header. }
const
  FT_DFM = 'object VARINSPForm: TVARINSPForm'#13#10 + '  Caption = ''Variance Inspector'''#13#10 + '  object Panel1: TPanel'#13#10 + '    object lblA: TLabel'#13#10 +
  '      Caption = ''object fake: TNotReal'''#13#10 + '    end'#13#10 + '    object lblB: TLabel'#13#10 + '    end'#13#10 + '    object tbl: TOvcTable'#13#10 + '    end'#13#10 +
  '  end'#13#10 + '  inherited Frame1: TMyFrame'#13#10 + '  end'#13#10 + '  object col1: TcxGridDBColumn [0]'#13#10 + '  end'#13#10 + 'end'#13#10;

function FtFind(const ARows: TFormTypeRows; const AName: string; Out ARow: TFormTypeRow): Boolean;
var
  R: TFormTypeRow;
begin
  Result:= False;
  for R in ARows do
    if SameText(R.TypeName, AName) then
    begin ARow:= R; Exit(True); end;
end;

function FtCountOf(const ARows: TFormTypeRows; const AName: string): Integer;
var
  R: TFormTypeRow;
begin
  if FtFind(ARows, AName, R) then
    Result:= R.Count
  else
    Result:= -1;
end;

procedure TestFormTypesScan;
var
  Rows  : TFormTypeRows;
  Merged: TFormTypeRows;
  Row   : TFormTypeRow ;
  Names : string       ;
  R     : TFormTypeRow ;
begin
  Rows:= ScanDfmTypes(FT_DFM);

  Check('formtypes.scan.distinct', Length(Rows) = 6, Format('expected 6 distinct types, got %d', [Length(Rows)]));
  Check('formtypes.scan.count.label', FtCountOf(Rows, 'TLabel') = 2, Format('TLabel count = %d', [FtCountOf(Rows, 'TLabel')]));
  Check('formtypes.scan.count.panel', FtCountOf(Rows, 'TPanel') = 1);
  Check('formtypes.scan.root', FtCountOf(Rows, 'TVARINSPForm') = 1, 'the root form type counts like any other');

  // 'inherited Frame1: TMyFrame' is a real header DFMs use for inherited forms.
  Check('formtypes.scan.inherited', FtCountOf(Rows, 'TMyFrame') = 1);

  // A collection item writes a '[0]' index after the type -- it is not part of it.
  Check('formtypes.scan.index.stripped', FtCountOf(Rows, 'TcxGridDBColumn') = 1, 'the [0] index must not end up in the type name');

  // The one that a naive line scan gets wrong: a Caption LITERAL containing what
  // looks like an object header. If this counts, the scanner is reading strings.
  Check('formtypes.scan.literal.ignored', FtCountOf(Rows, 'TNotReal') = -1, 'a type named inside a quoted literal must NOT be harvested');

  // Name-ascending, case-insensitive -- so a family (every TOvc*) sits together.
  Names:= '';
  for R in Rows do
    Names:= Names + R.TypeName + ' ';
  Check('formtypes.scan.sorted', Trim(Names) = 'TcxGridDBColumn TLabel TMyFrame TOvcTable TPanel TVARINSPForm', Trim(Names));

  Check('formtypes.scan.empty' , Length(ScanDfmTypes(''      )) = 0, 'empty text'                                      );
  Check('formtypes.scan.binary', Length(ScanDfmTypes(#0#1#2#3)) = 0, 'a binary .dfm yields nothing rather than raising');

  // Only TypeName/Count are the harvest's business; decoration comes later.
  if FtFind(Rows, 'TOvcTable', Row) then
  begin
    Check('formtypes.scan.undecorated.visual', Row.Visual = tvkUnknown);
    Check('formtypes.scan.undecorated.flags', (not Row.Ruled) and (not Row.Skipped) and (Row.Origin = roDfm));
  end
  else
    Check('formtypes.scan.undecorated.visual', False, 'TOvcTable missing');

  // Merging two forms sums the shared type and keeps the union.
  Merged:= MergeFormTypes([Rows, ScanDfmTypes(FT_DFM)]);
  Check('formtypes.merge.union', Length(Merged) = 6, Format('expected 6, got %d', [Length(Merged)]));
  Check('formtypes.merge.sums', FtCountOf(Merged, 'TLabel') = 4, Format('TLabel across two identical forms = %d', [FtCountOf(Merged, 'TLabel')]));
  Check('formtypes.merge.empty', Length(MergeFormTypes([])) = 0);
end; // procedure

procedure TestSkipList;
const
  SRC =
    '# ConvRulesEditor -- classes marked "do not convert".'#13#10 +
    '# Written by the editor; safe to hand-edit or diff.'#13#10 +
    'skip TLabel'#13#10 +
    'skip TPanel'#13#10 +
    'filter DevExpress = ^Tdx'#13#10 +
    'filter DevExpress = ^Tcx'#13#10 +
    'filter Standard = +std'#13#10 +
    '# a hand-written note'#13#10 +
    'somethingelse entirely'#13#10;
var
  L  : TSkipList;
  L2 : TSkipList;
  L3 : TSkipList;
  Txt: string   ;
begin
  L:= ParseSkipList(SRC);

  Check('skiplist.parse.classes', Length(L.Classes) = 2, Format('%d', [Length(L.Classes)]));
  Check('skiplist.parse.class.first', SameText(L.Classes[0], 'TLabel'), L.Classes[0]);
  Check('skiplist.parse.filters', Length(L.Filters) = 2, Format('%d', [Length(L.Filters)]));
  Check('skiplist.parse.filter.accumulates', (Length(L.Filters[0].Patterns) = 2) and (L.Filters[0].Patterns[1] = '^Tcx'), 'two lines with one name make one filter');
  Check('skiplist.parse.filter.std', L.Filters[1].IncludeStandard and (Length(L.Filters[1].Patterns) = 0), '+std is a flag, not a regex');

  // A hand edit must survive a rewrite. The generated header must NOT come back
  // as foreign, or it would double on every save.
  Check('skiplist.parse.foreign.kept', Length(L.Foreign) = 2, Format('%d', [Length(L.Foreign)]));
  Check('skiplist.parse.header.not.foreign', not ContainsText(string.Join('|', L.Foreign), 'ConvRulesEditor --'), 'the generated header is not user content');

  Txt:= EmitSkipList(L);
  Check('skiplist.emit.crlf', ContainsText(Txt, #13#10) and not ContainsText(Txt.Replace(#13#10, ''), #10), 'CRLF only');
  Check('skiplist.emit.header', StartsText('# ConvRulesEditor --', Txt));
  Check('skiplist.emit.keeps.foreign', ContainsText(Txt, 'somethingelse entirely'));

  L2:= ParseSkipList(Txt);
  Check('skiplist.roundtrip.classes', Length(L2.Classes) = Length(L.Classes));
  Check('skiplist.roundtrip.filters', Length(L2.Filters) = Length(L.Filters));
  Check('skiplist.roundtrip.foreign', Length(L2.Foreign) = Length(L.Foreign));
  Check('skiplist.roundtrip.stable', EmitSkipList(L2) = Txt, 'a second emit must be byte-identical');

  Check('skiplist.isskipped.hit', IsSkipped(L, 'TLabel'));
  Check('skiplist.isskipped.ci', IsSkipped(L, 'tlabel'), 'class names are case-insensitive');
  Check('skiplist.isskipped.miss', not IsSkipped(L, 'TOvcTable'), 'positive control for the two above');

  L2:= SetSkipped(L, 'TOvcTable', True);
  Check('skiplist.set.on', IsSkipped(L2, 'TOvcTable'));
  Check('skiplist.set.on.nodup', Length(SetSkipped(L2, 'TOvcTable', True).Classes) = Length(L2.Classes), 'marking twice adds one row');
  L2:= SetSkipped(L2, 'TLabel', False);
  Check('skiplist.set.off', not IsSkipped(L2, 'TLabel'));
  Check('skiplist.set.off.spares.others', IsSkipped(L2, 'TPanel'), 'unmarking one must not clear the rest');

  Check('skiplist.path', SameText(ExtractFileName(SkipFilePath('C:\rules')), SKIP_FILE_NAME));
  Check('skiplist.path.empty', SkipFilePath('') = '', 'no folder yet -> no path, never a file at the CWD');

  Check('skiplist.parse.empty', Length(ParseSkipList('').Classes) = 0);
  Check('skiplist.emit.empty.header.only', StartsText('# ConvRulesEditor --', EmitSkipList(Default(TSkipList))));

  // Malformed-input coverage. Each shape below was chosen because a prior
  // revision of ParseSkipList silently DESTROYED one of them (a "filter Name ="
  // line with no value was accepted, created an empty filter record, and then
  // EmitSkipList rendered nothing for it -- the line vanished on the next
  // save). The doc-comment's contract is "never raises; an unparseable line
  // becomes a Foreign line" -- these checks hold the parser to that.
  L3:= ParseSkipList('filter DevExpress');
  Check('skiplist.malformed.filter.noequals', (Length(L3.Filters) = 0) and (Length(L3.Foreign) = 1), 'a filter line with no = must be foreign, not silently dropped');

  L3:= ParseSkipList('filter = ^Tdx');
  Check('skiplist.malformed.filter.noname', (Length(L3.Filters) = 0) and (Length(L3.Foreign) = 1), 'an empty filter name must be foreign');

  L3:= ParseSkipList('filter Name =');
  Check('skiplist.malformed.filter.novalue', (Length(L3.Filters) = 0) and (Length(L3.Foreign) = 1), 'an empty filter value must be foreign, not a silently dropped record -- this was the regression');
  Check('skiplist.malformed.filter.novalue.roundtrip', EmitSkipList(ParseSkipList(EmitSkipList(L3))) = EmitSkipList(L3), 'saving twice must not lose the line a second time either');

  L3:= ParseSkipList('skip');
  Check('skiplist.malformed.skip.bare', (Length(L3.Classes) = 0) and (Length(L3.Foreign) = 1), 'a bare "skip" with no class name must be foreign, not silently dropped');

  L3:= ParseSkipList('filter DevExpress = ^Tdx'#13#10 + 'filter devexpress = ^Tcx');
  Check('skiplist.filter.name.caseinsensitive.merge', (Length(L3.Filters) = 1) and (Length(L3.Filters[0].Patterns) = 2) and SameText(L3.Filters[0].Name, 'DevExpress'), 'two filter lines whose names differ only by case accumulate into one filter');

  // Finding 2 (2026-09-20 whole-branch review): a mark ticked before any rules
  // folder is known must survive the first LoadSkipList of that folder's skip
  // file -- MergePendingMarks is the pure merge LoadSkipList wires in instead
  // of the bare FSkipList:= ParseSkipList(...) reset that discarded them.
  var Pending: TSkipList:= Default(TSkipList);
  Pending.Classes:= ['TOvcTable'];             // ticked with no folder open yet
  Pending.Foreign:= ['ignored pending foreign line']; // must NOT leak into the merge
  var PendingFilter: TNamedFilter;
  PendingFilter.Name    := 'Extra';
  PendingFilter.Patterns:= ['^Tfoo'];
  var PendingDup: TNamedFilter;
  PendingDup.Name    := 'DevExpress'; // same name as a filter already on disk
  PendingDup.Patterns:= ['^Tzzz'];    // must NOT duplicate or replace the file's entry
  Pending.Filters:= [PendingFilter, PendingDup];

  var Merged: TSkipList:= MergePendingMarks(L, Pending);
  Check('skiplist.merge.pending.class.survives', IsSkipped(Merged, 'TOvcTable'), 'a mark made before the folder was known must not be discarded by the first load');
  Check('skiplist.merge.file.class.kept', IsSkipped(Merged, 'TLabel') and IsSkipped(Merged, 'TPanel'), 'marks already on disk must still be there after the merge');
  Check('skiplist.merge.classes.union', Length(Merged.Classes) = 3, Format('expected 3 (2 file + 1 pending), got %d', [Length(Merged.Classes)]));
  Check('skiplist.merge.filter.new.added', Length(Merged.Filters) = 3, Format('2 file filters + 1 new pending filter, got %d', [Length(Merged.Filters)]));
  Check('skiplist.merge.filter.dup.not.duplicated', SameText(Merged.Filters[0].Name, 'DevExpress') and (Length(Merged.Filters[0].Patterns) = 2) and not ContainsText(string.Join('|', Merged.Filters[0].Patterns), '^Tzzz'), 'a same-named pending filter must not replace or duplicate the file''s own entry');
  Check('skiplist.merge.foreign.file.only', Length(Merged.Foreign) = Length(L.Foreign), 'Foreign comes only from AFromFile; APending never contributes its own');
  Check('skiplist.merge.foreign.pending.excluded', not ContainsText(string.Join('|', Merged.Foreign), 'ignored pending foreign line'), 'a pending Foreign line must not leak into the merged result');
  Check('skiplist.merge.empty.pending.noop', Length(MergePendingMarks(L, Default(TSkipList)).Classes) = Length(L.Classes), 'nothing pending -> the file''s own list is unchanged');

  // A3 (2026-09-20 whole-branch review, Minor 10): ApplyNamedFilterClick used to
  // APPEND a new TNamedFilter on every Apply, so pressing it twice on the same
  // name wrote the pattern line twice; SetNamedFilter replaces by name instead.
  // It also drops blank memo lines, which used to survive into Patterns and get
  // emitted as a foreign "filter Name = " line preserved forever.
  var Base: TSkipList:= Default(TSkipList);
  var FilterOne: TNamedFilter;
  FilterOne.Name    := 'DevExpress';
  FilterOne.Patterns:= ['^Tdx', ''];  // trailing blank memo line
  var Once: TSkipList:= SetNamedFilter(Base, FilterOne);
  Check('namedfilter.set.once.count', Length(Once.Filters) = 1, Format('%d', [Length(Once.Filters)]));
  Check('namedfilter.set.blank.dropped', Length(Once.Filters[0].Patterns) = 1, 'the blank memo line must not become a Patterns entry');

  var FilterTwo: TNamedFilter;
  FilterTwo.Name    := 'DevExpress'; // same name, applied again
  FilterTwo.Patterns:= ['^Tdx', '^Tcx'];
  var Twice: TSkipList:= SetNamedFilter(Once, FilterTwo);
  Check('namedfilter.set.replace.not.duplicate', Length(Twice.Filters) = 1, 'apply twice on the same name -> one record, not two');
  Check('namedfilter.set.replace.content', Length(Twice.Filters[0].Patterns) = 2, 'the second Apply''s patterns replace the first''s');

  var FilterOther: TNamedFilter;
  FilterOther.Name    := 'Raize';
  FilterOther.Patterns:= ['^TRz'];
  var TwoNames: TSkipList:= SetNamedFilter(Twice, FilterOther);
  Check('namedfilter.set.new.name.appends', Length(TwoNames.Filters) = 2, 'a different name is appended, not merged');

  // Fix wave, Minor 9: the name match is case-insensitive (IndexOfFilter ->
  // SameText) but neither the doc nor a test pinned it -- 'devexpress' must
  // replace the existing 'DevExpress' record, not add a second one.
  var FilterCaseDiff: TNamedFilter;
  FilterCaseDiff.Name    := 'devexpress';
  FilterCaseDiff.Patterns:= ['^Tcx'];
  var CaseDiff: TSkipList:= SetNamedFilter(TwoNames, FilterCaseDiff);
  Check('namedfilter.set.case.insensitive.one.record', Length(CaseDiff.Filters) = 2, 'still 2 names total (DevExpress/Raize) -- ''devexpress'' must replace, not add a third');
  // IndexOfFilter stays implementation-private (SetNamedFilter's own doc, above,
  // is what pins case-insensitivity); DevExpress was the FIRST filter set, so a
  // correct replace-by-name keeps it at Filters[0].
  Check('namedfilter.set.case.insensitive.replaced', (Length(CaseDiff.Filters[0].Patterns) = 1) and (CaseDiff.Filters[0].Patterns[0] = '^Tcx'), 'the lowercase Apply must have replaced the DevExpress record''s content, in place');
end; // procedure

procedure TestFormTypesFilter;
var
  Err: string;
begin
  // --- the standard-controls test is deliberately LITERAL: Vcl./FMX. only.
  Check('formtypes.std.vcl', IsStandardVclOrFmxUnit('Vcl.StdCtrls'));
  Check('formtypes.std.fmx', IsStandardVclOrFmxUnit('FMX.Forms'   ));
  Check('formtypes.std.ci', IsStandardVclOrFmxUnit('vcl.graphics'), 'case-insensitive');
  Check('formtypes.std.empty' , not IsStandardVclOrFmxUnit(''              ), 'unresolved unit'                                            );
  Check('formtypes.std.system', not IsStandardVclOrFmxUnit('System.Classes'), 'RTL is not a "standard Delphi CONTROL"'                     );
  Check('formtypes.std.data'  , not IsStandardVclOrFmxUnit('Data.DB'       ), 'TIntegerField must not vanish behind a box labelled VCL/FMX');
  Check('formtypes.std.thirdparty', not IsStandardVclOrFmxUnit('ovcTable'));
  Check('formtypes.std.prefixonly', not IsStandardVclOrFmxUnit('VclSomething'), 'the namespace DOT is what makes it standard, not the letters');

  // --- exclusion is OR across patterns, case-insensitive, unanchored.
  Check('formtypes.excl.none', not TypeIsExcluded('TOvcTable', 'ovcTable', [], False, Err));
  Check('formtypes.excl.match', TypeIsExcluded('TOvcTable', 'ovcTable', ['^TOvc'], False, Err));
  Check('formtypes.excl.unanchored', TypeIsExcluded('TOvcTable', 'ovcTable', ['Ovc'  ], False, Err), 'a bare substring pattern matches');
  Check('formtypes.excl.ci'        , TypeIsExcluded('TOvcTable', 'ovcTable', ['^tovc'], False, Err), 'patterns are case-insensitive'   );
  Check('formtypes.excl.or', TypeIsExcluded('TLabel', 'Vcl.StdCtrls', ['^TOvc', '^TLabel'], False, Err), 'ANY pattern matching excludes');
  Check('formtypes.excl.or.none', not TypeIsExcluded('TPanel', 'Vcl.ExtCtrls', ['^TOvc', '^TLabel'], False, Err));
  Check('formtypes.excl.blank.skipped', not TypeIsExcluded('TPanel', 'Vcl.ExtCtrls', ['', '   '], False, Err), 'a blank condition row must not exclude everything');

  // --- the standard checkbox is independent of the patterns.
  Check('formtypes.excl.std.on', TypeIsExcluded('TLabel', 'Vcl.StdCtrls', [], True, Err));
  Check('formtypes.excl.std.off', not TypeIsExcluded('TLabel', 'Vcl.StdCtrls', [], False, Err));
  Check('formtypes.excl.std.spares.thirdparty', not TypeIsExcluded('TOvcTable', 'ovcTable', [], True, Err), 'a third-party control survives the standard-controls box');
  Check('formtypes.excl.std.unresolved', not TypeIsExcluded('TMystery', '', [], True, Err), 'an unresolved unit must not be assumed standard');

  // --- a malformed pattern reports and excludes NOTHING. It must never raise,
  //     and AError must be set -- a silent fail-open would hide a dead condition.
  Err:= '';
  Check('formtypes.excl.bad.nomatch', not TypeIsExcluded('TOvcTable', 'ovcTable', ['(unclosed'], False, Err));
  Check('formtypes.excl.bad.reports', Err <> '', 'a malformed regex must surface an error, not fail silently');
  Err:= '';
  Check('formtypes.excl.bad.other.still.runs', TypeIsExcluded('TOvcTable', 'ovcTable', ['(unclosed', '^TOvc'], False, Err), 'one bad condition must not disable the good ones');
  Check('formtypes.excl.good.no.error', not TypeIsExcluded('TPanel', 'Vcl.ExtCtrls', ['^TOvc'], False, Err) and (Err = ''));
end; // procedure

{ StampSkipMarks / SkipListFromRows / ApplyNamedFilterToRows: the pure decision
  logic behind ApplySkipMarks, SaveSkipList and ApplyNamedFilterClick
  (ConvRules.MainForm.pas, outside this test project's compile closure), per the
  2026-09-20 controller ruling that logic left in MainForm is permanently
  uncovered. }
procedure TestApplySkipMarks;
var
  Rows  : TFormTypeRows;
  Stamp : TFormTypeRows;
  List  : TSkipList    ;
  Hits  : Integer      ;
  Err   : string       ;
  Marked: TFormTypeRows;
begin
  SetLength(Rows, 3);
  Rows[0]:= Default(TFormTypeRow); Rows[0].TypeName:= 'TLabel';
  Rows[1]:= Default(TFormTypeRow); Rows[1].TypeName:= 'TPanel'; Rows[1].Skipped:= True;
  Rows[2]:= Default(TFormTypeRow); Rows[2].TypeName:= 'TOvcTable';

  // --- StampSkipMarks: file is truth, including UN-marking a row the caller
  //     had previously marked.
  List:= SetSkipped(Default(TSkipList), 'TLabel', True);
  Stamp:= StampSkipMarks(Rows, List);
  Check('stamp.marks.hit', Stamp[0].Skipped, 'TLabel is in the list');
  Check('stamp.marks.unmarks', not Stamp[1].Skipped, 'TPanel is NOT in the list, so a prior Skipped=True must be cleared');
  Check('stamp.marks.miss', not Stamp[2].Skipped);
  Check('stamp.marks.source.untouched', Length(Rows) = 3, 'ARows is not mutated in place');

  // --- SkipListFromRows: every row is written, marked AND unmarked; a class
  //     absent from ARows is left untouched (not evicted).
  List:= SetSkipped(Default(TSkipList), 'TStrayClass', True); // not in Rows at all
  List:= SkipListFromRows(List, Stamp);
  Check('skiplistfromrows.marked.kept', IsSkipped(List, 'TLabel'));
  Check('skiplistfromrows.unmarked.written', not IsSkipped(List, 'TPanel'), 'un-marking must persist, not just skip the write');
  Check('skiplistfromrows.absent.untouched', IsSkipped(List, 'TStrayClass'), 'a class not present in the current rows must not be evicted');

  // --- ApplyNamedFilterToRows: bulk-marks by pattern/standard-unit, counts only
  //     NEWLY marked rows, and surfaces the first bad pattern without stopping.
  Marked:= ApplyNamedFilterToRows(Rows, ['^TOvc'], ['', '', 'ovcTable'], False, Hits, Err);
  Check('namedfilter.marks.match', Marked[2].Skipped, 'TOvcTable matches ^TOvc');
  Check('namedfilter.marks.leaves.others', not Marked[0].Skipped);
  Check('namedfilter.hits.count', Hits = 1, Format('%d', [Hits]));
  Check('namedfilter.error.clean', Err = '');

  Marked:= ApplyNamedFilterToRows(Rows, [], ['', 'Vcl.ExtCtrls', ''], True, Hits, Err);
  Check('namedfilter.std.match', Marked[1].Skipped, 'TPanel/Vcl.ExtCtrls matches the standard-controls flag');
  Check('namedfilter.std.hits.already.marked', Hits = 0, 'TPanel was already Skipped=True in the fixture, so this is not a NEW hit');

  Marked:= ApplyNamedFilterToRows(Rows, ['(unclosed'], ['', '', ''], False, Hits, Err);
  Check('namedfilter.badpattern.reports', Err <> '', 'a malformed pattern must surface, not fail silently');
  Check('namedfilter.badpattern.excludes.nothing', Hits = 0, 'a bad pattern must be fail-open, matching TypeIsExcluded');

  Marked:= ApplyNamedFilterToRows(Rows, ['^TL'], nil, False, Hits, Err);
  Check('namedfilter.declaringunits.short', Marked[0].Skipped, 'fewer declaring units than rows must not raise -- missing entries are treated as blank');
end; // procedure

procedure TestClassRowModel;
var
  Dfm : TFormTypeRows;
  Rows: TFormTypeRows;
  Row : TFormTypeRow ;
  Cnt : TRowCounts   ;
  Vis : TArray<Integer>;
begin
  Dfm:= ScanDfmTypes(
    'object Form1: TVarInspForm'#13#10 +
    '  object Btn1: TabcToggleBtn'#13#10 +
    '  end'#13#10 +
    '  object Btn2: TabcToggleBtn'#13#10 +
    '  end'#13#10 +
    'end'#13#10);

  // --- union, origin-marked, .dfm first
  Rows:= MergeClassRows(Dfm, ['TVarInspForm', 'TVarRow', 'TsgDXFImageAccess']);
  Check('classrows.merge.total', Length(Rows) = 4, Format('%d', [Length(Rows)]));
  Check('classrows.merge.dfm.first', Rows[0].Origin in [roDfm, roBoth], 'dfm rows sort ahead of pas-only rows');
  Check('classrows.merge.count.kept', (Rows[0].TypeName = 'TabcToggleBtn') and (Rows[0].Count = 2), 'the dfm instance count survives the merge');

  Check('classrows.merge.both', MergeClassRows(Dfm, ['TVarInspForm'])[1].Origin = roBoth, 'a class on the form AND declared in the unit is one row, both origins');
  Check('classrows.merge.pasonly', Rows[High(Rows)].Origin = roPas);
  Check('classrows.merge.nodup', Length(MergeClassRows(Dfm, ['TabcToggleBtn'])) = 2, 'a name in both sources makes ONE row');
  Check('classrows.merge.ci', Length(MergeClassRows(Dfm, ['tabctogglebtn'])) = 2, 'case-insensitive');
  Check('classrows.merge.nopas', Length(MergeClassRows(Dfm, [])) = 2, 'a non-form unit still lists its dfm rows');
  Check('classrows.merge.nodfm', Length(MergeClassRows(nil, ['TOnlyDeclared'])) = 1, 'a unit with no .dfm still lists its declared classes');
  Check('classrows.merge.blank.ignored', Length(MergeClassRows(nil, ['', '   '])) = 0);

  // --- three states, and which one wins
  Row:= Default(TFormTypeRow);
  Check('rowstate.todo', RowState(Row) = rsToDo);
  Row.Ruled:= True;
  Check('rowstate.ruled', RowState(Row) = rsRuled);
  Row.Skipped:= True;
  Check('rowstate.skipped.beats.ruled', RowState(Row) = rsSkipped, 'an explicit user decision beats a derived fact');
  Row:= Default(TFormTypeRow); Row.Skipped:= True;
  Check('rowstate.skipped', RowState(Row) = rsSkipped);

  // --- the counts are the progress line; they must partition the rows
  SetLength(Rows, 4);
  Rows[0]:= Default(TFormTypeRow); Rows[0].TypeName:= 'TA';
  Rows[1]:= Default(TFormTypeRow); Rows[1].TypeName:= 'TB'; Rows[1].Ruled  := True;
  Rows[2]:= Default(TFormTypeRow); Rows[2].TypeName:= 'TC'; Rows[2].Skipped:= True;
  Rows[3]:= Default(TFormTypeRow); Rows[3].TypeName:= 'TD'; Rows[3].Ruled:= True; Rows[3].Skipped:= True;
  Cnt:= CountRows(Rows);
  Check('counts.total'  , Cnt.Total   = 4, Format('%d', [Cnt.Total  ]));
  Check('counts.ruled'  , Cnt.Ruled   = 1, Format('%d', [Cnt.Ruled  ]));
  Check('counts.skipped', Cnt.Skipped = 2, Format('%d', [Cnt.Skipped]));
  Check('counts.todo'   , Cnt.ToDo    = 1, Format('%d', [Cnt.ToDo   ]));
  Check('counts.partition', Cnt.Ruled + Cnt.Skipped + Cnt.ToDo = Cnt.Total, 'every row is counted exactly once');

  // --- the search filters VISIBILITY only
  Vis:= VisibleRowIndexes(Rows, '');
  Check('visible.all', Length(Vis) = 4, 'a blank search shows everything');
  Vis:= VisibleRowIndexes(Rows, 'tb');
  Check('visible.substring.ci', (Length(Vis) = 1) and (Vis[0] = 1), 'case-insensitive substring');
  Vis:= VisibleRowIndexes(Rows, 'zzz');
  Check('visible.none', Length(Vis) = 0);
  Check('visible.counts.unmoved', CountRows(Rows).Total = 4, 'a search must never change the score');
  Vis:= VisibleRowIndexes(Rows, '  ');
  Check('visible.blank.search', Length(Vis) = 4, 'whitespace is not a filter');
end; // procedure

{ ResolveSelectedRow / ListIndexForRow: the listbox-position <-> row-index map
  that SelectedRowIndex, FormTypeDrawItem and ToggleFormTypeSkip
  (ConvRules.MainForm.pas, outside this test project's compile closure) all
  route through, so a filtered list can never address the wrong class. }
procedure TestSelectedRowMapping;
var
  Vis: TArray<Integer>;
begin
  Vis:= [2, 5, 7]; // list slot 0/1/2 -> row 2/5/7; row count 8 (rows 0..7)

  // --- forward: list index -> row index
  Check('resolve.first', ResolveSelectedRow(Vis, 0, 8) = 2);
  Check('resolve.last', ResolveSelectedRow(Vis, 2, 8) = 7);
  Check('resolve.negative', ResolveSelectedRow(Vis, -1, 8) = -1, 'no selection');
  Check('resolve.past.end', ResolveSelectedRow(Vis, 3, 8) = -1, 'no such list slot');
  Check('resolve.empty.map', ResolveSelectedRow(nil, 0, 8) = -1, 'nothing visible, nothing selectable');
  Check('resolve.stale.row', ResolveSelectedRow(Vis, 2, 5) = -1, 'the mapped row index is outside the current row array');

  // --- reverse: row index -> list index, for re-selecting after a refresh
  Check('listidx.found.first', ListIndexForRow(Vis, 2) = 0);
  Check('listidx.found.middle', ListIndexForRow(Vis, 5) = 1);
  Check('listidx.found.last', ListIndexForRow(Vis, 7) = 2);
  Check('listidx.missing', ListIndexForRow(Vis, 3) = -1, 'row 3 is filtered out of the current view');
  Check('listidx.empty.map', ListIndexForRow(nil, 2) = -1);
end; // procedure

{ DescribeFormTypeRow / FormTypesProgressCaption: the checkbox list's three
  renderings and the progress line, extracted from FormTypeDrawItem and
  RefreshFormTypes (ConvRules.MainForm.pas, which ConvRulesModelTests.dpr does
  not compile) so they are reachable by an automated test. }
procedure TestFormTypeRendering;
var
  Row: TFormTypeRow;
  Cnt: TRowCounts;
begin
  // --- origin and visual mark
  Row:= Default(TFormTypeRow);
  Row.TypeName:= 'TFoo';
  Row.Origin  := roPas;
  Row.Visual  := tvkVisual;
  Check('rowtext.pas.visual', DescribeFormTypeRow(Row) = 'pas [V] TFoo', DescribeFormTypeRow(Row));

  Row.Origin:= roDfm;
  Row.Visual:= tvkNonVisual;
  Check('rowtext.dfm.nonvisual', DescribeFormTypeRow(Row) = 'dfm [N] TFoo', DescribeFormTypeRow(Row));

  Row.Origin:= roBoth;
  Check('rowtext.both.is.dfm', DescribeFormTypeRow(Row) = 'dfm [N] TFoo', 'only roPas renders as pas; roBoth reads as dfm, same as roDfm');

  Row.Visual:= tvkUnknown;
  Check('rowtext.unknown.mark', DescribeFormTypeRow(Row) = 'dfm [?] TFoo');

  // --- instance count, zero is omitted
  Row:= Default(TFormTypeRow); Row.TypeName:= 'TFoo'; Row.Origin:= roDfm;
  Check('rowtext.count.zero.omitted', DescribeFormTypeRow(Row) = 'dfm [?] TFoo');
  Row.Count:= 5;
  Check('rowtext.count.shown', DescribeFormTypeRow(Row) = 'dfm [?] TFoo  (5)');

  // --- ruled-by suffix, and the +N more guard (RuleCount is 0 until Task 11
  // fills it in; exercised here directly with a synthetic value)
  Row.Ruled:= True; Row.RuledBy:= 'bde.rules';
  Check('rowtext.ruledby', DescribeFormTypeRow(Row) = 'dfm [?] TFoo  (5)  -- bde.rules');
  Row.RuleCount:= 1;
  Check('rowtext.rulecount.one.no.suffix', DescribeFormTypeRow(Row) = 'dfm [?] TFoo  (5)  -- bde.rules', 'RuleCount = 1 means only the named rule; no +N more');
  Row.RuleCount:= 3;
  Check('rowtext.rulecount.more', DescribeFormTypeRow(Row) = 'dfm [?] TFoo  (5)  -- bde.rules  +2 more');

  // --- progress line: filter error wins over everything, even good counts
  Cnt:= Default(TRowCounts);
  Cnt.Total:= 5; Cnt.Ruled:= 2; Cnt.Skipped:= 1; Cnt.ToDo:= 2;
  Check('progress.filtererror', FormTypesProgressCaption(Cnt, 3, 'bad regex') = 'FILTER ERROR -- bad regex', FormTypesProgressCaption(Cnt, 3, 'bad regex'));

  // --- a search hiding rows: "N of M shown"
  Check('progress.filtered', FormTypesProgressCaption(Cnt, 3, '') = '3 of 5 shown -- 2 ruled, 1 skipped, 2 to do', FormTypesProgressCaption(Cnt, 3, ''));

  // --- nothing hidden: the plain form
  Check('progress.full', FormTypesProgressCaption(Cnt, 5, '') = '5 classes -- 2 ruled, 1 skipped, 2 to do', FormTypesProgressCaption(Cnt, 5, ''));

  // --- zero rows is the plain form too, not "0 of 0 shown"
  Cnt:= Default(TRowCounts);
  Check('progress.empty', FormTypesProgressCaption(Cnt, 0, '') = '0 classes -- 0 ruled, 0 skipped, 0 to do');
end; // procedure

{ DescribeOutlineOutcome: the status-line branching HarvestUnitClasses
  (ConvRules.MainForm.pas, outside this test project's compile closure) folds
  into its Result. Extracted so it has automated coverage at all. }
procedure TestDescribeOutlineOutcome;
begin
  // --- served from an already-covered or already-warm index: nothing to say
  Check('outline.describe.warm', DescribeOutlineOutcome(True, False, 'Foo.pas', '') = '', 'a normal successful answer needs no status note');

  // --- had to build a scratch index this call: say so, once
  Check('outline.describe.indexed',
    DescribeOutlineOutcome(True, True, 'Foo.pas', '') = ' (Foo.pas was not in any index; a local scratch index was built for it -- once only)');

  // --- the engine failed: fall back, and name the error
  Check('outline.describe.failed',
    DescribeOutlineOutcome(False, False, 'Foo.pas', 'db locked') = ' NOTE: the indexer could not list classes (db locked) -- fell back to a text scan, which cannot see conditionals or comments.');

  // --- a failed call ignores AIndexedNow -- there is nothing to report about indexing
  // when the call itself did not succeed.
  Check('outline.describe.failed.ignores.indexed',
    DescribeOutlineOutcome(False, True, 'Foo.pas', 'db locked') = ' NOTE: the indexer could not list classes (db locked) -- fell back to a text scan, which cannot see conditionals or comments.',
    'failure wins over AIndexedNow');
end; // procedure

{ ConvRules.RuleCatalog -- the folder-wide index of what is already converted.
  RC_BOOK mirrors the real convrules\BDE-to-FireDAC.rules shapes: qualified types,
  and a header carrying extra uses-units after the target. }
const
  RC_BOOK = '// a header comment'#13#10 + '#convert Bde.DBTables.TTable -> FireDAC.Comp.Client.TFDTable, FireDAC.Stan.Intf, FireDAC.DApt'#13#10 +
  '#link Active <- Active'#13#10 + '#convert Vcl.Graphics.TFont -> Vcl.Graphics.TFont'#13#10 + '#link Color <- Color'#13#10;

procedure TestRuleCatalogParse;
var
  Cat : TRuleCatalog     ;
  E   : TRuleCatalogEntry;
begin
  Check('catalog.bare.qualified', BareTypeName('Bde.DBTables.TTable') = 'TTable', BareTypeName('Bde.DBTables.TTable'));
  Check('catalog.bare.plain', BareTypeName('TTable') = 'TTable');
  Check('catalog.bare.empty', BareTypeName(''      ) = ''      );

  Cat:= CatalogFromText(RC_BOOK, 'C:\rules\bde.rules');
  Check('catalog.parse.count', Length(Cat) = 2, Format('expected 2 #convert, got %d', [Length(Cat)]));

  if Length(Cat) = 2 then
  begin
    Check('catalog.parse.from', Cat[0].FromType = 'Bde.DBTables.TTable', Cat[0].FromType);

    // The header carries THREE comma-separated items after '->'; only the first is
    // the target type, the rest are units to add. If they leak into ToType the
    // panel will report a nonsense target and a later save would write it back.
    Check('catalog.parse.to.strips.units', Cat[0].ToType = 'FireDAC.Comp.Client.TFDTable', Cat[0].ToType);

    Check('catalog.parse.path', Cat[0].FilePath = 'C:\rules\bde.rules', Cat[0].FilePath);

    // Line 1 is the comment, so the first #convert is on line 2.
    Check('catalog.parse.lineno'       , Cat[0].LineNo = 2, Format('first #convert LineNo = %d, expected 2' , [Cat[0].LineNo]));
    Check('catalog.parse.lineno.second', Cat[1].LineNo = 4, Format('second #convert LineNo = %d, expected 4', [Cat[1].LineNo]));
    Check('catalog.parse.order', Cat[1].FromType = 'Vcl.Graphics.TFont', Cat[1].FromType);
  end; // if

  Check('catalog.parse.none' , Length(CatalogFromText('// nothing here'#13#10, 'x')) = 0);
  Check('catalog.parse.empty', Length(CatalogFromText(''                     , 'x')) = 0);

  // --- lookup is BARE-name based: the .dfm side is always bare.
  Check('catalog.find.bare', FindRuleForType(Cat, 'TTable', E) and (E.FromType = 'Bde.DBTables.TTable'), 'a bare DFM name must find a qualified rule');
  Check('catalog.find.file', FindRuleForType(Cat, 'TTable', E) and (E.FilePath = 'C:\rules\bde.rules'), 'the owning book is reported');
  Check('catalog.find.ci'       , FindRuleForType(Cat, 'ttable'             , E), 'case-insensitive'           );
  Check('catalog.find.qualified', FindRuleForType(Cat, 'Bde.DBTables.TTable', E), 'a qualified query works too');
  Check('catalog.find.miss', not FindRuleForType(Cat, 'TOvcTable', E), 'an unconverted type must NOT be reported as ruled');
  Check('catalog.find.empty', not FindRuleForType(nil, 'TTable', E));

  Check('catalog.merge', Length(MergeCatalogs([Cat, Cat])) = 4);
  Check('catalog.merge.none', Length(MergeCatalogs([])) = 0);
end; // procedure

{ RulesForType feeds the rule chooser (ConvRules.RuleChooser): one From class may
  legitimately be converted by more than one rule, in different books, for
  different campaigns -- unlike FindRuleForType, which deliberately answers only
  the first. }
procedure TestRulesForType;
var
  Cat: TRuleCatalog;
  Got: TArray<TRuleCatalogEntry>;
begin
  Cat:= CatalogFromText(
    '#convert TabcToggleBtn -> TcxButton'#13#10 +
    '#convert TOvcTable -> TcxGrid'#13#10, 'A.rules');
  Cat:= MergeCatalogs([Cat, CatalogFromText('#convert TabcToggleBtn -> TdxBarButton'#13#10, 'B.rules')]);

  Got:= RulesForType(Cat, 'TabcToggleBtn');
  Check('rulesfor.many', Length(Got) = 2, Format('%d', [Length(Got)]));
  Check('rulesfor.many.tos', (Got[0].ToType <> Got[1].ToType), 'two different To classes for one From is legal');
  Check('rulesfor.one', Length(RulesForType(Cat, 'TOvcTable')) = 1);
  Check('rulesfor.none', Length(RulesForType(Cat, 'TNotThere')) = 0, 'positive control for the two above');
  Check('rulesfor.ci', Length(RulesForType(Cat, 'tabctogglebtn')) = 2, 'type names are case-insensitive');
  Check('rulesfor.bare', Length(RulesForType(Cat, 'UnitA.TabcToggleBtn')) = 2, 'a qualified name matches the bare From, as FindRuleForType does');
end; // procedure

{ A #mapping NAME must also live in exactly one file. Same invariant as one-rule-
  per-type, different key -- and it matters sooner: atomizing spreads #apply across
  files, so the health check has to be able to see a name declared twice BEFORE the
  first split happens.

  THE TRAP THIS PINS. A #mapping is not one line. The declaration
  (`#mapping N from T to C`) is followed by sibling #when/#else clause lines that
  repeat the NAME and are not re-declarations. The model marks the declaration with
  MapFromType <> ''; keying on the name alone would count BdeBatchMode six times in
  one file and report the corpus as duplicated when it is clean. }
procedure TestMappingCatalog;
var
  Cat  : TMappingCatalog   ;
  Dups : TMappingDuplicates;
  A    : TMappingCatalog   ;
  B    : TMappingCatalog   ;
  Real_: TMappingCatalog   ;
  Dir  : string            ;
const
  DECL_PLUS_CLAUSES = '#mapping BdeBatchMode from Bde.DBTables.TBatchMode to FireDAC.Comp.BatchMove.TFDBatchMove'#13#10 +
  '#mapping BdeBatchMode #when Mode = batAppend -> Mode = dmAppend'#13#10 + '#mapping BdeBatchMode #else -> Mode = dmAlwaysInsert'#13#10;
begin
  // --- only the DECLARATION is an entry; the two clauses are not.
  Cat:= MappingCatalogFromText(DECL_PLUS_CLAUSES, 'C:\rules\bde.rules');
  Check('catalog.mapping.decl.only', Length(Cat) = 1, Format('a declaration plus 2 clauses is ONE entry, got %d', [Length(Cat)]));
  if Length(Cat) = 1 then
  begin
    Check('catalog.mapping.name', SameText(Cat[0].Name    , 'BdeBatchMode'      ), Cat[0].Name    );
    Check('catalog.mapping.path', SameText(Cat[0].FilePath, 'C:\rules\bde.rules'), Cat[0].FilePath);
    Check('catalog.mapping.lineno', Cat[0].LineNo = 1, IntToStr(Cat[0].LineNo));
  end;

  Check('catalog.mapping.empty', Length(MappingCatalogFromText('', 'x')) = 0);
  Check('catalog.mapping.dup.empty', Length(FindDuplicateMappings(nil)) = 0);

  // --- two DIFFERENT names across two files is the intended state.
  A:= MappingCatalogFromText('#mapping One from A.T to B.C'#13#10, 'C:\rules\a.rules');
  B:= MappingCatalogFromText('#mapping Two from A.T to B.C'#13#10, 'C:\rules\b.rules');
  Check('catalog.mapping.dup.none', Length(FindDuplicateMappings(A + B)) = 0, 'distinct names in distinct files must report nothing');

  // --- THE case this exists for: one name, two files.
  B:= MappingCatalogFromText('#mapping One from X.T to Y.C'#13#10, 'C:\rules\legacy.rules');
  Dups:= FindDuplicateMappings(A + B);
  Check('catalog.mapping.dup.two.files', Length(Dups) = 1, Format('expected 1 duplicated mapping name, got %d', [Length(Dups)]));
  if Length(Dups) = 1 then
  begin
    Check('catalog.mapping.dup.names.it', SameText(Dups[0].Name, 'One'), Dups[0].Name);
    Check('catalog.mapping.dup.holds.both', Length(Dups[0].Entries) = 2, Format('both sites or it is not actionable, got %d', [Length(Dups[0].Entries)]));
    Check(
      'catalog.mapping.dup.scan.order',
      (Length(Dups[0].Entries) = 2) and SameText(ExtractFileName(Dups[0].Entries[0].FilePath), 'a.rules') and SameText(ExtractFileName(Dups[0].Entries[1].FilePath), 'legacy.rules')
    );
  end;

  // --- case-insensitively, as Pascal is.
  B:= MappingCatalogFromText('#mapping ONE from X.T to Y.C'#13#10, 'C:\rules\ci.rules');
  Check('catalog.mapping.dup.ci', Length(FindDuplicateMappings(A + B)) = 1);

  // --- twice in the SAME file is still one name in two places.
  Check(
    'catalog.mapping.dup.same.file',
    Length(FindDuplicateMappings( MappingCatalogFromText('#mapping One from A.T to B.C'#13#10 + '#mapping One from C.T to D.C'#13#10, 'C:\rules\same.rules'))) = 1);

  // --- REAL CORPUS. BDE-to-FireDAC.rules carries 10 #mapping LINES and exactly 2
  //     DECLARATIONS. Counting lines would give 10 and report 2 false duplicates.
  // ConvRulesCorpusPath is declared further down this file; inline the same rule.
  Dir:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..\..\convrules\BDE-to-FireDAC.rules'));
  if not TFile.Exists(Dir) then
    Skip('catalog.mapping.real', 'BDE-to-FireDAC.rules absent')
  else
  begin
    Real_:= MappingCatalogFromText(TFile.ReadAllText(Dir), Dir);
    Check('catalog.mapping.real.count', Length(Real_) = 2, Format('expected 2 declarations among 10 #mapping lines, got %d', [Length(Real_)]));
    Check('catalog.mapping.real.clean', Length(FindDuplicateMappings(Real_)) = 0, 'the shipped book declares each mapping once');
  end;
end; // procedure

{ "Open owning rule" needs to turn a catalog entry back into a BLOCK in the book it
  came from. HeaderIndexFor is that lookup, and it is pure so the risky half (loading
  a file, discarding edits) stays in the form.

  WHY IT IS NOT JUST LineNo - 1. The catalog is an INDEX and the book on disk moves
  underneath it: add a comment at the top and every recorded line is off by one. A
  lookup that trusted LineNo would then select the WRONG BLOCK -- silently, because a
  neighbouring #convert is still a plausible-looking rule. So LineNo is a HINT,
  verified against the From type, and the type wins when they disagree.

  Out-of-range must return -1 rather than raise: the index can name a line past the
  end of a book that has since been trimmed, and that is a stale index, not a crash. }
procedure TestHeaderIndexFor;
var
  Book : TRuleBook        ;
  E    : TRuleCatalogEntry;
const
  SRC = '// header comment'#13#10 + '#convert Bde.DBTables.TQuery -> FireDAC.Comp.Client.TFDQuery'#13#10 + '#link SQL <- SQL'#13#10 +
  '#convert Bde.DBTables.TTable -> FireDAC.Comp.Client.TFDTable'#13#10;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(SRC);

    // --- exact hit: LineNo 2 is the TQuery header (1-based -> node index 1).
    E.FromType:= 'Bde.DBTables.TQuery'; E.ToType:= ''; E.FilePath:= 'x'; E.LineNo:= 2;
    Check('catalog.header.by.lineno', HeaderIndexFor(Book, E) = 1, IntToStr(HeaderIndexFor(Book, E)));

    // --- the second block, to prove it is not just finding the first #convert.
    E.FromType:= 'Bde.DBTables.TTable'; E.LineNo:= 4;
    Check('catalog.header.second.block', HeaderIndexFor(Book, E) = 3, IntToStr(HeaderIndexFor(Book, E)));

    // --- STALE LineNo: points at the #link, not a header. Must fall back to the
    //     From type and still land on the TQuery header.
    E.FromType:= 'Bde.DBTables.TQuery'; E.LineNo:= 3;
    Check('catalog.header.stale.lineno.falls.back', HeaderIndexFor(Book, E) = 1, Format('stale LineNo must resolve by From, got %d', [HeaderIndexFor(Book, E)]));

    // --- a BARE From in the index against a QUALIFIED one in the book still matches.
    E.FromType:= 'TQuery'; E.LineNo:= 0;
    Check('catalog.header.bare.matches.qualified', HeaderIndexFor(Book, E) = 1, IntToStr(HeaderIndexFor(Book, E)));

    // --- a type the book does not convert -> -1.
    E.FromType:= 'Vcl.StdCtrls.TButton'; E.LineNo:= 2;
    Check('catalog.header.missing.type', HeaderIndexFor(Book, E) = -1, IntToStr(HeaderIndexFor(Book, E)));

    // --- out of range must be -1, NOT an exception.
    E.FromType:= 'Bde.DBTables.TQuery'; E.LineNo:= 9999;
    Check('catalog.header.out.of.range', HeaderIndexFor(Book, E) = 1, 'an out-of-range hint still resolves by From');
    E.FromType:= 'Nope.TNothing'; E.LineNo:= 9999;
    Check('catalog.header.out.of.range.unknown', HeaderIndexFor(Book, E) = -1, 'out of range AND unknown must be -1, not a crash');

    E.FromType:= ''; E.LineNo:= 0;
    Check('catalog.header.empty.from', HeaderIndexFor(Book, E) = -1);
  finally
    Book.Free;
  end; // try
end; // procedure

{ Task 4 names a NEW atom file and guarantees the path is free.

  RuleFileNameFor must strip the uses-units that ride after a comma on a #convert
  header -- '-> FireDAC.Comp.Client.TFDQuery, FireDAC.Stan.Intf, ...' names ONE target
  and a list of units to add. Taking the whole tail would put half a uses clause in a
  file name. This is the same rule CatalogFromText applies to ToType.

  UniqueRulePath is a SAFETY function, not a convenience: DoSave writes wherever
  FFilePath points, and WriteBlocksTo APPENDS to an existing file. Returning a path
  that already exists would silently graft a new rule onto an unrelated atom. It must
  never return an existing path, and the test asserts that against real files.

  NOTE the file-NAME convention itself is owner ruling 1c and is not settled; it lives
  in one constant so a ruling costs one line. These checks pin the STRIPPING and the
  UNIQUENESS, which no ruling changes. }
procedure TestAtomFileNaming;
var
  Dir: string;
  P1 : string;
  P2 : string;
  P3 : string;
begin
  // --- units after the comma are NOT part of the target type.
  Check(
    'atom.name.strips.units', SameText(RuleFileNameFor('Bde.DBTables.TQuery', 'FireDAC.Comp.Client.TFDQuery, FireDAC.Stan.Intf, FireDAC.DApt'), 'TQuery-to-TFDQuery.rules'),
    RuleFileNameFor('Bde.DBTables.TQuery', 'FireDAC.Comp.Client.TFDQuery, FireDAC.Stan.Intf'));

  // --- already-bare names work unchanged.
  Check('atom.name.bare', SameText(RuleFileNameFor('TEdit', 'TMemo'), 'TEdit-to-TMemo.rules'), RuleFileNameFor('TEdit', 'TMemo'));

  // --- a name must never contain a path separator or other illegal character,
  //     whatever the book spells, or the "new file" would escape the folder.
  Check('atom.name.sanitised', Pos('\', RuleFileNameFor('A\B.TX', 'C/D.TY')) = 0, RuleFileNameFor('A\B.TX', 'C/D.TY'));
  Check('atom.name.sanitised.slash', Pos('/', RuleFileNameFor('A\B.TX', 'C/D.TY')) = 0);

  // --- empty input must not produce a dangling "-to-.rules".
  Check('atom.name.empty', RuleFileNameFor('', '') = '', RuleFileNameFor('', ''));

  // --- UniqueRulePath against REAL files.
  Dir:= TPath.Combine(TPath.GetTempPath, 'convrules_atom_' + IntToStr(GetCurrentProcessId));
  TDirectory.CreateDirectory(Dir);
  try
    P1:= UniqueRulePath(Dir, 'TQuery-to-TFDQuery.rules');
    Check('atom.path.free.is.plain', SameText(ExtractFileName(P1), 'TQuery-to-TFDQuery.rules'), ExtractFileName(P1));
    Check('atom.path.not.exists', not TFile.Exists(P1));

    TFile.WriteAllText(P1, '#convert A.T -> B.T'#13#10);
    P2:= UniqueRulePath(Dir, 'TQuery-to-TFDQuery.rules');
    Check('atom.path.avoids.existing', not SameText(P1, P2), 'must not hand back a path DoSave would append to');
    Check('atom.path.second.not.exists', not TFile.Exists(P2), P2);

    TFile.WriteAllText(P2, '#convert A.T -> B.T'#13#10);
    P3:= UniqueRulePath(Dir, 'TQuery-to-TFDQuery.rules');
    Check('atom.path.third', (not TFile.Exists(P3)) and (not SameText(P3, P1)) and (not SameText(P3, P2)), P3);

    Check('atom.path.in.folder', SameText(ExcludeTrailingPathDelimiter(ExtractFilePath(P3)), ExcludeTrailingPathDelimiter(Dir)), P3);
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end; // procedure

{ One rule per type is the corpus invariant (owner, 2026-09-08): an atomic rule
  lives in exactly ONE file, because the same conversion in two places is how two
  versions of it diverge. FindDuplicates is what makes that invariant checkable. }
procedure TestRuleCatalogDuplicates;
var
  Cat : TRuleCatalog      ;
  Dups: TCatalogDuplicates;
  A   : TRuleCatalog      ;
  B   : TRuleCatalog      ;
begin
  // --- the intended state: one rule per type, across two files.
  A:= CatalogFromText('#convert Bde.DBTables.TQuery -> FireDAC.Comp.Client.TFDQuery'#13#10, 'C:\rules\bde.rules' );
  B:= CatalogFromText('#convert Vcl.Graphics.TFont -> Vcl.Graphics.TFont'#13#10           , 'C:\rules\font.rules');
  Dups:= FindDuplicates(MergeCatalogs([A, B]));
  Check('catalog.dup.none', Length(Dups) = 0, Format('a clean corpus must report nothing, got %d', [Length(Dups)]));

  Check('catalog.dup.empty', Length(FindDuplicates(nil)) = 0);

  // --- the same type in two files. THE case this exists for.
  B:= CatalogFromText('#convert Bde.DBTables.TQuery -> Other.TSomethingElse'#13#10, 'C:\rules\legacy.rules');
  Cat:= MergeCatalogs([A, B]);
  Dups:= FindDuplicates(Cat);
  Check('catalog.dup.found', Length(Dups) = 1, Format('expected 1 duplicated type, got %d', [Length(Dups)]));
  if Length(Dups) = 1 then
  begin
    Check('catalog.dup.names.the.type', SameText(BareTypeName(Dups[0].FromType), 'TQuery'), Dups[0].FromType);
    // BOTH sites, not just the loser -- the fix is to move or delete one, and you
    // cannot do that without being told where both are.
    Check('catalog.dup.holds.both', Length(Dups[0].Entries) = 2, Format('expected both sites, got %d', [Length(Dups[0].Entries)]));
    Check(
      'catalog.dup.scan.order',
      (Length(Dups[0].Entries) = 2)
        and SameText(ExtractFileName(Dups[0].Entries[0].FilePath), 'bde.rules')
        and SameText(ExtractFileName(Dups[0].Entries[1].FilePath), 'legacy.rules'),
      'sites come back in scan order -- the first is what FindRuleForType picks');
  end; // if

  // --- a QUALIFIED name in one book and a BARE one in another is still a
  //     duplicate. A qualified-string comparison would miss exactly this.
  B:= CatalogFromText('#convert TQuery -> Other.TSomethingElse'#13#10, 'C:\rules\bare.rules');
  Dups:= FindDuplicates(MergeCatalogs([A, B]));
  Check('catalog.dup.bare.vs.qualified', Length(Dups) = 1, 'Bde.DBTables.TQuery and a bare TQuery are the same rule twice');

  // --- case-insensitively, as Pascal is.
  B:= CatalogFromText('#convert bde.dbtables.tquery -> Other.T'#13#10, 'C:\rules\ci.rules');
  Check('catalog.dup.ci', Length(FindDuplicates(MergeCatalogs([A, B]))) = 1);

  // --- twice in the SAME file counts too: one rule, one place, and that place
  //     cannot be the same file twice either.
  Dups:= FindDuplicates(CatalogFromText( '#convert Bde.DBTables.TQuery -> A.TOne'#13#10 + '#convert Bde.DBTables.TQuery -> A.TTwo'#13#10, 'C:\rules\same.rules'));
  Check('catalog.dup.same.file', Length(Dups) = 1, 'a type declared twice in one file is still a duplicate');
  Check('catalog.dup.same.file.both', (Length(Dups) = 1) and (Length(Dups[0].Entries) = 2));

  // --- three sites report as ONE duplicated type carrying three entries, not as
  //     two or three separate findings.
  Dups:= FindDuplicates(CatalogFromText( '#convert TQuery -> A.T1'#13#10 + '#convert TQuery -> A.T2'#13#10 + '#convert TQuery -> A.T3'#13#10, 'C:\rules\three.rules'));
  Check('catalog.dup.three.is.one.finding', Length(Dups) = 1, Format('expected 1 finding, got %d', [Length(Dups)]));
  Check('catalog.dup.three.entries', (Length(Dups) = 1) and (Length(Dups[0].Entries) = 3));

  // --- the REAL corpus must be clean. If this ever fails, the corpus is wrong,
  //     not the test.
  begin
    var Dir: string:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..\..\convrules'));
    if TDirectory.Exists(Dir) then
    begin
      var Errs: TArray<string>                                                     ;
      // Owner ruling 2026-09-20 (finding 4): several rules per class ACROSS books
      // is normal and legal -- only a SAME-book collision is a defect the real
      // corpus must stay clean of. Asserting bare FindDuplicates here would fail
      // the first time the owner legitimately adds a second campaign's rule for
      // a class already ruled in another book.
      var RealDups: TCatalogDuplicates:= SameBookDups(FindDuplicates(ScanRulesFolder(Dir, Errs)));
      var Msg: string:= ''                                                         ;
      if Length(RealDups) > 0 then
        Msg:= RealDups[0].FromType + ' in ' + ExtractFileName(RealDups[0].Entries[0].FilePath) + ' and ' + ExtractFileName(RealDups[0].Entries[1].FilePath);
      Check('catalog.dup.real.corpus.clean', Length(RealDups) = 0, Msg);
    end
    else
      Skip('catalog.dup.real.corpus.clean', 'no convrules\ folder');
  end; // begin
end; // procedure

{ Under the owner's ruling (2026-09-20), two rules for one From type in DIFFERENT
  books is normal -- convert-apply just needs a choice made, which the chooser
  gives it. Only when both sites are the SAME file does apply have no defined way
  to pick, so SameBookDups narrows FindDuplicates' full list down to that case. }
procedure TestSameBookDups;
var
  D: TCatalogDuplicates;
begin
  SetLength(D, 1);
  D[0].FromType:= 'TabcToggleBtn';
  SetLength(D[0].Entries, 2);
  D[0].Entries[0].FilePath:= 'A.rules';
  D[0].Entries[1].FilePath:= 'B.rules';
  Check('samebook.across.books.ok', Length(SameBookDups(D)) = 0, 'two books converting one class differently is legal');

  D[0].Entries[1].FilePath:= 'A.rules';
  Check('samebook.same.book.warns', Length(SameBookDups(D)) = 1, 'one book cannot convert one class two ways');

  // Windows paths are case-insensitive and can differ in separator style; a naive
  // '=' comparison would miss both and under-warn.
  D[0].Entries[0].FilePath:= 'C:\rules\A.rules';
  D[0].Entries[1].FilePath:= 'c:\rules\a.rules';
  Check('samebook.path.casing', Length(SameBookDups(D)) = 1, 'same file, different case, is still the same book');

  D[0].Entries[0].FilePath:= 'C:\rules\A.rules';
  D[0].Entries[1].FilePath:= 'C:/rules/A.rules';
  Check('samebook.path.separator', Length(SameBookDups(D)) = 1, 'same file, different separator style, is still the same book');
end; // procedure

procedure TestRuleCatalogIndex;
var
  Cat : TRuleCatalog     ;
  Back: TRuleCatalog     ;
  Txt : string           ;
  Dir : string           ;
  f   : string           ;
  Errs: TArray<string>   ;
  E   : TRuleCatalogEntry;
begin
  Cat:= CatalogFromText(RC_BOOK, 'C:\rules\bde.rules');
  Txt:= CatalogToIndexText(Cat);

  Check('catalog.index.header', StartsStr(CATALOG_INDEX_HEADER, Txt), 'the index must announce its version');

  Back:= CatalogFromIndexText(Txt);
  Check('catalog.index.roundtrip.count', Length(Back) = Length(Cat), Format('%d out, %d back', [Length(Cat), Length(Back)]));
  if (Length(Back) = 2) and (Length(Cat) = 2) then
  begin
    Check('catalog.index.roundtrip.from', Back[0].FromType = Cat[0].FromType);
    Check('catalog.index.roundtrip.to'  , Back[0].ToType   = Cat[0].ToType  );
    Check('catalog.index.roundtrip.path', Back[0].FilePath = Cat[0].FilePath);
    Check('catalog.index.roundtrip.line', Back[0].LineNo   = Cat[0].LineNo  );
  end;

  // A wrong/absent header refuses the WHOLE file. Half an index under-reports
  // coverage, which reads as "no rule yet" and invites a duplicate.
  Check(
    'catalog.index.bad.header', Length(CatalogFromIndexText('# something else'#13#10'A'#9'B'#9'C'#9'1'#13#10)) = 0, 'an unrecognised header must yield nothing, not a partial read'
  );
  Check('catalog.index.empty', Length(CatalogFromIndexText('')) = 0);
  Check('catalog.index.short.line', Length(CatalogFromIndexText(CATALOG_INDEX_HEADER + #13#10 + 'A'#9'B'#13#10)) = 0, 'a record without four fields is skipped');

  // --- folder scan, against a real temp folder.
  Dir:= TPath.Combine(TPath.GetTempPath, 'convrules_cat_' + IntToStr(GetTickCount));
  TDirectory.CreateDirectory(Dir);
  try
    f:= TPath.Combine(Dir, 'a.rules');
    TFile.WriteAllText(f, RC_BOOK);
    TFile.WriteAllText(TPath.Combine(Dir, 'notes.txt'), 'ignored');

    Cat:= ScanRulesFolder(Dir, Errs);
    Check('catalog.scan.count', Length(Cat) = 2, Format('expected 2 from one book, got %d', [Length(Cat)]));
    Check('catalog.scan.noerrors', Length(Errs) = 0);
    Check('catalog.scan.path', (Length(Cat) > 0) and SameText(Cat[0].FilePath, f), 'entries carry the real file path');
    Check('catalog.scan.ignores.other.ext', not FindRuleForType(Cat, 'ignored', E));
  finally
    TDirectory.Delete(Dir, True);
  end; // try

  Check('catalog.scan.missing.folder', Length(ScanRulesFolder(TPath.Combine(TPath.GetTempPath, 'no_such_convrules_dir'), Errs)) = 0, 'a missing folder is empty, not an exception');
end; // procedure

{ The catalog against the REAL convrules\ folder this repo ships. A synthetic book
  cannot show that ToType stays clean on headers carrying eleven trailing units,
  which is exactly the shape BDE-to-FireDAC.rules is full of. Skips on a checkout
  that has no convrules\ folder rather than failing. }
procedure TestRuleCatalogRealFolder;
var
  Dir  : string           ;
  Cat  : TRuleCatalog     ;
  Errs : TArray<string>   ;
  E    : TRuleCatalogEntry;
  Bad  : string           ;
  i    : Integer          ;
begin
  // The runner lives at <root>\src\tools\convrules-editor\tests\ -- climb 4.
  Dir:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..\..\convrules'));
  if not TDirectory.Exists(Dir) then
  begin
    Skip('catalog.real', 'no convrules\ folder at ' + Dir);
    Exit;
  end;

  Cat:= ScanRulesFolder(Dir, Errs);
  Check('catalog.real.nonempty', Length(Cat) > 0, Format('scanned %s, got %d entries', [Dir, Length(Cat)]));
  Check('catalog.real.noerrors', Length(Errs) = 0, string.Join('; ', Errs));

  // The units-leak guard, on real headers. '#convert Bde.DBTables.TTable ->
  // FireDAC.Comp.Client.TFDTable, FireDAC.Stan.Intf, ...' must yield a bare type.
  Bad:= '';
  for i:= 0 to High(Cat) do
    if (Pos(',', Cat[i].ToType) > 0) or (Pos(' ', Trim(Cat[i].ToType)) > 0) then
    begin
      Bad:= Format('%s (line %d of %s)', [Cat[i].ToType, Cat[i].LineNo, ExtractFileName(Cat[i].FilePath)]);
      Break;
    end;
  Check('catalog.real.to.is.a.type', Bad = '', 'a ToType still carries uses-units: ' + Bad);

  // Every entry must be attributable -- that is what makes a later save routable.
  Bad:= '';
  for i:= 0 to High(Cat) do
    if (Trim(Cat[i].FromType) = '') or (Cat[i].FilePath = '') or (Cat[i].LineNo <= 0) then
    begin
      Bad:= Format('entry %d is unattributable', [i]);
      Break;
    end;
  Check('catalog.real.attributable', Bad = '', Bad);

  // VARINSP.dfm carries TQuery and TTable, and the BDE book converts both -- this
  // is the exact lookup the form-types panel does to grey a row.
  Check('catalog.real.finds.TQuery', FindRuleForType(Cat, 'TQuery', E), 'the shipped BDE book converts Bde.DBTables.TQuery');
  Check('catalog.real.finds.TTable', FindRuleForType(Cat, 'TTable', E));
  Check('catalog.real.misses.TOvcTable', not FindRuleForType(Cat, 'TOvcTable', E), 'nothing converts TOvcTable yet -- it must NOT show as already ruled');
end; // procedure

{ Enum member auto-suggest. Shapes are the real ones: BDE TBatchMode -> FireDAC
  TFDBatchMoveMode (which convrules\BDE-to-FireDAC.rules:134-139 already maps by
  hand), and the Orpheus/VCL layout pair recorded in the Phase G design. }
procedure TestSuggestEnumPairs;
var
  Pairs  : TEnumPairs    ;
  Surplus: TArray<string>;
  SRC    : TArray<string>;
  Tgt    : TArray<string>;

  function TargetFor(const ASrc: string): string;
  var
    P: TEnumPair;
  begin
    Result:= '<none>';
    for P in Pairs do
      if SameText(P.FromMember, ASrc) then
        Exit(P.ToMember);
  end;

begin
  // --- the lowercase tag, which is what makes name matching work at all.
  Check('enum.tag.bde', LowercaseTagOf(['batAppend', 'batUpdate', 'batDelete']) = 'bat', LowercaseTagOf(['batAppend', 'batUpdate', 'batDelete']));
  Check('enum.tag.fd', LowercaseTagOf(['dmAppend', 'dmUpdate', 'dmAlwaysInsert']) = 'dm');
  Check('enum.tag.single', LowercaseTagOf(['ablGlyphLeft']) = 'abl', 'one member still yields its lowercase lead, not the whole name');
  Check('enum.tag.none', LowercaseTagOf(['Alpha', 'Beta']) = '', 'members with no lowercase lead have no tag');
  Check('enum.tag.empty', LowercaseTagOf([]) = '');
  Check('enum.tag.disjoint', LowercaseTagOf(['batAppend', 'dmAppend']) = '', 'no shared lead -> no tag');

  // THE TRAP: a raw common prefix of (abcOne, abcOnly) is 'abcOn', and stripping
  // that would compare 'e' with 'ly'. The tag must stop at the lowercase run.
  Check('enum.tag.stops.at.case.boundary', LowercaseTagOf(['abcOne', 'abcOnly']) = 'abc', LowercaseTagOf(['abcOne', 'abcOnly']));

  // --- the real BDE -> FireDAC pair.
  SRC:= ['batAppend', 'batUpdate', 'batAppendUpdate', 'batDelete', 'batCopy'       ];
  Tgt:= ['dmAppend' , 'dmUpdate' , 'dmAppendUpdate' , 'dmDelete' , 'dmAlwaysInsert'];
  Pairs:= SuggestEnumPairs(SRC, Tgt, Surplus);

  Check('enum.pairs.one.per.source', Length(Pairs) = 5, Format('expected 5 rows, got %d', [Length(Pairs)]));
  Check('enum.pairs.append', TargetFor('batAppend') = 'dmAppend');
  Check('enum.pairs.update', TargetFor('batUpdate') = 'dmUpdate');
  Check('enum.pairs.appendupdate', TargetFor('batAppendUpdate') = 'dmAppendUpdate', 'the longer name must not be stolen by the shorter one');
  Check('enum.pairs.delete', TargetFor('batDelete') = 'dmDelete');

  // batCopy has no dmCopy. That is the interesting answer, not a failure -- the
  // hand-written book maps it to dmAlwaysInsert, which no name rule could know.
  Check('enum.pairs.unmatched.is.blank', TargetFor('batCopy') = '', 'a source member with no name match must come back blank, not guessed');
  Check('enum.pairs.surplus.reported', (Length(Surplus) = 1) and SameText(Surplus[0], 'dmAlwaysInsert'), Format('surplus=%d: %s', [Length(Surplus), string.Join(',', Surplus)]));

  Check(
    'enum.pairs.order.preserved', (Length(Pairs) = 5) and (Pairs[0].FromMember = 'batAppend') and (Pairs[4].FromMember = 'batCopy'), 'rows come back in source declaration order');

  // --- the Orpheus/VCL layout pair from the Phase G design: 6 vs 4, 4 match.
  SRC:= ['ablGlyphLeft', 'ablGlyphRight', 'ablGlyphTop', 'ablGlyphBottom', 'ablGlyphOverlay', 'ablGlyphNone'];
  Tgt:= ['blGlyphLeft', 'blGlyphRight', 'blGlyphTop', 'blGlyphBottom'];
  Pairs:= SuggestEnumPairs(SRC, Tgt, Surplus);
  Check('enum.pairs.abc.count', Length(Pairs) = 6);
  Check('enum.pairs.abc.matched', (TargetFor('ablGlyphLeft') = 'blGlyphLeft') and (TargetFor('ablGlyphBottom') = 'blGlyphBottom'));
  Check('enum.pairs.abc.surplus.source', (TargetFor('ablGlyphOverlay') = '') and (TargetFor('ablGlyphNone') = ''), 'the two extra source members stay unmapped');
  Check('enum.pairs.abc.no.target.surplus', Length(Surplus) = 0, 'every target was used');

  // --- case-insensitivity and degenerate inputs.
  // Case-insensitivity applies to the NAME half. The tag is a LOWERCASE run by
  // definition, so an ALL-CAPS member ('DMAPPEND') correctly has no tag at all
  // and its bare name stays the whole identifier -- vary case after the tag.
  Pairs:= SuggestEnumPairs(['batAppend'], ['dmAPPEND'], Surplus);
  Check('enum.pairs.ci', (Length(Pairs) = 1) and (Pairs[0].ToMember = 'dmAPPEND'), 'matching is case-insensitive but returns the target VERBATIM');
  Pairs:= SuggestEnumPairs(['batAppend'], ['DMAPPEND'], Surplus);
  Check('enum.pairs.no.tag.no.match', Pairs[0].ToMember = '', 'an all-caps target has no lowercase tag, so its bare name is the whole name');

  Pairs:= SuggestEnumPairs([], ['dmAppend'], Surplus);
  Check('enum.pairs.no.source'            , Length(Pairs  ) = 0);
  Check('enum.pairs.no.source.all.surplus', Length(Surplus) = 1);

  Pairs:= SuggestEnumPairs(['batAppend'], [], Surplus);
  Check('enum.pairs.no.target', (Length(Pairs) = 1) and (Pairs[0].ToMember = ''));
  Check('enum.pairs.no.target.no.surplus', Length(Surplus) = 0);

  // A target may only be consumed ONCE -- two source members must not both claim
  // the same target, or the generated book would write a duplicate arm.
  // Reached only via DUPLICATE input: within one enum, members are unique and
  // share a tag, so their bare names are unique too and two of them can never
  // claim the same target. Duplicates CAN arrive from a caller, so the guard is
  // real -- and this is the input that actually exercises it.
  Pairs:= SuggestEnumPairs(['batAppend', 'batAppend'], ['dmAppend'], Surplus);
  Check(
    'enum.pairs.target.used.once', (Length(Pairs) = 2) and (Pairs[0].ToMember = 'dmAppend') and (Pairs[1].ToMember = ''),
    'a duplicated source member must not claim the same target twice');
  Check('enum.pairs.used.once.no.surplus', Length(Surplus) = 0, 'the target was consumed, so it is not surplus');
end; // begin

procedure TestOutlineClassNames;
const
  JSON =
    '[' +
    ' {"kind":"unit","name":"VARINSP","qname":"VARINSP","line":9},' +
    ' {"kind":"enum","name":"TFinalColor","qname":"VARINSP.TFinalColor","line":160},' +
    ' {"kind":"class","name":"TVarInspForm","qname":"VARINSP.TVarInspForm","line":190},' +
    ' {"kind":"class","name":"TsgDXFImageAccess","qname":"VARINSP.TsgDXFImageAccess","line":178},' +
    ' {"kind":"class","name":"tvarinspform","qname":"VARINSP.tvarinspform","line":9999},' +
    ' {"kind":"record","name":"TRectangleAround","qname":"VARINSP.TRectangleAround","line":172}' +
    ']';
var
  N : TArray<string>;
  N2: TArray<string>;
begin
  N:= ParseOutlineClassNames(JSON);
  Check('outline.classes.count', Length(N) = 2, Format('%d', [Length(N)]));
  Check('outline.classes.first', N[0] = 'TVarInspForm', N[0]);
  Check('outline.classes.order', N[1] = 'TsgDXFImageAccess', 'document order, not sorted');

  // A fresh, separate call (not the same N above) -- proves the case-insensitive
  // dedupe reliably keeps the FIRST-SEEN casing ('TVarInspForm') rather than
  // letting the later lowercase stub ('tvarinspform') win or overwrite it.
  N2:= ParseOutlineClassNames(JSON);
  Check(
    'outline.classes.dedupe.ci', (Length(N2) = 2) and (N2[0] = 'TVarInspForm'),
    'a forward stub repeats the name -- one row only, and first-seen casing must survive de-duplication');

  // The CLI prints a '(loaded defaults from ...)' preamble on some runs and not
  // others. Slicing first-'[' .. last-']' is what the IDE plugin does; without
  // it the parse fails on exactly the runs that print it.
  Check('outline.classes.preamble', Length(ParseOutlineClassNames('(loaded defaults from C:\x.json)'#13#10 + JSON)) = 2, 'CLI preamble must be tolerated');
  Check('outline.classes.trailing', Length(ParseOutlineClassNames(JSON + #13#10'note: 1 of 2 files changed')) = 2, 'trailing note must be tolerated');

  Check('outline.classes.empty.array', Length(ParseOutlineClassNames('[]')) = 0);
  Check('outline.classes.garbage', Length(ParseOutlineClassNames('not json at all')) = 0, 'never raises');
  Check('outline.classes.blank', Length(ParseOutlineClassNames('')) = 0);
  Check('outline.classes.no.classes', Length(ParseOutlineClassNames('[{"kind":"unit","name":"U"}]')) = 0, 'positive control: the parser can return empty for a real payload');

  // Well-formed brackets around MALFORMED JSON -- the hardest case for "never
  // raises": Pos('[')/LastDelimiter(']') both succeed, so ParseJSONValue is
  // actually reached and must throw into the except handler, not before it.
  Check('outline.classes.malformed.inside.brackets', Length(ParseOutlineClassNames('[{"kind": "class", "name":]')) = 0, 'invalid JSON between real brackets must be caught, not raised');
end; // procedure

{ The persistent per-unit scratch index path: stable per unit, distinct across
  units sharing a stem, and rooted under %LOCALAPPDATA%\DragLint\ConvRulesEditor. }
procedure TestScratchDbPath;
var
  A: string;
  B: string;
begin
  A:= ScratchDbPath('C:\Projects\M2022\VARINSP.PAS');
  B:= ScratchDbPath('C:\Projects\DB\ORM3\CLIENT\VARINSP.PAS');
  Check('scratchdb.stem', ContainsText(ExtractFileName(A), 'VARINSP'), A);
  Check('scratchdb.ext', SameText(ExtractFileExt(A), '.sqlite'), A);
  Check('scratchdb.stable', A = ScratchDbPath('C:\Projects\M2022\VARINSP.PAS'), 'same unit -> same DB, or the cold cost is paid every time');
  Check('scratchdb.ci', A = ScratchDbPath('c:\projects\m2022\varinsp.pas'), 'Windows paths are case-insensitive');
  Check('scratchdb.distinct', A <> B, 'two units with the SAME stem must not collide');
  Check('scratchdb.under.localappdata', ContainsText(A, 'ConvRulesEditor'), A);
  Check('scratchdb.blank', ScratchDbPath('') = '', 'no file -> no path');
end; // procedure

{ Live: OutlineClasses index-on-demand. Self-contained on purpose -- an orphan
  unit in no corpus and no manifest is exactly the shape this feature exists
  for (VARINSP is one), and it keeps the test from depending on which big
  indexes happen to exist on the machine. Proves: (1) an uncovered unit gets
  indexed on demand and answers correctly, (2) the scratch DB persists so the
  SECOND call does not pay the index cost again, (3) a unit a CONFIGURED db
  already covers is answered directly and never indexed. }
procedure TestOutlineClassesLive;
var
  Exe      : string        ;
  Eng      : TEngineAdapter;
  Covered  : TEngineAdapter;
  Classes  : TArray<string>;
  Indexed  : Boolean       ;
  Err      : string        ;
  Orphan   : string        ;
  ScratchDb: string        ;
  CopyDb   : string        ;
begin
  Exe:= ResolveExe;
  if Exe = '' then
  begin
    Skip('outline.classes.live', 'drag-lint.exe not found');
    Exit;
  end;

  Orphan:= TPath.Combine(TPath.GetTempPath, 'ConvRulesOrphanProbe.pas');
  TFile.WriteAllText(Orphan,
    'unit ConvRulesOrphanProbe;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TOrphanProbe = class(TObject)'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.'#13#10);
  ScratchDb:= ScratchDbPath(Orphan);
  CopyDb   := ScratchDb + '.covered-copy.sqlite';
  if TFile.Exists(ScratchDb) then
    TFile.Delete(ScratchDb); // start cold, or the first assertion lies
  if TFile.Exists(CopyDb) then
    TFile.Delete(CopyDb);

  Eng:= TEngineAdapter.Create(Exe, []);
  try
    Check('outline.live.orphan.ok', Eng.OutlineClasses(Orphan, Classes, Indexed, Err), Err);
    Check('outline.live.orphan.indexed', Indexed, 'an uncovered unit must be indexed on demand');
    Check('outline.live.orphan.class', (Length(Classes) = 1) and (Classes[0] = 'TOrphanProbe'), Format('%d classes', [Length(Classes)]));

    // R1.4: the scratch DB persists, so the SECOND call must not index again.
    // This is the assertion that proves the 27 s cold cost is paid once.
    Check('outline.live.orphan.warm', Eng.OutlineClasses(Orphan, Classes, Indexed, Err) and not Indexed, 'the second call must reuse the scratch DB');

    // R1.3 / A10 (2026-09-20 whole-branch review, Minor 12): this used to configure
    // Covered with the SAME scratch DB the warm call just proved above it can answer
    // from -- so a broken "resolve-dbs --in / outline against the configured DB"
    // path could never fail outline.live.covered.notindexed; it would just fall
    // through to the still-present warm scratch DB and read as covered either way.
    // Copying the scratch DB to a SECOND path and deleting the original removes that
    // fallback: if the configured-DB path were broken, OutlineClasses would have
    // nothing to fall through to at ScratchDb and would have to re-index (Indexed =
    // True) or fail (Result = False), either of which this assertion would catch.
    // Fix wave, Minor 10: TFile.Copy raises if ScratchDb is not there -- which
    // would mean outline.live.orphan.warm's own call above failed to create it,
    // an EARLIER assertion's job to catch. Guard so that surfaces as a Check
    // failure here too rather than an exception escaping this procedure and
    // aborting whatever runs after it.
    if TFile.Exists(ScratchDb) then
    begin
      TFile.Copy(ScratchDb, CopyDb);
      TFile.Delete(ScratchDb);
      Covered:= TEngineAdapter.Create(Exe, [CopyDb]);
      try
        Check('outline.live.covered.ok', Covered.OutlineClasses(Orphan, Classes, Indexed, Err), Err);
        Check('outline.live.covered.notindexed', not Indexed, 'a covered unit must never pay the index cost');
      finally
        Covered.Free;
      end;
    end
    else
      Check('outline.live.covered.setup', False, 'ScratchDb missing before the covered/warm split copy -- outline.live.orphan.warm must not have created it');
  finally
    Eng.Free;
    if TFile.Exists(Orphan) then
      TFile.Delete(Orphan);
    // A9 (2026-09-20 whole-branch review, Minor 17): the probe .pas is deleted
    // above, but its scratch DB(s) under %LOCALAPPDATA% otherwise survive this
    // test run forever.
    if TFile.Exists(ScratchDb) then
      TFile.Delete(ScratchDb);
    if TFile.Exists(CopyDb) then
      TFile.Delete(CopyDb);
  end; // try
end; // procedure

procedure TestMappingGridHooks;
var
  Book   : TArray<TRuleNode>       ;
  Blk    : TArray<TRuleNode>       ;
  Names  : TArray<string>          ;
  Conds  : TArray<TConditionalFrom>;
  Targets: TArray<string>          ;
begin
  Book:= ParseAll([
      '#mapping M from X.TStyle to cxButtons.TcxButton', '#mapping M #when Style = stOK -> Default = True, ModalResult = mrOk',
      '#mapping M #when Style = stCancel -> Cancel = True', '#mapping M #else -> ModalResult = mrNone', '#convert X.TBtn -> cxButtons.TcxButton', '#apply M']);
  Blk:= ParseAll(['#apply M']);

  Names:= AppliedMappingNames(Blk);
  Check('applied.names', (Length(Names) = 1) and (Names[0] = 'M'), 'the block applies M');

  Conds:= ConditionalFromPaths(Book, Names);
  Check('cond.one.path', Length(Conds) = 1, 'every clause reads the same From property, so there is ONE conditional leaf, got ' + IntToStr(Length(Conds)));
  Check(
    'cond.case.count', ConditionalCasesOf(Conds, 'Style') = 3,
    'two #when plus the #else are three branches of the same decision, got ' + IntToStr(ConditionalCasesOf(Conds, 'Style')));
  Check('cond.case.count.casing', ConditionalCasesOf(Conds, 'STYLE'  ) = 3, 'path matching is case-insensitive'                    );
  Check('cond.unrelated.leaf'   , ConditionalCasesOf(Conds, 'Caption') = 0, 'a leaf no mapping decides must stay freely assignable');
  Check('cond.needs.apply', Length(ConditionalFromPaths(Book, nil)) = 0, 'a mapping the block does not #apply must not claim that block''s From leaves');

  Targets:= MappedTargetPaths(Book, Names);
  Check('targets.count', Length(Targets) = 3, string.Join(',', Targets));
  Check('targets.deduped', CountOf(Targets, 'ModalResult') = 1, 'ModalResult is set by two clauses, and must be withheld from the pool once');
  Check('targets.needs.apply', Length(MappedTargetPaths(Book, nil)) = 0, 'an unapplied mapping must not take leaves out of the pool');
end; // procedure

{ Absolute path of a rule book in the repo's top-level convrules\ directory.
  The test exe lives in src\tools\convrules-editor\tests, so four levels up is the
  repo root. }
function ConvRulesCorpusPath(const AFileName: string): string;
begin
  Result:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..\..\convrules\' + AFileName));
end;

{ Conformance harness for one imported reFind rule book.

  These files are Embarcadero's OWN reFind migration instructions, committed under
  convrules\vendor\ verbatim (see docs\converter\refind-corpus.md and
  convrules\vendor\README.md). They moved out of convrules\ on 2026-09-09 because
  they carry no #convert and so contribute nothing to the rule catalog, while a
  future atomization of their #migrate lines would collide with BDE-to-FireDAC.rules
  in the duplicate report. They remain a product deliverable a user can open in the
  editor, NOT an optional fixture -- so an absent file is a FAILURE, never a Skip.

  Three assertions, and none of them may be relaxed to get green:
    * a non-trivial count of RECOGNISED (non-blank, non-comment) lines, which stops a
      parser from "passing" by classifying the whole file as blank;
    * ZERO rnkUnknown lines -- the claim under test is that our DSL is a reFind
      superset, and every unknown line is a hole in that claim;
    * byte-exact round-trip: SaveToString must reproduce the file's exact text. }
procedure CheckReFindCorpus(const AId, AFileName: string; AMinRecognised: Integer);
var
  P           : string   ;
  Txt         : string   ;
  Round       : string   ;
  FirstUnknown: string   ;
  Book        : TRuleBook;
  n           : TRuleNode;
  Unknown     : Integer  ;
  Recognised  : Integer  ;
begin
  P:= ConvRulesCorpusPath(AFileName);
  if not TFile.Exists(P) then
  begin
    Check(AId + '.present', False, 'committed corpus file is missing: ' + P);
    Exit;
  end;
  Check(AId + '.present', True);

  Txt:= TFile.ReadAllText(P, TEncoding.ASCII);
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(Txt);

    Unknown     := 0;
    Recognised  := 0;
    FirstUnknown:= '';
    for n in Book.Nodes do
      if n.Kind = rnkUnknown then
      begin
        Inc(Unknown);
        if FirstUnknown = '' then
          FirstUnknown:= n.Raw;
      end
    else if not (n.Kind in [rnkBlank, rnkComment]) then
      Inc(Recognised);

    Check(AId + '.recognised.nontrivial', Recognised >= AMinRecognised, Format('%d recognised lines, want >= %d', [Recognised, AMinRecognised]));
    Check(AId + '.no.unknown', Unknown = 0, Format('%d unknown line(s); first: "%s"', [Unknown, FirstUnknown]));

    Round:= Book.SaveToString;
    Check(AId + '.roundtrip', Round = Txt, Format('round-trip altered the corpus (got %d chars, want %d)', [Length(Round), Length(Txt)]));
  finally
    Book.Free;
  end; // try
end; // procedure

{ Task 9: our DSL claims to be a reFind SUPERSET. This measures that claim against
  Embarcadero's two shipped reFind instruction files rather than invented input.

  READ THE LIMITS before trusting the green:
  * '.roundtrip' proves line-split / line-ending fidelity ONLY. TRuleNode.Emit returns
    Raw verbatim whenever Dirty is False, and LoadFromString never sets Dirty, so the
    round-trip cannot exercise ANY field reconstruction -- for #migrate exactly as much
    as for rnkPcre. TestReFindCorpusReconstructs is the test that does.
  * '.recognised.nontrivial' is met by line SHAPE, not by comprehension: for the rename
    corpus every non-blank line contains ' -> ', so the threshold is satisfied by the
    file format alone.
  * '.no.unknown' is the only assertion with real grammar content, and its strength
    differs per file -- keyword dispatch for the BDE corpus, an unanchored catch-all
    for the rename corpus. See docs\converter\refind-corpus.md. }
procedure TestReFindCorpusLoads;
begin
  // 69 directives (#unuse / #remove / #remove DFM: / #migrate) across 77 lines.
  CheckReFindCorpus('refind.bde', 'vendor\FireDAC_Migrate_BDE.rules', 20);
  // 197 bare 'old -> new' unit renames -- reFind's plain find/replace form.
  CheckReFindCorpus('refind.units', 'vendor\FireDAC_Rename_Units.rules', 20);
end;

{ The kinds TRuleNode.Emit rebuilds FROM ITS TYPED FIELDS when Dirty. Everything else
  (rnkMigrate, rnkPcre, rnkComment, rnkBlank, rnkUnknown) falls to Emit's else branch
  and returns Raw whatever Dirty says. }
const
  RECONSTRUCTING_KINDS = [rnkConvert, rnkLink, rnkDefault, rnkIgnore, rnkRemove, rnkUnuse, rnkUse, rnkUseSwap, rnkNote, rnkMapping, rnkApply];

  { Task 9 follow-up: make the BDE corpus prove something the plain round-trip cannot.

  Marking a node Dirty forces Emit to REBUILD the line out of the fields the parser
  decomposed it into, instead of echoing Raw. Doing that to the real corpus and getting
  the original bytes back is genuine evidence that parse and emit are inverses for those
  directive forms -- which is what "superset of reFind" has to mean in practice.

  Deliberately scoped to the kinds that HAVE a reconstruction path: dirtying a
  raw-only kind would prove nothing while making the check look broader than it is.
  The third assertion pins the known gap so it cannot close silently. }
procedure TestReFindCorpusReconstructs;
var
  P          : string   ;
  Txt        : string   ;
  Rebuilt    : string   ;
  Book       : TRuleBook;
  n          : TRuleNode;
  FirstUnuse : TRuleNode;
  Rebuildable: Integer  ;
  Migrates   : Integer  ;
  Bare       : Integer  ;
begin
  P:= ConvRulesCorpusPath('vendor\FireDAC_Migrate_BDE.rules');
  if not TFile.Exists(P) then
  begin
    Check('refind.bde.reconstruct.present', False, 'committed corpus file is missing: ' + P);
    Exit;
  end;

  Txt:= TFile.ReadAllText(P, TEncoding.ASCII);
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(Txt);

    Rebuildable:= 0;
    Migrates   := 0;
    Bare       := 0;
    FirstUnuse:= nil;
    for n in Book.Nodes do
    begin
      if n.Kind in RECONSTRUCTING_KINDS then
      begin
        Inc(Rebuildable);
        n.Dirty:= True; // force Emit down the field-reconstruction path
        if (n.Kind = rnkUnuse) and (FirstUnuse = nil) then
          FirstUnuse:= n;
      end;
      if n.Kind = rnkMigrate then
      begin
        Inc(Migrates);
        // A decomposed #migrate would have filled these; none of them does.
        if (n.FromType = '') and (n.ToType = '') and (n.Units = '') then
          Inc(Bare);
      end;
    end; // for

    { 6 x #unuse + 2 x #remove + 1 x #remove DFM: = 9 lines with a real parse->emit
      inverse to check. Small, but it is the honest number. }
    Check('refind.bde.reconstruct.count', Rebuildable >= 9, Format('%d reconstructable nodes, want >= 9', [Rebuildable]));

    Rebuilt:= Book.SaveToString;
    Check(
      'refind.bde.reconstruct.exact', Rebuilt = Txt,
      Format('re-emitting %d nodes from their parsed fields did not reproduce the corpus ' + '(got %d chars, want %d)', [Rebuildable, Length(Rebuilt), Length(Txt)]));

    { GAP, pinned: #migrate is recognised but NOT decomposed -- ParseLine sets only Kind
      and Raw, so Emit passes it straight through and all 60 of the corpus's #migrate
      lines round-trip vacuously. If someone teaches the parser to split #migrate, this
      check fails on purpose: update it AND docs\converter\refind-corpus.md together. }
    Check('refind.bde.migrate.notdecomposed', (Migrates >= 60) and (Bare = Migrates), Format('%d of %d #migrate nodes carry no parsed fields', [Bare, Migrates]));

    { Sensitivity guard: '.reconstruct.exact' would also pass if Dirty were ignored and
      every node echoed Raw. Perturb one parsed FIELD -- not Raw -- and the output must
      change. If it does not, the reconstruction path is dead and the check above is
      vacuous. }
    if FirstUnuse = nil then
      Check('refind.bde.reconstruct.live', False, 'no rnkUnuse node to perturb')
    else
    begin
      FirstUnuse.UnuseUnit:= 'ZZZ.Sentinel';
      Rebuilt:= Book.SaveToString;
      Check(
        'refind.bde.reconstruct.live', (Rebuilt <> Txt) and (Pos('#unuse ZZZ.Sentinel', Rebuilt) > 0),
        'editing a parsed field did not change the emitted text -- Emit ignored Dirty');
    end;
  finally
    Book.Free;
  end; // try
end; // procedure

{ convrules\BDE-to-FireDAC.rules is the assembled conversion LIBRARY: the BDE corpus
  re-expressed as #convert blocks with their property links filled in, machine-written
  by replaying the editor's own Auto-Match rule against drag-lint property trees.

  It is a product deliverable a user opens and edits, so -- exactly like the two
  imported reFind books -- an absent file is a FAILURE, never a Skip. What is pinned
  here are the invariants that must survive ANY edit the user makes, NOT the current
  block/link counts (those are expected to move as they work through it):

    * it loads with ZERO rnkUnknown lines;
    * SaveToString reproduces it byte for byte;
    * every #convert block "maps something", i.e. carries at least one
      #link / #apply / #ignore. This is the one that earns its keep: a block that
      maps nothing is SILENTLY DROPPED on save (TRuleBook.BlockMapsSomething, and
      docs\converter\convrules-dsl.md "Known limits" #3), so a library whose blocks
      were all #note would look fine and evaporate the first time it was saved. }
procedure TestConversionLibraryLoads;
var
  P   : string         ;
  Txt : string         ;
  Book: TRuleBook      ;
  Hdrs: TArray<Integer>;
  H   : Integer        ;
  Bad : Integer        ;
begin
  { The recognised-line floor is deliberately far below what the file carries today
    (~300 directives): this is a working document meant to be cut down, and a tight
    threshold would fail on legitimate editing rather than on a parser regression. }
  CheckReFindCorpus('convlib.bde2fd', 'BDE-to-FireDAC.rules', 50);

  P:= ConvRulesCorpusPath('BDE-to-FireDAC.rules');
  if not TFile.Exists(P) then Exit; // already reported by CheckReFindCorpus
  Txt:= TFile.ReadAllText(P, TEncoding.ASCII);
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(Txt);
    Hdrs:= Book.ConvertHeaders;
    Check('convlib.bde2fd.blocks', Length(Hdrs) > 0, 'no #convert block parsed');
    Bad:= 0;
    for H in Hdrs do
      if not TRuleBook.BlockMapsSomething(Book.NodesInBlock(H)) then
        Inc(Bad);
    Check('convlib.bde2fd.blocks.survive.save', Bad = 0, Format('%d of %d #convert block(s) map nothing and would be dropped on save', [Bad, Length(Hdrs)]));
  finally
    Book.Free;
  end; // try
end; // procedure

{ The library is almost entirely made of kinds that DO reconstruct (#convert, #link,
  #note, #mapping, #apply, #unuse, #remove), which makes it a far stronger parse/emit
  inverse witness than the reFind corpus -- there the honest number was 9 lines, here
  it is the whole file. Same shape as TestReFindCorpusReconstructs, including its
  sensitivity guard, because '.exact' alone would also pass if Dirty were ignored. }
procedure TestConversionLibraryReconstructs;
var
  P          : string   ;
  Txt        : string   ;
  Rebuilt    : string   ;
  Book       : TRuleBook;
  n          : TRuleNode;
  FirstLink  : TRuleNode;
  Rebuildable: Integer  ;
begin
  P:= ConvRulesCorpusPath('BDE-to-FireDAC.rules');
  if not TFile.Exists(P) then
  begin
    Check('convlib.bde2fd.reconstruct.present', False, 'library file is missing: ' + P);
    Exit;
  end;

  Txt:= TFile.ReadAllText(P, TEncoding.ASCII);
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(Txt);
    Rebuildable:= 0;
    FirstLink:= nil;
    for n in Book.Nodes do
      if n.Kind in RECONSTRUCTING_KINDS then
      begin
        Inc(Rebuildable);
        n.Dirty:= True;
        if (n.Kind = rnkLink) and (FirstLink = nil) then
          FirstLink:= n;
      end;

    Check('convlib.bde2fd.reconstruct.count', Rebuildable >= 50, Format('%d reconstructable nodes, want >= 50', [Rebuildable]));
    Rebuilt:= Book.SaveToString;
    Check(
      'convlib.bde2fd.reconstruct.exact', Rebuilt = Txt,
      Format('re-emitting %d nodes from their parsed fields did not reproduce the ' + 'library (got %d chars, want %d) -- the file is no longer canonical DSL', [Rebuildable, Length(Rebuilt), Length(Txt)])
    );

    if FirstLink = nil then
      Check('convlib.bde2fd.reconstruct.live', False, 'no rnkLink node to perturb')
    else
    begin
      FirstLink.LinkTo:= 'ZZZ.Sentinel';
      Rebuilt:= Book.SaveToString;
      Check(
        'convlib.bde2fd.reconstruct.live', (Rebuilt <> Txt) and (Pos('#link ZZZ.Sentinel <- ', Rebuilt) > 0),
        'editing a parsed field did not change the emitted text -- Emit ignored Dirty');
    end;
  finally
    Book.Free;
  end; // try
end; // procedure

{ The silent-damage guard for the conversion library.

  '#remove <P>' is FILE-SCOPED and takes a BARE property name -- unlike #migrate it has
  no '<Class>:' qualifier -- so it strips P from EVERY component in the converted file.
  Emitting one for a property that some OTHER #convert block legitimately reads would
  destroy that block's mapping, and nothing in the DSL would complain. This asserts the
  invariant the library is built to: no plain #remove names a property that any #link
  anywhere takes as its SOURCE (directly, or as the root of a dotted source path, since
  removing Params also removes Params.Items.Name).

  '#remove DFM: <P>' is deliberately EXCLUDED from the check, because it is a different
  statement: it drops only the value persisted in the .dfm and KEEPS the property in
  code. The corpus's '#remove DFM: Origin' coexists with '#link Origin <- Origin' on
  purpose -- Origin is the one inherited Data.DB.TField.Origin, carried by both
  Data.DB.TAutoIncField and FireDAC.Comp.DataSet.TFDAutoIncField (verified against
  library-Win64), so the link is real while the DFM remove only discards a stale
  BDE-format value. Promoting that line to a plain '#remove Origin' WOULD break the
  link -- and this test fails if anyone does, which is the point. }
procedure TestConversionLibraryRemovesAreSafe;
var
  P   : string   ;
  Txt : string   ;
  Bad : string   ;
  Book: TRuleBook;
  n   : TRuleNode;
  L2  : TRuleNode;
  SRC : string   ;
  Prop: string   ;
  Dot : Integer  ;
  NBad: Integer  ;
begin
  P:= ConvRulesCorpusPath('BDE-to-FireDAC.rules');
  if not TFile.Exists(P) then
  begin
    Check('convlib.bde2fd.removes.present', False, 'library file is missing: ' + P);
    Exit;
  end;

  Txt:= TFile.ReadAllText(P, TEncoding.ASCII);
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(Txt);
    NBad:= 0;
    Bad := '';
    for n in Book.Nodes do
    begin
      if (n.Kind <> rnkRemove) or n.RemoveDfmOnly then
        Continue;
      Prop:= Trim(n.RemoveProp);
      if Prop = '' then
        Continue;
      for L2 in Book.Nodes do
      begin
        if L2.Kind <> rnkLink then
          Continue;
        SRC:= Trim(L2.LinkFrom);
        Dot:= Pos('.', SRC);
        if Dot > 0 then
          SRC:= Copy(SRC, 1, Dot - 1);
        if SameText(SRC, Prop) then
        begin
          Inc(NBad);
          if Bad = '' then
            Bad:= Format('#remove %s vs #link %s <- %s', [Prop, L2.LinkTo, L2.LinkFrom]);
        end;
      end; // for
    end; // for
    Check('convlib.bde2fd.removes.dont.strip.links', NBad = 0, Format('%d file-scope #remove/#link collision(s); first: %s', [NBad, Bad]));
  finally
    Book.Free;
  end; // try
end; // procedure

{ Property name a '#note - NEAR-MISS: <P> ...' line names, or '' when the note is not
  a NEAR-MISS note. The name runs to the first blank or '('. }
function NearMissProp(const ANote: string): string;
const
  NEAR_MISS_TAG = 'NEAR-MISS:';
var
  At : Integer;
  Rest: string;
  Stop: Integer;
begin
  Result:= '';
  At:= Pos(NEAR_MISS_TAG, ANote);
  if At = 0 then
    Exit;
  Rest:= TrimLeft(Copy(ANote, At + Length(NEAR_MISS_TAG), MaxInt));
  Stop:= 1;
  while (Stop <= Length(Rest)) and not CharInSet(Rest[Stop], [' ', '(']) do
    Inc(Stop);
  Result:= Copy(Rest, 1, Stop - 1);
end;

{ Every NEAR-MISS property the book silences, as 'Block:Prop' entries joined by ', '
  ('' = none); ANear receives the number of NEAR-MISS notes seen.

  Silencing has three forms: an #ignore in the SAME #convert block as the note; a
  file-scope #ignore (before the first #convert) naming it; and a '#remove <P>' or
  '#remove DFM: <P>' whose root names it. #remove takes a bare name and acts on EVERY
  component, wherever it is written -- a #remove inside a #convert block is still
  file-scoped in this DSL -- so every #remove is matched against the NEAR-MISS
  properties of EVERY block, as is a file-scope #ignore. The DFM: form counts here,
  unlike in TestConversionLibraryRemovesAreSafe: it drops the persisted .dfm value,
  and losing TableName's .dfm value IS the defect this guard exists for. }
function NearMissSilenced(const AText: string; out ANear: Integer): string;
var
  Book     : TRuleBook  ;
  n        : TRuleNode  ;
  NearProps: TStringList;
  AllNear  : TStringList;
  Ignored  : TStringList;
  FileScope: TStringList;
  Silenced : TStringList;
  Prop     : string     ;
  Block    : string     ;
  S        : string     ;
  Dot      : Integer    ;
  InBlock  : Boolean    ;

  procedure CloseBlock;
  var
    Q: string;
  begin
    for Q in NearProps do
      if Ignored.IndexOf(Q) >= 0 then
        Silenced.Add(Block + ':' + Q);
    NearProps.Clear;
    Ignored.Clear;
  end;

begin
  ANear  := 0;
  Block  := '(file scope)';
  InBlock:= False;
  Book     := TRuleBook.Create;
  NearProps:= TStringList.Create;
  AllNear  := TStringList.Create;
  Ignored  := TStringList.Create;
  FileScope:= TStringList.Create;
  Silenced := TStringList.Create;
  try
    NearProps.CaseSensitive:= False;
    AllNear.CaseSensitive  := False;
    Ignored.CaseSensitive  := False;
    FileScope.CaseSensitive:= False;
    Book.LoadFromString(AText);
    for n in Book.Nodes do
      case n.Kind of
        rnkConvert:
          begin
            CloseBlock;
            Block  := Trim(n.FromType);
            InBlock:= True;
          end;
        rnkNote:
          begin
            Prop:= NearMissProp(n.NoteText);
            if Prop <> '' then
            begin
              Inc(ANear);
              NearProps.Add(Prop);
              AllNear.Add(Prop);
            end;
          end;
        rnkIgnore:
          if InBlock then
            Ignored.Add(Trim(n.IgnorePath))
          else
            FileScope.Add('#ignore ' + Trim(n.IgnorePath));
        rnkRemove:
          begin
            Prop:= Trim(n.RemoveProp);
            Dot := Pos('.', Prop);
            if Dot > 0 then
              Prop:= Copy(Prop, 1, Dot - 1);
            if Prop <> '' then
              FileScope.Add(IfThen(n.RemoveDfmOnly, '#remove DFM: ', '#remove ') + Prop);
          end;
      end; // case
    CloseBlock;
    for S in FileScope do
      if AllNear.IndexOf(Copy(S, LastDelimiter(' ', S) + 1, MaxInt)) >= 0 then
        Silenced.Add('(file scope ' + S + ')');
    Result:= string.Join(', ', Silenced.ToStringArray);
  finally
    Silenced.Free;
    FileScope.Free;
    Ignored.Free;
    AllNear.Free;
    NearProps.Free;
    Book.Free;
  end; // try
end;

{ The NEAR-MISS-as-#ignore guard for the conversion library.

  A '#note - NEAR-MISS: <P>' says the TARGET still has <P> and the property is an
  unresolved MAPPING. Commit 0d16ffef nonetheless also emitted '#ignore <P>' for every
  one of them, and #ignore is exactly what silences the engine's unlinked-property
  warning -- so 'TableName' was dropped from every converted TFDTable without a word.
  Invariant: no NEAR-MISS property is silenced -- not by an #ignore in its block, not
  by a file-scope #ignore, not by a bare file-scope #remove (NearMissSilenced). It must
  be either #link'd or left bare so the engine reports it. The positive control pins
  the NEAR-MISS note count, and two in-memory variants of the book (a preamble
  '#remove TableName', a file-scope '#ignore TableName') must each be caught. }
procedure TestConversionLibraryNearMissNotIgnored;
const
  NEAR_MISS_NOTES = 13;
  PREAMBLE_ANCHOR = '#remove PrivateDir' + sLineBreak;
var
  P     : string ;
  Txt   : string ;
  Got   : string ;
  NNear : Integer;
begin
  P:= ConvRulesCorpusPath('BDE-to-FireDAC.rules');
  if not TFile.Exists(P) then
  begin
    Check('convlib.bde2fd.near.miss.present', False, 'library file is missing: ' + P);
    Exit;
  end;

  Txt:= TFile.ReadAllText(P, TEncoding.ASCII);
  Got:= NearMissSilenced(Txt, NNear);
  Check(
    'convlib.bde2fd.near.miss.found', NNear = NEAR_MISS_NOTES,
    Format('%d NEAR-MISS note(s), want %d -- a changed count must be a deliberate edit of NEAR_MISS_NOTES', [NNear, NEAR_MISS_NOTES]));
  Check('convlib.bde2fd.near.miss.not.ignored', Got = '', 'NEAR-MISS propert(ies) silenced: ' + Got);

  Check('convlib.bde2fd.near.miss.anchor', Pos(PREAMBLE_ANCHOR, Txt) > 0, 'the preamble anchor line is gone: ' + Trim(PREAMBLE_ANCHOR));
  Got:= NearMissSilenced(StringReplace(Txt, PREAMBLE_ANCHOR, PREAMBLE_ANCHOR + '#remove TableName' + sLineBreak, []), NNear);
  Check('convlib.bde2fd.near.miss.catches.file.remove', Pos('(file scope #remove TableName)', Got) > 0, 'a preamble #remove TableName was not caught: ' + Got);
  Got:= NearMissSilenced(StringReplace(Txt, PREAMBLE_ANCHOR, PREAMBLE_ANCHOR + '#remove DFM: TableName' + sLineBreak, []), NNear);
  Check('convlib.bde2fd.near.miss.catches.file.remove.dfm', Pos('(file scope #remove DFM: TableName)', Got) > 0, 'a preamble #remove DFM: TableName was not caught: ' + Got);
  Got:= NearMissSilenced(StringReplace(Txt, PREAMBLE_ANCHOR, PREAMBLE_ANCHOR + '#ignore TableName' + sLineBreak, []), NNear);
  Check('convlib.bde2fd.near.miss.catches.file.ignore', Pos('(file scope #ignore TableName)', Got) > 0, 'a file-scope #ignore TableName was not caught: ' + Got);
end; // procedure

function HarvestNames(const AUnits: TArray<THarvestedUnit>): string;
var
  Names: TArray<string>;
  i    : Integer;
begin
  SetLength(Names, Length(AUnits));
  for i:= 0 to High(AUnits) do
    Names[i]:= AUnits[i].UnitName;
  Result:= string.Join(',', Names);
end;

procedure TestUsesHarvestText;
var
  R: TArray<THarvestedUnit>;
begin
  R:= HarvestText('uses Forms, DB {comment, Fake}, Foo in ''Foo.pas'';');
  Check('harvest.text.uses.names', HarvestNames(R) = 'Forms,DB,Foo', HarvestNames(R));
  Check('harvest.text.uses.usedby', (Length(R) = 3) and (R[0].UsedBy = PASTED_SOURCE), HarvestNames(R));
  Check('harvest.text.uses.nosection', (Length(R) = 3) and (R[0].Section = ''), HarvestNames(R));

  R:= HarvestText('Forms, Vcl.Dialogs; DB' + #13#10 + 'Data.DB');
  Check('harvest.text.list.names', HarvestNames(R) = 'Forms,Vcl.Dialogs,DB,Data.DB', HarvestNames(R));

  // Prose: '3' (number), 'units:' (colon) and '12x.' (trailing dot) are not identifiers.
  R:= HarvestText('Replace these 3 units: Forms and 12x.');
  Check('harvest.text.list.drops.nonidents', HarvestNames(R) = 'Replace,these,Forms,and', HarvestNames(R));

  R:= HarvestText('Forms forms FORMS');
  Check('harvest.text.dedup.nocase', HarvestNames(R) = 'Forms', HarvestNames(R));

  R:= HarvestText('');
  Check('harvest.text.empty', Length(R) = 0, IntToStr(Length(R)));

  // A .dpr uses-clause selection WITHOUT the keyword (ruling R14): the `in` word,
  // the quoted path and both comment styles must not become units.
  R:= HarvestText('U1 in ''U1.pas'' {Form1},' + #13#10 + '  Sub.U2 in ''..\Sub\U2.pas'', // old DM' + #13#10 + '  Vcl.Forms');
  Check('harvest.text.dpr.fragment', HarvestNames(R) = 'U1,Sub.U2,Vcl.Forms', HarvestNames(R));
  R:= HarvestText('A IN ''a.pas'' (* Old, Junk *), B');
  Check('harvest.text.list.strips.paren.comment.and.IN', HarvestNames(R) = 'A,B', HarvestNames(R));
end;

procedure TestDprMembers;
const
  DPR =
    'program App;' + #13#10 +
    'uses' + #13#10 +
    '  Vcl.Forms,' + #13#10 +
    '  U1 in ''U1.pas'' {Form1},' + #13#10 +
    '  Sub.U2 in ''..\Sub\U2.pas'' {dm: TDataModule};' + #13#10 +
    'begin' + #13#10 +
    'end.';
var
  M: TArray<TDprMember>;
begin
  M:= ReadDprMembers(DPR, 'C:\P\App');
  Check('dpr.members.count', Length(M) = 3, IntToStr(Length(M)));
  if Length(M) <> 3 then
    Exit;
  Check('dpr.members.plain.name', M[0].UnitName = 'Vcl.Forms', M[0].UnitName);
  Check('dpr.members.plain.nopath', M[0].FilePath = '', M[0].FilePath);
  Check('dpr.members.in.path', SameText(M[1].FilePath, 'C:\P\App\U1.pas'), M[1].FilePath);
  Check('dpr.members.dotted.relative', (M[2].UnitName = 'Sub.U2') and SameText(M[2].FilePath, 'C:\P\Sub\U2.pas'), M[2].UnitName + ' ' + M[2].FilePath);
end;

procedure TestHarvestMergeAndFlag;
var
  A: TArray<THarvestedUnit>;
  B: TArray<THarvestedUnit>;
  R: TArray<THarvestedUnit>;
  H: THarvestedUnit;
begin
  H.UnitName:= 'Forms';
  H.Section := 'interface';
  H.UsedBy  := 'U1';
  A:= [H];
  H.UnitName:= 'forms';
  H.UsedBy  := 'U2';
  B:= [H];
  H.UnitName:= 'DB';
  H.Section := '';
  H.UsedBy  := PASTED_SOURCE;
  B:= B + [H];
  R:= MergeHarvest(A, B);
  Check('harvest.merge.nocase', HarvestNames(R) = 'Forms,DB', HarvestNames(R));
  Check('harvest.merge.first.kept', (Length(R) = 2) and (R[0].UsedBy = 'U1'), HarvestNames(R));
  Check('harvest.indexof.nocase', IndexOfUnit(R, 'db') = 1, IntToStr(IndexOfUnit(R, 'db')));
  Check('harvest.without', HarvestNames(WithoutUnit(R, 'FORMS')) = 'DB', HarvestNames(WithoutUnit(R, 'FORMS')));
  if Length(R) <> 2 then
    Exit;
  Check('harvest.flag.section', HarvestFlagText(R[0]) = 'interface, U1', HarvestFlagText(R[0]));
  Check('harvest.flag.nosection', HarvestFlagText(R[1]) = PASTED_SOURCE, HarvestFlagText(R[1]));
end;

procedure TestProjectSettings;
const
  DPROJ =
    '<Project>' + #13#10 +
    '<PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup>' + #13#10 +
    '<PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">' + #13#10 +
    '  <Base>true</Base>' + #13#10 +
    '</PropertyGroup>' + #13#10 +
    '<PropertyGroup Condition="''$(Base)''!=''''">' + #13#10 +
    '  <DCC_Namespace>System;Data;Vcl;$(DCC_Namespace)</DCC_Namespace>' + #13#10 +
    '  <DCC_UnitSearchPath>..\Common;.\;$(BDS)\lib;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>' + #13#10 +
    '</PropertyGroup>' + #13#10 +
    '<PropertyGroup Condition="''$(Base_Win32)''!=''''">' + #13#10 +
    '  <DCC_Namespace>Winapi;Bde;$(DCC_Namespace)</DCC_Namespace>' + #13#10 +
    '</PropertyGroup>' + #13#10 +
    '<PropertyGroup Condition="''$(Base_Win64)''!=''''">' + #13#10 +
    '  <DCC_Namespace>Winapi;$(DCC_Namespace)</DCC_Namespace>' + #13#10 +
    '</PropertyGroup>' + #13#10 +
    '<PropertyGroup Condition="''$(Cfg_1)''!=''''">' + #13#10 +
    '  <DCC_UnitSearchPath>C:\CfgOnly;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>' + #13#10 +
    '</PropertyGroup>' + #13#10 +
    '</Project>';
var
  S: TProjectSettings;
begin
  S:= ReadProjectSettings(DPROJ, 'C:\P\App', cpWin64);
  Check('dproj.mainsource', SameText(S.MainSource, 'C:\P\App\App.dpr'), S.MainSource);
  Check('dproj.projectdir', SameText(S.ProjectDir, 'C:\P\App'), S.ProjectDir);
  Check('dproj.win64.scopes.inherit', string.Join(';', S.Scopes) = 'Winapi;System;Data;Vcl', string.Join(';', S.Scopes));
  Check('dproj.searchpath.relative', SameText(string.Join(';', S.SearchPath), 'C:\P\Common;C:\P\App'), string.Join(';', S.SearchPath));
  Check('dproj.searchpath.macro.skipped', string.Join(';', S.Skipped) = '$(BDS)\lib', string.Join(';', S.Skipped));
  Check('dproj.cfg.groups.ignored', Pos('CFGONLY', UpperCase(string.Join(';', S.SearchPath))) = 0, string.Join(';', S.SearchPath));
  S:= ReadProjectSettings(DPROJ, 'C:\P\App', cpWin32);
  Check('dproj.win32.scopes.bde', string.Join(';', S.Scopes) = 'Winapi;Bde;System;Data;Vcl', string.Join(';', S.Scopes));
  S:= ReadProjectSettings(DPROJ, 'C:\P\App', cpBoth);
  Check('dproj.both.is.win64', string.Join(';', S.Scopes) = 'Winapi;System;Data;Vcl', string.Join(';', S.Scopes));
  S:= ReadProjectSettings('<Project></Project>', 'C:\P\App', cpWin64);
  Check('dproj.no.mainsource', S.MainSource = '', S.MainSource);
end;

procedure TestProjectFileForDb;
begin
  Check('dbproject.drag.folder', SameText(ProjectFileForDb('C:\P\App\_D-RAG\App.sqlite'), 'C:\P\App\App.dproj'), ProjectFileForDb('C:\P\App\_D-RAG\App.sqlite'));
  Check('dbproject.other.folder', ProjectFileForDb('C:\P\App\App.sqlite') = '', ProjectFileForDb('C:\P\App\App.sqlite'));
  Check('dbproject.empty', ProjectFileForDb('') = '', '');
end;

procedure TestHarvestFiles;
var
  Dir : string;
  R   : TArray<THarvestedUnit>;
  Errs: TArray<string>;
  i   : Integer;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'convrules-harvest-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'App.dproj'), '<Project><PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup></Project>', TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'App.dpr'),
      'program App;' + #13#10 + 'uses' + #13#10 + '  Vcl.Forms,' + #13#10 + '  U1 in ''U1.pas'',' + #13#10 + '  Gone in ''Gone.pas'';' + #13#10 + 'begin end.', TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'U1.pas'),
      'unit U1;' + #13#10 + 'interface' + #13#10 + 'uses DB, Forms;' + #13#10 + 'implementation' + #13#10 + 'uses DBTables;' + #13#10 + 'end.', TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'notes.txt'), 'x', TEncoding.ASCII);

    R:= HarvestFiles([TPath.Combine(Dir, 'App.dproj'), TPath.Combine(Dir, 'notes.txt')], Errs);
    Check('harvest.files.dproj.names', HarvestNames(R) = 'Vcl.Forms,U1,Gone,DB,Forms,DBTables', HarvestNames(R));
    Check('harvest.files.dpr.usedby', (Length(R) > 0) and (R[0].UsedBy = 'App') and (R[0].Section = ''), HarvestNames(R));
    i:= IndexOfUnit(R, 'DBTables');
    Check('harvest.files.member.section', (i >= 0) and (R[i].Section = 'implementation') and (R[i].UsedBy = 'U1'), IntToStr(i));
    Check('harvest.files.member.gone.reported', (Length(Errs) = 2) and (Pos('Gone', Errs[0]) > 0), string.Join(' | ', Errs));
    Check('harvest.files.other.ext.reported', (Length(Errs) = 2) and (Pos('notes.txt', Errs[1]) > 0), string.Join(' | ', Errs));

    R:= HarvestFiles([TPath.Combine(Dir, 'U1.pas')], Errs);
    Check('harvest.files.pas', (HarvestNames(R) = 'DB,Forms,DBTables') and (Length(Errs) = 0), HarvestNames(R));

    R:= HarvestFiles([TPath.Combine(Dir, 'NoSuch.pas')], Errs);
    Check('harvest.files.unreadable.reported', (Length(R) = 0) and (Length(Errs) = 1), string.Join(' | ', Errs));
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

function FixtureSettings(APlatform: TConvPlatform): TProjectSettings;
begin
  Result.ProjectDir:= 'C:\P\App';
  Result.MainSource:= 'C:\P\App\App.dpr';
  Result.SearchPath:= ['C:\P\Common'];
  if APlatform = cpWin32 then
    Result.Scopes:= ['Winapi', 'Bde', 'System', 'Data', 'Vcl']
  else
    Result.Scopes:= ['Winapi', 'System', 'Data', 'Vcl'];
  Result.Skipped:= nil;
end;

procedure TestUnitResolver;
var
  Files  : TArray<string>;
  Probe  : TFileProbe;
  Members: TArray<TDprMember>;
  M      : TDprMember;
  Plain  : TDprMember;
  Lib    : TArray<string>;
  R      : TDestinationResolver;
  S      : TUnitStatus;
begin
  Files:= ['C:\P\App\Local.pas', 'C:\P\Common\Shared.dcu'];
  Probe:= function(const APath: string): Boolean
    begin
      Result:= IndexText(APath, Files) >= 0;
    end;
  M.UnitName:= 'DMain';
  M.FilePath:= 'C:\P\App\DMain.pas';
  Members:= [M];
  Lib:= ['Vcl.Forms', 'Data.DB', 'System.SysUtils', 'Bde.DBTables', 'Local', 'Winapi.Foo', 'System.Foo'];

  R:= TDestinationResolver.Create(FixtureSettings(cpWin64), Members, Lib, Probe);
  try
    S:= R.Classify('DMain');
    Check('resolver.member', (S.Kind = uskProject) and SameText(S.Resolved, 'C:\P\App\DMain.pas'), StatusText(S) + ' ' + S.Resolved);
    S:= R.Classify('Local');
    Check('resolver.project.before.library', (S.Kind = uskProject) and SameText(S.Resolved, 'C:\P\App\Local.pas'), StatusText(S));
    S:= R.Classify('Shared');
    Check('resolver.searchpath.dcu', S.Kind = uskProject, StatusText(S));
    S:= R.Classify('Vcl.Forms');
    Check('resolver.library', S.Kind = uskLibrary, StatusText(S));
    S:= R.Classify('Forms');
    Check('resolver.viascope', (S.Kind = uskViaScope) and (S.Resolved = 'Vcl.Forms'), StatusText(S));
    Check('resolver.viascope.text', StatusText(S) = 'via scope -> Vcl.Forms', StatusText(S));
    S:= R.Classify('forms');
    Check('resolver.nocase', (S.Kind = uskViaScope) and SameText(S.Resolved, 'Vcl.Forms'), StatusText(S));
    S:= R.Classify('Foo');
    Check('resolver.scope.order', S.Resolved = 'Winapi.Foo', S.Resolved);
    S:= R.Classify('DBTables');
    Check('resolver.win64.dbtables.missing', S.Kind = uskMissing, StatusText(S));
    Check('resolver.missing.text', StatusText(S) = STATUS_MISSING_TEXT, StatusText(S));
  finally
    R.Free;
  end;

  R:= TDestinationResolver.Create(FixtureSettings(cpWin32), Members, Lib, Probe);
  try
    S:= R.Classify('DBTables');
    Check('resolver.win32.dbtables.viascope', (S.Kind = uskViaScope) and (S.Resolved = 'Bde.DBTables'), StatusText(S));
  finally
    R.Free;
  end;

  R:= TDestinationResolver.Create(FixtureSettings(cpWin64), nil, nil, Probe);
  try
    S:= R.Classify('Vcl.Forms');
    Check('resolver.empty.library.missing', S.Kind = uskMissing, StatusText(S));
  finally
    R.Free;
  end;

  Plain.UnitName:= 'Vcl.Forms';
  Plain.FilePath:= '';
  R:= TDestinationResolver.Create(FixtureSettings(cpWin64), [M, Plain], Lib, Probe);
  try
    S:= R.Classify('Vcl.Forms');
    Check('resolver.plain.dpr.entry.not.member', S.Kind = uskLibrary, StatusText(S));
  finally
    R.Free;
  end;

  Check('status.unknown.text', StatusText(UnknownStatus) = 'no destination', StatusText(UnknownStatus));
  S.Kind:= uskLibrary;
  Check('shouldadd.findmissing.library', not ShouldAdd(S, True, True), '');
  Check('shouldadd.all.library', ShouldAdd(S, False, True), '');
  S.Kind:= uskViaScope;
  Check('shouldadd.unqualified.on', ShouldAdd(S, True, True), '');
  Check('shouldadd.unqualified.off', not ShouldAdd(S, True, False), '');
  S.Kind:= uskMissing;
  Check('shouldadd.missing', ShouldAdd(S, True, False), '');
  Check('shouldadd.unknown', ShouldAdd(UnknownStatus, True, False), '');
end;

procedure TestUnitResolverDisk;
var
  Dir: string;
  St : TProjectSettings;
  R  : TDestinationResolver;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'convrules-resolver-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'OnDisk.pas'), 'unit OnDisk; end.', TEncoding.ASCII);
    St.ProjectDir:= Dir;
    St.MainSource:= '';
    St.SearchPath:= [TPath.Combine(Dir, 'NoSuchFolder')];
    St.Scopes    := nil;
    St.Skipped   := nil;
    R:= TDestinationResolver.Create(St, nil, nil, nil);
    try
      Check('resolver.disk.found', R.Classify('ondisk').Kind = uskProject, StatusText(R.Classify('ondisk')));
      Check('resolver.disk.missing', R.Classify('NotThere').Kind = uskMissing, StatusText(R.Classify('NotThere')));
    finally
      R.Free;
    end;
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

{ ConvRules.UnitMask: session-only masks over harvested rows, and the display order. }
function MaskRow(const AName: string; AKind: TUnitStatusKind; const AResolved: string): TUnitRow;
begin
  Result.Harvest.UnitName:= AName;
  Result.Harvest.Section := '';
  Result.Harvest.UsedBy  := 'U1';
  Result.Status.Kind     := AKind;
  Result.Status.Resolved := AResolved;
end;

function RowNames(const ARows: TArray<TUnitRow>): string;
var
  Names: TArray<string>;
  i    : Integer;
begin
  SetLength(Names, Length(ARows));
  for i:= 0 to High(ARows) do
    Names[i]:= ARows[i].Harvest.UnitName;
  Result:= string.Join(',', Names);
end;

procedure TestUnitMask;
var
  Rows  : TArray<TUnitRow>;
  M     : TUnitMask;
  Hidden: Integer;
  Shown : TArray<TUnitRow>;
begin
  Rows:= [MaskRow('Vcl.Forms', uskLibrary, ''), MaskRow('Local', uskProject, 'C:\P\Common\Local.pas'),
    MaskRow('Forms', uskViaScope, 'Vcl.Forms'), MaskRow('DBTables', uskMissing, ''), MaskRow('cxGrid', uskMissing, '')];
  M:= Default(TUnitMask);
  Shown:= ApplyMask(Rows, M, Hidden);
  Check('mask.none', (Hidden = 0) and (Length(Shown) = 5), IntToStr(Hidden));
  M.HideLibrary:= True;
  Check('mask.library', RowNames(ApplyMask(Rows, M, Hidden)) = 'Local,Forms,DBTables,cxGrid', RowNames(ApplyMask(Rows, M, Hidden)));
  M:= Default(TUnitMask);
  M.HideProject:= True;
  Check('mask.project', RowNames(ApplyMask(Rows, M, Hidden)) = 'Vcl.Forms,Forms,DBTables,cxGrid', RowNames(ApplyMask(Rows, M, Hidden)));
  M:= Default(TUnitMask);
  M.HideQualified:= True;
  Check('mask.qualified', RowNames(ApplyMask(Rows, M, Hidden)) = 'Local,Forms,DBTables,cxGrid', RowNames(ApplyMask(Rows, M, Hidden)));
  M:= Default(TUnitMask);
  M.Folder:= 'C:\P\Common';
  Shown:= ApplyMask(Rows, M, Hidden);
  Check('mask.folder', (RowNames(Shown) = 'Vcl.Forms,Forms,DBTables,cxGrid') and (Hidden = 1), RowNames(Shown));
  M.Folder:= 'C:\P\Com';
  Check('mask.folder.prefix.trap', Length(ApplyMask(Rows, M, Hidden)) = 5, IntToStr(Hidden));
  M:= Default(TUnitMask);
  M.NameMask:= 'cx*';
  M.NameMode:= usmWildcard;
  Check('mask.name.wildcard', RowNames(ApplyMask(Rows, M, Hidden)) = 'Vcl.Forms,Local,Forms,DBTables', RowNames(ApplyMask(Rows, M, Hidden)));
  M.NameMask:= '^db';
  M.NameMode:= usmRegex;
  Check('mask.name.regex', RowNames(ApplyMask(Rows, M, Hidden)) = 'Vcl.Forms,Local,Forms,cxGrid', RowNames(ApplyMask(Rows, M, Hidden)));
  M.NameMask:= '[';
  Check('mask.name.invalid.hides.nothing', Length(ApplyMask(Rows, M, Hidden)) = 5, IntToStr(Hidden));
  Check('sort.missing.first', RowNames(SortForDisplay(Rows)) = 'DBTables,cxGrid,Forms,Local,Vcl.Forms', RowNames(SortForDisplay(Rows)));
end;

{ ConvRules.UnitMask.FilterHarvestRows: the check boxes, the rules and the masks
  together, and the three buckets every harvested row lands in exactly once. }
procedure TestFilterHarvestRows;
const
  TOTAL = 7;
var
  Rows   : TArray<TUnitRow>;
  M      : TUnitMask;
  V      : THarvestView;
  HasRule: THasRuleFunc;
begin
  Rows:= [MaskRow('NoDest', uskUnknown, ''), MaskRow('Local', uskProject, 'C:\P\Local.pas'),
    MaskRow('Vcl.Forms', uskLibrary, ''), MaskRow('Forms', uskViaScope, 'Vcl.Forms'),
    MaskRow('DBTables', uskMissing, ''), MaskRow('Ruled', uskMissing, ''), MaskRow('cxGrid', uskMissing, '')];
  HasRule:= function(const AUnit: string): Boolean
    begin
      Result:= SameText(AUnit, 'ruled');
    end;
  M:= Default(TUnitMask);
  M.NameMask:= 'cx*';
  M.NameMode:= usmWildcard;

  V:= FilterHarvestRows(Rows, True, True, HasRule, M);
  Check('view.missing.shown', RowNames(V.Shown) = 'DBTables,Forms,NoDest', RowNames(V.Shown));
  Check('view.missing.counts', (V.Masked = 1) and (V.Filtered = 3), Format('masked=%d filtered=%d', [V.Masked, V.Filtered]));
  Check('view.missing.buckets.sum', Length(V.Shown) + V.Masked + V.Filtered = TOTAL, IntToStr(Length(V.Shown) + V.Masked + V.Filtered));

  V:= FilterHarvestRows(Rows, False, True, HasRule, M);
  Check('view.all.shown', RowNames(V.Shown) = 'DBTables,Forms,NoDest,Local,Vcl.Forms', RowNames(V.Shown));
  Check('view.all.counts', (V.Masked = 1) and (V.Filtered = 1), Format('masked=%d filtered=%d', [V.Masked, V.Filtered]));
  Check('view.all.buckets.sum', Length(V.Shown) + V.Masked + V.Filtered = TOTAL, IntToStr(Length(V.Shown) + V.Masked + V.Filtered));

  V:= FilterHarvestRows(Rows, True, False, nil, Default(TUnitMask));
  Check('view.noscope.norule.shown', RowNames(V.Shown) = 'DBTables,Ruled,cxGrid,NoDest', RowNames(V.Shown));
  Check('view.noscope.norule.counts', (V.Masked = 0) and (V.Filtered = 3), Format('masked=%d filtered=%d', [V.Masked, V.Filtered]));
  Check('view.noscope.buckets.sum', Length(V.Shown) + V.Masked + V.Filtered = TOTAL, IntToStr(Length(V.Shown) + V.Masked + V.Filtered));

  Check('view.empty', (Length(FilterHarvestRows(nil, True, True, HasRule, M).Shown) = 0), '');

  // Ruling R16: a candidate yields to a harvested twin only when that twin is LISTED.
  Check('indexofrow.nocase', IndexOfRow(Rows, 'forms') = 3, IntToStr(IndexOfRow(Rows, 'forms')));
  Check('indexofrow.absent', IndexOfRow(Rows, 'Nope') = -1, IntToStr(IndexOfRow(Rows, 'Nope')));
end;

{ ConvRules.UsesHarvest.DestPlatformLabel: the Destination row's platform label (ruling R17). }
procedure TestDestPlatformLabel;
begin
  Check('destplatform.win32', DestPlatformLabel(cpWin32) = 'Platform: Win32', DestPlatformLabel(cpWin32));
  Check('destplatform.win64', DestPlatformLabel(cpWin64) = 'Platform: Win64', DestPlatformLabel(cpWin64));
  Check('destplatform.both', DestPlatformLabel(cpBoth) = 'Platform: Both -> Win64', DestPlatformLabel(cpBoth));
end;

{ Occurrences of ASub in S (non-overlapping). }
function Occurrences(const ASub, S: string): Integer;
var
  P: Integer;
begin
  Result:= 0;
  P:= Pos(ASub, S);
  while P > 0 do
  begin
    Inc(Result);
    P:= PosEx(ASub, S, P + Length(ASub));
  end;
end;

procedure TestBookDepth;
const
  CRLF          = #13#10;
  BOOK_NO_DEPTH = '// header' + CRLF + '#unuse OldU' + CRLF + '#convert TA -> TB' + CRLF + '#link Caption <- Caption' + CRLF;
  DEPTH_LOW     = 2;
  DEPTH_MID     = 3;
  DEPTH_FOUR    = 4;
  DEPTH_HIGH    = 7;
  DEPTH_OVER    = 11;
var
  B     : TRuleBook;
  N     : TRuleNode;
  S     : string;
  Hdr   : TRuleNode;
  Raised: Boolean;
begin
  B:= TRuleBook.Create;
  try
    N:= B.ParseLine('#depth 3');
    try
      Check('depth.parse.valid', (N.Kind = rnkDepth) and N.DepthValid and (N.DepthValue = DEPTH_MID));
    finally
      N.Free;
    end;
    // Directive names are case-insensitive (ParseLine lower-cases Dir). A TRAILING
    // comment is NOT stripped by ParseLine (StripComment only detects whole-line
    // comments), so '#depth 3 // x' is invalid -- deliberately not tested as valid.
    N:= B.ParseLine('#DEPTH 3');
    try
      Check('depth.parse.case', (N.Kind = rnkDepth) and N.DepthValid and (N.DepthValue = DEPTH_MID));
    finally
      N.Free;
    end;
    N:= B.ParseLine('#depth x');
    try
      Check('depth.parse.nonint', (N.Kind = rnkDepth) and not N.DepthValid);
    finally
      N.Free;
    end;
    N:= B.ParseLine('#depth 11');
    try
      Check('depth.parse.range.high', (N.Kind = rnkDepth) and not N.DepthValid);
    finally
      N.Free;
    end;
    N:= B.ParseLine('#depth 0');
    try
      Check('depth.parse.range.low', (N.Kind = rnkDepth) and not N.DepthValid);
    finally
      N.Free;
    end;
    // The engine accepts DECIMAL DIGITS only (IsDecimalDigits): a sign, a '$' hex
    // or a '0x' prefix is an engine error even where TryStrToInt would accept it.
    var LDigitsOnly: Boolean:= True;
    for var LBody: string in ['#depth +3', '#depth $A', '#depth 0x0A'] do
    begin
      N:= B.ParseLine(LBody);
      try
        LDigitsOnly:= LDigitsOnly and (N.Kind = rnkDepth) and not N.DepthValid;
      finally
        N.Free;
      end;
    end;
    Check('depth.parse.digits.only', LDigitsOnly);
    N:= B.ParseLine('#depth 03');
    try
      Check('depth.parse.digits.leading.zero', N.DepthValid and (N.DepthValue = DEPTH_MID));
    finally
      N.Free;
    end;

    B.LoadFromString(BOOK_NO_DEPTH);
    Check('depth.absent.default', (B.Depth = BOOK_DEPTH_DEFAULT) and (B.DepthState = bdsAbsent));
    Check('depth.absent.roundtrip', B.Snapshot = BOOK_NO_DEPTH, B.Snapshot);
    // Owner decision 1 (2026-10-04): an explicit pick of the DEFAULT on a book with
    // no #depth is recorded; only a book that already says exactly that skips it.
    Check('depth.pick.default.on.absent.writes', B.DepthPickWrites(BOOK_DEPTH_DEFAULT));

    Hdr:= B.Nodes[B.ConvertHeaders[0]];
    B.SetDepth(DEPTH_MID);
    S:= B.Snapshot;
    Check('depth.set.inserts', (B.Depth = DEPTH_MID) and (B.DepthState = bdsValid) and (Pos('#depth 3', S) > 0) and (Pos('#depth 3', S) < Pos('#convert', S)), S);
    Check('depth.set.header.found.by.node', B.Nodes.IndexOf(Hdr) = B.ConvertHeaders[0]);

    B.SetDepth(DEPTH_HIGH);
    S:= B.Snapshot;
    Check('depth.set.updates', (B.Depth = DEPTH_HIGH) and (Occurrences('#depth', S) = 1) and (Pos('#depth 7', S) > 0), S);

    B.LoadFromString('#depth 4' + CRLF + BOOK_NO_DEPTH);
    Check('depth.load.valid', (B.Depth = DEPTH_FOUR) and (B.DepthState = bdsValid));
    Check('depth.pick.same.on.valid.no.write', (not B.DepthPickWrites(DEPTH_FOUR)) and B.DepthPickWrites(DEPTH_HIGH));
    Check('depth.roundtrip.verbatim', B.Snapshot = '#depth 4' + CRLF + BOOK_NO_DEPTH, B.Snapshot);

    B.LoadFromString('#depth deep' + CRLF + BOOK_NO_DEPTH);
    Check('depth.invalid.default', (B.Depth = BOOK_DEPTH_DEFAULT) and (B.DepthState = bdsInvalid));
    Check('depth.pick.default.on.invalid.writes', B.DepthPickWrites(BOOK_DEPTH_DEFAULT));
    Check('depth.invalid.verbatim', Pos('#depth deep', B.Snapshot) = 1, B.Snapshot);

    B.LoadFromString('#depth 2' + CRLF + '#depth 9' + CRLF + BOOK_NO_DEPTH);
    Check('depth.duplicate.first.wins', (B.Depth = DEPTH_LOW) and (B.DepthState = bdsDuplicate));
    Check('depth.pick.same.on.duplicate.writes', B.DepthPickWrites(DEPTH_LOW));
    // An explicit depth change REPAIRS a duplicate (ruling R11): the engine rejects a
    // book with two #depth lines, so the first is set and every other one deleted.
    Hdr:= B.Nodes[B.ConvertHeaders[0]];
    B.SetDepth(DEPTH_HIGH);
    S:= B.Snapshot;
    Check('depth.set.duplicate.repairs', (B.Depth = DEPTH_HIGH) and (B.DepthState = bdsValid) and (Pos('#depth 7', S) = 1) and (Occurrences('#depth', S) = 1), S);
    Check('depth.set.duplicate.header.found.by.node', B.Nodes.IndexOf(Hdr) = B.ConvertHeaders[0]);

    // First line invalid, second valid: the engine still rejects the book, so the
    // state is bdsDuplicate (it wins over bdsInvalid) and no book value is claimed.
    B.LoadFromString('#depth x' + CRLF + '#depth 4' + CRLF + BOOK_NO_DEPTH);
    Check('depth.duplicate.first.invalid', (B.DepthState = bdsDuplicate) and (B.Depth = BOOK_DEPTH_DEFAULT));

    Raised:= False;
    try
      B.SetDepth(DEPTH_OVER);
    except  // not swallowed: the catch sets Raised and the next Check fails when it is not set
      on EArgumentOutOfRangeException do
        Raised:= True;
    end;
    Check('depth.set.range.raises', Raised);

    B.LoadFromString('#unuse OldU' + CRLF);
    B.SetDepth(DEPTH_LOW);
    Check('depth.set.no.convert', Pos('#depth 2', B.Snapshot) > 0, B.Snapshot);
  finally
    B.Free;
  end;
end;

{ A From-only #convert (a From class, no To yet) must survive load, save + reload
  and a dirty re-emit, so a conversion can be authored in two sittings. The block
  carries an #ignore so Snapshot (which drops a block that maps nothing) keeps it. }
procedure TestConvertFromOnly;
const
  CRLF      = #13#10;
  FROM_TYPE = 'TNoSuchClassXyz';
  UNIT_NAME = 'NoSuchUnitXyz';

  function HeaderText(const ABook: TRuleBook): string;
  var
    LHdr: TRuleNode;
  begin
    if Length(ABook.ConvertHeaders) = 0 then
      Exit('<no #convert header>');
    LHdr:= ABook.Nodes[ABook.ConvertHeaders[0]];
    Result:= Format('from=[%s] to=[%s] units=[%s]', [LHdr.FromType, LHdr.ToType, LHdr.Units]);
  end;

  function RoundTrips(const AHeaderLine, AUnits: string; out ADetail: string): Boolean;
  var
    LBook : TRuleBook;
    LOther: TRuleBook;
    LWant : string;
  begin
    LWant:= Format('from=[%s] to=[] units=[%s]', [FROM_TYPE, AUnits]);
    LBook := TRuleBook.Create;
    LOther:= TRuleBook.Create;
    try
      LBook.LoadFromString(AHeaderLine + CRLF + '#ignore Tag' + CRLF);
      ADetail:= 'load ' + HeaderText(LBook);
      Result:= HeaderText(LBook) = LWant;

      LOther.LoadFromString(LBook.Snapshot);
      ADetail:= ADetail + '; reload ' + HeaderText(LOther);
      Result:= Result and (HeaderText(LOther) = LWant);

      // A dirty node re-emits through TRuleNode.Emit, not Raw.
      LBook.Nodes[LBook.ConvertHeaders[0]].Dirty:= True;
      LOther.LoadFromString(LBook.Snapshot);
      ADetail:= ADetail + '; dirty reload ' + HeaderText(LOther);
      Result:= Result and (HeaderText(LOther) = LWant);
    finally
      LOther.Free;
      LBook.Free;
    end; // try
  end;

var
  Detail: string;
begin
  Check('model.convert.from.only.roundtrip', RoundTrips('#convert ' + FROM_TYPE + ' -> ', '', Detail), Detail);
  Check('model.convert.from.only.with.unit.roundtrip', RoundTrips('#convert ' + FROM_TYPE + ' -> , ' + UNIT_NAME, UNIT_NAME, Detail), Detail);
end;

procedure TestEngineProgress;
const
  // The engine's real shape: elapsed_s is FormatFloat('0.0'), the rest are integers.
  LINE_A   = '{"progress":{"elapsed_s":15.0,"verb":"proptree","class":"FireDAC.Comp.Client.TFDQuery","depth":3,"max_depth":5,"classes_done":41,"classes_queued":28,"nodes":9120}}';
  ELAPSED  = 15;
  ELAPSED_TRUNC = 12;
  DEPTH    = 3;
  MAXDEPTH = 5;
  DONE     = 41;
  QUEUED   = 28;
  NODES    = 9120;
  TWO      = 2;
  COULD_NOT_START = -1; // RunCaptureStreaming: the process was never started
  MANY_LINES = 10000;
  LINE_WRONG_TYPES = '{"progress":{"depth":"x","verb":7,"elapsed_s":null,"class":[]}}';
var
  Sp      : TLineSplitter;
  Lines   : string;
  P       : TEngineProgress;
  Tok     : TCancelToken;
  Sink    : TProc<string>;
  Parsed  : Boolean;
  Names   : Boolean;
  Counts  : Boolean;
  Defaults: Boolean;
  Raised  : string;
  LCount  : Integer;
  LFirst  : string;
  LLast   : string;
  LChunk  : TStringBuilder;
begin
  Lines:= '';
  Sink:= procedure(ALine: string)
    begin
      Lines:= Lines + '[' + ALine + ']';
    end;
  Sp:= TLineSplitter.Create;
  try
    Sp.Feed('ab', Sink);
    Check('split.partial.held', Lines = '', Lines);
    Sp.Feed('c'#13#10'de', Sink);
    Check('split.crlf', Lines = '[abc]', Lines);
    Sp.Feed(#10#10'f', Sink);
    Check('split.lf.and.empty', Lines = '[abc][de][]', Lines);
    Sp.Flush(Sink);
    Check('split.flush.tail', Lines = '[abc][de][][f]', Lines);
    Sp.Flush(Sink);
    Check('split.flush.twice.noop', Lines = '[abc][de][][f]', Lines);
  finally
    Sp.Free;
  end;

  Lines:= '';
  Sp:= TLineSplitter.Create;
  try
    Sp.Feed('abc'#13, Sink);
    Sp.Feed(#10, Sink);
    Sp.Flush(Sink);
    Check('split.crlf.across.feeds', Lines = '[abc]', Lines);
  finally
    Sp.Free;
  end;

  // One chunk holding many lines: every line comes back, in order.
  LCount:= 0;
  LChunk:= TStringBuilder.Create;
  try
    for var LIdx: Integer:= 0 to MANY_LINES - 1 do
      LChunk.Append('line').Append(LIdx).Append(#13#10);
    Lines:= LChunk.ToString;
  finally
    LChunk.Free;
  end;
  Sp:= TLineSplitter.Create;
  try
    Sp.Feed(Lines,
      procedure(ALine: string)
      begin
        if LCount = 0 then
          LFirst:= ALine;
        LLast:= ALine;
        Inc(LCount);
      end);
    Check('split.many.lines.one.chunk', (LCount = MANY_LINES) and (LFirst = 'line0') and (LLast = 'line' + IntToStr(MANY_LINES - 1)),
      Format('count=%d first=[%s] last=[%s]', [LCount, LFirst, LLast]));
  finally
    Sp.Free;
  end;

  Parsed:= TryParseProgressLine(LINE_A, P);
  Names:= (P.ElapsedS = ELAPSED) and (P.Verb = 'proptree') and (P.QName = 'FireDAC.Comp.Client.TFDQuery');
  Counts:= (P.Depth = DEPTH) and (P.MaxDepth = MAXDEPTH) and (P.ClassesDone = DONE)
    and (P.ClassesQueued = QUEUED) and (P.Nodes = NODES);
  Check('progress.parse.accept', Parsed and Names and Counts);
  Check('progress.parse.padded', TryParseProgressLine('  ' + LINE_A + '  ', P));
  TryParseProgressLine('{"progress":{"elapsed_s":12.3,"depth":1}}', P);
  Check('progress.elapsed.decimal', P.ElapsedS = ELAPSED_TRUNC, IntToStr(P.ElapsedS));
  TryParseProgressLine('{"progress":{"elapsed_s":0.0,"depth":1}}', P);
  Check('progress.elapsed.zero', (P.ElapsedS = 0) and (P.Depth = 1), IntToStr(P.ElapsedS));
  Check('progress.reject.text', not TryParseProgressLine('(loaded defaults from C:\x.json)', P));
  Check('progress.reject.fatal', not TryParseProgressLine('FATAL: Exception: Unknown argument: --depth', P));
  Check('progress.reject.other.json', not TryParseProgressLine('{"schema":"apply/1","ok":true}', P));
  Check('progress.reject.extra.key', not TryParseProgressLine('{"progress":{"depth":1},"x":1}', P));
  Check('progress.reject.empty', not TryParseProgressLine('', P));
  Check('progress.reject.broken.json', not TryParseProgressLine('{"progress":{"depth":', P));

  Raised:= '';
  Parsed:= False;
  try
    Parsed:= TryParseProgressLine(LINE_WRONG_TYPES, P);
  except  // not swallowed: the text lands in Raised and the progress.wrong.type.no.raise Check fails on it
    on E: Exception do
      Raised:= E.ClassName + ': ' + E.Message;
  end;
  Defaults:= (P.Depth = 0) and (P.Verb = '') and (P.ElapsedS = 0) and (P.QName = '');
  Check('progress.wrong.type.no.raise', (Raised = '') and Parsed and Defaults,
    Format('raised=[%s] parsed=%s depth=%d verb=[%s] elapsed=%d class=[%s]',
      [Raised, BoolToStr(Parsed, True), P.Depth, P.Verb, P.ElapsedS, P.QName]));

  TryParseProgressLine(LINE_A, P);
  Check('progress.text', ProgressText(P) = 'TFDQuery -- depth 3 of 5 -- 41 done, 28 queued -- 15 s', ProgressText(P));
  P.QName:= '';
  Check('progress.text.no.class', ProgressText(P) = 'proptree -- depth 3 of 5 -- 41 done, 28 queued -- 15 s', ProgressText(P));

  Tok:= TCancelToken.Create;
  try
    Check('cancel.initially.clear', not Tok.IsCancelled);
    Tok.Cancel;
    Tok.Cancel;
    Check('cancel.set.idempotent', Tok.IsCancelled);
  finally
    Tok.Free;
  end;
  // Editor-side outcomes are NEGATIVE: never the engine's exit codes 0..3 (3 = FATAL)
  // and never -1 (could not start).
  Check('exit.codes.distinct', (ENGINE_OUTCOME_TIMEOUT < COULD_NOT_START) and (ENGINE_OUTCOME_CANCELLED < COULD_NOT_START)
    and (ENGINE_OUTCOME_TIMEOUT <> ENGINE_OUTCOME_CANCELLED) and (PROGRESS_INTERVAL_S = TWO));
end;

procedure TestEngineArgsAndCaps;
const
  INFO = '(loaded defaults from C:\x.json)' + #13#10
    + '{"version":"1.20.6-alpha","capabilities":{"apply_unit_rules":true,"book_depth":true,"progress_lines":false,"lazy_validate":"true"}}' + #13#10;
  DEPTH_THREE = 3;
var
  Caps: TArray<string>;
begin
  Check('args.none', DepthArgs(0, False) = '');
  Check('args.depth', DepthArgs(DEPTH_THREE, False) = ' --depth 3', DepthArgs(DEPTH_THREE, False));
  Check('args.progress', DepthArgs(0, True) = ' --progress-interval 2', DepthArgs(0, True));
  Check('args.both', DepthArgs(DEPTH_THREE, True) = ' --depth 3 --progress-interval 2', DepthArgs(DEPTH_THREE, True));
  Caps:= ParseCapabilityNames(INFO);
  Check('caps.true.only', (Length(Caps) = 2) and MatchText('apply_unit_rules', Caps) and MatchText('book_depth', Caps), string.Join(',', Caps));
  Check('caps.string.true.is.not.true', not MatchText('lazy_validate', Caps));
  Check('caps.garbage', Length(ParseCapabilityNames('FATAL: no')) = 0);
  Check('caps.no.block', Length(ParseCapabilityNames('{"version":"1"}')) = 0);
  Check('caps.consts', (CAPABILITY_BOOK_DEPTH = 'book_depth') and (CAPABILITY_PROGRESS_LINES = 'progress_lines')
    and (CAPABILITY_INHERITED_INSTANCES = 'inherited_instances'));
end;

{ CapabilityNames is bounded by its own InfoTimeoutMs, not ENGINE_TIMEOUT_MS: a
  stand-in engine (a .cmd that sleeps) must give [] within the bound. A second
  stand-in that answers proves the .cmd mechanism reaches CapabilityNames at all --
  without it, a stand-in that never started would pass the timeout check. }
{ R7: engine pipe output is the system ANSI code page (ACP), not UTF-8. A DBCS character split
  across two pipe reads must stay whole; on a single-byte code page nothing is held and E9 stays e-acute. }
procedure TestAnsiChunkDecode;
const
  CP1252 = 1252;
  CP932  = 932;
var
  LPending: TBytes;
  LGot    : string;
  LBad    : Integer;
  LSjis   : TBytes;
begin
  // cp1252: E9 is U+00E9, whole or at any chunk boundary; nothing is ever held.
  LPending:= nil;
  LGot:= DecodeAnsiChunk(LPending, [Byte($61), Byte($E9), Byte($62)], CP1252);
  Check('ansi.cp1252.e9', (LGot = 'a' + #$00E9 + 'b') and (Length(LPending) = 0));
  LPending:= nil;
  LGot:= DecodeAnsiChunk(LPending, [Byte($61)], CP1252) + DecodeAnsiChunk(LPending, [Byte($E9)], CP1252) + DecodeAnsiChunk(LPending, [Byte($62)], CP1252);
  Check('ansi.cp1252.e9.boundary', (LGot = 'a' + #$00E9 + 'b') and (Length(LPending) = 0));
  // The regression a UTF-8 decoder would cause: a lone E9 is not a valid UTF-8 sequence.
  var LUtf8: TEncoding:= TMBCSEncoding.Create(CP_UTF8, 0, 0);
  try
    Check('ansi.utf8.would.break.e9', LUtf8.GetString([Byte($E9)]) = #$FFFD);
  finally
    LUtf8.Free;
  end; // try
  // cp932 (Shift-JIS): 82 A0 = U+3042; 'a' 82 A0 'b' 83 41 (U+30A2). Every 2-way split.
  LSjis:= [Byte($61), Byte($82), Byte($A0), Byte($62), Byte($83), Byte($41)];
  LBad:= 0;
  for var LCut: Integer:= 0 to Length(LSjis) do
  begin
    LPending:= nil;
    LGot:= DecodeAnsiChunk(LPending, Copy(LSjis, 0, LCut), CP932);
    LGot:= LGot + DecodeAnsiChunk(LPending, Copy(LSjis, LCut, Length(LSjis) - LCut), CP932);
    LGot:= LGot + FlushAnsiPending(LPending, CP932);
    if LGot <> 'a' + #$3042 + 'b' + #$30A2 then
      Inc(LBad);
  end;
  Check('ansi.cp932.every.split', LBad = 0, IntToStr(LBad) + ' bad splits');
  LPending:= nil;
  DecodeAnsiChunk(LPending, [Byte($82)], CP932);
  Check('ansi.cp932.holds.lead', Length(LPending) = 1);
  Check('ansi.cp932.completes', DecodeAnsiChunk(LPending, [Byte($A0)], CP932) = #$3042);
  // A lead byte with no trail byte at end of stream is flushed, not dropped silently.
  LPending:= nil;
  DecodeAnsiChunk(LPending, [Byte($82)], CP932);
  Check('ansi.flush.truncated', (FlushAnsiPending(LPending, CP932) <> '') and (Length(LPending) = 0));
end;

{ OUTENC: engine 1.36.0 writes ASCII + \uXXXX by default and takes --output-encoding; older
  engines write CP_ACP and reject the flag. The editor passes utf8 exactly when info --json's
  version is 1.36.0 or newer, and then decodes the pipes as UTF-8 without breaking a character
  split across two reads. A non-ASCII identifier (Cyrillic, accented, outside the BMP) must
  come back whole -- through the pure decoder and through a real pipe. }
procedure TestOutputEncoding;
const
  INFO_136 = '(loaded defaults from C:\x.json)' + #13#10 + '{"schema":"info/1","version":"1.36.0-alpha","capabilities":{"batch_units":true}}';
  INFO_1351 = '{"version":"1.35.1-alpha","capabilities":{"batch_units":true}}';
  // A name in Cyrillic, one accented, one outside the BMP (U+1D49C, a surrogate pair).
  NAME = 'T' + #$0424 + #$043E + #$0440 + #$043C + #$0430 + '_Caf' + #$00E9 + '_' + #$D835 + #$DC9C;
  STANDIN_PREFIX = '@echo {"version":"';
  STANDIN_TAIL = '"}' + #13#10 + '@echo ARGS=%*' + #13#10 + '@type "%~dp0name.txt"' + #13#10;
var
  LBytes  : TBytes;
  LPending: TBytes;
  LGot    : string;
  LBad    : Integer;
  Dir     : string;
  Eng     : TEngineAdapter;
  LCaps   : TArray<string>;
  LParsed : Boolean;
  LOut    : string;
begin
  // The gate: the version, numbers only.
  Check('outenc.version.136', SupportsOutputEncoding(INFO_136));
  Check('outenc.version.1351', not SupportsOutputEncoding(INFO_1351));
  Check('outenc.version.newer', SupportsOutputEncoding('{"version":"1.40.2"}') and SupportsOutputEncoding('{"version":"2.0.0-alpha"}'));
  Check('outenc.version.none', not SupportsOutputEncoding('{"capabilities":{}}') and not SupportsOutputEncoding('FATAL: no')
    and not SupportsOutputEncoding('') and not SupportsOutputEncoding('{"version":"x"}'));
  Check('outenc.args', (OutputEncodingArgs(True) = ' --output-encoding utf8') and (OutputEncodingArgs(False) = ''));
  Check('outenc.codepage', (PipeCodePage(True) = CP_UTF8) and (PipeCodePage(False) = CP_ACP));
  // The default ascii mode is safe for --json: the escape IS the JSON escape.
  var LJson: TJSONValue:= TJSONObject.ParseJSONValue('{"name":"T\u0424\u043e\u0440\u043c\u0430_Caf\u00e9_\ud835\udc9c"}');
  try
    Check('outenc.ascii.json.decodes', (LJson is TJSONObject) and (TJSONObject(LJson).GetValue<string>('name') = NAME));
  finally
    LJson.Free;
  end; // try
  // UTF-8 pipe bytes, cut at every position into two reads: always the same name.
  LBytes:= TEncoding.UTF8.GetBytes('a ' + NAME + ' b');
  LBad:= 0;
  for var LCut: Integer:= 0 to Length(LBytes) do
  begin
    LPending:= nil;
    LGot:= DecodeAnsiChunk(LPending, Copy(LBytes, 0, LCut), CP_UTF8);
    LGot:= LGot + DecodeAnsiChunk(LPending, Copy(LBytes, LCut, Length(LBytes) - LCut), CP_UTF8);
    LGot:= LGot + FlushAnsiPending(LPending, CP_UTF8);
    if LGot <> 'a ' + NAME + ' b' then
      Inc(LBad);
  end;
  Check('outenc.utf8.every.split', LBad = 0, IntToStr(LBad) + ' bad splits');
  // One byte per read.
  LPending:= nil;
  LGot:= '';
  for var LByte: Byte in LBytes do
    LGot:= LGot + DecodeAnsiChunk(LPending, [LByte], CP_UTF8);
  Check('outenc.utf8.byte.by.byte', (LGot + FlushAnsiPending(LPending, CP_UTF8)) = 'a ' + NAME + ' b');
  Check('outenc.utf8.prefix', (Utf8CompletePrefixLen([Byte($61), Byte($D0)]) = 1)
    and (Utf8CompletePrefixLen([Byte($F0), Byte($9D), Byte($92)]) = 0)
    and (Utf8CompletePrefixLen([Byte($D0), Byte($A4)]) = 2)
    and (Utf8CompletePrefixLen([Byte($61), Byte($80)]) = 2)
    and (Utf8CompletePrefixLen([]) = 0));
  // A lone invalid byte is decoded (U+FFFD), never held back or dropped.
  LPending:= nil;
  Check('outenc.utf8.invalid.not.held', (DecodeAnsiChunk(LPending, [Byte($E9), Byte($61)], CP_UTF8) <> '') and (Length(LPending) = 0));

  // Through a real pipe: a stand-in that answers info with a version, echoes its arguments and
  // writes the name as UTF-8 bytes.
  Dir:= TPath.Combine(TPath.GetTempPath, 'outenc-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    TFile.WriteAllBytes(TPath.Combine(Dir, 'name.txt'), TEncoding.UTF8.GetBytes(NAME));
    TFile.WriteAllText(TPath.Combine(Dir, 'e136.cmd'), STANDIN_PREFIX + '1.36.0-alpha' + STANDIN_TAIL, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'e1351.cmd'), STANDIN_PREFIX + '1.35.1-alpha' + STANDIN_TAIL, TEncoding.ASCII);
    Eng:= TEngineAdapter.Create(TPath.Combine(Dir, 'e136.cmd'), []);
    try
      Check('outenc.adapter.default.off', not Eng.OutputUtf8);
      Eng.CapabilityProbeTimed(LCaps, LParsed);
      Check('outenc.adapter.136.on', LParsed and Eng.OutputUtf8);
      Eng.RunCaptureTimed('query x', ENGINE_TIMEOUT_MS, LOut);
      Check('outenc.adapter.136.flag', Pos('ARGS=query x --output-encoding utf8', LOut) > 0, LOut);
      Check('outenc.adapter.136.name.round.trip', Pos(NAME, LOut) > 0, LOut);
      // The probe itself runs without the flag (an older engine would refuse it).
      Eng.InfoOutput(nil, LOut);
      Check('outenc.adapter.probe.no.flag', (Pos('ARGS=info --json', LOut) > 0) and (Pos('--output-encoding', LOut) = 0) and Eng.OutputUtf8, LOut);
    finally
      Eng.Free;
    end;
    Eng:= TEngineAdapter.Create(TPath.Combine(Dir, 'e1351.cmd'), []);
    try
      Eng.OutputUtf8:= True; // as if a newer engine had been probed before a swap
      Eng.CapabilityProbeTimed(LCaps, LParsed);
      Check('outenc.adapter.1351.off', LParsed and not Eng.OutputUtf8);
      Eng.RunCaptureTimed('query x', ENGINE_TIMEOUT_MS, LOut);
      Check('outenc.adapter.1351.no.flag', (Pos('ARGS=query x', LOut) > 0) and (Pos('--output-encoding', LOut) = 0), LOut);
    finally
      Eng.Free;
    end;
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end;
{ R2b round 1: a failed start-up probe is not repeated on every refresh (a hung engine would
  freeze the UI up to 15 s each time). }
procedure TestStartupProbeDue;
const
  T0 = 100000;
begin
  Check('probe.due.first', StartupProbeDue(False, 0, T0, False));
  Check('probe.due.cached.never', not StartupProbeDue(True, 0, T0, False) and not StartupProbeDue(True, T0, T0 + STARTUP_REPROBE_MS * 2, False));
  Check('probe.due.failed.waits', not StartupProbeDue(False, T0, T0 + STARTUP_REPROBE_MS - 1, False));
  Check('probe.due.failed.after.60s', StartupProbeDue(False, T0, T0 + STARTUP_REPROBE_MS, False) and (STARTUP_REPROBE_MS = 60000));
  Check('probe.due.busy.never', not StartupProbeDue(False, 0, T0, True) and not StartupProbeDue(False, T0, T0 + STARTUP_REPROBE_MS * 2, True));
end;

procedure TestCapabilityProbeTimeout;
const
  BOUND_MS  = 1500;
  MARGIN_MS = 2500;  // the bound plus process start-up; the stand-in sleeps ~6 s
  SLEEP_CMD = '@ping -n 7 127.0.0.1 >nul' + #13#10;
  ANSWER_CMD = '@echo {"capabilities":{"book_depth":true}}' + #13#10;
  EXIT_OK   = 0;
var
  Dir    : string;
  Eng    : TEngineAdapter;
  Caps   : TArray<string>;
  TStart : UInt64;
  Elapsed: UInt64;
  LParsed: Boolean;
  LCached: Boolean;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'caps-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'answer.cmd'), ANSWER_CMD, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'sleep.cmd'), SLEEP_CMD, TEncoding.ASCII);

    Eng:= TEngineAdapter.Create(TPath.Combine(Dir, 'answer.cmd'), []);
    try
      var LAns: TArray<string>;
      var LAnsCode: Integer:= Eng.CapabilityProbeTimed(LAns, LParsed);
      var LAnsNote: string:= StartupProbeVerdict(LAnsCode, LParsed, LCached);
      Check('caps.startup.answer.cached', (LAnsCode = EXIT_OK) and LCached and (LAnsNote = '') and MatchText(CAPABILITY_BOOK_DEPTH, LAns), IntToStr(LAnsCode));
      Check('caps.startup.verdict.pure', (StartupProbeVerdict(EXIT_OK, True, LCached) = '') and LCached
        and (StartupProbeVerdict(ENGINE_OUTCOME_TIMEOUT, False, LCached) <> '') and not LCached
        and (StartupProbeVerdict(EXIT_OK, False, LCached) <> '') and not LCached);
      Check('caps.info.timeout.default', Eng.InfoTimeoutMs = INFO_TIMEOUT_MS, IntToStr(Eng.InfoTimeoutMs));
      Caps:= Eng.CapabilityNames;
      Check('caps.standin.answers', MatchText(CAPABILITY_BOOK_DEPTH, Caps), string.Join(',', Caps));
    finally
      Eng.Free;
    end;

    Eng:= TEngineAdapter.Create(TPath.Combine(Dir, 'sleep.cmd'), []);
    try
      Eng.InfoTimeoutMs:= BOUND_MS;
      TStart := GetTickCount64;
      Caps   := Eng.CapabilityNames;
      Elapsed:= GetTickCount64 - TStart;
      Check('caps.timeout.is.none', (Length(Caps) = 0) and (Elapsed < BOUND_MS + MARGIN_MS),
        Format('%d caps in %d ms', [Length(Caps), Elapsed]));
      // R2b: the start-up probe must see the timeout as a failure, not as "no capabilities".
      var LCode: Integer:= Eng.CapabilityProbeTimed(Caps, LParsed);
      var LNote: string:= StartupProbeVerdict(LCode, LParsed, LCached);
      Check('caps.startup.timeout.not.cached', (LCode <> EXIT_OK) and not LCached and (LNote <> ''), IntToStr(LCode));
    finally
      Eng.Free;
    end;
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end;

{ RunCaptureStreaming against a pwsh stand-in for the engine. SKIPs when pwsh.exe
  is not on PATH (it is on the dev box: PowerShell 7). }
procedure TestRunCaptureStreaming;
const
  SCRIPT =
      '[Console]::Error.WriteLine(''{"progress":{"elapsed_s":1,"verb":"proptree","class":"A.TX","depth":1,"max_depth":5,"classes_done":1,"classes_queued":2,"nodes":10}}'')' + #13#10
    + '[Console]::Error.WriteLine(''(loaded defaults from test)'')' + #13#10
    + '[Console]::Out.WriteLine(''{"qname":"A.TX"}'')' + #13#10
    + '[Console]::Error.WriteLine(''{"progress":{"elapsed_s":2,"verb":"proptree","class":"A.TX","depth":2,"max_depth":5,"classes_done":3,"classes_queued":0,"nodes":20}}'')' + #13#10
    + 'if ($args[0] -eq ''sleep'') { Start-Sleep -Seconds 4; Set-Content -LiteralPath $args[1] -Value survived }' + #13#10
    + 'if ($args[0] -eq ''fatal'') { [Console]::Error.WriteLine(''FATAL: cannot open the index''); exit 3 }' + #13#10
    + 'exit 0' + #13#10;
  LONG_MS       = 60000;
  SHORT_MS      = 1500;
  CANCEL_MAX_MS = 1500;
  SURVIVE_WAIT  = 6000;
  TWO           = 2;
  ENGINE_FATAL  = 3; // the engine's own FATAL exit code (unknown flag, DB cannot be opened)
var
  Pwsh, Dir, Ps1, Marker, Output: string;
  Eng  : TEngineAdapter;
  Seen : Integer;
  Last : TEngineProgress;
  Tok  : TCancelToken;
  Code : Integer;
  TCancel, TBack: UInt64;
begin
  Pwsh:= FileSearch('pwsh.exe', GetEnvironmentVariable('PATH'));
  if Pwsh = '' then
  begin
    Skip('stream.*', 'pwsh.exe not on PATH');
    Exit;
  end;
  Dir:= TPath.Combine(TPath.GetTempPath, 'stream-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  Eng:= TEngineAdapter.Create(Pwsh, []);
  try
    Ps1:= TPath.Combine(Dir, 'fake.ps1');
    TFile.WriteAllText(Ps1, SCRIPT, TEncoding.ASCII);
    Marker:= TPath.Combine(Dir, 'survived.txt');

    Seen:= 0;
    Code:= Eng.RunCaptureStreaming(Format('-NoProfile -NonInteractive -File "%s"', [Ps1]), LONG_MS,
      procedure(const AProgress: TEngineProgress)
      begin
        Inc(Seen);
        Last:= AProgress;
      end, nil, Output);
    Check('stream.exit0', Code = 0, IntToStr(Code) + ' ' + Output);
    Check('stream.stdout.kept', Pos('{"qname":"A.TX"}', Output) > 0, Output);
    Check('stream.stderr.kept', Pos('(loaded defaults from test)', Output) > 0, Output);
    Check('stream.progress.not.in.output', Pos('"progress"', Output) = 0, Output);
    Check('stream.progress.seen', (Seen = TWO) and (Last.Depth = TWO) and (Last.QName = 'A.TX'), IntToStr(Seen));

    // The engine's real exit 3 (FATAL) must come back AS 3, with its stderr text --
    // never confused with the editor's own timeout outcome.
    Code:= Eng.RunCaptureStreaming(Format('-NoProfile -NonInteractive -File "%s" fatal', [Ps1]), LONG_MS, nil, nil, Output);
    Check('stream.exit3.not.timeout', (Code = ENGINE_FATAL) and (Code <> ENGINE_OUTCOME_TIMEOUT) and (Pos('[timeout', Output) = 0), IntToStr(Code) + ' ' + Output);
    Check('stream.exit3.fatal.kept', Pos('FATAL: cannot open the index', Output) > 0, Output);

    Tok:= TCancelToken.Create;
    try
      TCancel:= 0;
      Code:= Eng.RunCaptureStreaming(Format('-NoProfile -NonInteractive -File "%s" sleep "%s"', [Ps1, Marker]), LONG_MS,
        procedure(const AProgress: TEngineProgress)
        begin
          if not Tok.IsCancelled then
          begin
            TCancel:= GetTickCount64;
            Tok.Cancel;
          end;
        end, Tok, Output);
      TBack:= GetTickCount64;
      Check('stream.cancel.code', Code = ENGINE_OUTCOME_CANCELLED, IntToStr(Code));
      Check('stream.cancel.fast', (TCancel > 0) and (TBack - TCancel < CANCEL_MAX_MS), Format('%d ms', [TBack - TCancel]));
      Sleep(SURVIVE_WAIT);  // dl:ok sleep-in-vcl@d144 -- REVIEWED 2026-09-30 console test runner, no VCL message loop: waits past the killed stand-in's would-be write
      Check('stream.cancel.killed', not TFile.Exists(Marker), 'the sleeping stand-in finished after Cancel');
    finally
      Tok.Free;
    end;

    Code:= Eng.RunCaptureStreaming(Format('-NoProfile -NonInteractive -File "%s" sleep "%s"', [Ps1, Marker]), SHORT_MS, nil, nil, Output);
    Check('stream.timeout.code', Code = ENGINE_OUTCOME_TIMEOUT, IntToStr(Code));

    // A progress sink that raises must not orphan the engine: the child is killed
    // on the way out, so the sleeping stand-in never writes its marker.
    var Raised: Boolean:= False;
    try
      Eng.RunCaptureStreaming(Format('-NoProfile -NonInteractive -File "%s" sleep "%s"', [Ps1, Marker]), LONG_MS,
        procedure(const AProgress: TEngineProgress)
        begin
          raise EAbort.Create('sink failed');
        end, nil, Output);
    except  // not swallowed: Raised is asserted by stream.raise.kills just below
      on EAbort do
        Raised:= True;
    end;
    Sleep(SURVIVE_WAIT);  // dl:ok sleep-in-vcl@d144 -- REVIEWED 2026-09-30 console test runner, no VCL message loop: waits past the killed stand-in's would-be write
    Check('stream.raise.kills', Raised and not TFile.Exists(Marker), Format('raised=%s marker=%s', [BoolToStr(Raised, True), BoolToStr(TFile.Exists(Marker), True)]));
  finally
    Eng.Free;
    TDirectory.Delete(Dir, True);
  end; // try
end;

{ GetProptree's LastCancelled describes the LAST call only, and a runner that
  raises comes back as an error, not an exception. The engine exe is a path that
  does not exist: a QUALIFIED name skips resolution, so the fake runner's answer
  is what that call sees; a BARE name then fails at resolution (the query process
  cannot start) inside the runner's work, before any proptree call. }
procedure TestProptreeCancelState;
const
  ENGINE_FATAL = 3; // the engine's own FATAL exit code
  DEPTH_THREE  = 3;
var
  Eng   : TEngineAdapter;
  Tree  : TProptree;
  Err   : string;
  Note  : string;
  Ok    : Boolean;
  Raised: Boolean;
begin
  Eng:= TEngineAdapter.Create(TPath.Combine(TPath.GetTempPath, 'no-such-engine-' + TPath.GetGUIDFileName + '.exe'), []);
  try
    Eng.LongCallRunner:=
      function(const ATitle: string; const AWork: TStreamingWork): Integer
      begin
        Result:= ENGINE_OUTCOME_CANCELLED;
      end;
    Ok:= Eng.GetProptree('U.TFoo', Tree, Err, Note);
    Check('engine.lastcancelled.set', (not Ok) and Eng.LastCancelled, Err);
    // The resolve runs INSIDE the runner's work since job C6, so this runner must
    // actually run it for the bare name's resolution failure to happen at all.
    Eng.LongCallRunner:=
      function(const ATitle: string; const AWork: TStreamingWork): Integer
      begin
        Result:= AWork(nil, nil);
      end;
    Ok:= Eng.GetProptree('TFoo', Tree, Err, Note);
    Check('engine.lastcancelled.reset.on.resolve.error', (not Ok) and (not Eng.LastCancelled) and (Pos('cannot resolve', Err) > 0), Err);

    // The engine's FATAL exit 3 is a FAILURE with the exit code named, not a timeout.
    Eng.LongCallRunner:=
      function(const ATitle: string; const AWork: TStreamingWork): Integer
      begin
        Result:= ENGINE_FATAL;
      end;
    Ok:= Eng.GetProptree('U.TFoo', Tree, Err, Note);
    Check('engine.proptree.exit3.is.failure', (not Ok) and (Pos('TIMED OUT', Err) = 0) and (Pos('exit 3', Err) > 0), Err);

    // The timeout advice names the Depth box only when it is usable (TreeDepth > 0
    // means the engine reports book_depth; an older engine's box is disabled).
    Eng.LongCallRunner:=
      function(const ATitle: string; const AWork: TStreamingWork): Integer
      begin
        Result:= ENGINE_OUTCOME_TIMEOUT;
      end;
    Eng.TreeDepth:= 0;
    Eng.GetProptree('U.TFoo', Tree, Err, Note);
    Check('engine.timeout.text.no.depth.box', (Pos('TIMED OUT', Err) > 0) and (Pos('Depth box', Err) = 0), Err);
    Eng.TreeDepth:= DEPTH_THREE;
    Eng.GetProptree('U.TFoo', Tree, Err, Note);
    Check('engine.timeout.text.depth.box', (Pos('TIMED OUT', Err) > 0) and (Pos('Depth box', Err) > 0), Err);

    Eng.LongCallRunner:=
      function(const ATitle: string; const AWork: TStreamingWork): Integer
      begin
        raise EInOutError.Create('worker failed');
      end;
    Raised:= False;
    Ok    := True;
    try
      Ok:= Eng.GetProptree('U.TFoo', Tree, Err, Note);
    except  // not swallowed: Raised is asserted by engine.proptree.runner.raise.is.error just below
      on Exception do
        Raised:= True;
    end;
    Check('engine.proptree.runner.raise.is.error', (not Raised) and (not Ok) and (Pos('worker failed', Err) > 0), Err);
  finally
    Eng.Free;
  end; // try
end;

{ ---------------------------------------------------------------------------
  Scoped validation (fix/validate-edited-blocks, 2026-10-05). The fixtures under
  fixtures\validate\ are REAL pinned-engine output (1.20.6-alpha-20261005-032338,
  --db library-Win64.sqlite) over the BDE book copied beside them:
    validate-bde-syntax.txt  convert-validate, no pair            exit 0, 0.6 s
    validate-bde-tquery.txt  --from Bde.DBTables.TQuery --to ...  exit 1, 145 errors
    validate-bde-ttable.txt  --from Bde.DBTables.TTable --to ...  exit 1, 14.8 s
    validate-bad-syntax.txt  bad-syntax.rules, no pair            exit 1 }

const
  { Facts about fixtures\validate\BDE-to-FireDAC.rules and its pinned-engine captures. }
  BDE_LINES               = 707; // lines in the book
  BDE_BLOCKS              = 10;  // #convert blocks, all with a To type
  BDE_TDATABASE_HDR       = 166; // #convert Bde.DBTables.TDatabase (#apply BdeTransIsolation)
  BDE_TTABLE_HDR          = 205; // #convert Bde.DBTables.TTable
  BDE_TTABLE_LAST         = 319; // its last line (blank, before the TQuery header)
  BDE_TQUERY_HDR          = 320; // #convert Bde.DBTables.TQuery
  BDE_TRANSISO_FIRST      = 130; // #mapping BdeTransIsolation: declaration ...
  BDE_TRANSISO_CLAUSE     = 131; // ... its first #when clause ...
  BDE_TRANSISO_LAST       = 133; // ... and its last line
  BDE_TRANSISO_LINES      = 4;
  BDE_BATCHMODE_CLAUSE    = 137; // a #mapping BdeBatchMode #when line, applied by TBatchMove only
  BDE_UNREACHABLE_LINK    = 274; // #link FieldOptions.AutoCreateMode -- FieldOptions is protected
  BLOCK_UNREACHABLE       = 4;   // FieldOptions.* links per dataset block (274-277 in TTable)
  TTABLE_CAPTURE_WARNINGS = 14;  // validate-bde-ttable.txt: every block vs the TTable pair
  TTABLE_CAPTURE_ERRORS   = 146;
  STUB_HDR_OFFSET         = 3;   // the appended From-only header: after the new block's 2 lines
function ValidateFixture(const AName: string): string;
var
  P: string;
begin
  P:= TPath.Combine(ExtractFilePath(ParamStr(0)), 'fixtures\validate\' + AName);
  if not TFile.Exists(P) then
    P:= 'fixtures\validate\' + AName;
  if TFile.Exists(P) then
    Result:= TFile.ReadAllText(P)
  else
    Result:= '';
end;

function CountDiags(const ADiags: TArray<TValidateDiag>; AWarnings: Boolean): Integer;
var
  D: TValidateDiag;
begin
  Result:= 0;
  for D in ADiags do
    if D.IsWarning = AWarnings then
      Inc(Result);
end;

function JobFrom(const AJobs: TArray<TValidateJob>; const AFrom: string): Integer;
var
  i: Integer;
begin
  for i:= 0 to High(AJobs) do
    if SameText(AJobs[i].FromType, AFrom) then
      Exit(i);
  Result:= -1;
end;

procedure TestValidateParse;
var
  D: TArray<TValidateDiag>;
  X: TValidateDiag;
  Noise: Boolean;
begin
  Check('validate.fixture.present', ValidateFixture('validate-bde-ttable.txt') <> '', 'fixtures\validate missing');
  D:= ParseValidateOutput(ValidateFixture('validate-bde-syntax.txt'));
  Check('validate.parse.syntax.ok.is.empty', Length(D) = 0, IntToStr(Length(D)));

  D:= ParseValidateOutput(ValidateFixture('validate-bad-syntax.txt'));
  Check('validate.parse.bad.two.errors', (Length(D) = 2) and (CountDiags(D, False) = 2), IntToStr(Length(D)));
  if Length(D) = 2 then
  begin
    Check('validate.parse.bad.depth.line1', (D[0].Line = 1) and (Pos('#depth', D[0].Text) > 0), D[0].Text);
    Check('validate.parse.bad.fromonly.line2', (D[1].Line = 2) and (Pos('has no To type', D[1].Text) > 0), D[1].Text);
  end;

  D:= ParseValidateOutput(ValidateFixture('validate-bde-ttable.txt'));
  Check('validate.parse.ttable.warnings', CountDiags(D, True) = TTABLE_CAPTURE_WARNINGS, IntToStr(CountDiags(D, True)));
  Check('validate.parse.ttable.errors', CountDiags(D, False) = TTABLE_CAPTURE_ERRORS, IntToStr(CountDiags(D, False)));
  Noise:= False;
  for X in D do
    if (Pos('loaded defaults', X.Text) > 0) or (Pos('resolver:', X.Text) > 0) or (X.Line = 0) then
      Noise:= True;
  Check('validate.parse.ttable.no.noise', not Noise);

  D:= ParseValidateOutput('OK'#13#10'FATAL: cannot open --db x.sqlite'#13#10'warning: something odd'#13#10 + '  resolver: edges were derived by r=1'#13#10'(loaded defaults from C:\x.json)'#13#10);
  Check('validate.parse.fatal.is.error.line0', (Length(D) = 2) and (D[0].Line = 0) and not D[0].IsWarning, IntToStr(Length(D)));
  if Length(D) = 2 then
    Check('validate.parse.bare.warning.line0', (D[1].Line = 0) and D[1].IsWarning, D[1].Text);
  Check('validate.noise.ok', IsValidateNoise('OK') and IsValidateNoise('  ') and IsValidateNoise('(loaded defaults from C:\Projects\.drag-lint.json)'));
  Check('validate.noise.not.diag', not IsValidateNoise('line 3: link ToPath not found'));
end;

procedure TestValidateScopeBlocks;
var
  Book   : TRuleBook;
  Src    : string   ;
  Txt    : string   ;
  Txt2   : string   ;
  Dropped: Integer  ;
  Map    : TArray<TRuleNode>;
  Jobs   : TArray<TValidateJob>;
  K      : Integer  ;
  D      : TArray<TValidateDiag>;
  Job    : TValidateJob;
begin
  Src:= ValidateFixture('BDE-to-FireDAC.rules');
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(Src);
    Txt:= Book.SaveCompleteWithMap(Dropped, Map);
    Check('validate.map.text.equals.savecomplete', Txt = Book.SaveCompleteToString(Dropped));
    // The captures were taken on the FILE; their line numbers hold only if Save
    // re-emits it unchanged.
    Check('validate.map.bde.canonical', Txt = Src, Format('%d vs %d bytes', [Length(Txt), Length(Src)]));
    Check('validate.map.one.node.per.line', Length(Map) = Length(Txt.Split([#13#10])) - 1, IntToStr(Length(Map)));
    Check('validate.map.header.line205', (Length(Map) >= BDE_TTABLE_HDR) and (Map[BDE_TTABLE_HDR - 1].Kind = rnkConvert) and (Map[BDE_TTABLE_HDR - 1].FromType = 'Bde.DBTables.TTable'));

    Jobs:= BlockJobs(Txt);
    Check('validate.blocks.count', Length(Jobs) = BDE_BLOCKS, IntToStr(Length(Jobs)));
    K:= JobFrom(Jobs, 'Bde.DBTables.TTable');
    // Not IfThen: it evaluates BOTH arguments, and Jobs[-1] is an access violation.
    var Span: string:= 'no job';
    if K >= 0 then
      Span:= Format('%d..%d', [Jobs[K].FirstLine, Jobs[K].LastLine]);
    Check('validate.blocks.ttable.span', (K >= 0) and (Jobs[K].FirstLine = BDE_TTABLE_HDR) and (Jobs[K].LastLine = BDE_TTABLE_LAST) and (Jobs[K].ToType = 'FireDAC.Comp.Client.TFDTable'), Span);
    K:= JobFrom(Jobs, 'Bde.DBTables.TDatabase');
    Check('validate.blocks.tdatabase.mapping.lines', (K >= 0) and (Length(Jobs[K].MappingLines) = BDE_TRANSISO_LINES) and (Jobs[K].MappingLines[0] = BDE_TRANSISO_FIRST) and (Jobs[K].MappingLines[High(Jobs[K].MappingLines)] = BDE_TRANSISO_LAST));

    Check('validate.changed.none', Length(ChangedBlockJobs(Txt, Txt)) = 0);
    Check('validate.changed.new.book.all', Length(ChangedBlockJobs('', Txt)) = BDE_BLOCKS);

    // One link edited in the TTable block: that block only.
    Book.Nodes[BDE_UNREACHABLE_LINK - 1].Raw:= Book.Nodes[BDE_UNREACHABLE_LINK - 1].Raw + ' ';
    Txt2:= Book.SaveCompleteToString(Dropped);
    Jobs:= ChangedBlockJobs(Txt, Txt2);
    Check('validate.changed.one.link', (Length(Jobs) = 1) and (Jobs[0].FromType = 'Bde.DBTables.TTable'), IntToStr(Length(Jobs)));
    Book.LoadFromString(Src);

    // A file-scope #mapping clause edited: the block that #applies it (TBatchMove).
    Book.Nodes[BDE_BATCHMODE_CLAUSE - 1].Raw:= Book.Nodes[BDE_BATCHMODE_CLAUSE - 1].Raw + ' ';
    Txt2:= Book.SaveCompleteToString(Dropped);
    Jobs:= ChangedBlockJobs(Txt, Txt2);
    Check('validate.changed.mapping', (Length(Jobs) = 1) and (Jobs[0].FromType = 'Bde.DBTables.TBatchMove'), IntToStr(Length(Jobs)));
    Book.LoadFromString(Src);

    // A new block, and a From-only block (skipped -- the syntax pass reports it).
    Txt2:= Txt + '#convert A.TNew -> B.TNew'#13#10'#link X <- X'#13#10'#convert A.TStub -> '#13#10'#link Y <- Y'#13#10;
    Jobs:= ChangedBlockJobs(Txt, Txt2);
    Check('validate.changed.new.header', (Length(Jobs) = 1) and (Jobs[0].FromType = 'A.TNew') and (Jobs[0].FirstLine = BDE_LINES + 1) and (Jobs[0].LastLine = BDE_LINES + 2), IntToStr(Length(Jobs)));
    Check('validate.jobatline.fromonly.false', not JobAtLine(Txt2, BDE_LINES + STUB_HDR_OFFSET, Job));
    Check('validate.jobatline.ttable', JobAtLine(Txt, BDE_TTABLE_HDR, Job) and (Job.LastLine = BDE_TTABLE_LAST));
    Check('validate.jobatline.not.header', not JobAtLine(Txt, BDE_TTABLE_HDR + 1, Job));

    // The 145-error TQuery capture filtered to the TQuery block: 4 warnings, 0 errors.
    Check('validate.jobatline.tquery', JobAtLine(Txt, BDE_TQUERY_HDR, Job));
    D:= DiagsForJob(ParseValidateOutput(ValidateFixture('validate-bde-tquery.txt')), Job);
    Check('validate.filter.tquery.own.block', (CountDiags(D, False) = 0) and (CountDiags(D, True) = BLOCK_UNREACHABLE), Format('%d err %d warn', [CountDiags(D, False), CountDiags(D, True)]));
    // TDatabase's pair pass keeps the BdeTransIsolation mapping lines it applies.
    Check('validate.jobatline.tdatabase', JobAtLine(Txt, BDE_TDATABASE_HDR, Job));
    D:= DiagsForJob([Default(TValidateDiag)], Job); // line 0 is always kept
    Check('validate.filter.line0.kept', Length(D) = 1);
    var M: TValidateDiag:= Default(TValidateDiag);
    M.Line:= BDE_TRANSISO_CLAUSE;
    var N: TValidateDiag:= Default(TValidateDiag);
    N.Line:= BDE_BATCHMODE_CLAUSE; // BdeBatchMode: not applied by TDatabase
    D:= DiagsForJob([M, N], Job);
    Check('validate.filter.applied.mapping.only', (Length(D) = 1) and (D[0].Line = BDE_TRANSISO_CLAUSE), IntToStr(Length(D)));
  finally
    Book.Free;
  end;
end;

{ Cancel (the progress window's button) mid-way through a Save's passes: the TTable
  pass completes, the TQuery pass is cancelled. The book is already on disk, so the
  cancelled block must stay OWED: NextPending keeps its key and ChangedBlockJobs
  returns it on the next save although it no longer differs from the snapshot. }
procedure TestValidateScopeCancel;
var
  Book   : TRuleBook;
  Src    : string   ;
  Old    : string   ;
  Txt    : string   ;
  Dropped: Integer  ;
  Map    : TArray<TRuleNode>;
  Jobs   : TArray<TValidateJob>;
  R      : TScopedValidation;
  Pending: TArray<string>;
  Calls  : Integer  ;
  Stop   : Boolean  ;
  Fake   : TValidateFn;
  Cancel : TCancelledFn;
  QMark  : TRuleMark;
begin
  Src:= ValidateFixture('BDE-to-FireDAC.rules');
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(Src);
    Old:= Book.SaveCompleteToString(Dropped);
    // Edit one link in TTable and one in TQuery: two changed blocks.
    Book.Nodes[BDE_UNREACHABLE_LINK - 1].Raw:= Book.Nodes[BDE_UNREACHABLE_LINK - 1].Raw + ' ';
    Book.Nodes[BDE_TQUERY_HDR].Raw:= Book.Nodes[BDE_TQUERY_HDR].Raw + ' ';
    Txt:= Book.SaveCompleteWithMap(Dropped, Map);
    Jobs:= ChangedBlockJobs(Old, Txt);
    Check('validate.cancel.two.jobs', Length(Jobs) = 2, IntToStr(Length(Jobs)));
    // A mark from an earlier save on the TQuery block must survive the cancel.
    QMark:= Default(TRuleMark);
    QMark.Text:= 'line 321: earlier';
    Map[BDE_TQUERY_HDR].Marks:= [QMark];

    Calls:= 0;
    Stop := False;
    Fake:= function(const AText, AFrom, ATo: string): string
      begin
        Inc(Calls);
        if AFrom = 'Bde.DBTables.TQuery' then
          Stop:= True; // the user presses Cancel during this pass
        if AFrom = 'Bde.DBTables.TTable' then
          Result:= ValidateFixture('validate-bde-ttable.txt')
        else
          Result:= ValidateFixture('validate-bde-syntax.txt');
      end;
    Cancel:= function: Boolean
      begin
        Result:= Stop;
      end;
    R:= RunScopedValidation(Txt, Jobs, Fake, Cancel);
    Check('validate.cancel.flag', R.Cancelled and R.SyntaxDone);
    Check('validate.cancel.done.flags', (Length(R.JobDone) = 2) and R.JobDone[0] and not R.JobDone[1]);
    Check('validate.cancel.kept.done.only', (R.Warnings = BLOCK_UNREACHABLE) and (R.Errors = 0), Format('%d/%d', [R.Errors, R.Warnings]));
    Check('validate.cancel.verdict', Pos('cancelled -- 1 changed block(s) not checked: Bde.DBTables.TQuery', ValidateVerdict(R)) = 1, ValidateVerdict(R));
    ApplyValidateMarks(Book.Nodes.ToArray, Map, Jobs, R);
    Check('validate.cancel.marks.kept', (Length(Map[BDE_TQUERY_HDR].Marks) = 1) and (Map[BDE_TQUERY_HDR].Marks[0].Text = 'line 321: earlier'));
    Check('validate.cancel.done.block.marked', Length(Map[BDE_UNREACHABLE_LINK - 1].Marks) = 1);

    Pending:= NextPending(nil, Jobs, R);
    Check('validate.pending.has.cancelled', (Length(Pending) = 1) and (Pending[0] = Jobs[1].Key), IntToStr(Length(Pending)));
    // Next save: nothing changed against the NEW snapshot, but TQuery is owed.
    Jobs:= ChangedBlockJobs(Txt, Txt, Pending);
    Check('validate.pending.revalidated', (Length(Jobs) = 1) and (Jobs[0].FromType = 'Bde.DBTables.TQuery'), IntToStr(Length(Jobs)));
    Stop:= False;
    Cancel:= function: Boolean
      begin
        Result:= False;
      end;
    R:= RunScopedValidation(Txt, Jobs, Fake, Cancel);
    Pending:= NextPending(Pending, Jobs, R);
    Check('validate.pending.cleared', (Length(Pending) = 0) and not R.Cancelled, IntToStr(Length(Pending)));
    Check('validate.pending.none.unchanged', Length(ChangedBlockJobs(Txt, Txt, Pending)) = 0);

    // Cancelled before anything ran: no pass done, syntax marks untouched.
    Calls:= 0;
    Map[0].Marks:= nil;
    QMark.FromSyntax:= True;
    Map[0].Marks:= [QMark];
    R:= RunScopedValidation(Txt, Jobs, Fake,
      function: Boolean
      begin
        Result:= True;
      end);
    Check('validate.cancel.early.no.calls', (Calls = 0) and R.Cancelled and not R.SyntaxDone, IntToStr(Calls));
    ApplyValidateMarks(Book.Nodes.ToArray, Map, Jobs, R);
    Check('validate.cancel.early.syntax.marks.kept', Length(Map[0].Marks) = 1);
    Check('validate.cancel.early.verdict', Pos('syntax not checked', ValidateVerdict(R)) > 0, ValidateVerdict(R));
  finally
    Book.Free;
  end;
end;

{ ValidateText's Output feeds ParseValidateOutput, which reads it LINE by line. A
  merged stdout+stderr pipe interleaves the two by chunk, and on 2026-10-05 a driven
  Save showed "Validate: s, not a re-parse). (+3 more)": the tail of the engine's
  stderr "resolver: ... (minutes, not a re-parse)." advisory, split from its head by
  a stdout chunk, parsed as an ERROR. Stand-in: stdout, stderr, stdout. Separate
  pipes put every stdout line first and the stderr line after them, whole. }
{ Engine 1.26.2 (pin 1.26.2-alpha-20261006-205908) prints, on STDERR, for a
  convert-validate without --from/--to:
    NOTE: --from and --to not both given -- the book was PARSED only; ...
  1.25.2 did not, and the parser read it as a line-0 ERROR, so every Save said
  "failed". The validate-1262-*.stdout.txt / *.stderr.txt fixtures are REAL 1.26.2
  captures, each stream on its own (2026-10-06): bde-syntax and bad-syntax without
  a pair; bde-ttable with --from Bde.DBTables.TTable --to
  FireDAC.Comp.Client.TFDTable --db library-Win64 (exit 1, stderr = the resolver
  advisory only). RunCaptureStreaming hands the validator stdout, then stderr. }
function Validate1262(const AStem: string): string;
begin
  Result:= ValidateFixture('validate-1262-' + AStem + '.stdout.txt') + ValidateFixture('validate-1262-' + AStem + '.stderr.txt');
end;

function HasLineZero(const ADiags: TArray<TValidateDiag>): Boolean;
var
  D: TValidateDiag;
begin
  Result:= False;
  for D in ADiags do
    if D.Line = 0 then
      Exit(True);
end;

procedure TestValidate1262Note;
const
  NOTE_NEGATIVES = 3;  // 'line 12: NOTE: x', 'ERROR: ... NOTE: ...', 'note: z' -- all errors
  NOTE_DIAG_LINE = 12;
var
  Book   : TRuleBook;
  Txt    : string   ;
  Old    : string   ;
  Dropped: Integer  ;
  Map    : TArray<TRuleNode>;
  D      : TArray<TValidateDiag>;
  R      : TScopedValidation;
  Fake   : TValidateFn;
begin
  Check('validate.1262.fixture.present', Pos('NOTE: --from and --to not both given', ValidateFixture('validate-1262-bde-syntax.stderr.txt')) = 1, 'validate-1262-bde-syntax.stderr.txt missing or reworded');
  Check('validate.1262.note.in.diag.not.noise', not IsValidateNoise('line 12: NOTE: x'));
  Check('validate.1262.error.with.note.not.noise', not IsValidateNoise('ERROR: bad flag -- NOTE: see --help'));
  Check('validate.1262.lowercase.note.not.noise', not IsValidateNoise('note: x'));
  D:= ParseValidateOutput('line ' + IntToStr(NOTE_DIAG_LINE) + ': NOTE: x'#13#10'ERROR: bad -- NOTE: y'#13#10'note: z'#13#10);
  Check('validate.1262.note.negatives.diags', (Length(D) = NOTE_NEGATIVES) and (CountDiags(D, False) = NOTE_NEGATIVES) and (D[0].Line = NOTE_DIAG_LINE)
    and (D[1].Line = 0) and (D[2].Line = 0), IntToStr(Length(D)));
  Check('validate.1262.note.is.noise', IsValidateNoise('NOTE: --from and --to not both given -- the book was PARSED only; #link/#default paths were not checked (convert-apply validates every block)'));
  D:= ParseValidateOutput('NOTE: something'#13#10'FATAL: cannot open --db x.sqlite'#13#10'ERROR: bad flag'#13#10);
  Check('validate.1262.fatal.error.still.errors', (Length(D) = 2) and (CountDiags(D, False) = 2) and HasLineZero(D), IntToStr(Length(D)));

  D:= ParseValidateOutput(Validate1262('bde-syntax'));
  Check('validate.1262.syntax.ok.is.empty', Length(D) = 0, IntToStr(Length(D)));
  D:= ParseValidateOutput(Validate1262('bad-syntax'));
  Check('validate.1262.bad.two.errors.no.line0', (Length(D) = 2) and (CountDiags(D, False) = 2) and not HasLineZero(D), IntToStr(Length(D)));
  D:= ParseValidateOutput(Validate1262('bde-ttable'));
  Check('validate.1262.ttable.counts', (CountDiags(D, True) = TTABLE_CAPTURE_WARNINGS) and (CountDiags(D, False) = TTABLE_CAPTURE_ERRORS) and not HasLineZero(D),
    Format('%d warn %d err', [CountDiags(D, True), CountDiags(D, False)]));

  Fake:= function(const AText, AFrom, ATo: string): string
    begin
      if AFrom = '' then
        Result:= Validate1262('bde-syntax')
      else if AFrom = 'Bde.DBTables.TTable' then
        Result:= Validate1262('bde-ttable')
      else
        Result:= 'FATAL: unexpected pair ' + AFrom;
    end;
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(ValidateFixture('BDE-to-FireDAC.rules'));
    Txt:= Book.SaveCompleteWithMap(Dropped, Map);
    R:= RunScopedValidation(Txt, nil, Fake);
    Check('validate.1262.run.unchanged.ok', (R.Errors = 0) and (R.Warnings = 0) and (ValidateVerdict(R) = 'OK'), ValidateVerdict(R));
    Book.Nodes[BDE_UNREACHABLE_LINK - 1].Raw:= Book.Nodes[BDE_UNREACHABLE_LINK - 1].Raw + ' ';
    Old:= Txt;
    Txt:= Book.SaveCompleteWithMap(Dropped, Map);
    R:= RunScopedValidation(Txt, ChangedBlockJobs(Old, Txt), Fake);
    Check('validate.1262.run.changed.warnings', ValidateVerdict(R) = 'OK, 4 warning(s) -- see marked rules', ValidateVerdict(R));
  finally
    Book.Free;
  end; // try
end;

// CONV-BOOKVALID: each pair pass costs one engine process (the dominant cost of
// a Save), so a pair shared by several blocks is asked ONCE and its answer is
// read for every block that owns the pair.
procedure TestValidatePairCache;
var
  Jobs : TArray<TValidateJob>;
  Calls: TArray<string>;
  Fake : TValidateFn;
  R    : TScopedValidation;
  Txt  : string;

  function Job(const AFrom, ATo, AKey: string; AFirst, ALast: Integer): TValidateJob;
  begin
    Result:= Default(TValidateJob);
    Result.FromType := AFrom;
    Result.ToType   := ATo;
    Result.Key      := AKey;
    Result.FirstLine:= AFirst;
    Result.LastLine := ALast;
  end;

begin
  Txt:= '#convert TA -> TB' + #13#10 + '#link x <- y' + #13#10 + '#convert TA -> TB' + #13#10 + '#link z <- w' + #13#10 + '#convert TC -> TD' + #13#10;
  Jobs:= [Job('TA', 'TB', 'a1', 1, 2), Job('TA', 'TB', 'a2', 3, 4), Job('TC', 'TD', 'c1', 5, 5)];  // dl:ok magic-literal@35db -- REVIEWED 2026-11-04 int3: test fixture data and its assertion
  Calls:= nil;
  Fake:= function(const AText, AFrom, ATo: string): string
    begin
      Calls:= Calls + [AFrom + '|' + ATo];
      if AFrom = 'TA' then  // dl:ok ifthen-to-if-expression@bccd -- REVIEWED 2026-11-04 int3: test fixture data and its assertion
        Result:= 'line 2: bad link' + #13#10 + 'line 4: bad link too'
      else
        Result:= 'OK';
    end;
  R:= RunScopedValidation(Txt, Jobs, Fake);
  Check('validate.paircache.calls', Length(Calls) = 3, string.Join(';', Calls));  // dl:ok magic-literal@2907 -- REVIEWED 2026-11-04 expected call count is the assertion data of the fixture
  Check('validate.paircache.diags.per.block', (Length(R.JobDiags[0]) = 1) and (Length(R.JobDiags[1]) = 1) and (Length(R.JobDiags[2]) = 0)  // dl:ok boolean-expression-complexity@0a39 -- REVIEWED 2026-11-04 int3: test fixture data and its assertion
    and R.JobDone[0] and R.JobDone[1] and R.JobDone[2], Format('%d/%d/%d', [Length(R.JobDiags[0]), Length(R.JobDiags[1]), Length(R.JobDiags[2])]));
end;

procedure TestValidateTextStreams;
const
  STANDIN_CMD = '@echo off'#13#10'echo line 1: warning: first'#13#10'echo   resolver: edges were derived by r=1 (minutes, not a re-parse). 1>&2'#13#10 +
    'echo line 2: warning: second'#13#10'exit /b 0'#13#10;
var
  Dir: string         ;
  Eng: TEngineAdapter ;
  Res: TValidateResult;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'validate-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'standin.cmd'), STANDIN_CMD, TEncoding.ASCII);
    Eng:= TEngineAdapter.Create(TPath.Combine(Dir, 'standin.cmd'), []);
    try
      Res:= Eng.ValidateText('#note x'#13#10, 'A.TFrom', 'B.TTo');
      var D: TArray<TValidateDiag>:= ParseValidateOutput(Res.Output);
      Check('validate.text.standin.ran', Pos('line 1: warning: first', Res.Output) > 0, Res.Output);
      Check('validate.text.stdout.before.stderr', (Pos('line 2: warning: second', Res.Output) > 0) and (Pos('line 2: warning: second', Res.Output) < Pos('resolver:', Res.Output)), Res.Output);
      Check('validate.text.two.warnings.no.error', (CountDiags(D, True) = 2) and (CountDiags(D, False) = 0), Res.Output);
    finally
      Eng.Free;
    end;
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

procedure TestValidateScopeRun;
var
  Book   : TRuleBook;
  Src    : string   ;
  Txt    : string   ;
  Dropped: Integer  ;
  Map    : TArray<TRuleNode>;
  Jobs   : TArray<TValidateJob>;
  Calls  : TArray<string>;
  R      : TScopedValidation;
  Fake   : TValidateFn;
  E, W   : Integer  ;
begin
  Src:= ValidateFixture('BDE-to-FireDAC.rules');
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(Src);
    Txt:= Book.SaveCompleteWithMap(Dropped, Map);
    Calls:= nil;
    Fake:= function(const AText, AFrom, ATo: string): string
      begin
        Calls:= Calls + [AFrom + '|' + ATo];
        if AFrom = '' then
          Result:= ValidateFixture('validate-bde-syntax.txt')
        else if AFrom = 'Bde.DBTables.TTable' then
          Result:= ValidateFixture('validate-bde-ttable.txt')
        else
          Result:= 'FATAL: unexpected pair ' + AFrom;
      end;

    // Unchanged save: the syntax pass only.
    R:= RunScopedValidation(Txt, ChangedBlockJobs(Txt, Txt), Fake);
    Check('validate.run.unchanged.one.call', (Length(Calls) = 1) and (Calls[0] = '|'), string.Join(';', Calls));
    Check('validate.run.unchanged.ok', (R.Errors = 0) and (R.Warnings = 0) and (ValidateVerdict(R) = 'OK'), ValidateVerdict(R));

    // The TTable block edited: syntax + its own pair; the 146 errors of the other
    // blocks are not kept, its 4 warnings are -- although the engine exited 1.
    Calls:= nil;
    Book.Nodes[BDE_UNREACHABLE_LINK - 1].Raw:= Book.Nodes[BDE_UNREACHABLE_LINK - 1].Raw + ' ';
    var Old: string:= Txt;
    Txt:= Book.SaveCompleteWithMap(Dropped, Map);
    Jobs:= ChangedBlockJobs(Old, Txt);
    R:= RunScopedValidation(Txt, Jobs, Fake);
    Check('validate.run.changed.two.calls', (Length(Calls) = 2) and (Calls[1] = 'Bde.DBTables.TTable|FireDAC.Comp.Client.TFDTable'), string.Join(';', Calls));
    Check('validate.run.changed.counts', (R.Errors = 0) and (R.Warnings = BLOCK_UNREACHABLE), Format('%d err %d warn', [R.Errors, R.Warnings]));
    Check('validate.run.verdict.warnings', ValidateVerdict(R) = 'OK, 4 warning(s) -- see marked rules', ValidateVerdict(R));

    // Marks: on the rule that emitted the line, never in the text.
    var Before: string:= Book.Snapshot;
    ApplyValidateMarks(Book.Nodes.ToArray, Map, Jobs, R);
    Check('validate.marks.on.link.274', (Length(Map[BDE_UNREACHABLE_LINK - 1].Marks) = 1) and Map[BDE_UNREACHABLE_LINK - 1].Marks[0].IsWarning and (Pos('FieldOptions.AutoCreateMode', Map[BDE_UNREACHABLE_LINK - 1].Marks[0].Text) > 0));
    Check('validate.marks.not.in.snapshot', Book.Snapshot = Before);
    MarksText(BlockMarkNodes(Book, BDE_TTABLE_HDR - 1), E, W);
    Check('validate.marks.block.ttable', (E = 0) and (W = BLOCK_UNREACHABLE), Format('%d/%d', [E, W]));
    MarksText(BlockMarkNodes(Book, BDE_TQUERY_HDR - 1), E, W);
    Check('validate.marks.block.tquery.none', (E = 0) and (W = 0), Format('%d/%d', [E, W]));
    Check('validate.marker.text', (MarkerText(0, BLOCK_UNREACHABLE) = '4 warn') and (MarkerText(1, 2) = '1 err, 2 warn') and (MarkerText(0, 0) = ''), MarkerText(1, 2));

    // A later save that did not change the block keeps its marks...
    ApplyValidateMarks(Book.Nodes.ToArray, Map, nil, RunScopedValidation(Txt, nil, Fake));
    Check('validate.marks.unchanged.kept', Length(Map[BDE_UNREACHABLE_LINK - 1].Marks) = 1);
    // ...and revalidating it replaces them.
    var Clean: TScopedValidation:= Default(TScopedValidation);
    SetLength(Clean.JobDiags, Length(Jobs));
    // Every pass completed and found nothing (a cancelled one would keep its marks).
    Clean.SyntaxDone:= True;
    SetLength(Clean.JobDone, Length(Jobs));
    for var k:= 0 to High(Jobs) do
      Clean.JobDone[k]:= True;
    ApplyValidateMarks(Book.Nodes.ToArray, Map, Jobs, Clean);
    Check('validate.marks.revalidated.cleared', Length(Map[BDE_UNREACHABLE_LINK - 1].Marks) = 0);

    // Syntax marks are replaced on every pass; a FATAL counts as an error.
    var Bad: TScopedValidation:= RunScopedValidation('x', nil,
      function(const AText, AFrom, ATo: string): string
      begin
        Result:= 'line 1: #depth must be an integer 1..10'#13#10'FATAL: db locked'#13#10;
      end);
    Check('validate.run.fatal.is.error', (Bad.Errors = 2) and (Pos('line 1: #depth', ValidateVerdict(Bad)) = 1) and (Pos('(+1 more)', ValidateVerdict(Bad)) > 0), ValidateVerdict(Bad));
    ApplyValidateMarks(Book.Nodes.ToArray, Map, nil, Bad);
    Check('validate.marks.syntax.added', (Length(Map[0].Marks) = 1) and Map[0].Marks[0].FromSyntax);
    ApplyValidateMarks(Book.Nodes.ToArray, Map, nil, Clean);
    Check('validate.marks.syntax.replaced', Length(Map[0].Marks) = 0);
  finally
    Book.Free;
  end;
end;

{ The live tests' engine is chosen EXPLICITLY: beside the runner, else the exe
  CONVRULES_TEST_ENGINE names. Never a silent fallback to third_party\dll-win64 --
  that folder is the live, rebuilt-without-warning engine (2026-10-05: an
  unreviewed 1.21.0 build sat there while this suite was being run). }
procedure TestChooseTestEngine;
var
  Dir : string;
  Exe : string;
  Why : string;
  Got : string;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'engchoice-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    Got:= ChooseTestEngine(Dir, '', Why);
    Check('engine.choice.none.is.empty', Got = '', Got);
    Check('engine.choice.none.says.why', (Pos(TEST_ENGINE_ENV, Why) > 0) and (Pos('beside', Why) > 0), Why);
    Got:= ChooseTestEngine(Dir, TPath.Combine(Dir, 'missing.exe'), Why);
    Check('engine.choice.env.missing.refused', (Got = '') and (Pos('missing.exe', Why) > 0), Got + ' / ' + Why);
    Exe:= TPath.Combine(Dir, 'named.exe');
    TFile.WriteAllText(Exe, 'x');
    Got:= ChooseTestEngine(Dir, Exe, Why);
    Check('engine.choice.env.used', SameText(Got, Exe), Got);
    TFile.WriteAllText(TPath.Combine(Dir, 'drag-lint.exe'), 'x');
    Got:= ChooseTestEngine(Dir, Exe, Why);
    Check('engine.choice.beside.wins', SameText(Got, TPath.Combine(Dir, 'drag-lint.exe')), Got);
    Check('engine.choice.never.dll-win64', Pos('dll-win64', LowerCase(ResolveExe)) = 0, ResolveExe);
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

{ Every engine verb whose stdout is PARSED (JSON / sql / query) reads it over a
  pipe of its own. The stand-ins write the stdout line in two pieces with a stderr
  line between them; a merged pipe puts the noise INSIDE the JSON. }
procedure TestStdoutSeparateFromStderr;
const
  CAPS_CMD = '@echo off'#13#10'<nul set /p ={"capabilities":{"book_depth"'#13#10'echo noise-on-stderr 1>&2'#13#10'echo :true}}'#13#10;
  SQL_CMD  = '@echo off'#13#10'<nul set /p ={"rows":[["A.pas"'#13#10'echo noise-on-stderr 1>&2'#13#10'echo ]]}'#13#10;
var
  Dir  : string;
  Eng  : TEngineAdapter;
  Files: TArray<string>;
  Err  : string;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'pipes-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'caps.cmd'), CAPS_CMD, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'sql.cmd'), SQL_CMD, TEncoding.ASCII);
    Eng:= TEngineAdapter.Create(TPath.Combine(Dir, 'caps.cmd'), []);
    try
      Check('pipes.info.json.whole', MatchText(CAPABILITY_BOOK_DEPTH, Eng.CapabilityNames), string.Join(',', Eng.CapabilityNames));
    finally
      Eng.Free;
    end;
    Eng:= TEngineAdapter.Create(TPath.Combine(Dir, 'sql.cmd'), []);
    try
      var Ok: Boolean:= Eng.ListIndexedFiles(['x.sqlite'], Files, Err);
      Check('pipes.sql.json.whole', Ok and (Length(Files) = 1) and (Files[0] = 'A.pas'), Err);
    finally
      Eng.Free;
    end;
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

{ ResolveClassQName (a `query`, 0.5-1 s) runs INSIDE the long-call runner, on its
  worker: the progress window and its Cancel cover it, and FTreeLoads (counted by
  the editor's runner) holds depth commits back. The stand-in engine logs every
  call and answers exit 1 (no such class / no tree). }
{ Lines in the stand-in engine's call log (0 when it was never called). }
function LogLineCount(const APath: string): Integer;
begin
  if TFile.Exists(APath) then
    Result:= Length(TFile.ReadAllLines(APath))
  else
    Result:= 0;
end;

procedure TestProptreeResolveInRunner;
const
  LOG_CMD = '@echo %1>>"%~dp0calls.log"'#13#10'@exit /b 1'#13#10;
var
  Dir     : string;
  Log     : string;
  Eng     : TEngineAdapter;
  Tree    : TProptree;
  Err     : string;
  Note    : string;
  CallsIn : Integer;
  Ran     : Boolean;
begin

  Dir:= TPath.Combine(TPath.GetTempPath, 'resolve-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  Log:= TPath.Combine(Dir, 'calls.log');
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'engine.cmd'), LOG_CMD, TEncoding.ASCII);
    Eng:= TEngineAdapter.Create(TPath.Combine(Dir, 'engine.cmd'), []);
    try
      CallsIn:= -1;
      Ran    := False;
      Eng.LongCallRunner:=
        function(const ATitle: string; const AWork: TStreamingWork): Integer
        begin
          CallsIn:= LogLineCount(Log); // engine calls made BEFORE the runner was entered
          Ran:= True;
          Result:= AWork(nil, nil);
        end;
      Eng.GetProptree('TFoo', Tree, Err, Note);
      Check('resolve.inside.runner', Ran and (CallsIn = 0), Format('engine calls before the runner: %d', [CallsIn]));
      Check('resolve.then.proptree', LogLineCount(Log) = 2, IntToStr(LogLineCount(Log)));

      // Cancel pressed before the work starts: no engine call at all.
      TFile.Delete(Log);
      Eng.LongCallRunner:=
        function(const ATitle: string; const AWork: TStreamingWork): Integer
        var
          T: TCancelToken;
        begin
          T:= TCancelToken.Create;
          try
            T.Cancel;
            Result:= AWork(nil, T);
          finally
            T.Free;
          end;
        end;
      var Ok: Boolean:= Eng.GetProptree('TFoo', Tree, Err, Note);
      Check('resolve.cancel.no.engine.call', (not Ok) and Eng.LastCancelled and (LogLineCount(Log) = 0), Format('calls=%d err=%s', [LogLineCount(Log), Err]));
    finally
      Eng.Free;
    end;
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

{ STARTUP2 (2026-10-27): RunInLongCall runs ordinary adapter calls inside the long-call
  runner (the progress window's worker) and its Cancel stops the engine call in flight.
  The --form start-up's three descendant sets (~6.5 s) and the unit picker's library
  lists (11.5 s) ran on the main thread with no window and no Cancel. The stand-ins log
  every call and answer one class name; the sleeping one runs ~6 s. }
procedure TestRunInLongCall;
const
  LOG_CMD         = '@echo %1>>"%~dp0calls.log"'#13#10'@echo TFoo'#13#10'@exit /b 0'#13#10;
  SLEEP_CMD       = '@ping -n 7 127.0.0.1 >nul'#13#10;
  PART_CMD        = '@echo TFoo'#13#10'@ping -n 7 127.0.0.1 >nul'#13#10;
  CANCEL_AFTER_MS = 300;
  CANCEL_BOUND_MS = 3000; // cancel + process teardown, far under the stand-in's ~6 s
  TITLE           = 'Loading class sets';
var
  Dir    : string;
  Log    : string;
  Eng    : TEngineAdapter;
  Names  : TArray<string>;
  Err    : string;
  Ok     : Boolean;
  Ran    : Boolean;
  CallsIn: Integer;
  Seen   : string;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'longcall-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  Log:= TPath.Combine(Dir, 'calls.log');
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'log.cmd'), LOG_CMD, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'sleep.cmd'), SLEEP_CMD, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'part.cmd'), PART_CMD, TEncoding.ASCII);
    Eng:= TEngineAdapter.Create(TPath.Combine(Dir, 'log.cmd'), []);
    try
      // No runner: inline, uncancellable, the answer is kept.
      Ok:= False;
      Ran:= Eng.RunInLongCall(TITLE, procedure begin Ok:= Eng.ListDescendantsOf('TControl', Names, Err); end);
      Check('longcall.inline.runs', Ran and Ok and (Length(Names) = 1) and not Eng.LastCancelled, Format('ran=%s ok=%s n=%d err=%s', [BoolToStr(Ran, True), BoolToStr(Ok, True), Length(Names), Err]));

      // A runner: the calls are made INSIDE it, under its title.
      TFile.Delete(Log);
      CallsIn:= -1;
      Seen   := '';
      Eng.LongCallRunner:=
        function(const ATitle: string; const AWork: TStreamingWork): Integer
        begin
          CallsIn:= LogLineCount(Log);
          Seen   := ATitle;
          Result := AWork(nil, nil);
        end;
      Ran:= Eng.RunInLongCall(TITLE, procedure begin Ok:= Eng.ListDescendantsOf('TControl', Names, Err); end);
      Check('longcall.inside.runner', Ran and Ok and (CallsIn = 0) and (LogLineCount(Log) = 1) and (Seen = TITLE), Format('before=%d after=%d title=%s', [CallsIn, LogLineCount(Log), Seen]));

      // Cancel pressed before the work starts: no engine call, not a success.
      TFile.Delete(Log);
      Eng.LongCallRunner:=
        function(const ATitle: string; const AWork: TStreamingWork): Integer
        var
          T: TCancelToken;
        begin
          T:= TCancelToken.Create;
          try
            T.Cancel;
            Result:= AWork(nil, T);
          finally
            T.Free;
          end;
        end;
      Ran:= Eng.RunInLongCall(TITLE, procedure begin Ok:= Eng.ListDescendantsOf('TControl', Names, Err); end);
      Check('longcall.cancel.before.no.call', (not Ran) and Eng.LastCancelled and (LogLineCount(Log) = 0), Format('ran=%s calls=%d', [BoolToStr(Ran, True), LogLineCount(Log)]));
    finally
      Eng.Free;
    end;

    // Cancel DURING an engine call: the call stops, its answer is a failure, not a short list.
    Eng:= TEngineAdapter.Create(TPath.Combine(Dir, 'sleep.cmd'), []);
    try
      Eng.LongCallRunner:=
        function(const ATitle: string; const AWork: TStreamingWork): Integer
        var
          T : TCancelToken;
          Th: TThread;
        begin
          T:= TCancelToken.Create;
          try
            // The stand-in for the user's Cancel click, from another thread as the window's is.
            Th:= TThread.CreateAnonymousThread(
              procedure
              begin
                TThread.Sleep(CANCEL_AFTER_MS);
                T.Cancel;
              end);
            Th.FreeOnTerminate:= False;
            Th.Start;
            try
              Result:= AWork(nil, T);
            finally
              Th.WaitFor;
              Th.Free;
            end;
          finally
            T.Free;
          end;
        end;
      Ok:= True;
      var LStart: UInt64:= GetTickCount64;
      Ran:= Eng.RunInLongCall(TITLE, procedure begin Ok:= Eng.ListUnits(['a.sqlite'], Names, Err); end);
      var LElapsed: UInt64:= GetTickCount64 - LStart;
      Check('longcall.cancel.stops.call', (not Ran) and Eng.LastCancelled and (not Ok) and (LElapsed < CANCEL_BOUND_MS), Format('ran=%s ok=%s %d ms err=%s', [BoolToStr(Ran, True), BoolToStr(Ok, True), LElapsed, Err]));

      // A descendant query cancelled after its first line: a failure, never that one line
      // as the whole set (it took exit 2 alone as a failure, and read a cancelled call's
      // partial output as the answer).
      var LPart: TEngineAdapter:= TEngineAdapter.Create(TPath.Combine(Dir, 'part.cmd'), []);
      try
        LPart.LongCallRunner:= Eng.LongCallRunner;
        Ok:= True;
        Ran:= LPart.RunInLongCall(TITLE, procedure begin Ok:= LPart.ListDescendantsOf('TControl', Names, Err); end);
        Check('longcall.cancel.descendants.not.short', (not Ran) and (not Ok) and (Length(Names) = 0), Format('ran=%s ok=%s n=%d err=%s', [BoolToStr(Ran, True), BoolToStr(Ok, True), Length(Names), Err]));
      finally
        LPart.Free;
      end;
    finally
      Eng.Free;
    end;
  finally
    TDirectory.Delete(Dir, True);
  end;

  // A cancelled load is said, with its consequence and how it is retried (never stale-silent).
  Check('longcall.sets.cancelled.text', ContainsText(DescendantSetsCancelledText, 'cancelled') and ContainsText(DescendantSetsCancelledText, '[?]') and ContainsText(DescendantSetsCancelledText, 'again'), DescendantSetsCancelledText);
  Check('longcall.picklists.cancelled.text', ContainsText(PickListsCancelledText, 'cancelled') and ContainsText(PickListsCancelledText, 'MISSING') and ContainsText(PickListsCancelledText, 'again'), PickListsCancelledText);

  // LIBDESC: a FAILED set load is said once with the ancestor and the engine's reason; nothing failed = no text.
  var LFailed: string:= DescendantSetsFailedText(['TControl', 'TPersistent'], ['engine exited 2', '']);
  Check('libdesc.failed.text.names', ContainsText(LFailed, 'TControl') and ContainsText(LFailed, 'engine exited 2') and ContainsText(LFailed, '[?]') and ContainsText(LFailed, 'again'), LFailed);
  Check('libdesc.failed.text.noreason', ContainsText(DescendantSetsFailedText(['TPersistent'], ['']), 'TPersistent'), DescendantSetsFailedText(['TPersistent'], ['']));
  Check('libdesc.classes.cancelled.text', ContainsText(ClassListsCancelledText, 'cancelled') and ContainsText(ClassListsCancelledText, 'again'), ClassListsCancelledText);
  Check('libdesc.failed.text.none', DescendantSetsFailedText([], []) = '', DescendantSetsFailedText([], []));
end;
{ ResolveClassQName answers are cached for the session (job C6 follow-up): every
  rule click resolved its From and To classes again (0.5-1.2 s each), so even a
  trivial load flashed the progress window. Keyed on the name (case-insensitive,
  as Delphi is) AND the --db set; a NEGATIVE answer (exit 1: no such class) is an
  answer and is cached; a FAILED lookup is not. Cleared by SetDbs, by
  ClearResolveCache and by IndexProject. The stand-ins log every call. }
{ Calls of one verb in the stand-in engine's log (each line is the verb, %1). }
function VerbCount(const APath, AVerb: string): Integer;
var
  L: string;
begin
  Result:= 0;
  if TFile.Exists(APath) then
    for L in TFile.ReadAllLines(APath) do
      if SameText(Trim(L), AVerb) then
        Inc(Result);
end;

procedure TestResolveCache;
const
  MISS_CMD = '@echo %1>>"%~dp0calls.log"'#13#10'@exit /b 1'#13#10;  // query: no such class; proptree: no tree
  FAIL_CMD = '@echo %1>>"%~dp0calls.log"'#13#10'@exit /b 2'#13#10;  // the call itself failed
var
  Dir : string;
  Log : string;
  Eng : TEngineAdapter;
  Tree: TProptree;
  Err : string;
  Note: string;
  Out : string;
  Q   : Integer; // query calls logged before the step under test

  procedure Load(const AName: string);
  begin
    Eng.GetProptree(AName, Tree, Err, Note);
  end;

begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'rcache-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  Log:= TPath.Combine(Dir, 'calls.log');
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'miss.cmd'), MISS_CMD, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'fail.cmd'), FAIL_CMD, TEncoding.ASCII);
    Eng:= TEngineAdapter.Create(TPath.Combine(Dir, 'miss.cmd'), ['a.sqlite']);
    try
      Eng.LongCallRunner:=
        function(const ATitle: string; const AWork: TStreamingWork): Integer
        begin
          Result:= AWork(nil, nil);
        end;
      Load('TFoo');
      Check('rcache.negative.answer', (VerbCount(Log, 'query') = 1) and (Pos('cannot resolve', Err) = 0), Err);
      Load('TFoo');
      Check('rcache.negative.cached', VerbCount(Log, 'query') = 1, IntToStr(VerbCount(Log, 'query')));
      Check('rcache.proptree.still.runs', VerbCount(Log, 'proptree') = 2, IntToStr(VerbCount(Log, 'proptree')));
      Load('tfoo');
      Check('rcache.key.case.insensitive', VerbCount(Log, 'query') = 1, IntToStr(VerbCount(Log, 'query')));
      Load('TBar');
      Check('rcache.key.other.name.misses', VerbCount(Log, 'query') = 2, IntToStr(VerbCount(Log, 'query')));
      Q:= VerbCount(Log, 'query');
      Eng.SetDbs(['b.sqlite']);
      Load('TFoo');
      Check('rcache.cleared.by.setdbs', VerbCount(Log, 'query') = Q + 1, IntToStr(VerbCount(Log, 'query')));
      Q:= VerbCount(Log, 'query');
      Eng.ClearResolveCache;
      Load('TFoo');
      Check('rcache.cleared.explicitly', VerbCount(Log, 'query') = Q + 1, IntToStr(VerbCount(Log, 'query')));
      Q:= VerbCount(Log, 'query');
      Eng.IndexProject('x.dproj', 'b.sqlite', Out);
      Load('TFoo');
      Check('rcache.cleared.by.reindex', VerbCount(Log, 'query') = Q + 1, IntToStr(VerbCount(Log, 'query')));
      // Cancelled before the lookup: nothing resolved, so nothing may be cached.
      Eng.ClearResolveCache;
      Q:= VerbCount(Log, 'query');
      Eng.LongCallRunner:=
        function(const ATitle: string; const AWork: TStreamingWork): Integer
        var
          T: TCancelToken;
        begin
          T:= TCancelToken.Create;
          try
            T.Cancel;
            Result:= AWork(nil, T);
          finally
            T.Free;
          end;
        end;
      Load('TBaz');
      Eng.LongCallRunner:=
        function(const ATitle: string; const AWork: TStreamingWork): Integer
        begin
          Result:= AWork(nil, nil);
        end;
      Load('TBaz');
      Check('rcache.cancel.not.cached', VerbCount(Log, 'query') = Q + 1, IntToStr(VerbCount(Log, 'query')));
    finally
      Eng.Free;
    end;
    TFile.Delete(Log);
    Eng:= TEngineAdapter.Create(TPath.Combine(Dir, 'fail.cmd'), ['a.sqlite']);
    try
      Eng.LongCallRunner:=
        function(const ATitle: string; const AWork: TStreamingWork): Integer
        begin
          Result:= AWork(nil, nil);
        end;
      Load('TFoo');
      Check('rcache.failure.reported', Pos('cannot resolve', Err) > 0, Err);
      Load('TFoo');
      Check('rcache.failure.not.cached', VerbCount(Log, 'query') = 2, IntToStr(VerbCount(Log, 'query')));
    finally
      Eng.Free;
    end;
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

{ C8 E1: the .dfm scan lists every inherited / inline object, nested ones included,
  with name, class, line, enclosing frame class and enclosing block type. Lists ('<',
  '(', '{' values) are skipped whole, so a collection's item/end never closes a
  component; quoted text is never a header. }
procedure TestInheritanceScan;
const
  DESC_DFM =
    'inherited dmlCPData: TdmlCPData' + sLineBreak +
    '  Height = 480' + sLineBreak +
    '  inherited tblFtrs: TTable' + sLineBreak +
    '    inherited tblFtrsDimName: TStringField' + sLineBreak +
    '      DisplayLabel = ''Characteristic Name''' + sLineBreak +
    '    end' + sLineBreak +
    '  end' + sLineBreak +
    '  inherited qryScrap: TQuery [2]' + sLineBreak +
    '    SQL.Strings = (' + sLineBreak +
    '      ''select a, b'' +' + sLineBreak +
    '      ''from t)'')' + sLineBreak +
    '  end' + sLineBreak +
    '  object qryOwn: TQuery' + sLineBreak +
    '  end' + sLineBreak +
    'end' + sLineBreak;
  FRAME_DFM =
    'object Form2: TForm2' + sLineBreak +
    '  Caption = ''inherited fake: TTable''' + sLineBreak +
    '  inline Frame11: TFrame1' + sLineBreak +
    '    inherited Button1: TButton' + sLineBreak +
    '      Caption = ''Go''' + sLineBreak +
    '    end' + sLineBreak +
    '  end' + sLineBreak +
    '  object Grid: TDBGrid' + sLineBreak +
    '    Columns = <' + sLineBreak +
    '      item' + sLineBreak +
    '        Expanded = False' + sLineBreak +
    '      end' + sLineBreak +
    '      item' + sLineBreak +
    '        Title.Caption = ''a > b''' + sLineBreak +
    '      end>' + sLineBreak +
    '  end' + sLineBreak +
    '  object After: TLabel' + sLineBreak +
    '  end' + sLineBreak +
    'end' + sLineBreak;
  // Ruling R2: a string CONTINUATION line holding '=' and '(' is not a property
  // assignment, so it must not open a list skip that would swallow every header after it.
  CONT_DFM =
    'inherited Form3: TForm3' + sLineBreak +
    '  object Lbl: TLabel' + sLineBreak +
    '    Hint =' + sLineBreak +
    '      ''abc = (def'' +' + sLineBreak +
    '      ''ghi''' + sLineBreak +
    '  end' + sLineBreak +
    '  inherited qryLate: TQuery' + sLineBreak +
    '  end' + sLineBreak +
    'end' + sLineBreak;
  LINE_DIM   = 4;
  LINE_SCRAP = 8;
  LINE_LATE  = 7;
  INSTANCES_IN_DESC = 3;
var
  S     : TDfmInheritance;
  Opener: TDfmOpener;
  Typ   : string;
begin
  S:= ScanDfmInheritance(DESC_DFM);
  Check('inherit.scan.root', S.RootClass = 'TdmlCPData', S.RootClass);
  Check('inherit.scan.count', Length(S.Instances) = INSTANCES_IN_DESC, IntToStr(Length(S.Instances)));
  if Length(S.Instances) = INSTANCES_IN_DESC then
  begin
    Check('inherit.scan.plain', (S.Instances[0].Name = 'tblFtrs') and (S.Instances[0].TypeName = 'TTable') and (S.Instances[0].Opener = doInherited)
      and (S.Instances[0].FrameClass = '') and (S.Instances[0].ParentType = ''));
    Check('inherit.scan.nested', (S.Instances[1].Name = 'tblFtrsDimName') and (S.Instances[1].Line = LINE_DIM) and (S.Instances[1].ParentType = 'TTable'),
      Format('%s line %d parent %s', [S.Instances[1].Name, S.Instances[1].Line, S.Instances[1].ParentType]));
    Check('inherit.scan.index.suffix', (S.Instances[2].TypeName = 'TQuery') and (S.Instances[2].Line = LINE_SCRAP), S.Instances[2].TypeName);
  end;
  Check('inherit.scan.list.skipped', FindDfmObject(DESC_DFM, 'qryOwn', Opener, Typ) and (Opener = doObject) and (Typ = 'TQuery'), Typ);

  S:= ScanDfmInheritance(FRAME_DFM);
  Check('inherit.scan.quoted.not.header', Length(S.Instances) = 2, IntToStr(Length(S.Instances)));
  if Length(S.Instances) = 2 then
  begin
    Check('inherit.scan.inline', (S.Instances[0].Name = 'Frame11') and (S.Instances[0].Opener = doInline) and (S.Instances[0].FrameClass = ''));
    Check('inherit.scan.frame.child', (S.Instances[1].Name = 'Button1') and (S.Instances[1].Opener = doInherited)
      and (S.Instances[1].FrameClass = 'TFrame1') and (S.Instances[1].ParentType = 'TFrame1'), S.Instances[1].FrameClass);
  end;
  Check('inherit.find.after.collection', FindDfmObject(FRAME_DFM, 'after', Opener, Typ) and (Opener = doObject) and (Typ = 'TLabel'), Typ);
  Check('inherit.find.ignores.frame.children', not FindDfmObject(FRAME_DFM, 'Button1', Opener, Typ));
  Check('inherit.find.absent', not FindDfmObject(FRAME_DFM, 'NoSuch', Opener, Typ));

  S:= ScanDfmInheritance(CONT_DFM);
  Check('inherit.scan.continuation.not.list', (Length(S.Instances) = 1) and (S.Instances[0].Name = 'qryLate') and (S.Instances[0].Line = LINE_LATE),
    IntToStr(Length(S.Instances)));

  S:= ScanDfmInheritance('TPF0'#0#1'garbage');
  Check('inherit.scan.binary', S.IsBinary and (Length(S.Instances) = 0));
  S:= ScanDfmInheritance('');
  Check('inherit.scan.empty', (S.RootClass = '') and (Length(S.Instances) = 0) and not S.IsBinary);
end;

{ C8 E1 helpers: bare class names, a book's #convert pairs (From-only stubs kept), the
  From-type test, and the two ConvRules.Usage helpers the scan now shares. }
procedure TestInheritancePairs;
const
  BOOK =
    '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls' + sLineBreak +
    '#link Caption <- Caption' + sLineBreak +
    '#convert TTable -> TFDTable' + sLineBreak +
    '#convert TQuery -> ' + sLineBreak;
  PAIRS_IN_BOOK = 3;
var
  Pairs: TArray<TTypePair>;
begin
  Check('inherit.bare.type', (BareType('Vcl.StdCtrls.TLabel') = 'TLabel') and (BareType('TTable') = 'TTable') and (BareType('') = ''));
  Pairs:= TypePairsOfText(BOOK);
  Check('inherit.pairs.count', Length(Pairs) = PAIRS_IN_BOOK, IntToStr(Length(Pairs)));
  if Length(Pairs) = PAIRS_IN_BOOK then
  begin
    Check('inherit.pairs.bare', (Pairs[0].FromType = 'TLabel') and (Pairs[0].ToType = 'TStaticText') and (Pairs[1].FromType = 'TTable') and (Pairs[1].ToType = 'TFDTable'));
    Check('inherit.pairs.from.only', (Pairs[2].FromType = 'TQuery') and (Pairs[2].ToType = ''));
  end;
  Check('inherit.isfrom', IsFromType('ttable', Pairs) and IsFromType('DBTables.TTable', Pairs) and not IsFromType('TMemo', Pairs));
  Check('inherit.isfrom.none', not IsFromType('TTable', nil));
  Check('usage.stripquoted.public', Pos('>', StripQuoted('Title.Caption = ''a > b''')) = 0);
  Check('usage.ispropname.public', IsPropName('Title.Caption') and not IsPropName('''abc'));
end;

{ A fake project index for the C8 walk: each row 'Class|PasPath|Parent[|f1:T1,f2:T2]'
  (the 4th part: the From-typed fields the class itself declares); a row 'Class|!'
  answers Failed (the engine could not be asked), 'Class|!|why' with Error 'why'. A class with no row is not in the
  index. ACalls (may be nil) records every question asked. }
function FakeLookup(const ARows: TArray<string>; ACalls: TStringList): TClassLookup;
const
  PARENT_FIELD = 2;
  FIELDS_FIELD = 3;
  FIELD_NAME   = 0;
  FIELD_TYPE   = 1;
var
  LRows: TArray<string>;
begin
  LRows:= ARows;
  Result:= function(const AClassName: string): TClassInfo
    var
      LParts: TArray<string>;
      LPair : TArray<string>;
      LField: TFieldDecl;
    begin
      Result:= Default(TClassInfo);
      if ACalls <> nil then
        ACalls.Add(AClassName);
      for var LRow: string in LRows do
      begin
        LParts:= LRow.Split(['|']);
        if not SameText(LParts[0], AClassName) then
          Continue;
        if LParts[1] = '?' then
          Result.Ambiguous:= True // two project units declare the class
        else if LParts[1] = '!' then
        begin
          Result.Failed:= True;
          Result.Error := if Length(LParts) > PARENT_FIELD then LParts[PARENT_FIELD] else '';
        end
        else
        begin
          Result.Found  := True;
          Result.PasPath:= LParts[1];
          if Length(LParts) > PARENT_FIELD then
            Result.ParentClass:= LParts[PARENT_FIELD];
          if Length(LParts) > FIELDS_FIELD then
            for var LText: string in LParts[FIELDS_FIELD].Split([',']) do
            begin
              LPair          := LText.Split([':']);
              LField.Name    := LPair[FIELD_NAME];
              LField.TypeName:= LPair[FIELD_TYPE];
              Result.Fields  := Result.Fields + [LField];
            end;
        end;
        Exit;
      end;
    end;
end;

const
  { FakeReader answers drUnreadable for a path whose text is this. }
  FAKE_UNREADABLE_DFM = '<unreadable>';

{ A fake file system for the C8 walk: APaths[i] holds ATexts[i] (FAKE_UNREADABLE_DFM =
  the file exists but cannot be read); anything else is absent. }
function FakeReader(const APaths, ATexts: TArray<string>): TDfmTextReader;
var
  LPaths, LTexts: TArray<string>;
begin
  LPaths:= APaths;
  LTexts:= ATexts;
  Result:= function(const APath: string; out AText: string): TDfmRead
    begin
      AText:= '';
      for var I: Integer:= 0 to High(LPaths) do
        if SameText(LPaths[I], APath) then
        begin
          if LTexts[I] = FAKE_UNREADABLE_DFM then
            Exit(drUnreadable);
          AText:= LTexts[I];
          Exit(drRead);
        end;
      Result:= drMissing;
    end;
end;

{ A fake `refs` answer for the C8 code-use scan: rows 'Name|Receiver|Line' for every
  unit; AFail = the engine could not answer (AError = FAKE_REFS_ERROR). }
function FakeCodeUses(const ARows: TArray<string>; AFail: Boolean): TCodeUseLookup;
const
  FAKE_REFS_ERROR = 'fake: refs unavailable';
  NAME_FIELD     = 0;
  RECEIVER_FIELD = 1;
  LINE_FIELD     = 2;
var
  LRows: TArray<string>;
begin
  LRows:= ARows;
  Result:= function(const AUnitPas, AClassName: string; out AUses: TArray<TCodeUse>; out AError: string): Boolean
    var
      LParts: TArray<string>;
      LUse  : TCodeUse;
    begin
      AUses := nil;
      AError:= '';
      if AFail then
      begin
        AError:= FAKE_REFS_ERROR;
        Exit(False);
      end;
      for var LRow: string in LRows do
      begin
        LParts   := LRow.Split(['|']);
        LUse.Name:= CodeUseName(LParts[NAME_FIELD], LParts[RECEIVER_FIELD]);
        LUse.Line:= StrToInt(LParts[LINE_FIELD]);
        AUses    := AUses + [LUse];
      end;
      Result:= True;
    end;
end;

{ C8 E2b: descendant CODE on an ancestor's From-typed field counts as an inherited
  use even with no .dfm block for it (spec: `tblFtrs.IndexName := ...` in a descendant
  whose .dfm never overrides tblFtrs). Same chain rule as E2a; no double count with a
  .dfm block; own fields, unknown names and converted fields are not uses; a walk
  that cannot decide makes the unit unknown, never outside. }
procedure TestInheritanceCodeUses;  // dl:ok cyclomatic-complexity@7d28 -- REVIEWED 2026-10-06 an assertion list plus a one-loop lookup helper (nested function V); the count is mostly the and-chains in Check conditions, and splitting the list would only scatter one fixture
const
  BASE_PAS = 'fx\Base.pas';
  MID_PAS  = 'fx\Mid.pas';
  LEAF_PAS = 'fx\Leaf.pas';
  BASE_DFM = 'object BaseDM: TBaseDM' + sLineBreak + '  object tblFtrs: TTable' + sLineBreak + '  end' + sLineBreak +
    '  object tblOps: TTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  MID_DFM  = 'inherited MidDM: TMidDM' + sLineBreak + '  inherited tblOps: TTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  BARE_LEAF_DFM = 'inherited LeafDM: TLeafDM' + sLineBreak + '  Height = 200' + sLineBreak + 'end' + sLineBreak;
  BLOCK_LEAF_DFM = 'inherited LeafDM: TLeafDM' + sLineBreak + '  inherited tblFtrs: TTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  NONFROM_LEAF_DFM = 'inherited LeafDM: TLeafDM' + sLineBreak + '  inherited tblFtrs: TFDTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  CONV_BASE_DFM = 'object BaseDM: TBaseDM' + sLineBreak + '  object tblFtrs: TFDTable' + sLineBreak + '  end' + sLineBreak +
    '  object tblOps: TTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  BINARY_DFM = BINARY_DFM_SIGNATURE + 'binary';
  LINE_FIRST = 40;
  DEPTH_BASE = 2;
  CHAIN_OPS  = 2;
  N_USES     = 2;
var
  Pairs : TArray<TTypePair>;
  Rows  : TArray<string>;
  Reader: TDfmTextReader;
  Inner : TDfmTextReader;
  Reads : Integer;
  U     : TUnitInheritance;
  P     : TTypePair;

  function V(const AName: string): TInstanceVerdict;
  begin
    Result:= Default(TInstanceVerdict);
    for var LV: TInstanceVerdict in U.Verdicts do
      if SameText(LV.Instance.Name, AName) then
        Exit(LV);
  end;

begin
  Check('code.use.name', (CodeUseName('IndexName', 'tblFtrs') = 'tblFtrs') and (CodeUseName('Post', 'Self.tblOps') = 'tblOps')
    and (CodeUseName('Open', 'tblA.Fields[0]') = 'tblA') and (CodeUseName('tblX', '') = 'tblX') and (CodeUseName('Go', 'Self') = 'Go'));
  P.FromType:= 'TTable';
  P.ToType  := 'TFDTable';
  Pairs:= [P];
  // Base also lists qryOwn, so only the own-class skip (not "no ancestor declares it") drops the leaf's qryOwn use.
  Rows := ['TLeafDM|' + LEAF_PAS + '|TMidDM|qryOwn:TTable', 'TMidDM|' + MID_PAS + '|TBaseDM', 'TBaseDM|' + BASE_PAS + '|TDataModule|tblFtrs:TTable,tblOps:TTable,qryOwn:TTable'];
  Reader:= FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm', 'fx\Base.dfm'], [BARE_LEAF_DFM, MID_DFM, BASE_DFM]);

  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(Rows, nil), Reader,
    FakeCodeUses(['IndexName|tblFtrs|41', 'tblFtrs||40', 'Post|Self.tblOps|50', 'Caption|lblNoSuch|60', 'Open|qryOwn|70'], False));
  Check('code.use.no.dfm.block', U.Known and (Length(U.Verdicts) = N_USES), Format('known=%s n=%d %s', [BoolToStr(U.Known, True), Length(U.Verdicts), U.Error]));
  Check('code.use.declared.two.up', V('tblFtrs').Instance.FromCode and (V('tblFtrs').State = asUnconverted) and (V('tblFtrs').DeclaringUnit = 'Base')
    and (V('tblFtrs').Instance.TypeName = 'TTable') and (V('tblFtrs').Instance.Line = LINE_FIRST));
  Check('code.use.chain.e2a', (Length(V('tblFtrs').Chain) = 1) and SameText(V('tblFtrs').Chain[0].PasPath, BASE_PAS) and (V('tblFtrs').Chain[0].Depth = DEPTH_BASE)
    and (Length(V('tblOps').Chain) = CHAIN_OPS) and SameText(V('tblOps').Chain[0].PasPath, MID_PAS));
  Check('code.use.unknown.dropped', V('lblNoSuch').Instance.Name = '');
  Check('code.use.own.field.dropped', V('qryOwn').Instance.Name = '');
  Check('code.use.note', InheritanceRowNote(U, True) = 'inherits 2 TTable instance(s) from Base -- convert it first (recommended)', InheritanceRowNote(U, True));
  Check('code.use.left.note', CodeUseLeftNote(U) = '2 inherited code use(s) left: ancestor Base not converted', CodeUseLeftNote(U));

  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(Rows, nil),
    FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm', 'fx\Base.dfm'], [BLOCK_LEAF_DFM, MID_DFM, BASE_DFM]),
    FakeCodeUses(['IndexName|tblFtrs|41'], False));
  Check('code.use.no.double.count', (Length(U.Verdicts) = 1) and not U.Verdicts[0].Instance.FromCode, Format('%d verdicts', [Length(U.Verdicts)]));
  Check('code.use.left.note.dfm.only', CodeUseLeftNote(U) = '');

  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(Rows, nil), Reader, FakeCodeUses([], True));
  Check('code.use.lookup.failed', not U.Known and (U.Error <> '') and (Length(U.Verdicts) = 0), U.Error);
  Check('code.use.lookup.failed.cause', ContainsText(U.Error, 'fake: refs unavailable'), U.Error);
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(Rows, nil), Reader, nil);
  Check('code.use.not.asked', U.Known and (Length(U.Verdicts) = 0));

  // A walk that cannot decide (the index fails on TBaseDM) is unknown, never outside or dropped.
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(['TLeafDM|' + LEAF_PAS + '|TMidDM', 'TMidDM|' + MID_PAS + '|TBaseDM', 'TBaseDM|!'], nil), Reader,
    FakeCodeUses(['IndexName|tblFtrs|41'], False));
  Check('code.use.walk.unknown', not U.Known and (Pos('TBaseDM', U.Error) > 0) and (Length(U.Verdicts) = 0), U.Error);
  // A converted ancestor's field no longer has the From type: not a use (E11).
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(['TLeafDM|' + LEAF_PAS + '|TMidDM', 'TMidDM|' + MID_PAS + '|TBaseDM',
    'TBaseDM|' + BASE_PAS + '|TDataModule|tblFtrs:TFDTable'], nil), Reader, FakeCodeUses(['IndexName|tblFtrs|41'], False));
  Check('code.use.converted.dropped', U.Known and (Length(U.Verdicts) = 0), Format('n=%d %s', [Length(U.Verdicts), U.Error]));
  // The PRODUCT shape of a converted ancestor: the filtered Fields omit tblFtrs (now a
  // TFDTable) while Base.dfm still opens it with the To type -- no inherited use left.
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(['TLeafDM|' + LEAF_PAS + '|TMidDM', 'TMidDM|' + MID_PAS + '|TBaseDM',
    'TBaseDM|' + BASE_PAS + '|TDataModule|tblOps:TTable'], nil),
    FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm', 'fx\Base.dfm'], [BARE_LEAF_DFM, MID_DFM, CONV_BASE_DFM]), FakeCodeUses(['IndexName|tblFtrs|41'], False));
  Check('code.use.converted.product.shape', U.Known and (Length(U.Verdicts) = 0), Format('n=%d %s', [Length(U.Verdicts), U.Error]));

  // An unusable (binary) ancestor .dfm: code-use matching itself still decides a name no
  // ancestor declares from Fields alone (no verdict), but since C8CHAIN the unit's ancestor
  // graph cannot be walked past that .dfm, so the unit is unknown (the gate asks once);
  // a declared name needs that .dfm for its chain (unknown too).
  Reader:= FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm', 'fx\Base.dfm'], [BARE_LEAF_DFM, BINARY_DFM, BASE_DFM]);
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(Rows, nil), Reader, FakeCodeUses(['Caption|lblNoSuch|60', 'ShowMessage||61'], False));
  Check('code.use.binary.dfm.nonfield.known', (not U.Known) and (Length(U.Verdicts) = 0) and ContainsText(U.Error, 'Mid.dfm'), Format('known=%s n=%d %s', [BoolToStr(U.Known, True), Length(U.Verdicts), U.Error]));
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(Rows, nil), Reader, FakeCodeUses(['IndexName|tblFtrs|41'], False));
  Check('code.use.binary.dfm.field.unknown', not U.Known and (Pos('Mid.dfm', U.Error) > 0) and (Length(U.Verdicts) = 0), U.Error);

  // One AnalyzeUnit reads each ancestor .dfm once, however many names walk past it.
  Inner:= FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm', 'fx\Base.dfm'], [BARE_LEAF_DFM, MID_DFM, BASE_DFM]);
  Reads:= 0;
  Reader:= function(const APath: string; out AText: string): TDfmRead
    begin
      if SameText(APath, 'fx\Base.dfm') then
        Inc(Reads);
      Result:= Inner(APath, AText);
    end;
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(Rows, nil), Reader, FakeCodeUses(['IndexName|tblFtrs|41', 'Post|tblOps|50'], False));
  Check('code.use.dfm.read.once', (Length(U.Verdicts) = N_USES) and (Reads = 1), Format('n=%d reads=%d', [Length(U.Verdicts), Reads]));

  // A leaf .dfm block with a NON-From type is no verdict; the code use then counts from
  // the ancestor's From-typed field.
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(Rows, nil),
    FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm', 'fx\Base.dfm'], [NONFROM_LEAF_DFM, MID_DFM, BASE_DFM]), FakeCodeUses(['IndexName|tblFtrs|41'], False));
  Check('code.use.leaf.block.nonfrom', U.Known and (Length(U.Verdicts) = 1) and U.Verdicts[0].Instance.FromCode and (U.Verdicts[0].DeclaringUnit = 'Base'),
    Format('n=%d %s', [Length(U.Verdicts), U.Error]));

  // Names match case-insensitively, against Fields and between uses (first line kept).
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(Rows, nil), Inner, FakeCodeUses(['IndexName|TBLFTRS|45', 'tblftrs||40'], False));
  Check('code.use.case.insensitive', (Length(U.Verdicts) = 1) and (U.Verdicts[0].DeclaringUnit = 'Base') and (U.Verdicts[0].Instance.Line = LINE_FIRST),
    Format('n=%d %s', [Length(U.Verdicts), U.Error]));
end;

{ C8: the class lookup reads `sql --json`'s POSITIONAL rows [path, parent] (measured
  on DMTEST 2026-10-05). One file = found (a forward declaration's second row in the
  same file is the same class); two files = ambiguous, never guessed. A name that is
  not a plain identifier never reaches the SQL. A truncated answer is a failure. }
procedure TestClassLookup;
const
  ONE = '{"schema":"sql/1","columns":[{"name":"path"},{"name":"c"}],"rows":[["C:\\DM\\dmCPData.pas","TdmlGlbReadings"]],"row_count":1}'
    + sLineBreak + '(loaded defaults from C:\Projects\.drag-lint.json)';
  NONE = '{"schema":"sql/1","rows":[],"row_count":0}';
  TWO  = '{"rows":[["C:\\a\\U.pas","TForm"],["C:\\b\\U.pas","TForm"]]}';
  FWD  = '{"rows":[["C:\\a\\U.pas",""],["C:\\a\\U.pas","TForm"]]}';
  CUT  = '{"rows":[["C:\\a\\U.pas","TForm"]],"row_count":1,"truncated":true}';
  OLD  = '{"rows":[["C:\\a\\U.pas","TForm"]],"row_count":1,"truncated":false,"stale":true,"stale_files":1}';
var
  P, A    : string;
  LAccepts: Boolean;
  LRejects: Boolean;
begin
  Check('lookup.rows.found', (ParseClassLookupRows(ONE, P, A) = cloFound) and (P = 'C:\DM\dmCPData.pas') and (A = 'TdmlGlbReadings'), P + ' ' + A);  // dl:ok hardcoded-absolute-path@4926 -- REVIEWED 2026-10-05 a path VALUE inside fixture JSON; nothing on disk is touched
  Check('lookup.rows.absent', (ParseClassLookupRows(NONE, P, A) = cloAbsent) and (P = ''));
  Check('lookup.rows.ambiguous', (ParseClassLookupRows(TWO, P, A) = cloAmbiguous) and (P = '') and (A = ''));
  Check('lookup.rows.forward.decl', (ParseClassLookupRows(FWD, P, A) = cloFound) and (A = 'TForm'), A);
  Check('lookup.rows.garbage', ParseClassLookupRows('FATAL: index locked', P, A) = cloFailed);
  Check('lookup.rows.truncated.failed', (ParseClassLookupRows(CUT, P, A) = cloFailed) and (P = ''));
  Check('lookup.rows.stale.failed', (ParseClassLookupRows(OLD, P, A) = cloFailed) and (P = ''));
  LAccepts:= IsPlainIdentifier('TdmlCPData') and IsPlainIdentifier('_T1');
  LRejects:= not (IsPlainIdentifier('') or IsPlainIdentifier('x'' OR 1=1') or IsPlainIdentifier('Unit.TFoo') or IsPlainIdentifier('1T'));
  Check('lookup.ident', LAccepts and LRejects);
end;

{ The C8 two-unit fixture: Anc.pas declares TAncForm (Label1: TLabel, object in
  Anc.dfm); ADescPas declares ADescClass = class(TAncForm) with ADescBody as its
  class body and ADescImpl after implementation; ADescDfm is its .dfm. }
procedure WriteC8Fixture(const ADir, ADescPas, ADescClass, ADescBody, ADescImpl, ADescDfm: string);
var
  LDescUnit, LDescForm: string;
begin
  LDescUnit:= TPath.GetFileNameWithoutExtension(ADescPas);
  LDescForm:= Copy(ADescClass, 2, MaxInt);
  TFile.WriteAllText(TPath.Combine(ADir, 'Fix.dpr'), 'program Fix;' + sLineBreak + 'uses' + sLineBreak + '  Vcl.Forms,' + sLineBreak +
    '  Anc in ''Anc.pas'' {AncForm},' + sLineBreak + '  ' + LDescUnit + ' in ''' + LDescUnit + '.pas'' {' + LDescForm + '};' + sLineBreak +
    'begin' + sLineBreak + 'end.' + sLineBreak, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(ADir, 'Anc.pas'), 'unit Anc;' + sLineBreak + 'interface' + sLineBreak + 'uses' + sLineBreak +
    '  Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, System.Classes;' + sLineBreak + 'type' + sLineBreak + '  TAncForm = class(TForm)' + sLineBreak +
    '    Label1: TLabel;' + sLineBreak + '  end;' + sLineBreak + 'implementation' + sLineBreak + '{$R *.dfm}' + sLineBreak + 'end.' + sLineBreak, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(ADir, 'Anc.dfm'), 'object AncForm: TAncForm' + sLineBreak + '  Caption = ''Anc''' + sLineBreak +
    '  object Label1: TLabel' + sLineBreak + '    Caption = ''Hello''' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak, TEncoding.ASCII);
  TFile.WriteAllText(ADescPas, 'unit ' + LDescUnit + ';' + sLineBreak + 'interface' + sLineBreak + 'uses' + sLineBreak + '  System.Classes, Anc;' + sLineBreak +
    'type' + sLineBreak + '  ' + ADescClass + ' = class(TAncForm)' + sLineBreak + ADescBody + '  end;' + sLineBreak + 'implementation' + sLineBreak +
    '{$R *.dfm}' + sLineBreak + ADescImpl + 'end.' + sLineBreak, TEncoding.ASCII);
  TFile.WriteAllText(ChangeFileExt(ADescPas, '.dfm'), ADescDfm, TEncoding.ASCII);
end;

{ C8 live: a 2-unit fixture indexed by the test engine; LookupClass answers from the
  real type_ancestors / files tables and AnalyzeUnit (through the editor's own
  EngineClassLookup binder) + DiskTextReader find the declaring ancestor on disk. A
  missing --db is a FAILED lookup: the pinned 1.21.1 engine exits 2 ("--db #1 of 1
  does not exist ... Nothing was answered") and creates no file (measured 2026-10-05). }
procedure TestClassLookupLive;
var
  Exe, Dir, Db, DescPas, Output, P, A, E: string;
  Eng: TEngineAdapter;
  U  : TUnitInheritance;
  Pr : TTypePair;
begin
  Exe:= ResolveExe;
  if Exe = '' then
  begin
    Skip('lookup.live', 'no test engine: ' + GEngineWhy);
    Exit;
  end;
  Dir:= TPath.Combine(TPath.GetTempPath, 'c8lookup-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    DescPas:= TPath.Combine(Dir, 'Desc.pas');
    Db     := TPath.Combine(Dir, 'Fix.sqlite');
    WriteC8Fixture(Dir, DescPas, 'TDescForm', '', '',
      'inherited DescForm: TDescForm' + sLineBreak + '  inherited Label1: TLabel' + sLineBreak + '    Caption = ''Desc''' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak);
    Eng:= TEngineAdapter.Create(Exe, [Db]);
    try
      Check('lookup.live.index', Eng.IndexProject(TPath.Combine(Dir, 'Fix.dpr'), Db, Output) = 0, Output);
      Check('lookup.live.found', (Eng.LookupClass(Db, 'TDescForm', P, A, E) = cloFound) and SameText(P, DescPas) and (A = 'TAncForm'), P + ' ' + A + ' ' + E);
      Check('lookup.live.nocase', (Eng.LookupClass(Db, 'tancform', P, A, E) = cloFound) and SameText(P, TPath.Combine(Dir, 'Anc.pas')) and (A = 'TForm'),
        P + ' ' + A + ' ' + E);
      Check('lookup.live.library.absent', Eng.LookupClass(Db, 'TForm', P, A, E) = cloAbsent, E);
      Check('lookup.live.injection.absent', Eng.LookupClass(Db, 'x'' OR ''1''=''1', P, A, E) = cloAbsent);
      // C8CHAIN Q-B: the library binder, with the fixture DB standing in for a platform library
      Check('libcheck.live.declared.past.failed.db', EngineLibraryClassCheck(Eng, [TPath.Combine(Dir, 'none.sqlite'), Db])('TAncForm', E) = laDeclared, E);
      Check('libcheck.live.absent', EngineLibraryClassCheck(Eng, [Db])('TJvNoSuchForm', E) = laAbsent, E);
      Check('libcheck.live.failed', (EngineLibraryClassCheck(Eng, [TPath.Combine(Dir, 'none.sqlite')])('TAncForm', E) = laFailed) and ContainsText(E, 'none.sqlite'), E);
      Check('libcheck.live.no.library', (EngineLibraryClassCheck(Eng, [])('TAncForm', E) = laFailed) and (E <> ''), E);
      Check('lookup.live.bad.db.failed', (Eng.LookupClass(TPath.Combine(Dir, 'none.sqlite'), 'TDescForm', P, A, E) = cloFailed) and (E <> '')
        and not TFile.Exists(TPath.Combine(Dir, 'none.sqlite')), E);
      Pr.FromType:= 'TLabel';
      Pr.ToType  := 'TStaticText';
      U:= AnalyzeUnit(DescPas, [Pr], EngineClassLookup(Eng, Db, [Pr]), DiskTextReader());
      Check('lookup.live.analysis', U.Known and (Length(U.Verdicts) = 1) and (U.Verdicts[0].State = asUnconverted) and (U.Verdicts[0].DeclaringUnit = 'Anc'),
        Format('known=%s n=%d %s', [BoolToStr(U.Known, True), Length(U.Verdicts), U.Error]));
      U:= AnalyzeUnit(DescPas, [Pr], EngineClassLookup(Eng, TPath.Combine(Dir, 'none.sqlite'), [Pr]), DiskTextReader());
      // The engine's own text ("--db #1 of 1 does not exist") reaches the unit's Error.
      Check('lookup.live.analysis.bad.db.unknown', not U.Known and ContainsText(U.Error, 'TDescForm') and ContainsText(U.Error, 'does not exist')
        and ContainsText(U.Error, 'none.sqlite'), U.Error);
    finally
      Eng.Free;
    end; // try
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end;

{ C8 E10: convert-apply's apply/1 inherited[] (spec N1 key names) is read into
  TApplyRow.InheritedLeft; a converted row's note lists what was left ONLY when the
  engine reports inherited_instances; a refusal stays a refusal (today's handling).
  E11: ancestor then descendant, each unit reindexed before its first book. }
procedure TestInheritedApply;
const
  // The engine's own reason texts (DRagLint.Convert.Apply, 1.22.0).
  REASON_PTD = 'declared in PathToData, which still has TTable -- convert PathToData first (recommended)';
  REASON_LIB = 'declaring ancestor not found (no ancestor .dfm of TLeafDM declares qryLib) -- convert it from its own project';
  REASON_ANC = 'declared in Anc, which already has TStaticText -- retyping an inherited instance is not supported yet';
  INH_JSON ='{"schema":"apply/1","ok":true,"error":"","rule_errors":[],"edits_count":2,"converted":[],"todos":[],"reemit_notes":[],"warnings":[],'
    + '"inherited":[{"name":"tblFtrs","type":"TTable","line":4,"ancestor_unit":"PathToData","ancestor_state":"unconverted","reason":"' + REASON_PTD + '"},'
    + '{"name":"tblOps","type":"TTable","line":9,"ancestor_unit":"PathToData","ancestor_state":"unconverted","reason":"' + REASON_PTD + '"},'
    + '{"name":"qryLib","type":"TQuery","line":12,"ancestor_unit":"","ancestor_state":"outside","reason":"' + REASON_LIB + '"}]}';
  OLD_JSON = '{"schema":"apply/1","ok":true,"error":"","rule_errors":[],"edits_count":1,"converted":[],"todos":[],"reemit_notes":[],"warnings":[]}';
  // Engine 1.22.0's own output for a .dfm holding ONLY inherited instances (captured
  // 2026-10-06 on the E11 fixture after its ancestor was converted): ok, exit 0, no edit.
  SKIPPED_JSON = '{"schema":"apply/1","mode":"apply","ok":true,"error":"","refused":false,"reason":"","rule_errors":[],"edits_count":0,"converted":[],'
    + '"todos":[],"reemit_notes":[],"warnings":["line 2: warning: inherited instance Label1: TLabel skipped -- ' + REASON_ANC + '"],'
    + '"component_part":"skipped-no-instances","inherited":[{"name":"Label1","type":"TLabel","line":2,"ancestor_unit":"Anc",'
    + '"ancestor_state":"converted","reason":"' + REASON_ANC + '"}]}';
  // Fix round 1: the inherited warning is no longer counted in "remaining" (it is the
  // "left" note's), and without inherited_retype the note says the unit may break.
  NOTE_SKIPPED = '0 edit(s), 0 remaining for manual work; no component of its own to convert; '
    + '1 inherited instance(s) left: ancestor Anc converted -- this unit still has TLabel there and may not compile or load'
    + ': this engine does not retype inherited instances (1.26.0 and later do)';
  NOTE_SKIPPED_RETYPE = '0 edit(s), 0 remaining for manual work; no component of its own to convert; '
    + '1 inherited instance(s) left: ancestor Anc converted -- this instance was not retyped';
  // One inherited warning and one other: only the other is manual remainder.
  MIXED_JSON = '{"schema":"apply/1","ok":true,"edits_count":1,"warnings":["line 2: warning: inherited instance Label1: TLabel skipped -- x",'
    + '"line 9: warning: something else"],"inherited":[{"name":"Label1","type":"TLabel","line":2,"ancestor_unit":"Anc","ancestor_state":"unconverted","reason":"x"}]}';
  // No inherited[] (not this contract): an inherited-shaped warning is still remainder.
  NO_LIST_JSON = '{"schema":"apply/1","ok":true,"edits_count":1,"warnings":["line 2: warning: inherited instance Label1: TLabel skipped -- x"]}';
  // A non-object entry is skipped; a wrongly-typed field reads as its default.
  BAD_ITEMS_JSON = '{"schema":"apply/1","ok":true,"edits_count":1,"inherited":[5,"x",null,{"name":"tblA","line":"four","type":7}]}';
  BAD_KEY_JSON   = '{"schema":"apply/1","ok":true,"edits_count":1,"inherited":{"name":"tblA"}}';
  REFUSED_JSON = '{"schema":"apply/1","ok":false,"refused":true,"reason":"inherited instances of TTable are not converted yet -- unit not changed","rule_errors":[],"edits_count":0}';
  ORIG = 'unit U;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + 'end.' + sLineBreak;
  LINE_TBL = 4;
  ITEMS    = 3;
  NOTE_LEFT = '2 inherited instance(s) left: ancestor PathToData not converted; 1 inherited instance(s) left: ancestor not determinable -- ' + REASON_LIB;
var
  Row : TApplyRow;
  Bad : TApplyRow;
  Dir, Anc, Desc: string;
  Rows: TArray<TConvertRow>;
  Log : TStringList;
  Index: TIndexFn;

  function ApplyWith(const AJson: string): TApplyFn;
  var
    LJson: string;
  begin
    LJson:= AJson;
    Result:= function(const AUnitPas, ARulesFile: string; out AJson2: string): Integer
      begin
        AJson2:= LJson;
        Result:= 0;
      end;
  end;

begin
  Row:= ParseApplyJson(INH_JSON, APPLY_FEATURES_ALL);
  Check('apply.inherited.parsed', Row.Ok and (Length(Row.InheritedLeft) = ITEMS), IntToStr(Length(Row.InheritedLeft)));
  if Length(Row.InheritedLeft) = ITEMS then
  begin
    Check('apply.inherited.fields', (Row.InheritedLeft[0].Name = 'tblFtrs') and (Row.InheritedLeft[0].TypeName = 'TTable') and (Row.InheritedLeft[0].Line = LINE_TBL));
    Check('apply.inherited.fields.ancestor', (Row.InheritedLeft[0].AncestorUnit = 'PathToData') and (Row.InheritedLeft[0].AncestorState = 'unconverted')
      and (Row.InheritedLeft[2].AncestorState = 'outside'));
  end;
  Check('apply.inherited.absent.key', Length(ParseApplyJson(OLD_JSON, APPLY_FEATURES_ALL).InheritedLeft) = 0);
  Bad:= ParseApplyJson(BAD_ITEMS_JSON, APPLY_FEATURES_ALL);
  Check('apply.inherited.malformed.items', Bad.Ok and (Length(Bad.InheritedLeft) = 1) and (Bad.InheritedLeft[0].Name = 'tblA') and (Bad.InheritedLeft[0].Line = 0)
    and (Bad.InheritedLeft[0].TypeName = ''), Format('ok=%s n=%d %s', [BoolToStr(Bad.Ok, True), Length(Bad.InheritedLeft), Bad.Error]));
  Bad:= ParseApplyJson(BAD_KEY_JSON, APPLY_FEATURES_ALL);
  Check('apply.inherited.malformed.key', Bad.Ok and (Length(Bad.InheritedLeft) = 0), Bad.Error);
  Check('apply.inherited.note', InheritedLeftNote(Row.InheritedLeft, True) = NOTE_LEFT, InheritedLeftNote(Row.InheritedLeft, True));
  Check('apply.inherited.note.empty', InheritedLeftNote(nil, True) = '');
  if Length(Row.InheritedLeft) = ITEMS then
  begin
    Check('apply.inherited.report', InheritedReportNote(Row.InheritedLeft[0], True) = 'tblFtrs: TTable line 4 -- ancestor PathToData not converted (' + REASON_PTD + ')',
      InheritedReportNote(Row.InheritedLeft[0], True));
    // outside: the reason is already in the words, so it is not repeated in parentheses.
    Check('apply.inherited.report.outside', InheritedReportNote(Row.InheritedLeft[2], True) = 'qryLib: TQuery line 12 -- ancestor not determinable -- ' + REASON_LIB,
      InheritedReportNote(Row.InheritedLeft[2], True));
  end;
  Bad:= ParseApplyJson(SKIPPED_JSON, APPLY_FEATURES_ALL);
  Check('apply.component.part', Bad.Ok and (Bad.ComponentPart = 'skipped-no-instances') and (ParseApplyJson(OLD_JSON, APPLY_FEATURES_ALL).ComponentPart = ''), Bad.ComponentPart);
  Check('apply.note.skipped', ConvertedRowNote(Bad, True, False) = NOTE_SKIPPED, ConvertedRowNote(Bad, True, False));
  Check('apply.note.skipped.retype', ConvertedRowNote(Bad, True, True) = NOTE_SKIPPED_RETYPE, ConvertedRowNote(Bad, True, True));
  Check('apply.note.plain', ConvertedRowNote(ParseApplyJson(OLD_JSON, APPLY_FEATURES_ALL), True, False) = '1 edit(s), 0 remaining for manual work', ConvertedRowNote(ParseApplyJson(OLD_JSON, APPLY_FEATURES_ALL), True, False));
  Check('apply.note.skipped.gated', ConvertedRowNote(Bad, False, False) = '0 edit(s), 0 remaining for manual work; no component of its own to convert', ConvertedRowNote(Bad, False, False));
  Check('apply.remainder.excludes.inherited', (Length(Bad.Remainder) = 0) and (Length(ParseApplyJson(MIXED_JSON, APPLY_FEATURES_ALL).Remainder) = 1)
    and (ParseApplyJson(MIXED_JSON, APPLY_FEATURES_ALL).Remainder[0] = 'line 9: warning: something else'), string.Join(' | ', ParseApplyJson(MIXED_JSON, APPLY_FEATURES_ALL).Remainder));
  Check('apply.remainder.no.list.keeps', Length(ParseApplyJson(NO_LIST_JSON, APPLY_FEATURES_ALL).Remainder) = 1);

  Dir:= TPath.Combine(TPath.GetTempPath, 'c8apply-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  Log:= TStringList.Create;
  try
    Anc := TPath.Combine(Dir, 'Anc.pas');
    Desc:= TPath.Combine(Dir, 'Desc.pas');
    TFile.WriteAllText(Anc, ORIG, TEncoding.ASCII);
    TFile.WriteAllText(Desc, ORIG, TEncoding.ASCII);
    Index:= function(out AOutput: string): Integer
      begin
        AOutput:= '';
        Log.Add('index');
        Result:= 0;
      end;

    Rows:= RunConversionUnits([Desc], ['A.rules'], ApplyWith(INH_JSON), Index, nil, nil, True);
    Check('runner.inherited.converted', (Length(Rows) = 1) and (Rows[0].Status = csConverted) and Rows[0].Note.EndsWith('; ' + NOTE_LEFT),
      if Length(Rows) = 1 then Rows[0].Note else IntToStr(Length(Rows)));
    Rows:= RunConversionUnits([Desc], ['A.rules'], ApplyWith(INH_JSON), Index, nil, nil, False);
    Check('runner.inherited.gated', (Length(Rows) = 1) and (Rows[0].Status = csConverted) and (Pos('inherited', Rows[0].Note) = 0),
      if Length(Rows) = 1 then Rows[0].Note else IntToStr(Length(Rows)));
    Rows:= RunConversionUnits([Desc], ['A.rules'], ApplyWith(REFUSED_JSON), Index, nil, nil, True);
    Check('runner.inherited.refusal.kept', (Length(Rows) = 1) and (Rows[0].Status = csRefused));
    // Engine 1.22.0: a .dfm with ONLY inherited instances is ok + exit 0 -- a converted row, never a failure.
    Rows:= RunConversionUnits([Desc], ['A.rules'], ApplyWith(SKIPPED_JSON), Index, nil, nil, True);
    Check('runner.inherited.skipped.no.instances', (Length(Rows) = 1) and (Rows[0].Status = csConverted) and (Rows[0].Note = NOTE_SKIPPED),
      if Length(Rows) = 1 then Rows[0].Note else IntToStr(Length(Rows)));
    Rows:= RunConversionUnits([Desc], ['A.rules'], ApplyWith(SKIPPED_JSON), Index, nil, nil, True, True);
    Check('runner.inherited.retype.passed', (Length(Rows) = 1) and (Rows[0].Note = NOTE_SKIPPED_RETYPE),
      if Length(Rows) = 1 then Rows[0].Note else IntToStr(Length(Rows)));

    Log.Clear;
    Rows:= RunConversionUnits([Anc, Desc], ['A.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        Log.Add('apply ' + ExtractFileName(AUnitPas));
        AJson := OLD_JSON;
        Result:= 0;
      end, Index, nil, nil, True);
    Check('runner.e11.two.rows', Length(Rows) = 2, IntToStr(Length(Rows)));
    Check('runner.e11.ancestor.then.reindexed.descendant', Log.CommaText = 'index,"apply Anc.pas",index,index,"apply Desc.pas",index', Log.CommaText);
  finally
    Log.Free;
    TDirectory.Delete(Dir, True);
  end; // try
end;

{ inherited[] `action` (engine 1.26.0 on, with inherited_retype). fixtures\inherited\:
    apply-desc-1220-n1.json        REAL 1.22.0 capture (pre-N2, no action): the
                                   inherited.live fixture's Desc.pas, Label1 SKIPPED
    apply-desc-1262-retyped.json   REAL 1.26.2 capture of the same run: Label1 RETYPED
    apply-inherited-actions-sample.json  HAND-WRITTEN, one entry per action value
  Temp paths in the captures were replaced by C:\fix\. }
function InheritedFixture(const AName: string): string;
begin
  Result:= TFile.ReadAllText(TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), 'fixtures\inherited\' + AName)));
end;

procedure TestInheritedActions;
const
  N1_NOTE = '0 edit(s), 0 remaining for manual work; no component of its own to convert; 1 inherited instance(s) left: ancestor Anc converted -- '
    + 'this unit still has TLabel there and may not compile or load: this engine does not retype inherited instances (1.26.0 and later do)';
  N1_NOTE_RETYPE = '0 edit(s), 0 remaining for manual work; no component of its own to convert; 1 inherited instance(s) left: ancestor Anc converted -- '
    + 'this instance was not retyped';
  SAMPLE_NOTE = '5 edit(s), 0 remaining for manual work; 2 inherited instance(s) retyped; 1 inherited instance(s) left: ancestor Base not converted; '
    + '1 inherited code use(s) left: ancestor Base not converted; 1 inherited instance(s) left: ancestor field use not verified against the index';
  { apply-inherited-actions-sample.json: inherited[] in this order. }
  SAMPLE_ENTRIES    = 5; // retyped, retyped, skipped, code, unverified
  SAMPLE_SKIPPED    = 2;
  SAMPLE_CODE       = 3;
  SAMPLE_UNVERIFIED = 4;
  SAMPLE_LEFT_LINES = 3; // every entry but the two retyped ones
  CODE_LINE         = 7; // a code use given a real line
  CODE_NOTE_PARTS   = 2; // a note holding 'code use(s) left' ONCE splits in two
var
  A    : TApplyRow;
  Row  : TConvertRow;
  Lines: TArray<string>;
  Joined: string;
  Code : TInheritedLeft;
begin
  // Pre-N2 (1.22.0, no action): today's behaviour, both capability states.
  A:= ParseApplyJson(InheritedFixture('apply-desc-1220-n1.json'), APPLY_FEATURES_ALL);
  Check('inh.action.n1.parsed', A.Ok and (Length(A.InheritedLeft) = 1) and (A.InheritedLeft[0].Action = '') and not IsRetypedInstance(A.InheritedLeft[0]));
  Check('inh.action.n1.note', ConvertedRowNote(A, True, False) = N1_NOTE, ConvertedRowNote(A, True, False));
  Check('inh.action.missing.is.left', ConvertedRowNote(A, True, True) = N1_NOTE_RETYPE, ConvertedRowNote(A, True, True));
  Row:= Default(TConvertRow);
  Row.Status:= csConverted;
  Row.Apply := A;
  Check('inh.action.n1.report.line', Length(InheritedReportLines(Row, True, False)) = 1);

  // N2 (1.26.2): the descendant's instance was RETYPED -- not left.
  A:= ParseApplyJson(InheritedFixture('apply-desc-1262-retyped.json'), APPLY_FEATURES_ALL);
  Check('inh.action.n2.parsed', A.Ok and (Length(A.InheritedLeft) = 1) and (A.InheritedLeft[0].Action = 'retyped') and (A.InheritedLeft[0].AncestorState = 'converted'));
  Check('inh.action.retyped.is.retyped', (Length(A.InheritedLeft) = 1) and IsRetypedInstance(A.InheritedLeft[0]));
  Check('inh.action.n2.note', ConvertedRowNote(A, True, True) = '3 edit(s), 0 remaining for manual work; 1 inherited instance(s) retyped', ConvertedRowNote(A, True, True));
  Check('inh.action.n2.no.n2.text', (Pos('N2', ConvertedRowNote(A, True, True)) = 0) and (Pos('N2', ConvertedRowNote(A, True, False)) = 0), ConvertedRowNote(A, True, False));
  Check('inh.action.n2.left.empty', InheritedLeftNote(A.InheritedLeft, True) = '', InheritedLeftNote(A.InheritedLeft, True));
  Row.Apply:= A;
  Check('inh.action.n2.no.report.line', Length(InheritedReportLines(Row, True, True)) = 0, string.Join(' | ', InheritedReportLines(Row, True, True)));

  // One entry per action value (hand-written sample).
  A:= ParseApplyJson(InheritedFixture('apply-inherited-actions-sample.json'), APPLY_FEATURES_ALL);
  Check('inh.action.sample.parsed', Length(A.InheritedLeft) = SAMPLE_ENTRIES, IntToStr(Length(A.InheritedLeft)));
  Check('inh.action.retyped.note', InheritedRetypedNote(A.InheritedLeft) = '2 inherited instance(s) retyped', InheritedRetypedNote(A.InheritedLeft));
  Check('inh.action.sample.note', ConvertedRowNote(A, True, True) = SAMPLE_NOTE, ConvertedRowNote(A, True, True));
  // The row the Convert tab shows (TConvertTab.AddRow): engine note, then the editor's
  // own code-use note only when CodeUseNoteDue -- never with inherited_retype.
  Row:= Default(TConvertRow);
  Row.Status:= csConverted;
  Row.Apply := A;
  Row.Note  := ConvertedRowNote(A, True, True);
  if CodeUseNoteDue(Row, [], True, True) then
    Row.Note:= Row.Note + '; 1 inherited code use(s) left: ancestor Base not converted';
  Check('inh.action.code.once', Length(Row.Note.Split(['code use(s) left'])) = CODE_NOTE_PARTS, Row.Note);
  Check('inh.action.gated', ConvertedRowNote(A, False, True) = '5 edit(s), 0 remaining for manual work', ConvertedRowNote(A, False, True));
  if Length(A.InheritedLeft) = SAMPLE_ENTRIES then
  begin
    Check('inh.action.skipped.left', not IsRetypedInstance(A.InheritedLeft[SAMPLE_SKIPPED]));
    Check('inh.action.code.left', not IsRetypedInstance(A.InheritedLeft[SAMPLE_CODE]));
    Check('inh.action.code.report', InheritedReportNote(A.InheritedLeft[SAMPLE_CODE], True)
      = 'C1: TLabel -- code use -- ancestor Base not converted (code use of Base''s TLabel field)', InheritedReportNote(A.InheritedLeft[SAMPLE_CODE], True));
    Code:= A.InheritedLeft[SAMPLE_CODE];
    Code.Line:= CODE_LINE;
    Check('inh.action.code.report.line', Pos('C1: TLabel line 7 -- code use -- ', InheritedReportNote(Code, True)) = 1, InheritedReportNote(Code, True));
    Code.AncestorState:= 'converted';
    // N8: converted + code stays left unless its pas_uses[] entry is mapped (no entry = not mapped).
    Check('inh.action.code.converted.n1', InheritedLeftNote([Code], False) = '1 inherited code use(s) left: ancestor Base converted; this engine does not retype inherited uses (1.26.0 and later do)', InheritedLeftNote([Code], False));
    Check('inh.action.code.converted.retype', InheritedLeftNote([Code], True) = '1 inherited code use(s) left: ancestor Base converted', InheritedLeftNote([Code], True));
    Code.PasUseStatus:= 'mapped';
    Check('inh.action.code.converted.mapped.n1', InheritedLeftNote([Code], False) = '', InheritedLeftNote([Code], False));
    Check('inh.action.code.converted.mapped.retype', InheritedLeftNote([Code], True) = '', InheritedLeftNote([Code], True));
    Code.AncestorState:= 'unconverted';
    Check('inh.action.code.unconverted.mapped.still.left', InheritedLeftNote([Code], True) = '1 inherited code use(s) left: ancestor Base not converted', InheritedLeftNote([Code], True));
    Check('inh.action.unverified.report', InheritedReportNote(A.InheritedLeft[SAMPLE_UNVERIFIED], True)
      = 'V1: TLabel line 11 -- ancestor field use not verified against the index (field use could not be checked)', InheritedReportNote(A.InheritedLeft[SAMPLE_UNVERIFIED], True));
  end;
  Row.Apply:= A;
  Lines:= InheritedReportLines(Row, True, True);
  Joined:= string.Join(' | ', Lines);
  Check('inh.action.sample.report.lines', (Length(Lines) = SAMPLE_LEFT_LINES) and (Pos('S1:', Joined) > 0) and (Pos('C1:', Joined) > Pos('S1:', Joined))
    and (Pos('V1:', Joined) > Pos('C1:', Joined)) and (Pos('A1:', Joined) = 0), Joined);
end;

{ N8: a converted ancestor + code use is NOT left once pas_uses[] says mapped. REAL capture
  (apply-desc-code-converted-1330.json: inherited Label1 code/converted, pas_uses Label1 mapped); the
  other statuses and a missing entry are inline variants of the same JSON. }
procedure TestInheritedCodeMapped;
const
  JSON_HEAD = '{"schema":"apply/1","ok":true,"edits_count":1,"component_part":"applied","inherited":[{"name":"Label1","type":"TLabel","line":13,"ancestor_unit":"Anc","ancestor_state":"converted","reason":"declared in Anc","action":"code"}]';
  NOTE_BASE = '1 edit(s), 0 remaining for manual work';
  NOTE_LEFT = NOTE_BASE + '; 1 inherited code use(s) left: ancestor Anc converted';
var
  Conv, Var1, Var2, Var3: TApplyRow;
  Row                   : TConvertRow;
  Lines                 : TArray<string>;
begin
  Conv:= ParseApplyJson(InheritedFixture('apply-desc-code-converted-1330.json'), APPLY_FEATURES_ALL);
  Check('inh.n8.real.linked', (Length(Conv.InheritedLeft) = 1) and (Conv.InheritedLeft[0].PasUseStatus = 'mapped'));
  Check('inh.n8.real.mapped', (Length(Conv.InheritedLeft) = 1) and IsCodeUseMapped(Conv.InheritedLeft[0]));
  Check('inh.n8.real.no.left.note', InheritedLeftNote(Conv.InheritedLeft, True) = '', InheritedLeftNote(Conv.InheritedLeft, True));
  Check('inh.n8.real.row.note', Pos('left', ConvertedRowNote(Conv, True, True)) = 0, ConvertedRowNote(Conv, True, True));
  Row:= Default(TConvertRow);
  Row.Status:= csConverted;
  Row.Apply := Conv;
  Check('inh.n8.real.no.report.line', Length(InheritedReportLines(Row, True, True)) = 0, string.Join(' | ', InheritedReportLines(Row, True, True)));
  // Features without afPasUses: no entry is read, so the use is still left.
  Var1:= ParseApplyJson(InheritedFixture('apply-desc-code-converted-1330.json'), []);
  Check('inh.n8.gated.still.left', (Length(Var1.InheritedLeft) = 1) and not IsCodeUseMapped(Var1.InheritedLeft[0])
    and (Pos('inherited code use(s) left', InheritedLeftNote(Var1.InheritedLeft, True)) > 0), InheritedLeftNote(Var1.InheritedLeft, True));

  Var1:= ParseApplyJson(JSON_HEAD + ',"pas_uses":[{"instance":"Label1","from_type":"TLabel","member":"Caption","status":"unmapped","lines":[13],"count":1}]}', APPLY_FEATURES_ALL);
  Check('inh.n8.unmapped.left', InheritedLeftNote(Var1.InheritedLeft, True) = '1 inherited code use(s) left: ancestor Anc converted', InheritedLeftNote(Var1.InheritedLeft, True));
  Check('inh.n8.unmapped.row.note', ConvertedRowNote(Var1, True, True) = NOTE_LEFT, ConvertedRowNote(Var1, True, True));
  Row.Apply:= Var1;
  Lines:= InheritedReportLines(Row, True, True);
  Check('inh.n8.unmapped.report.line', (Length(Lines) = 1) and (Pos('Label1: TLabel line 13 -- code use -- ancestor Anc converted', Lines[0]) > 0), string.Join(' | ', Lines));

  Var2:= ParseApplyJson(JSON_HEAD + ',"pas_uses":[{"instance":"Other","from_type":"TLabel","member":"Caption","status":"mapped"}]}', APPLY_FEATURES_ALL);
  Check('inh.n8.no.matching.entry.left', ConvertedRowNote(Var2, True, True) = NOTE_LEFT, ConvertedRowNote(Var2, True, True));
  Var2:= ParseApplyJson(JSON_HEAD + '}', APPLY_FEATURES_ALL);
  Check('inh.n8.no.pas_uses.left', ConvertedRowNote(Var2, True, True) = NOTE_LEFT, ConvertedRowNote(Var2, True, True));

  // Two entries for the instance: all must be mapped.
  Var3:= ParseApplyJson(JSON_HEAD + ',"pas_uses":[{"instance":"label1","status":"mapped"},{"instance":"Label1","status":"cast-refused"}]}', APPLY_FEATURES_ALL);
  Check('inh.n8.one.not.mapped.left', (Length(Var3.InheritedLeft) = 1) and (Var3.InheritedLeft[0].PasUseStatus = 'cast-refused') and (ConvertedRowNote(Var3, True, True) = NOTE_LEFT), ConvertedRowNote(Var3, True, True));
  Var3:= ParseApplyJson(JSON_HEAD + ',"pas_uses":[{"instance":"label1","status":"mapped"},{"instance":"Label1","status":"mapped"}]}', APPLY_FEATURES_ALL);
  Check('inh.n8.all.mapped.quiet', ConvertedRowNote(Var3, True, True) = NOTE_BASE, ConvertedRowNote(Var3, True, True));
  // Bad shapes never raise and never read as mapped.
  Var3:= ParseApplyJson(JSON_HEAD + ',"pas_uses":[{"instance":7,"status":true},"x",null]}', APPLY_FEATURES_ALL);
  Check('inh.n8.bad.shape.left', ConvertedRowNote(Var3, True, True) = NOTE_LEFT, ConvertedRowNote(Var3, True, True));
end;
{ B10 (engine 1.26.7 inherited_code_unconverted, checked on the 1.33.0 pin): REAL captures of a
  descendant whose .dfm has NO Label1 block but whose code reads Label1.Caption (fixtures\inherited\
  make-capture.ps1). Ancestor unconverted -> the engine lists the use in inherited[] as skipped /
  unconverted; ancestor converted first -> action code / converted. With both inherited_retype and
  inherited_code_unconverted the editor adds NO code-use note of its own (CodeUseNoteDue). }
procedure TestInheritedCodeUnconverted;
const
  ENTRY_LINE = 13;
  NOTE_UNC   = '0 edit(s), 0 remaining for manual work; no component of its own to convert; 1 inherited instance(s) left: ancestor Anc not converted';
var
  Unc, Conv: TApplyRow;
  Row      : TConvertRow;
begin
  Unc := ParseApplyJson(InheritedFixture('apply-desc-code-unconverted-1330.json'), APPLY_FEATURES_ALL);
  Conv:= ParseApplyJson(InheritedFixture('apply-desc-code-converted-1330.json'), APPLY_FEATURES_ALL);
  Check('inh.codeunc.unconverted.parsed', Unc.Ok and (Length(Unc.InheritedLeft) = 1));
  if Length(Unc.InheritedLeft) = 1 then
    Check('inh.codeunc.unconverted.entry', (Unc.InheritedLeft[0].Name = 'Label1') and (Unc.InheritedLeft[0].AncestorUnit = 'Anc')
      and (Unc.InheritedLeft[0].AncestorState = 'unconverted') and (Unc.InheritedLeft[0].Line = ENTRY_LINE));
  Check('inh.codeunc.unconverted.is.left', (Length(Unc.InheritedLeft) = 1) and not IsRetypedInstance(Unc.InheritedLeft[0]),
    if Length(Unc.InheritedLeft) = 1 then Unc.InheritedLeft[0].Action else '');
  Check('inh.codeunc.unconverted.note', ConvertedRowNote(Unc, True, True) = NOTE_UNC, ConvertedRowNote(Unc, True, True));
  Check('inh.codeunc.converted.parsed', Conv.Ok and (Length(Conv.InheritedLeft) = 1) and (Conv.InheritedLeft[0].Action = 'code')
    and (Conv.InheritedLeft[0].AncestorState = 'converted') and (Conv.InheritedLeft[0].Line = ENTRY_LINE));

  // Gate per engine state, on the real rows: the editor's own note only when the engine lacks either capability.
  Row:= Default(TConvertRow);
  Row.Status:= csConverted;
  Row.Apply := Unc;
  Check('inh.codeunc.gate.both', not CodeUseNoteDue(Row, [], True, True));
  Check('inh.codeunc.gate.no.codeunc', CodeUseNoteDue(Row, [], True, False));
  Check('inh.codeunc.gate.no.retype', CodeUseNoteDue(Row, [], False, True));
  Check('inh.codeunc.gate.neither', CodeUseNoteDue(Row, [], False, False));
  Row.Apply:= Conv;
  Check('inh.codeunc.converted.gate.both', not CodeUseNoteDue(Row, [], True, True));
end;
{ C8 E11 live, ONLY against an engine that reports inherited_instances: Anc then Desc
  in one run; Anc's Label1 is converted, and (N2, inherited_retype, 1.26.0 on) Desc's
  inherited Label1 is retyped too and reported as retyped, not left. }
procedure TestInheritedRunLive;
var
  Exe, Dir, Db, Dpr, AncPas, DescPas, Book, Output: string;
  DescDfm: string;
  Eng : TEngineAdapter;
  Job : TConvertJob;
  Rows: TArray<TConvertRow>;
  LShape: Boolean;
  LEntry: Boolean;
begin
  Exe:= ResolveExe;
  if (Exe = '') or not TFile.Exists(LibWin64) then
  begin
    Skip('inherited.live', 'exe or library-Win64 absent: ' + GEngineWhy);
    Exit;
  end;
  Eng:= TEngineAdapter.Create(Exe, []);
  try
    if not Eng.HasCapability(CAPABILITY_INHERITED_INSTANCES) then
    begin
      Skip('inherited.live', 'engine lacks ' + CAPABILITY_INHERITED_INSTANCES);
      Exit;
    end;
    // The checks below pin N2 (retyped descendant); a pre-1.26 engine's N1 answer is
    // covered by TestInheritedActions over its real capture.
    if not Eng.HasCapability(CAPABILITY_INHERITED_RETYPE) then
    begin
      Skip('inherited.live', 'engine lacks ' + CAPABILITY_INHERITED_RETYPE);
      Exit;
    end;
  finally
    Eng.Free;
  end; // try
  Dir:= TPath.Combine(TPath.GetTempPath, 'c8run-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    Dpr    := TPath.Combine(Dir, 'Fix.dpr');
    AncPas := TPath.Combine(Dir, 'Anc.pas');
    DescPas:= TPath.Combine(Dir, 'Desc.pas');
    Db     := TPath.Combine(Dir, 'Fix.sqlite');
    Book   := TPath.Combine(Dir, 'Fix.rules');
    TFile.WriteAllText(Dpr, 'program Fix;' + sLineBreak + 'uses' + sLineBreak + '  Vcl.Forms,' + sLineBreak + '  Anc in ''Anc.pas'' {AncForm},' + sLineBreak +
      '  Desc in ''Desc.pas'' {DescForm};' + sLineBreak + 'begin' + sLineBreak + 'end.' + sLineBreak, TEncoding.ASCII);
    TFile.WriteAllText(AncPas, 'unit Anc;' + sLineBreak + 'interface' + sLineBreak + 'uses' + sLineBreak + '  Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, System.Classes;' + sLineBreak +
      'type' + sLineBreak + '  TAncForm = class(TForm)' + sLineBreak + '    Label1: TLabel;' + sLineBreak + '  end;' + sLineBreak + 'implementation' + sLineBreak +
      '{$R *.dfm}' + sLineBreak + 'end.' + sLineBreak, TEncoding.ASCII);
    TFile.WriteAllText(ChangeFileExt(AncPas, '.dfm'), 'object AncForm: TAncForm' + sLineBreak + '  object Label1: TLabel' + sLineBreak +
      '    Caption = ''Hello''' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak, TEncoding.ASCII);
    TFile.WriteAllText(DescPas, 'unit Desc;' + sLineBreak + 'interface' + sLineBreak + 'uses' + sLineBreak + '  Anc;' + sLineBreak + 'type' + sLineBreak +
      '  TDescForm = class(TAncForm)' + sLineBreak + '  end;' + sLineBreak + 'implementation' + sLineBreak + '{$R *.dfm}' + sLineBreak + 'end.' + sLineBreak, TEncoding.ASCII);
    DescDfm:= 'inherited DescForm: TDescForm' + sLineBreak + '  inherited Label1: TLabel' + sLineBreak + '    Caption = ''Desc''' + sLineBreak + '  end' + sLineBreak +
      'end' + sLineBreak;
    TFile.WriteAllText(ChangeFileExt(DescPas, '.dfm'), DescDfm, TEncoding.ASCII);
    TFile.WriteAllText(Book, '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls' + sLineBreak + '#link Caption <- Caption' + sLineBreak, TEncoding.ASCII);
    Eng:= TEngineAdapter.Create(Exe, [Db, LibWin64]);
    try
      Check('inherited.live.index', Eng.IndexProject(Dpr, Db, Output) = 0, Output);
      Job:= Default(TConvertJob);
      Job.Units             := [AncPas, DescPas];
      Job.Books             := [Book];
      Job.Dbs               := [Db, LibWin64];
      Job.ProjectDb         := Db;
      Job.ProjectFile       := Dpr;
      Job.InheritedSupported:= True;
      Job.RetypeSupported   := Eng.HasCapability(CAPABILITY_INHERITED_RETYPE);
      Rows:= RunConversion(Job, Eng, nil, nil, nil);
      Check('inherited.live.both.converted', (Length(Rows) = 2) and (Rows[0].Status = csConverted) and (Rows[1].Status = csConverted), Format('%d rows', [Length(Rows)]));
      Check('inherited.live.ancestor.retyped', Pos('object Label1: TStaticText', TFile.ReadAllText(ChangeFileExt(AncPas, '.dfm'))) > 0,
        TFile.ReadAllText(ChangeFileExt(AncPas, '.dfm')));
      // Engine N2 (1.26.0 on, inherited_retype): the descendant's inherited instance is
      // RETYPED in place; inherited[] still lists it, ancestor_state converted, action
      // retyped -- and it is NOT left. The pre-N2 (1.22.0) behaviour -- skipped, .dfm
      // byte-unchanged, "left ... (N2)" -- is pinned by TestInheritedActions over a real
      // 1.22.0 capture. This live test now pins N2 and goes RED on an older engine.
      Check('inherited.live.retype.capability', Job.RetypeSupported, 'engine lacks ' + CAPABILITY_INHERITED_RETYPE);
      Check('inherited.live.descendant.retyped', TFile.ReadAllText(ChangeFileExt(DescPas, '.dfm')) = DescDfm.Replace('inherited Label1: TLabel', 'inherited Label1: TStaticText'),
        TFile.ReadAllText(ChangeFileExt(DescPas, '.dfm')));
      LShape:= (Length(Rows) = 2) and (Length(Rows[1].Apply.InheritedLeft) = 1);
      LEntry:= LShape and (Rows[1].Apply.InheritedLeft[0].Name = 'Label1') and (Rows[1].Apply.InheritedLeft[0].AncestorUnit = 'Anc')
        and (Rows[1].Apply.InheritedLeft[0].AncestorState = 'converted');
      Check('inherited.live.descendant.none.left', LEntry and IsRetypedInstance(Rows[1].Apply.InheritedLeft[0]) and (InheritedLeftNote(Rows[1].Apply.InheritedLeft, True) = ''),
        if LShape then Format('action=%s, part=%s', [Rows[1].Apply.InheritedLeft[0].Action, Rows[1].Apply.ComponentPart]) else '');
      Check('inherited.live.descendant.note', (Length(Rows) = 2) and Rows[1].Note.EndsWith('0 remaining for manual work; 1 inherited instance(s) retyped')
        and (Pos('N2', Rows[1].Note) = 0), if Length(Rows) = 2 then Rows[1].Note else '');
    finally
      Eng.Free;
    end; // try
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end;

{ C8 E2b engine reads: positional rows [name, type] and [name, receiver, line]. }
procedure TestCodeRefs;
const
  FIELDS_JSON = '{"rows":[["tblFtrs","TTable"],["qryX","TQuery"]]}' + sLineBreak + '(loaded defaults from C:\x.json)';
  REFS_JSON   = '{"rows":[["Post","tblFtrs",3371],["tblOps",null,3380],["Open","Self.qryX",3390]]}';
  LINE_FIRST = 3371;
  REF_ROWS   = 3;
var
  Fields : TArray<TEngineField>;
  Refs   : TArray<TEngineCodeRef>;
  LParsed: Boolean;
begin
  Check('fields.rows', ParseFieldRows(FIELDS_JSON, Fields) and (Length(Fields) = 2) and (Fields[0].Name = 'tblFtrs') and (Fields[1].TypeName = 'TQuery'));
  Check('fields.rows.garbage', not ParseFieldRows('FATAL', Fields) and (Length(Fields) = 0));
  LParsed:= ParseCodeRefRows(REFS_JSON, Refs) and (Length(Refs) = REF_ROWS);
  Check('refs.rows', LParsed and (Refs[0].Receiver = 'tblFtrs') and (Refs[0].Line = LINE_FIRST) and (Refs[1].Name = 'tblOps') and (Refs[1].Receiver = ''));
  Check('refs.rows.garbage', not ParseCodeRefRows('', Refs));
  Check('refs.rows.stale', not ParseCodeRefRows('{"rows":[["Post","tblFtrs",1]],"stale":true,"stale_files":2}', Refs) and (Length(Refs) = 0));
  Check('sql.quote', SqlQuoted('C:\a''b\U.pas') = '''C:\a''''b\U.pas''');  // dl:ok hardcoded-absolute-path@336f -- REVIEWED 2026-10-05 quoting test text; nothing on disk is touched
end;

{ The identifiers a ListCodeRefs answer stands for (CodeUseName per row). }
function CodeNames(const ARefs: TArray<TEngineCodeRef>): TArray<string>;
begin
  Result:= nil;
  for var LRef: TEngineCodeRef in ARefs do
    Result:= Result + [CodeUseName(LRef.Name, LRef.Receiver)];
end;

{ C8 E2b live: a descendant whose .dfm has NO block for Label1 but whose FormCreate
  writes Label1.Caption, and has a LOCAL Label2. The index must answer the field (on
  TAncForm) and the use (in TDesc2Form's method), never the local, and AnalyzeUnit
  must report the use as an inherited code use. }
procedure TestCodeRefsLive;
var
  Exe, Dir, Db, DescPas, AncPas, Output, Err: string;
  Eng   : TEngineAdapter;
  Fields: TArray<TEngineField>;
  Refs  : TArray<TEngineCodeRef>;  // dl:ok duplicate-code@e1ac -- REVIEWED 2026-10-05 the live-test skeleton (engine skip, private temp dir, fixture, adapter, try/finally) is repeated on purpose so each live test reads on its own; the shared fixture text is already WriteC8Fixture
  U     : TUnitInheritance;
  Pr    : TTypePair;
  LUsed : Boolean;
begin
  Exe:= ResolveExe;
  if Exe = '' then
  begin
    Skip('coderefs.live', 'no test engine: ' + GEngineWhy);
    Exit;
  end;
  Dir:= TPath.Combine(TPath.GetTempPath, 'c8code-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    DescPas:= TPath.Combine(Dir, 'Desc2.pas');
    Db     := TPath.Combine(Dir, 'Fix.sqlite');
    WriteC8Fixture(Dir, DescPas, 'TDesc2Form', '    procedure FormCreate(Sender: TObject);' + sLineBreak,
      'procedure TDesc2Form.FormCreate(Sender: TObject);' + sLineBreak + 'var' + sLineBreak + '  Label2: Integer;' + sLineBreak +
      'begin' + sLineBreak + '  Label1.Caption:= ''Two'';' + sLineBreak + '  Label2:= 0;' + sLineBreak + '  Tag:= Label2;' + sLineBreak + 'end;' + sLineBreak,
      'inherited Desc2Form: TDesc2Form' + sLineBreak + '  OnCreate = FormCreate' + sLineBreak + 'end' + sLineBreak);
    Eng:= TEngineAdapter.Create(Exe, [Db]);
    try
      Check('coderefs.live.index', Eng.IndexProject(TPath.Combine(Dir, 'Fix.dpr'), Db, Output) = 0, Output);
      AncPas:= TPath.Combine(Dir, 'Anc.pas');
      Check('coderefs.live.fields', Eng.ListClassFields(Db, 'TAncForm', AncPas, ['TLabel'], Fields, Err) and (Length(Fields) = 1) and (Fields[0].Name = 'Label1'), Err);
      Check('coderefs.live.fields.filtered', Eng.ListClassFields(Db, 'TAncForm', AncPas, ['TTable'], Fields, Err) and (Length(Fields) = 0), Err);
      Check('coderefs.live.fields.other.file', Eng.ListClassFields(Db, 'TAncForm', DescPas, ['TLabel'], Fields, Err) and (Length(Fields) = 0), Err);
      LUsed:= False;
      if Eng.ListCodeRefs(Db, DescPas, 'TDesc2Form', Refs, Err) then
        for var LRef: TEngineCodeRef in Refs do
          if SameText(CodeUseName(LRef.Name, LRef.Receiver), 'Label1') then
            LUsed:= True;
      Check('coderefs.live.use.found', LUsed, Format('%d refs %s', [Length(Refs), Err]));
      Check('coderefs.live.local.ignored', (Length(Refs) > 0) and not MatchText('Label2', CodeNames(Refs)), string.Join(',', CodeNames(Refs)));
      // 1.35.1 binds every implicit-Self use of an inherited PROJECT field to the field
      // (cross-unit), so only field-resolved refs are read: the unresolved member rows
      // (Label1's library Caption) and TForm.Tag (a LIBRARY ancestor's member, unresolved
      // without the library store) are not answered. One row: the Label1 read.
      Check('coderefs.live.fields.only', (Length(Refs) = 1) and SameText(CodeNames(Refs)[0], 'Label1'), string.Join(',', CodeNames(Refs)));
      Check('coderefs.live.library.member.dropped', not MatchText('Tag', CodeNames(Refs)), string.Join(',', CodeNames(Refs)));
      Check('coderefs.live.bad.db.failed', not Eng.ListCodeRefs(TPath.Combine(Dir, 'none.sqlite'), DescPas, 'TDesc2Form', Refs, Err) and (Err <> ''), Err);
      Check('coderefs.live.unit.not.indexed.failed', not Eng.ListCodeRefs(Db, TPath.Combine(Dir, 'Nope.pas'), 'TDesc2Form', Refs, Err)
        and ContainsText(Err, 'not in the index'), Err);
      Pr.FromType:= 'TLabel';
      Pr.ToType  := 'TStaticText';
      U:= AnalyzeUnit(DescPas, [Pr], EngineClassLookup(Eng, Db, [Pr]), DiskTextReader(), EngineCodeUses(Eng, Db));
      Check('coderefs.live.analysis', U.Known and (Length(U.Verdicts) = 1) and U.Verdicts[0].Instance.FromCode and (U.Verdicts[0].DeclaringUnit = 'Anc'),
        Format('known=%s n=%d %s', [BoolToStr(U.Known, True), Length(U.Verdicts), U.Error]));
      // A unit edited after it was indexed: the engine answers "stale": true, and a C8
      // read refuses it (a stale DB is not authoritative) -- measured on 1.21.1.
      TFile.AppendAllText(DescPas, '// edited after indexing' + sLineBreak, TEncoding.ASCII);
      TFile.SetLastWriteTime(DescPas, Now + 1 / MinsPerDay);
      Check('coderefs.live.stale.failed', not Eng.ListCodeRefs(Db, DescPas, 'TDesc2Form', Refs, Err) and ContainsText(Err, 'stale'), Err);
    finally
      Eng.Free;
    end; // try
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end;

{ An analysis the index could not decide (Known = False, AError). }
function UnknownUnit(const APas, AError: string): TUnitInheritance;
begin
  Result:= Default(TUnitInheritance);
  Result.UnitPas:= APas;
  Result.Error  := AError;
end;

{ A decided analysis with no verdicts. }
function FreshUnit(const APas: string): TUnitInheritance;
begin
  Result:= Default(TUnitInheritance);
  Result.UnitPas:= APas;
  Result.Known  := True;
end;

{ C8 Task 6, analysis pass: one .dfm read per PASS (not per unit), a cancel makes the
  unit unknown with "cancelled" without asking the index, and the status text for the
  units the analysis could not decide. ConvertTab.pas is outside this closure. }
procedure TestInheritanceTabAnalysis;
const
  LEAF_DFM  = 'inherited LeafDM: TLeafDM' + sLineBreak + '  inherited tblFtrs: TTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  LEAF2_DFM = 'inherited Leaf2DM: TLeaf2DM' + sLineBreak + '  inherited tblFtrs: TTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  BASE_DFM  = 'object BaseDM: TBaseDM' + sLineBreak + '  object tblFtrs: TTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  N_UNITS   = 2;
var
  P       : TTypePair;
  Rows    : TArray<string>;
  Inner   : TDfmTextReader;
  BaseRead: Integer;
  Calls   : TStringList;
  Units   : TArray<TUnitInheritance>;
  U       : TUnitInheritance;
  Uses1   : TArray<TCodeUse>;
  Err     : string;
  LOrder  : Boolean;
  LKnown  : Boolean;
begin
  P.FromType:= 'TTable';
  P.ToType  := 'TFDTable';
  Rows:= ['TLeafDM|fx\Leaf.pas|TBaseDM', 'TLeaf2DM|fx\Leaf2.pas|TBaseDM', 'TBaseDM|fx\Base.pas|TDataModule'];
  Inner:= FakeReader(['fx\Leaf.dfm', 'fx\Leaf2.dfm', 'fx\Base.dfm'], [LEAF_DFM, LEAF2_DFM, BASE_DFM]);
  BaseRead:= 0;
  Units:= AnalyzeUnits(['fx\Leaf.pas', 'fx\Leaf2.pas'], [P], FakeLookup(Rows, nil),
    function(const APath: string; out AText: string): TDfmRead
    begin
      if SameText(APath, 'fx\Base.dfm') then
        Inc(BaseRead);
      Result:= Inner(APath, AText);
    end);
  LOrder:= (Length(Units) = N_UNITS) and (Units[0].UnitPas = 'fx\Leaf.pas') and (Units[1].UnitPas = 'fx\Leaf2.pas');
  LKnown:= LOrder and Units[0].Known and Units[1].Known and (Length(Units[0].Verdicts) = 1) and (Length(Units[1].Verdicts) = 1);
  Check('tab.analyze.units.order', LKnown, IntToStr(Length(Units)));
  Check('tab.analyze.units.one.read.per.pass', BaseRead = 1, IntToStr(BaseRead));

  Calls:= TStringList.Create;
  try
    U:= AnalyzeUnit('fx\Leaf.pas', [P], CancellableLookup(FakeLookup(Rows, Calls), function: Boolean begin Result:= True; end), Inner);
    Check('tab.cancel.unknown', not U.Known and ContainsText(U.Error, ANALYSIS_CANCELLED) and (Length(U.Verdicts) = 0), U.Error);
    Check('tab.cancel.index.not.asked', Calls.Count = 0, Calls.CommaText);
    U:= AnalyzeUnit('fx\Leaf.pas', [P], CancellableLookup(FakeLookup(Rows, Calls), function: Boolean begin Result:= False; end), Inner);
    Check('tab.cancel.not.passes.through', U.Known and (Length(U.Verdicts) = 1) and (Calls.Count > 0), U.Error);
  finally
    Calls.Free;
  end; // try
  Check('tab.cancel.code.uses', not CancellableCodeUses(FakeCodeUses(['tblFtrs||40'], False), function: Boolean begin Result:= True; end)('fx\Leaf.pas', 'TLeafDM', Uses1, Err)
    and (Err = ANALYSIS_CANCELLED) and (Length(Uses1) = 0), Err);
  Check('tab.cancel.code.uses.not', CancellableCodeUses(FakeCodeUses(['tblFtrs||40'], False), function: Boolean begin Result:= False; end)('fx\Leaf.pas', 'TLeafDM', Uses1, Err)
    and (Length(Uses1) = 1), Err);

  Check('tab.unknown.text.none', UnknownUnitsText([FreshUnit('a\A.pas'), UnknownUnit('a\B.pas', '')]) = '');
  Check('tab.unknown.text.first.plus.more', UnknownUnitsText([FreshUnit('a\A.pas'), UnknownUnit('a\B.pas', 'boom'), UnknownUnit('a\C.pas', 'bang'), UnknownUnit('a\D.pas', 'pow')])
    = 'B.pas: boom (+2 more)', UnknownUnitsText([UnknownUnit('a\B.pas', 'boom'), UnknownUnit('a\C.pas', 'bang'), UnknownUnit('a\D.pas', 'pow')]));
end;

{ C8 Task 6 fix round 1: Convert's gate after its inherited-instance check (cancelled
  = stop; any unit unchecked = ask once; else run), one code-use note per unit (not
  per book), and the report's 8-column `inherited left` lines. }
procedure TestInheritanceTabGate;
const
  REPORT_COLS = 8;
  NOTE_COL    = REPORT_COLS - 1; // the Note column is the last
  INH_JSON = '{"schema":"apply/1","ok":true,"error":"","rule_errors":[],"edits_count":2,"converted":[],"todos":[],"reemit_notes":[],"warnings":[],'
    + '"inherited":[{"name":"tblFtrs","type":"TTable","line":4,"ancestor_unit":"PathToData","ancestor_state":"unconverted","reason":"ancestor not converted"},'
    + '{"name":"qryLib","type":"TQuery","line":12,"ancestor_unit":"LibForms","ancestor_state":"outside","reason":"ancestor not in any --db"}]}';
var
  Q      : string;
  Row    : TConvertRow;
  Earlier: TConvertRow;
  Lines  : TArray<string>;
  Cols   : TArray<string>;
  LShape : Boolean;
begin
  Check('tab.gate.cancelled', (InheritanceGate(True, [UnknownUnit('a\A.pas', 'boom')], 'boom', Q) = igCancelled) and (Q = ''), Q);
  Check('tab.gate.cancelled.text', GATE_CANCELLED_TEXT = 'Convert cancelled: the inherited-instance check was cancelled.');
  Check('tab.gate.proceed', (InheritanceGate(False, [FreshUnit('a\A.pas'), UnknownUnit('a\B.pas', '')], '', Q) = igProceed) and (Q = ''), Q);
  Check('tab.gate.ask.units', (InheritanceGate(False, [FreshUnit('a\A.pas'), UnknownUnit('a\B.pas', 'x'), UnknownUnit('a\C.pas', 'y')], 'x', Q) = igAsk)
    and (Q = 'Could not check inherited instances for B.pas, C.pas -- convert anyway?'), Q);
  Check('tab.gate.ask.error.only', (InheritanceGate(False, [FreshUnit('a\A.pas')], 'Fix.rules: locked', Q) = igAsk)
    and (Q = 'Could not check inherited instances for the listed units -- convert anyway?'), Q);
  Check('tab.gate.stop.text', InheritanceGateStopText('boom') = 'Convert cancelled: inherited instances could not be checked -- boom', InheritanceGateStopText('boom'));
  // M2: a drop under a run, the analysis or one of its prompts is refused (OLE delivers
  // drops inside a MessageDlg's modal loop); a run outranks a check.
  Check('tab.add.refused.running', SourcesAddRefusal(True, False) = 'A conversion is running -- sources cannot be added until it finishes.', SourcesAddRefusal(True, False));
  Check('tab.add.refused.running.wins', SourcesAddRefusal(True, True) = SourcesAddRefusal(True, False), SourcesAddRefusal(True, True));
  Check('tab.add.refused.checking', SourcesAddRefusal(False, True) = 'Inherited instances are being checked -- add the sources again when it finishes.', SourcesAddRefusal(False, True));
  Check('tab.add.allowed', SourcesAddRefusal(False, False) = '', SourcesAddRefusal(False, False));
  // N1: a click on Convert that the progress window's modal loop swallowed is reported,
  // never run later (a destructive run does not start by itself).
  Check('tab.lost.click.win32', (LOST_CLICK_HIT_ERROR = HTERROR) and (LOST_CLICK_LBUTTONDOWN = WM_LBUTTONDOWN) and (LOST_CLICK_LBUTTONDBLCLK = WM_LBUTTONDBLCLK));
  Check('tab.lost.click.convert', ConvertClickLost(HTERROR, WM_LBUTTONDOWN, 'Validating', True));
  Check('tab.lost.click.dblclk', ConvertClickLost(HTERROR, WM_LBUTTONDBLCLK, 'Validating', True));
  Check('tab.lost.click.move', not ConvertClickLost(HTERROR, WM_MOUSEMOVE, 'Validating', True), '(hovering is not a click)');
  Check('tab.lost.click.release', not ConvertClickLost(HTERROR, WM_LBUTTONUP, 'Validating', True));
  Check('tab.lost.click.enabled', not ConvertClickLost(HTCLIENT, WM_LBUTTONDOWN, 'Validating', True), '(an enabled window gets the click itself)');
  Check('tab.lost.click.not.busy', not ConvertClickLost(HTERROR, WM_LBUTTONDOWN, '', True), '(no long call: a dialog of someone else disabled the editor)');
  Check('tab.lost.click.other', not ConvertClickLost(HTERROR, WM_LBUTTONDOWN, 'Validating', False));
  Check('tab.lost.click.status', LostConvertClickStatus('Saved Fix.rules.', 'Validating the book')
    = 'Saved Fix.rules. | Convert was NOT started: it was clicked while the editor was busy (Validating the book). Click Convert again.',
    LostConvertClickStatus('Saved Fix.rules.', 'Validating the book'));
  Check('tab.lost.click.status.empty', LostConvertClickStatus('', 'Checking 1 source unit(s)')
    = 'Convert was NOT started: it was clicked while the editor was busy (Checking 1 source unit(s)). Click Convert again.',
    LostConvertClickStatus('', 'Checking 1 source unit(s)'));

  Row:= Default(TConvertRow);
  Row.UnitPas:= 'x\Desc.pas';
  Row.Book   := 'B2.rules';
  Row.Status := csConverted;
  Earlier:= Row;
  Earlier.Book:= 'B1.rules';
  Check('tab.note.due.first', CodeUseNoteDue(Row, [], False, False));
  // An engine with inherited_retype lists code uses in inherited[] itself (C8 M4).
  Check('tab.note.due.not.with.retype', not CodeUseNoteDue(Row, [], True, True));
  // Retype alone: the engine lists code uses of a CONVERTED ancestor only, so the unconverted-ancestor gap keeps the note.
  Check('tab.note.due.retype.without.code.unconverted', CodeUseNoteDue(Row, [], True, False));
  Check('tab.note.due.once.per.unit', not CodeUseNoteDue(Row, [Earlier], False, False));
  Earlier.UnitPas:= 'x\Other.pas';
  Check('tab.note.due.other.unit', CodeUseNoteDue(Row, [Earlier], False, False));
  Check('tab.note.due.other.unit.not.with.retype', not CodeUseNoteDue(Row, [Earlier], True, True));
  Row.Status:= csRefused;
  Check('tab.note.due.not.converted', not CodeUseNoteDue(Row, [], False, False));

  Row:= Default(TConvertRow);
  Row.UnitPas:= 'x\Desc.pas';
  Row.Book   := 'B.rules';
  Row.Status := csConverted;
  Row.Apply  := ParseApplyJson(INH_JSON, APPLY_FEATURES_ALL);
  Lines:= InheritedReportLines(Row, True, True);
  Cols := if Length(Lines) > 0 then Lines[0].Split([#9]) else nil;
  LShape:= (Length(Lines) = Length(Row.Apply.InheritedLeft)) and (Length(Cols) = REPORT_COLS);
  Check('tab.report.lines.shape', LShape, Format('%d lines, %d cols', [Length(Lines), Length(Cols)]));
  if LShape then
    Check('tab.report.lines.text', (Cols[0] = 'B.rules') and (Cols[1] = 'x\Desc.pas') and (Cols[2] = REPORT_STATUS_INHERITED_LEFT) and (Cols[2] = 'inherited left')
      and (Cols[NOTE_COL] = InheritedReportNote(Row.Apply.InheritedLeft[0], True)), Lines[0]);
  // Controller ruling M4: the engine's inherited[] is authoritative (reported after the
  // runner's reindex), so nothing filters it -- not even an ancestor converted earlier
  // in the run (that case is tab.r4.runner.engine.unfiltered).
  Check('tab.report.lines.engine.unfiltered', (Length(Lines) = Length(Row.Apply.InheritedLeft)) and (Length(Lines) > 0)
    and (Pos('PathToData', Lines[0]) > 0), string.Join(' | ', Lines));
  Check('tab.report.lines.gated', Length(InheritedReportLines(Row, False, True)) = 0);
  Row.Status:= csRolledBack;
  Check('tab.report.lines.converted.only', Length(InheritedReportLines(Row, True, True)) = 0);
end;

{ C8 Task 6, ruling R4: an ancestor converted EARLIER IN THE SAME RUN converted its
  descendants' code uses too, so the editor's code-use note omits it. The engine's own
  inherited[] is NOT filtered (controller ruling M4: it is reported after the runner's
  reindex and is authoritative) -- neither in the note nor in the runner's row. }
procedure TestInheritanceTabR4;
const
  REASON_LIB = 'declaring ancestor not found (no ancestor .dfm of TLeafDM declares qryLib) -- convert it from its own project';
  INH_JSON  = '{"schema":"apply/1","ok":true,"error":"","rule_errors":[],"edits_count":2,"converted":[],"todos":[],"reemit_notes":[],"warnings":[],'
    + '"inherited":[{"name":"tblFtrs","type":"TTable","line":4,"ancestor_unit":"PathToData","ancestor_state":"unconverted","reason":"ancestor not converted"},'
    + '{"name":"qryLib","type":"TQuery","line":12,"ancestor_unit":"","ancestor_state":"outside","reason":"' + REASON_LIB + '"}]}';
  OLD_JSON  = '{"schema":"apply/1","ok":true,"error":"","rule_errors":[],"edits_count":1,"converted":[],"todos":[],"reemit_notes":[],"warnings":[]}';
  ORIG      = 'unit U;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + 'end.' + sLineBreak;
  NOTE_LIB  = '1 inherited instance(s) left: ancestor not determinable -- ' + REASON_LIB;
  N_ROWS    = 2;
var
  U     : TUnitInheritance;
  V     : TInstanceVerdict;
  Items : TArray<TInheritedLeft>;
  Item  : TInheritedLeft;
  CRows : TArray<TConvertRow>;
  CRow  : TConvertRow;
  Dir   : string;
  Index : TIndexFn;
  LShape: Boolean;
begin
  U:= FreshUnit('fx\Leaf.pas');
  V:= Default(TInstanceVerdict);
  V.Instance.Name    := 'tblFtrs';
  V.Instance.TypeName:= 'TTable';
  V.Instance.FromCode:= True;
  V.State            := asUnconverted;
  V.DeclaringUnit    := 'Base';
  U.Verdicts:= [V];
  V.Instance.Name    := 'qryOps';
  V.DeclaringUnit    := 'Mid';
  U.Verdicts:= U.Verdicts + [V];
  Check('tab.r4.code.left.all', CodeUseLeftNote(U) = '1 inherited code use(s) left: ancestor Base not converted; 1 inherited code use(s) left: ancestor Mid not converted', CodeUseLeftNote(U));
  Check('tab.r4.code.left.omits.converted', CodeUseLeftNote(U, ['base']) = '1 inherited code use(s) left: ancestor Mid not converted', CodeUseLeftNote(U, ['base']));
  Check('tab.r4.code.left.all.converted', CodeUseLeftNote(U, ['Base', 'Mid']) = '');

  Item:= Default(TInheritedLeft);
  Item.AncestorUnit := 'PathToData';
  Item.AncestorState:= 'unconverted';
  Items:= [Item];
  Item.AncestorUnit := '';
  Item.AncestorState:= 'outside';
  Item.Reason       := REASON_LIB;
  Items:= Items + [Item];
  Check('tab.r4.left.engine.all', InheritedLeftNote(Items, True) = '1 inherited instance(s) left: ancestor PathToData not converted; ' + NOTE_LIB, InheritedLeftNote(Items, True));

  CRows:= nil;
  CRow:= Default(TConvertRow);
  CRow.UnitPas:= 'x\PathToData.pas';
  CRow.Status := csConverted;
  CRows:= CRows + [CRow, CRow];
  CRow.UnitPas:= 'x\Rolled.pas';
  CRow.Status := csRolledBack;
  CRows:= CRows + [CRow];
  CRow.UnitPas:= 'x\My.Dotted.pas';
  CRow.Status := csConverted;
  CRows:= CRows + [CRow];
  Check('tab.r4.units.converted.in', string.Join(',', UnitsConvertedIn(CRows)) = 'PathToData,My.Dotted', string.Join(',', UnitsConvertedIn(CRows)));

  Dir:= TPath.Combine(TPath.GetTempPath, 'c8tab-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'PathToData.pas'), ORIG, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'Desc.pas'), ORIG, TEncoding.ASCII);
    Index:= function(out AOutput: string): Integer
      begin
        AOutput:= '';
        Result := 0;
      end;
    CRows:= RunConversionUnits([TPath.Combine(Dir, 'PathToData.pas'), TPath.Combine(Dir, 'Desc.pas')], ['A.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        AJson := if SameText(ExtractFileName(AUnitPas), 'Desc.pas') then INH_JSON else OLD_JSON;
        Result:= 0;
      end, Index, nil, nil, True);
    LShape:= (Length(CRows) = N_ROWS) and (CRows[1].Status = csConverted);
    Check('tab.r4.runner.engine.unfiltered', LShape and CRows[1].Note.EndsWith('; ' + NOTE_LIB) and (Pos('ancestor PathToData not converted', CRows[1].Note) > 0),
      if Length(CRows) = N_ROWS then CRows[1].Note else IntToStr(Length(CRows)));
    CRows:= RunConversionUnits([TPath.Combine(Dir, 'Desc.pas')], ['A.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        AJson := INH_JSON;
        Result:= 0;
      end, Index, nil, nil, True);
    Check('tab.r4.runner.keeps.unconverted.ancestor', (Length(CRows) = 1) and (Pos('ancestor PathToData not converted', CRows[0].Note) > 0),
      if Length(CRows) = 1 then CRows[0].Note else IntToStr(Length(CRows)));
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end;

{ C8 Task 8 (engine 1.22.0, N1+N5): the row note and the report note for every
  ancestor_state the engine sends -- unconverted, converted (retype is N2), mismatched
  (the type read from the engine's reason; a reason of another shape falls back to it
  verbatim), outside (ancestor_unit is '', grouped by reason) and any other state. }
procedure TestInheritedStateTexts;
const
  REASON_MIS   = 'declared in Base as TADOTable, neither TTable nor TFDTable -- not converted';
  REASON_MIS_2 = 'declared in Base as TClientDataSet, neither TTable nor TFDTable -- not converted';
  REASON_ODD   = 'the declaring object has some other type';
  REASON_OUT_A = 'declaring ancestor not found (Mid.dfm is binary (TPF0)) -- convert it from its own project';
  REASON_OUT_B = 'declaring ancestor not found (no ancestor .dfm of TLeafDM declares qryLib) -- convert it from its own project';
  NOTE_MIS     = '2 inherited instance(s) left: ancestor Base has TADOTable (neither TTable nor TFDTable)';
  ITEM_LINE    = 3; // the 'line 3' of the report notes below
  NOTE_CONV_N1 = '1 inherited instance(s) left: ancestor Anc converted -- this unit still has TTable there and may not compile or load: this engine '
    + 'does not retype inherited instances (1.26.0 and later do)';
var
  Items: TArray<TInheritedLeft>;

  function Item(const AName, AUnit, AState, AReason: string): TInheritedLeft;
  begin
    Result:= Default(TInheritedLeft);
    Result.Name         := AName;
    Result.TypeName     := 'TTable';
    Result.Line         := ITEM_LINE;
    Result.AncestorUnit := AUnit;
    Result.AncestorState:= AState;
    Result.Reason       := AReason;
  end;

begin
  Check('state.converted', InheritedLeftNote([Item('tblA', 'Anc', 'converted', 'x')], True) = '1 inherited instance(s) left: ancestor Anc converted -- this instance was not retyped',
    InheritedLeftNote([Item('tblA', 'Anc', 'converted', 'x')], True));
  Items:= [Item('tblA', 'Base', 'mismatched', REASON_MIS), Item('tblB', 'Base', 'mismatched', REASON_MIS)];
  Check('state.mismatched', InheritedLeftNote(Items, True) = NOTE_MIS, InheritedLeftNote(Items, True));
  Items:= Items + [Item('tblC', 'Base', 'mismatched', REASON_MIS_2)];
  Check('state.mismatched.by.found.type', InheritedLeftNote(Items, True) = NOTE_MIS + '; 1 inherited instance(s) left: ancestor Base has TClientDataSet (neither TTable nor TFDTable)',
    InheritedLeftNote(Items, True));
  Check('state.mismatched.fallback', InheritedLeftNote([Item('tblA', 'Base', 'mismatched', REASON_ODD)], True) = '1 inherited instance(s) left: ancestor Base has another type -- ' + REASON_ODD,
    InheritedLeftNote([Item('tblA', 'Base', 'mismatched', REASON_ODD)], True));
  Check('state.mismatched.fallback.other.unit', Pos('has another type', InheritedLeftNote([Item('tblA', 'Mid', 'mismatched', REASON_MIS)], True)) > 0,
    InheritedLeftNote([Item('tblA', 'Mid', 'mismatched', REASON_MIS)], True));
  Items:= [Item('tblA', '', 'outside', REASON_OUT_A), Item('tblB', '', 'outside', REASON_OUT_B), Item('tblC', '', 'outside', REASON_OUT_A)];
  Check('state.outside.by.reason', InheritedLeftNote(Items, True) = '2 inherited instance(s) left: ancestor not determinable -- ' + REASON_OUT_A
    + '; 1 inherited instance(s) left: ancestor not determinable -- ' + REASON_OUT_B, InheritedLeftNote(Items, True));
  Check('state.other', InheritedLeftNote([Item('tblA', 'Anc', 'frobbed', 'x')], True) = '1 inherited instance(s) left: ancestor Anc: frobbed',
    InheritedLeftNote([Item('tblA', 'Anc', 'frobbed', 'x')], True));
  Check('state.report.mismatched', InheritedReportNote(Item('tblA', 'Base', 'mismatched', REASON_MIS), True)
    = 'tblA: TTable line 3 -- ancestor Base has TADOTable (neither TTable nor TFDTable) (' + REASON_MIS + ')', InheritedReportNote(Item('tblA', 'Base', 'mismatched', REASON_MIS), True));
  Check('state.report.fallback.once', InheritedReportNote(Item('tblA', 'Base', 'mismatched', REASON_ODD), True) = 'tblA: TTable line 3 -- ancestor Base has another type -- ' + REASON_ODD,
    InheritedReportNote(Item('tblA', 'Base', 'mismatched', REASON_ODD), True));
  Check('state.report.converted', InheritedReportNote(Item('tblA', 'Anc', 'converted', 'why'), True)
    = 'tblA: TTable line 3 -- ancestor Anc converted -- this instance was not retyped (why)', InheritedReportNote(Item('tblA', 'Anc', 'converted', 'why'), True));
  Check('state.report.no.reason', InheritedReportNote(Item('tblA', 'Anc', 'unconverted', ''), True) = 'tblA: TTable line 3 -- ancestor Anc not converted',
    InheritedReportNote(Item('tblA', 'Anc', 'unconverted', ''), True));

  // Fix round 1 (controller ruling): until the engine retypes (N2) a converted ancestor
  // leaves this unit with the From type there -- say it may not compile or load.
  Check('state.converted.no.retype', InheritedLeftNote([Item('tblA', 'Anc', 'converted', 'x')], False) = NOTE_CONV_N1,
    InheritedLeftNote([Item('tblA', 'Anc', 'converted', 'x')], False));
  Items:= [Item('tblA', 'Anc', 'converted', 'x'), Item('tblB', 'Anc', 'converted', 'y')];
  Items[1].TypeName:= 'TQuery';
  Check('state.converted.no.retype.by.type', InheritedLeftNote(Items, False) = NOTE_CONV_N1 + '; 1 inherited instance(s) left: ancestor Anc converted -- this unit still has '
    + 'TQuery there and may not compile or load: this engine does not retype inherited instances (1.26.0 and later do)', InheritedLeftNote(Items, False));
  Check('state.unconverted.same.both', InheritedLeftNote([Item('tblA', 'Anc', 'unconverted', 'x')], False) = InheritedLeftNote([Item('tblA', 'Anc', 'unconverted', 'x')], True));
  Check('state.report.converted.no.retype', InheritedReportNote(Item('tblA', 'Anc', 'converted', 'why'), False)
    = 'tblA: TTable line 3 -- ancestor Anc converted -- this unit still has TTable there and may not compile or load: this engine does not retype inherited '
    + 'instances (1.26.0 and later do) (why)', InheritedReportNote(Item('tblA', 'Anc', 'converted', 'why'), False));
end;

{ C8 Task 6: the real disk reader (missing, BOM stripped as TFile.ReadAllText does,
  binary passed through for the scanner to recognise, locked = unreadable) and ONE
  reindex-and-retry on a STALE index (never more; other failures are not retried). }
procedure TestInheritanceTabDiskAndStale;
const
  STALE_ERR = 'cannot ask the index about TLeafDM (class lookup failed for x.sqlite: the index is stale (2 file(s) changed since it was indexed) -- reindex the project first)';
  BIN_TAIL: array[0..1] of Byte = (0, $FF);
  N_ASKED   = 2;
var
  Units  : TArray<TUnitInheritance>;
  Dir    : string;
  Txt    : string;
  Lock   : TFileStream;
  Reindex: Integer;
  Asked  : TArray<string>;
  Ok     : TIndexRefresh;
  LAll   : Boolean;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'c8disk-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    Check('tab.disk.missing', DiskTextReader()(TPath.Combine(Dir, 'None.dfm'), Txt) = drMissing);
    TFile.WriteAllText(TPath.Combine(Dir, 'Bom.dfm'), 'object A: TA' + sLineBreak + 'end' + sLineBreak, TEncoding.UTF8);
    Check('tab.disk.bom.stripped', (DiskTextReader()(TPath.Combine(Dir, 'Bom.dfm'), Txt) = drRead) and Txt.StartsWith('object A: TA')
      and (ScanDfmInheritance(Txt).RootClass = 'TA'), Txt);
    TFile.WriteAllBytes(TPath.Combine(Dir, 'Bin.dfm'), TEncoding.ASCII.GetBytes(BINARY_DFM_SIGNATURE) + [BIN_TAIL[0], BIN_TAIL[1]]);
    Check('tab.disk.binary', (DiskTextReader()(TPath.Combine(Dir, 'Bin.dfm'), Txt) = drRead) and ScanDfmInheritance(Txt).IsBinary, Copy(Txt, 1, Length(BINARY_DFM_SIGNATURE)));
    TFile.WriteAllText(TPath.Combine(Dir, 'Locked.dfm'), 'object A: TA' + sLineBreak + 'end' + sLineBreak, TEncoding.ASCII);
    Lock:= TFileStream.Create(TPath.Combine(Dir, 'Locked.dfm'), fmOpenReadWrite or fmShareExclusive);
    try
      Check('tab.disk.unreadable', DiskTextReader()(TPath.Combine(Dir, 'Locked.dfm'), Txt) = drUnreadable);
    finally
      Lock.Free;
    end; // try
  finally
    TDirectory.Delete(Dir, True);
  end; // try

  Check('tab.stale.match', IsStaleIndexError(STALE_ERR) and not IsStaleIndexError('cannot ask the index about TX (DB does not exist)'));
  Ok:= function(out AError: string): Boolean
    begin
      Inc(Reindex);
      AError:= '';
      Result:= True;
    end;
  Reindex:= 0;
  Asked  := nil;
  Units:= AnalyzeRetryingStale(['a\A.pas', 'a\B.pas'],
    function(const APaths: TArray<string>): TArray<TUnitInheritance>
    begin
      Asked := Asked + [string.Join('+', APaths)];
      Result:= [FreshUnit('a\A.pas'), UnknownUnit('a\B.pas', 'DB does not exist')];
    end, Ok);
  Check('tab.stale.not.stale.no.reindex', (Reindex = 0) and (Length(Asked) = 1) and not Units[1].Known, IntToStr(Reindex));
  Reindex:= 0;
  Asked  := nil;
  Units:= AnalyzeRetryingStale(['a\A.pas', 'a\B.pas', 'a\C.pas'],
    function(const APaths: TArray<string>): TArray<TUnitInheritance>
    begin
      Asked:= Asked + [string.Join('+', APaths)];
      if Length(Asked) = 1 then
        Result:= [UnknownUnit('a\A.pas', STALE_ERR), FreshUnit('a\B.pas'), UnknownUnit('a\C.pas', STALE_ERR)]
      else
        Result:= [FreshUnit('a\A.pas'), FreshUnit('a\C.pas')];
    end, Ok);
  LAll:= Units[0].Known and Units[1].Known and Units[2].Known and (Units[2].UnitPas = 'a\C.pas');
  Check('tab.stale.reindex.once.retry.stale.only', (Reindex = 1) and (string.Join(' | ', Asked) = 'a\A.pas+a\B.pas+a\C.pas | a\A.pas+a\C.pas') and LAll,
    string.Join(' | ', Asked));
  Reindex:= 0;
  Asked  := nil;
  Units:= AnalyzeRetryingStale(['a\A.pas'],
    function(const APaths: TArray<string>): TArray<TUnitInheritance>
    begin
      Asked := Asked + [string.Join('+', APaths)];
      Result:= [UnknownUnit('a\A.pas', STALE_ERR + ' #' + IntToStr(Length(Asked)))];
    end, Ok);
  Check('tab.stale.twice.stays.unknown', (Reindex = 1) and (Length(Asked) = N_ASKED) and not Units[0].Known and Units[0].Error.EndsWith('#2'), Units[0].Error);
  Reindex:= 0;
  Asked  := nil;
  Units:= AnalyzeRetryingStale(['a\A.pas'],
    function(const APaths: TArray<string>): TArray<TUnitInheritance>
    begin
      Asked := Asked + [string.Join('+', APaths)];
      Result:= [UnknownUnit('a\A.pas', STALE_ERR)];
    end,
    function(out AError: string): Boolean
    begin
      Inc(Reindex);
      AError:= 'boom';
      Result:= False;
    end);
  Check('tab.stale.reindex.failed', (Reindex = 1) and (Length(Asked) = 1) and not Units[0].Known and Units[0].Error.EndsWith('; reindex failed: boom'), Units[0].Error);
end;

{ C8 E5-E9 decisions, on hand-built verdicts (the walk itself is TestInheritanceWalk):
  the row note's exact text, the topmost-first chain, the offer, the insertion
  (dedupe, directly before the descendant), the ordering warning (never a block) and
  the notes for an engine without inherited_instances. }
procedure TestInheritanceDecisions;
const
  BASE_PAS = 'fx\Base.pas';
  MID_PAS  = 'fx\Mid.pas';
  LEAF_PAS = 'fx\Leaf.pas';
  X_PAS    = 'fx\X.pas';
  Y_PAS    = 'fx\Y.pas';
  LOW_PAS  = 'fx\Low.pas';
  DEPTH_MID   = 1;
  DEPTH_BASE  = 2;
  DEPTH_FRAME = 3;
  N_WARN     = 2;
  N_NOTES    = 2;
var
  Leaf, Done, Unknown, CodeOnly, NoAnc, Framed, MidU: TUnitInheritance;
  Warn : TArray<string>;
  Notes: TArray<string>;

  function Link(const APas: string; ADepth: Integer): TChainUnit;
  begin
    Result.PasPath:= APas;
    Result.Depth  := ADepth;
  end;

  function Verdict(const AName, AType: string; AState: TAncestorState; const AUnit: string; const AChain: TArray<TChainUnit>): TInstanceVerdict;
  begin
    Result:= Default(TInstanceVerdict);
    Result.Instance.Name    := AName;
    Result.Instance.TypeName:= AType;
    Result.State            := AState;
    Result.DeclaringUnit    := AUnit;
    Result.DeclaringPas     := if AState = asOutside then '' else 'fx\' + AUnit + '.pas';
    Result.Chain            := AChain;
  end;

begin
  Leaf:= Default(TUnitInheritance);
  Leaf.UnitPas := LEAF_PAS;
  Leaf.Known   := True;
  // Bottom-up first-seen (Mid before Base): only the Depth sort puts Base first.
  Leaf.Verdicts:= [Verdict('tblOps', 'TTable', asUnconverted, 'Base', [Link(MID_PAS, DEPTH_MID), Link(BASE_PAS, DEPTH_BASE)]),
    Verdict('tblFtrs', 'TTable', asUnconverted, 'Base', [Link(BASE_PAS, DEPTH_BASE)]),
    Verdict('qryX', 'TQuery', asUnconverted, 'Base', [Link(BASE_PAS, DEPTH_BASE)]),
    Verdict('qryLib', 'TQuery', asOutside, 'TDataModule', [])];
  Check('inherit.note.text', InheritanceRowNote(Leaf, True) = 'inherits 3 TTable, TQuery instance(s) from Base -- convert it first (recommended); '
    + 'inherits from TDataModule, which is not in this project''s index -- convert it from its own project', InheritanceRowNote(Leaf, True));
  NoAnc:= Leaf;
  NoAnc.Verdicts:= [Verdict('qryLib', 'TQuery', asOutside, OUTSIDE_NO_ANCESTOR, [])];
  Check('inherit.note.outside.no.ancestor', (InheritanceRowNote(NoAnc, True) = OutsideNote(NoAnc.Verdicts[0]))
    and not InheritanceRowNote(NoAnc, True).Contains(OUTSIDE_NO_ANCESTOR), InheritanceRowNote(NoAnc, True));
  Done:= Leaf;
  Done.Verdicts:= [Verdict('tblFtrs', 'TTable', asConverted, 'Base', [])];
  Check('inherit.note.converted.silent', InheritanceRowNote(Done, True) = '', InheritanceRowNote(Done, True));
  Unknown:= Leaf;
  Unknown.Known:= False;
  Check('inherit.note.unknown.silent', InheritanceRowNote(Unknown, True) = '');

  Check('inherit.chain.topmost.first', string.Join(',', AncestorChain(Leaf)) = BASE_PAS + ',' + MID_PAS, string.Join(',', AncestorChain(Leaf)));
  // Mid is first met at depth 1 (below Base), then at depth 3 as a frame above it: its largest Depth wins.
  Framed:= Leaf;
  Framed.Verdicts:= [Verdict('tblOps', 'TTable', asUnconverted, 'Base', [Link(MID_PAS, DEPTH_MID), Link(BASE_PAS, DEPTH_BASE)]),
    Verdict('qryFrm', 'TQuery', asUnconverted, 'Mid', [Link(MID_PAS, DEPTH_FRAME)])];
  Check('inherit.chain.max.depth', string.Join(',', AncestorChain(Framed)) = MID_PAS + ',' + BASE_PAS, string.Join(',', AncestorChain(Framed)));
  Check('inherit.chain.converted.empty', Length(AncestorChain(Done)) = 0);
  Check('inherit.offer.text', OfferText(MissingAncestors(AncestorChain(Leaf), [LEAF_PAS]), LEAF_PAS, UnconvertedTypes(Leaf), True) = 'Add Base.pas, Mid.pas ahead of Leaf.pas?',
    OfferText(MissingAncestors(AncestorChain(Leaf), [LEAF_PAS]), LEAF_PAS, UnconvertedTypes(Leaf), True));
  Check('inherit.offer.missing', string.Join(',', MissingAncestors([BASE_PAS, MID_PAS], ['FX\mid.pas', LEAF_PAS])) = BASE_PAS);
  Check('inherit.offer.none.when.listed', Length(MissingAncestors([BASE_PAS, MID_PAS], [MID_PAS, BASE_PAS, LEAF_PAS])) = 0);

  Check('inherit.insert.before', string.Join(',', InsertAncestors([X_PAS, LEAF_PAS, Y_PAS], LEAF_PAS, [BASE_PAS, MID_PAS])) = string.Join(',', [X_PAS, BASE_PAS, MID_PAS, LEAF_PAS, Y_PAS]),
    string.Join(',', InsertAncestors([X_PAS, LEAF_PAS, Y_PAS], LEAF_PAS, [BASE_PAS, MID_PAS])));
  Check('inherit.insert.skips.listed', string.Join(',', InsertAncestors([MID_PAS, LEAF_PAS], LEAF_PAS, [BASE_PAS, MID_PAS])) = string.Join(',', [BASE_PAS, MID_PAS, LEAF_PAS]),
    string.Join(',', InsertAncestors([MID_PAS, LEAF_PAS], LEAF_PAS, [BASE_PAS, MID_PAS])));
  Check('inherit.insert.around.listed.middle', string.Join(',', InsertAncestors([Y_PAS, MID_PAS, LEAF_PAS], LEAF_PAS, [BASE_PAS, MID_PAS, LOW_PAS]))
    = string.Join(',', [Y_PAS, BASE_PAS, MID_PAS, LOW_PAS, LEAF_PAS]), string.Join(',', InsertAncestors([Y_PAS, MID_PAS, LEAF_PAS], LEAF_PAS, [BASE_PAS, MID_PAS, LOW_PAS])));
  // Mid re-opens Base's tblOps, so a result with Base below Mid trips E7 on its own.
  MidU:= Default(TUnitInheritance);
  MidU.UnitPas := MID_PAS;
  MidU.Known   := True;
  MidU.Verdicts:= [Verdict('tblOps', 'TTable', asUnconverted, 'Base', [Link(BASE_PAS, DEPTH_MID)])];
  Check('inherit.insert.result.order.clean', Length(OrderWarnings(InsertAncestors([MID_PAS, LEAF_PAS], LEAF_PAS, AncestorChain(Leaf)), [Leaf, MidU], True)) = 0,
    string.Join(' | ', OrderWarnings(InsertAncestors([MID_PAS, LEAF_PAS], LEAF_PAS, AncestorChain(Leaf)), [Leaf, MidU], True)));
  Check('inherit.insert.unit.absent.appends', string.Join(',', InsertAncestors([X_PAS], LEAF_PAS, [BASE_PAS])) = string.Join(',', [X_PAS, BASE_PAS]));

  Warn:= OrderWarnings([LEAF_PAS, BASE_PAS, MID_PAS], [Leaf], True);
  Check('inherit.order.warns', (Length(Warn) = N_WARN) and (Warn[0] = 'Leaf.pas is listed above its ancestor Base.pas, which is not converted yet')
    and (Warn[1] = 'Leaf.pas is listed above its ancestor Mid.pas, which is not converted yet'), string.Join(' | ', Warn));
  Check('inherit.order.ok', Length(OrderWarnings([BASE_PAS, MID_PAS, LEAF_PAS], [Leaf], True)) = 0);
  Check('inherit.order.unlisted.ancestor', Length(OrderWarnings([LEAF_PAS], [Leaf], True)) = 0);
  Check('inherit.order.converted.silent', Length(OrderWarnings([LEAF_PAS, BASE_PAS], [Done], True)) = 0);
  Check('inherit.order.text', OrderBlockText(Warn, [BASE_PAS, MID_PAS, LEAF_PAS]).StartsWith('Some units are listed above an ancestor that is not converted yet:')
    and OrderBlockText(Warn, [BASE_PAS, MID_PAS, LEAF_PAS]).Contains(Warn[0]) and OrderBlockText(Warn, [BASE_PAS, MID_PAS, LEAF_PAS]).EndsWith('Reorder the list and run?'),
    OrderBlockText(Warn, [BASE_PAS, MID_PAS, LEAF_PAS]));

  Notes:= EngineRefusalNotes([Leaf, Done, Unknown], False);
  Check('inherit.refusal.notes', (Length(Notes) = N_NOTES)
    and (Notes[0] = 'Leaf.pas: 4 inherited instance(s) of a From type -- this engine refuses such a unit (no inherited_instances capability), so it will be left unchanged')
    and (Notes[1] = 'Leaf.pas: 1 inherited instance(s) of a From type -- this engine refuses such a unit (no inherited_instances capability), so it will be left unchanged'),
    string.Join(' | ', Notes));
  Check('inherit.refusal.notes.supported', Length(EngineRefusalNotes([Leaf], True)) = 0);
  CodeOnly:= Leaf;
  CodeOnly.Verdicts:= [Verdict('tblFtrs', 'TTable', asUnconverted, 'Base', [Link(BASE_PAS, DEPTH_BASE)])];
  CodeOnly.Verdicts[0].Instance.FromCode:= True;
  Check('inherit.refusal.notes.code.only.silent', Length(EngineRefusalNotes([CodeOnly], False)) = 0);
  Check('inherit.chain.code.use', string.Join(',', AncestorChain(CodeOnly)) = BASE_PAS);

  // Fix round 1 (controller ruling): until the engine retypes inherited instances (N2),
  // converting an ancestor first breaks the descendant, and the order does not change
  // this run's result. E5 stays verbatim and gains a suffix; E6 gains a sentence; E7 no
  // longer claims reordering helps. With retype, the texts above are unchanged.
  Check('inherit.types.unconverted', string.Join(',', UnconvertedTypes(Leaf)) = 'TTable,TQuery', string.Join(',', UnconvertedTypes(Leaf)));
  Check('inherit.note.text.no.retype', InheritanceRowNote(Leaf, False) = 'inherits 3 TTable, TQuery instance(s) from Base -- convert it first (recommended)'
    + ' -- with this engine, converting it now breaks this unit (1.26.0 and later retype inherited instances); '
    + 'inherits from TDataModule, which is not in this project''s index -- convert it from its own project', InheritanceRowNote(Leaf, False));
  Check('inherit.offer.text.no.retype', OfferText(MissingAncestors(AncestorChain(Leaf), [LEAF_PAS]), LEAF_PAS, UnconvertedTypes(Leaf), False)
    = 'Add Base.pas, Mid.pas ahead of Leaf.pas? Converting Base.pas, Mid.pas leaves Leaf.pas''s inherited instance(s) as TTable, TQuery with this engine (1.26.0 and later retype them) '
    + '-- Leaf.pas may not compile or load.', OfferText(MissingAncestors(AncestorChain(Leaf), [LEAF_PAS]), LEAF_PAS, UnconvertedTypes(Leaf), False));
  Warn:= OrderWarnings([LEAF_PAS, BASE_PAS], [Leaf], False);
  Check('inherit.order.warns.no.retype', (Length(Warn) = 1) and (Warn[0] = 'Leaf.pas is listed above its ancestor Base.pas.'), string.Join(' | ', Warn));
  Check('inherit.order.cancel.text', ORDER_CANCELLED_TEXT = 'Convert cancelled: nothing was run.', ORDER_CANCELLED_TEXT);
end;

{ C8 E2 / E3 / E8: the ancestor walk over a fake index. The fixture mirrors the
  measured DMTEST shape: the leaf's tblFtrs is declared two levels up (Base), and
  the middle unit does not mention it; Mid re-opens tblOps; qryLib is declared by
  no project unit (the chain leaves the index at TDataModule -- outside). }
procedure TestInheritanceWalk;  // dl:ok cyclomatic-complexity@2712 -- REVIEWED 2026-10-06 an assertion list plus a one-loop lookup helper (nested function V); the count is mostly the and-chains in Check conditions (Task 8 added the mismatched checks), and splitting the list would only scatter one fixture
const
  BASE_PAS = 'fx\Base.pas';
  MID_PAS  = 'fx\Mid.pas';
  LEAF_PAS = 'fx\Leaf.pas';
  BASE_DFM = 'object BaseDM: TBaseDM' + sLineBreak + '  object tblFtrs: TTable' + sLineBreak + '  end' + sLineBreak +
    '  object tblOps: TTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  BASE_DONE_DFM = 'object BaseDM: TBaseDM' + sLineBreak + '  object tblFtrs: TFDTable' + sLineBreak + '  end' + sLineBreak +
    '  object tblOps: TFDTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  BASE_MIS_DFM = 'object BaseDM: TBaseDM' + sLineBreak + '  object tblFtrs: TADOTable' + sLineBreak + '  end' + sLineBreak +
    '  object tblOps: TFDTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  NOTE_MISMATCHED = 'inherits 1 TTable instance(s) from Base, where they are TADOTable -- not this book''s From or To type';
  MID_DFM  = 'inherited MidDM: TMidDM' + sLineBreak + '  inherited tblOps: TTable' + sLineBreak + '    ReadOnly = True' + sLineBreak +
    '  end' + sLineBreak + 'end' + sLineBreak;
  LEAF_DFM ='inherited LeafDM: TLeafDM' + sLineBreak + '  inherited tblFtrs: TTable' + sLineBreak + '  end' + sLineBreak +
    '  inherited tblOps: TTable' + sLineBreak + '  end' + sLineBreak + '  inherited qryLib: TQuery' + sLineBreak + '  end' + sLineBreak +
    '  inherited memNote: TMemo' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  FORM_DFM = 'object Form2: TForm2' + sLineBreak + '  inline Frame11: TFrame1' + sLineBreak + '    inherited Button1: TButton' + sLineBreak +
    '    end' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  FRAME_DFM = 'object Frame1: TFrame1' + sLineBreak + '  object Button1: TButton' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  ANCF_DFM = 'object AncF: TAncF' + sLineBreak + '  inline Frame11: TFrame1' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  DESCF_DFM = 'inherited DescF: TDescF' + sLineBreak + '  inherited Frame11: TFrame1' + sLineBreak + '    inherited Button1: TButton' + sLineBreak +
    '    end' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  LOOP_DFM = 'inherited LoopDM: TLoopA' + sLineBreak + '  inherited tblX: TTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  CHAIN_DEPTH_BASE = 2;
  LEAF_FROM_INSTANCES = 3;
  OPS_CHAIN_UNITS = 2;
  CACHE_CALLS_AFTER_BROKEN = 3;
  NOTE_OUTSIDE_LIB = 'inherits from TDataModule, which is not in this project''s index -- convert it from its own project';
  NOTE_NO_ANCESTOR = 'inherits qryLib from an ancestor that is not in this project''s index -- convert it from its own project';
var
  Pairs : TArray<TTypePair>;
  Rows  : TArray<string>;
  U     : TUnitInheritance;
  Calls : TStringList;
  Cache : TDictionary<string, TClassInfo>;
  Cached: TClassLookup;
  Info  : TClassInfo;

  function Pair(const AFrom, ATo: string): TTypePair;
  begin
    Result.FromType:= AFrom;
    Result.ToType  := ATo;
  end;

  function V(const AName: string): TInstanceVerdict;
  begin
    Result:= Default(TInstanceVerdict);
    for var LV: TInstanceVerdict in U.Verdicts do
      if SameText(LV.Instance.Name, AName) then
        Exit(LV);
  end;

begin
  Pairs:= [Pair('TTable', 'TFDTable'), Pair('TQuery', 'TFDQuery'), Pair('TButton', 'TcxButton')];
  Rows := ['TLeafDM|' + LEAF_PAS + '|TMidDM', 'TMidDM|' + MID_PAS + '|TBaseDM', 'TBaseDM|' + BASE_PAS + '|TDataModule'];
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(Rows, nil),
    FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm', 'fx\Base.dfm'], [LEAF_DFM, MID_DFM, BASE_DFM]));
  Check('inherit.walk.known', U.Known and (U.Error = ''), U.Error);
  Check('inherit.walk.from.filter', Length(U.Verdicts) = LEAF_FROM_INSTANCES, IntToStr(Length(U.Verdicts)) + ' (memNote is a TMemo: not a From type)');
  Check('inherit.walk.two.levels', (V('tblFtrs').State = asUnconverted) and (V('tblFtrs').DeclaringUnit = 'Base') and SameText(V('tblFtrs').DeclaringPas, BASE_PAS));
  Check('inherit.walk.skips.silent.middle', (Length(V('tblFtrs').Chain) = 1) and SameText(V('tblFtrs').Chain[0].PasPath, BASE_PAS)
    and (V('tblFtrs').Chain[0].Depth = CHAIN_DEPTH_BASE));
  Check('inherit.walk.intermediate.in.chain', (Length(V('tblOps').Chain) = OPS_CHAIN_UNITS) and SameText(V('tblOps').Chain[0].PasPath, MID_PAS)
    and SameText(V('tblOps').Chain[1].PasPath, BASE_PAS));
  Check('inherit.walk.outside.library', (V('qryLib').State = asOutside) and (V('qryLib').DeclaringUnit = 'TDataModule') and (V('qryLib').DeclaringPas = '')
    and (Length(V('qryLib').Chain) = 0), V('qryLib').DeclaringUnit);
  Check('inherit.note.outside', OutsideNote(V('qryLib')) = NOTE_OUTSIDE_LIB, OutsideNote(V('qryLib')));
  Check('inherit.note.not.outside', OutsideNote(V('tblFtrs')) = '', OutsideNote(V('tblFtrs')));

  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(Rows, nil),
    FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm', 'fx\Base.dfm'], [LEAF_DFM, MID_DFM, BASE_DONE_DFM]));
  Check('inherit.walk.converted', (V('tblFtrs').State = asConverted) and (V('tblFtrs').DeclaringUnit = 'Base') and (Length(V('tblFtrs').Chain) = 0));
  Check('inherit.note.converted.silent.walk', InheritanceRowNote(U, True) = NOTE_OUTSIDE_LIB, InheritanceRowNote(U, True));

  // Task 8 (reverses preflight ruling C4): a declaring object of a THIRD type -- neither
  // the book's From (TTable) nor its To (TFDTable) -- is mismatched, as the engine says.
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(Rows, nil),
    FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm', 'fx\Base.dfm'], [LEAF_DFM, MID_DFM, BASE_MIS_DFM]));
  Check('inherit.walk.mismatched', (V('tblFtrs').State = asMismatched) and (V('tblFtrs').DeclaringUnit = 'Base') and (V('tblFtrs').FoundType = 'TADOTable')
    and (Length(V('tblFtrs').Chain) = 0), Format('state=%d found=%s', [Ord(V('tblFtrs').State), V('tblFtrs').FoundType]));
  Check('inherit.walk.mismatched.to.is.converted', V('tblOps').State = asConverted, IntToStr(Ord(V('tblOps').State)));
  Check('inherit.note.mismatched', InheritanceRowNote(U, True) = NOTE_MISMATCHED + '; ' + NOTE_OUTSIDE_LIB, InheritanceRowNote(U, True));
  // C8CHAIN: the mismatched declaring unit (Base) is still never offered; Mid, whose .dfm still
  // opens tblOps as a TTable, now is (the ancestor graph, owner ruling Q5).
  Check('inherit.chain.mismatched.not.offered', not ContainsText(string.Join(',', AncestorChain(U)), BASE_PAS), string.Join(',', AncestorChain(U)));
  Check('inherit.order.mismatched.silent', Length(OrderWarnings([LEAF_PAS, BASE_PAS], [U], True)) = 0);
  Check('inherit.walk.mismatched.direct', ResolveInstance(V('tblFtrs').Instance, 'TMidDM', FakeLookup(Rows, nil),
    FakeReader(['fx\Mid.dfm', 'fx\Base.dfm'], [MID_DFM, BASE_MIS_DFM]), Pairs).State = asMismatched);

  U:= AnalyzeUnit('fx\Form2.pas', Pairs, FakeLookup(['TForm2|fx\Form2.pas|TForm', 'TFrame1|fx\Frame1.pas|TFrame'], nil),
    FakeReader(['fx\Form2.dfm', 'fx\Frame1.dfm'], [FORM_DFM, FRAME_DFM]));
  Check('inherit.walk.inline.frame', (Length(U.Verdicts) = 1) and (V('Button1').State = asUnconverted) and (V('Button1').DeclaringUnit = 'Frame1'),
    Format('%d verdicts', [Length(U.Verdicts)]));
  Check('inherit.walk.inline.not.listed', V('Frame11').Instance.Name = '');

  U:= AnalyzeUnit('fx\DescF.pas', Pairs,
    FakeLookup(['TDescF|fx\DescF.pas|TAncF', 'TAncF|fx\AncF.pas|TForm', 'TFrame1|fx\Frame1.pas|TFrame'], nil),
    FakeReader(['fx\DescF.dfm', 'fx\AncF.dfm', 'fx\Frame1.dfm'], [DESCF_DFM, ANCF_DFM, FRAME_DFM]));
  Check('inherit.walk.frame.in.ancestor', (V('Button1').State = asUnconverted) and (V('Button1').DeclaringUnit = 'Frame1'), V('Button1').DeclaringUnit);

  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(Rows, nil), FakeReader([], []));
  Check('inherit.walk.no.dfm', not U.Known and (Length(U.Verdicts) = 0));
  U:= AnalyzeUnit(LEAF_PAS, nil, FakeLookup(Rows, nil), FakeReader(['fx\Leaf.dfm'], [LEAF_DFM]));
  Check('inherit.walk.no.checked.book', not U.Known and (Length(U.Verdicts) = 0));
  U:= AnalyzeUnit(LEAF_PAS, [Pair('TMemoX', 'TcxMemo')], FakeLookup(Rows, nil), FakeReader(['fx\Leaf.dfm'], [LEAF_DFM]));
  Check('inherit.walk.no.from.match', U.Known and (Length(U.Verdicts) = 0));
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(['TMidDM|' + MID_PAS + '|TBaseDM'], nil), FakeReader(['fx\Leaf.dfm'], [LEAF_DFM]));
  Check('inherit.walk.unit.not.indexed', not U.Known and (Length(U.Verdicts) = 0));
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(['TLeafDM|' + LEAF_PAS + '|TMidDM', 'TMidDM|!'], nil),
    FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm'], [LEAF_DFM, MID_DFM]));
  Check('inherit.walk.lookup.failed', not U.Known and (Length(U.Verdicts) = 0) and (U.Error <> ''), U.Error);
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(['TLeafDM|' + LEAF_PAS + '|TMidDM', 'TMidDM|!|index is locked'], nil),
    FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm'], [LEAF_DFM, MID_DFM]));
  Check('inherit.walk.lookup.failed.cause', not U.Known and ContainsText(U.Error, 'TMidDM') and ContainsText(U.Error, 'index is locked'), U.Error);
  U:= AnalyzeUnit('fx\Loop.pas', Pairs, FakeLookup(['TLoopA|fx\Loop.pas|TLoopB', 'TLoopB|fx\LoopB.pas|TLoopA'], nil),
    FakeReader(['fx\Loop.dfm'], [LOOP_DFM]));
  Check('inherit.walk.cycle.ends', not U.Known and (Length(U.Verdicts) = 0) and ContainsText(U.Error, 'loops back to TLoopB') and ContainsText(U.Error, 'tblX'),
    U.Error);

  // C3: the unit's own class records no ancestor at all -- outside, but there is no
  // class to name, so the note names the instance instead of a pseudo-class.
  U:= AnalyzeUnit(LEAF_PAS, Pairs, FakeLookup(['TLeafDM|' + LEAF_PAS + '|'], nil), FakeReader(['fx\Leaf.dfm'], [LEAF_DFM]));
  Check('inherit.walk.no.ancestor', U.Known and (V('qryLib').State = asOutside) and (V('qryLib').DeclaringUnit = OUTSIDE_NO_ANCESTOR),
    V('qryLib').DeclaringUnit);
  Check('inherit.note.no.ancestor', OutsideNote(V('qryLib')) = NOTE_NO_ANCESTOR, OutsideNote(V('qryLib')));
  Check('inherit.unit.name', UnitNameOf('fx\PathToData.pas') = 'PathToData');

  Calls:= TStringList.Create;
  Cache:= TDictionary<string, TClassInfo>.Create;
  try
    Cached:= CachingLookup(FakeLookup(Rows + ['TBroken|!'], Calls), Cache);
    Info:= Cached('TBaseDM');
    Check('inherit.cache.answers', Info.Found and SameText(Info.PasPath, BASE_PAS), Info.PasPath);
    Info:= Cached('tbasedm');
    Check('inherit.cache.one.question', Info.Found and (Calls.Count = 1), Calls.CommaText);
    Cached('TBroken');
    Cached('TBroken');
    Check('inherit.cache.failure.not.cached', Calls.Count = CACHE_CALLS_AFTER_BROKEN, Calls.CommaText);
  finally
    Cache.Free;
    Calls.Free;
  end; // try
end;

{ C8 E2 edges: the frame fallback at any nesting depth inside the frame (a panel
  between frame and button), a re-opening intermediate form kept in Chain below the
  frame, and the outcomes that are UNKNOWN (cycle, depth cap, binary or unreadable
  ancestor .dfm -- never reported as outside) or that end at an INDEXED class with no
  ancestor (the no-ancestor wording, never naming that class). }
procedure TestInheritanceWalkEdges;
const
  FRAMEP_DFM = 'object Frame1: TFrame1' + sLineBreak + '  object Panel1: TPanel' + sLineBreak + '    object Button1: TButton' + sLineBreak +
    '    end' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  ANCF_DFM = 'object AncF: TAncF' + sLineBreak + '  inline Frame11: TFrame1' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  DESCP_DFM = 'inherited DescF: TDescF' + sLineBreak + '  inherited Frame11: TFrame1' + sLineBreak + '    inherited Panel1: TPanel' + sLineBreak +
    '      inherited Button1: TButton' + sLineBreak + '      end' + sLineBreak + '    end' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  MIDF_DFM = 'inherited MidF: TMidF' + sLineBreak + '  inherited Frame11: TFrame1' + sLineBreak + '    inherited Panel1: TPanel' + sLineBreak +
    '      inherited Button1: TButton' + sLineBreak + '      end' + sLineBreak + '    end' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  LEAF_DFM = 'inherited LeafDM: TLeafDM' + sLineBreak + '  inherited tblFtrs: TTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  MID_DFM  = 'inherited MidDM: TMidDM' + sLineBreak + 'end' + sLineBreak;
  BASE_DFM = 'object BaseDM: TBaseDM' + sLineBreak + '  object tblFtrs: TTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  BINARY_DFM = BINARY_DFM_SIGNATURE + #1#2#3;
  CAP_DFM  = 'inherited C0: TC0' + sLineBreak + '  inherited tblX: TTable' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  CAP_EXTRA_CLASSES = 8;
  REOPEN_CHAIN_UNITS = 2;
  NOTE_NO_ANCESTOR = 'inherits tblFtrs from an ancestor that is not in this project''s index -- convert it from its own project';
var
  Pairs: TArray<TTypePair>;
  Rows : TArray<string>;
  U    : TUnitInheritance;
  S    : TDfmInheritance;
  R    : TInstanceVerdict;
  Btn  : TInstanceVerdict;

  function Pair(const AFrom, ATo: string): TTypePair;
  begin
    Result.FromType:= AFrom;
    Result.ToType  := ATo;
  end;

  function V(const AName: string): TInstanceVerdict;
  begin
    Result:= Default(TInstanceVerdict);
    for var LV: TInstanceVerdict in U.Verdicts do
      if SameText(LV.Instance.Name, AName) then
        Exit(LV);
  end;

begin
  Pairs:= [Pair('TTable', 'TFDTable'), Pair('TButton', 'TcxButton')];

  S:= ScanDfmInheritance(DESCP_DFM);
  Btn:= Default(TInstanceVerdict);
  for var LInst: TInheritedInstance in S.Instances do
    if LInst.Name = 'Button1' then
      Btn.Instance:= LInst;
  Check('inherit.scan.enclosing', (Length(Btn.Instance.Enclosing) = REOPEN_CHAIN_UNITS) and (Btn.Instance.Enclosing[0] = 'TPanel')
    and (Btn.Instance.Enclosing[1] = 'TFrame1'), string.Join(',', Btn.Instance.Enclosing));

  // A panel between the frame and the button: the fallback must reach TFrame1.
  U:= AnalyzeUnit('fx\DescF.pas', Pairs,
    FakeLookup(['TDescF|fx\DescF.pas|TAncF', 'TAncF|fx\AncF.pas|TForm', 'TFrame1|fx\Frame1.pas|TFrame'], nil),
    FakeReader(['fx\DescF.dfm', 'fx\AncF.dfm', 'fx\Frame1.dfm'], [DESCP_DFM, ANCF_DFM, FRAMEP_DFM]));
  Check('inherit.walk.frame.panel.between', U.Known and (V('Button1').State = asUnconverted) and (V('Button1').DeclaringUnit = 'Frame1'),
    V('Button1').DeclaringUnit + ' ' + U.Error);

  // An intermediate form re-opens Frame11 / Panel1 / Button1: it stays in Chain, and
  // the frame (converted first) sits above it.
  U:= AnalyzeUnit('fx\DescF.pas', Pairs,
    FakeLookup(['TDescF|fx\DescF.pas|TMidF', 'TMidF|fx\MidF.pas|TAncF', 'TAncF|fx\AncF.pas|TForm', 'TFrame1|fx\Frame1.pas|TFrame'], nil),
    FakeReader(['fx\DescF.dfm', 'fx\MidF.dfm', 'fx\AncF.dfm', 'fx\Frame1.dfm'], [DESCP_DFM, MIDF_DFM, ANCF_DFM, FRAMEP_DFM]));
  Btn:= V('Button1');
  Check('inherit.walk.frame.reopen.in.chain', (Btn.DeclaringUnit = 'Frame1') and (Length(Btn.Chain) = REOPEN_CHAIN_UNITS)
    and SameText(Btn.Chain[0].PasPath, 'fx\MidF.pas') and SameText(Btn.Chain[1].PasPath, 'fx\Frame1.pas'),
    Format('%s, %d chain units', [Btn.DeclaringUnit, Length(Btn.Chain)]));
  if Length(Btn.Chain) = REOPEN_CHAIN_UNITS then
    Check('inherit.walk.frame.depth.above.forms', Btn.Chain[1].Depth > Btn.Chain[0].Depth,
      Format('MidF %d, Frame1 %d', [Btn.Chain[0].Depth, Btn.Chain[1].Depth]));

  Rows:= ['TLeafDM|fx\Leaf.pas|TMidDM', 'TMidDM|fx\Mid.pas|TBaseDM', 'TBaseDM|fx\Base.pas|TDataModule'];
  U:= AnalyzeUnit('fx\Leaf.pas', Pairs, FakeLookup(Rows, nil), FakeReader(['fx\Leaf.dfm', 'fx\Base.dfm'], [LEAF_DFM, BASE_DFM]));
  Check('inherit.walk.missing.dfm.skipped', U.Known and (V('tblFtrs').State = asUnconverted) and (V('tblFtrs').DeclaringUnit = 'Base'), U.Error);
  U:= AnalyzeUnit('fx\Leaf.pas', Pairs, FakeLookup(Rows, nil),
    FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm', 'fx\Base.dfm'], [LEAF_DFM, BINARY_DFM, BASE_DFM]));
  Check('inherit.walk.binary.ancestor.unknown', not U.Known and (Length(U.Verdicts) = 0) and ContainsText(U.Error, 'TMidDM'), U.Error);
  U:= AnalyzeUnit('fx\Leaf.pas', Pairs, FakeLookup(Rows, nil),
    FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm', 'fx\Base.dfm'], [LEAF_DFM, FAKE_UNREADABLE_DFM, BASE_DFM]));
  Check('inherit.walk.unreadable.ancestor.unknown', not U.Known and (Length(U.Verdicts) = 0) and ContainsText(U.Error, 'TMidDM'), U.Error);

  // An INDEXED ancestor with no ancestor of its own ends the chain: no-ancestor wording.
  U:= AnalyzeUnit('fx\Leaf.pas', Pairs, FakeLookup(['TLeafDM|fx\Leaf.pas|TMidDM', 'TMidDM|fx\Mid.pas|'], nil),
    FakeReader(['fx\Leaf.dfm', 'fx\Mid.dfm'], [LEAF_DFM, MID_DFM]));
  Check('inherit.walk.indexed.no.ancestor', U.Known and (V('tblFtrs').State = asOutside) and (V('tblFtrs').DeclaringUnit = OUTSIDE_NO_ANCESTOR),
    V('tblFtrs').DeclaringUnit);
  Check('inherit.note.indexed.no.ancestor', (OutsideNote(V('tblFtrs')) = NOTE_NO_ANCESTOR) and not ContainsText(OutsideNote(V('tblFtrs')), 'TMidDM'),
    OutsideNote(V('tblFtrs')));

  // A chain longer than MAX_CHAIN_DEPTH is unknown, not outside.
  Rows:= nil;
  for var I: Integer:= 0 to MAX_CHAIN_DEPTH + CAP_EXTRA_CLASSES do
    Rows:= Rows + [Format('TC%d|fx\C%d.pas|TC%d', [I, I, I + 1])];
  U:= AnalyzeUnit('fx\C0.pas', Pairs, FakeLookup(Rows, nil), FakeReader(['fx\C0.dfm'], [CAP_DFM]));
  Check('inherit.walk.depth.cap.unknown', not U.Known and (Length(U.Verdicts) = 0) and ContainsText(U.Error, 'longer than ' + IntToStr(MAX_CHAIN_DEPTH)),
    U.Error);

  // The failure travels as a state, not as an empty string.
  R:= ResolveInstance(Btn.Instance, 'TBroken', FakeLookup(['TBroken|!'], nil), FakeReader([], []), []);
  Check('inherit.resolve.unknown.state', (R.State = asUnknown) and ContainsText(R.Reason, 'TBroken') and (OutsideNote(R) = ''), R.Reason);
end;

{ C10 E1-E3: a #link's glyph expression is split off AFTER the cast suffix, at the
  first ' G[', kept verbatim, found by its bare FromPath, and re-emitted canonically. }
procedure TestGlyphLinkParse;
const
  LINE_IMG   = '#link OptionsImage.Glyph <- Picture G[*/4], G[1/5]G[2/5]G[3/5]G[4/5] : AssignGraphic';
  LINE_COUNT = '#link OptionsImage.NumGlyphs <- Picture G[count]';
  LINE_PLAIN = '#link Caption <- Caption';
  LINE_TWO   = '#link SomeOtherGlyph <- Picture G[5/5]';
  LINE_LOOSE = '#link Glyph2 <- Picture   G[5/5]   :   AssignGraphic';
  BOOK_TEXT = '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons'#13#10 + LINE_IMG + #13#10 + LINE_COUNT + #13#10
    + LINE_PLAIN + #13#10 + LINE_TWO + #13#10;
  NODES_IN_BOOK = 5;
  LINKS_IN_BOOK = 4;
  IDX_IMG   = 1; // node index of LINE_IMG in BOOK_TEXT (0 is the #convert header)
  IDX_COUNT = 2;
  IDX_PLAIN = 3;
  IDX_TWO   = 4;
var
  Book : TRuleBook;
  Book2: TRuleBook;
  N    : TRuleNode;
  Path : string;
  Expr : string;
  Links: TArray<TRuleNode>;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(BOOK_TEXT);
    Check('glyph.parse.nodes', Book.Nodes.Count = NODES_IN_BOOK, IntToStr(Book.Nodes.Count));
    if Book.Nodes.Count <> NODES_IN_BOOK then
      Exit;
    N:= Book.Nodes[IDX_IMG];
    Check('glyph.parse.from.bare', N.LinkFrom = 'Picture', N.LinkFrom);
    Check('glyph.parse.expr.verbatim', N.GlyphExpr = 'G[*/4], G[1/5]G[2/5]G[3/5]G[4/5]', N.GlyphExpr);
    Check('glyph.parse.cast', N.Cast = 'AssignGraphic', N.Cast);
    N:= Book.Nodes[IDX_COUNT];
    Check('glyph.parse.count.link', (N.LinkFrom = 'Picture') and (N.GlyphExpr = 'G[count]') and (N.Cast = ''), N.GlyphExpr + '|' + N.Cast);
    Check('glyph.parse.plain.empty', (Book.Nodes[IDX_PLAIN].GlyphExpr = '') and (Book.Nodes[IDX_PLAIN].LinkFrom = 'Caption'));
    Check('glyph.roundtrip.untouched', Book.SaveToString = BOOK_TEXT);
    Check('glyph.snapshot.clean', Book.Snapshot = BOOK_TEXT, 'a canonical G-link book must not read dirty');
    Book.Nodes[IDX_IMG].Dirty:= True;
    Book.Nodes[IDX_COUNT].Dirty:= True;
    Book.Nodes[IDX_TWO].Dirty:= True;
    Check('glyph.roundtrip.dirty', Book.SaveToString = BOOK_TEXT, Book.Nodes[IDX_IMG].Emit);
    Check('glyph.links.for.block', Length(Book.LinksForBlock(0)) = LINKS_IN_BOOK, IntToStr(Length(Book.LinksForBlock(0))));
    Check('glyph.links.two.from.same', (Book.Nodes[IDX_TWO].LinkFrom = 'Picture') and (Book.Nodes[IDX_TWO].GlyphExpr = 'G[5/5]'));
    Links:= Book.LinksForBlock(0);
    Check('glyph.links.two.from.same.distinct',
      (Length(Links) = LINKS_IN_BOOK) and (Links[0] = Book.Nodes[IDX_IMG]) and (Links[LINKS_IN_BOOK - 1] = Book.Nodes[IDX_TWO])
      and (Links[0].GlyphExpr <> Links[LINKS_IN_BOOK - 1].GlyphExpr),
      'LinksForBlock must return both Picture G-links as separate nodes with their own expressions');
  finally
    Book.Free;
  end;
  Book2:= TRuleBook.Create;
  try
    Book2.LoadFromString(LINE_LOOSE + #13#10);
    N:= Book2.Nodes[0];
    Check('glyph.parse.loose', (N.LinkFrom = 'Picture') and (N.GlyphExpr = 'G[5/5]') and (N.Cast = 'AssignGraphic'), N.Raw);
    Check('glyph.roundtrip.loose.raw', Book2.SaveToString = LINE_LOOSE + #13#10);
    N.Dirty:= True;
    Check('glyph.emit.canonical', N.Emit = '#link Glyph2 <- Picture G[5/5] : AssignGraphic', N.Emit);
  finally
    Book2.Free;
  end;
  Path:= 'Picture G[1/2]G[2/2]';
  Check('glyph.split.helper', SplitGlyphExprOff(Path, Expr) and (Path = 'Picture') and (Expr = 'G[1/2]G[2/2]'), Path + '|' + Expr);
  Path:= 'Font.Size';
  Check('glyph.split.none', (not SplitGlyphExprOff(Path, Expr)) and (Path = 'Font.Size') and (Expr = ''));
  Path:= 'Picture g[1/2]';
  Check('glyph.split.case.sensitive', (not SplitGlyphExprOff(Path, Expr)) and (Path = 'Picture g[1/2]'), 'lower-case g[ is a path, as in the engine');
end;

{ C10 E11/E12: convert-apply and convert-validate are given --castlib when the adapter
  knows an EXISTING cast library, and never otherwise (a missing file would make the
  engine exit 2 on every call). A .cmd stand-in echoes its arguments. }
procedure TestGlyphCastLibArgs;
const
  ECHO_CMD = '@echo %*'#13#10;
var
  Dir  : string;
  Lib  : string;
  Eng  : TEngineAdapter;
  Json : string;
  V    : TValidateResult;
begin
  Check('glyph.caps.name', CAPABILITY_GLYPH_STITCH = 'glyph_stitch', CAPABILITY_GLYPH_STITCH);
  Dir:= TPath.Combine(TPath.GetTempPath, 'castlib-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'echo.cmd'), ECHO_CMD, TEncoding.ASCII);
    Lib:= TPath.Combine(Dir, 'casts.castlib');
    TFile.WriteAllText(Lib, '# empty'#13#10, TEncoding.ASCII);
    Eng:= TEngineAdapter.Create(TPath.Combine(Dir, 'echo.cmd'), []);
    try
      Check('glyph.castlib.default.empty', Eng.CastLibFile = '');
      Eng.ApplyConversion('U.pas', 'B.rules', [], Json);
      Check('glyph.castlib.absent.no.arg', Pos('--castlib', Json) = 0, Json);
      Eng.CastLibFile:= TPath.Combine(Dir, 'missing.castlib');
      Eng.ApplyConversion('U.pas', 'B.rules', [], Json);
      Check('glyph.castlib.missing.no.arg', Pos('--castlib', Json) = 0, Json);
      Eng.CastLibFile:= Lib;
      Eng.ApplyConversion('U.pas', 'B.rules', [], Json);
      Check('glyph.castlib.apply.arg', Pos('--castlib "' + Lib + '"', Json) > 0, Json);
      Check('glyph.castlib.apply.keeps.flags', (Pos('--apply', Json) > 0) and (Pos('--format json', Json) > 0), Json);
      // C12: the runner ALWAYS calls the --only overload (nil = unscoped), so the
      // castlib must travel on THAT overload's command line, scoped and unscoped.
      Eng.ApplyConversion('U.pas', 'B.rules', [], ['BtnA', 'BtnB'], Json);
      Check('glyph.castlib.apply.only.scoped.arg', (Pos('--castlib "' + Lib + '"', Json) > 0) and (Pos('--only "BtnA,BtnB"', Json) > 0), Json);
      Eng.ApplyConversion('U.pas', 'B.rules', [], nil, Json);
      Check('glyph.castlib.apply.only.unscoped.arg', (Pos('--castlib "' + Lib + '"', Json) > 0) and (Pos('--only', Json) = 0), Json);
      V:=Eng.ValidateText('#convert A -> B'#13#10, '', '', nil);
      Check('glyph.castlib.validate.arg', Pos('--castlib "' + Lib + '"', V.Output) > 0, V.Output);
    finally
      Eng.Free;
    end;
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

{ Engine 1.27.0 apply/1 items (editor-1270 Task 2). fixtures\apply1270\:
    apply-cast-site-1270.json      REAL 1.27.0 capture: one cast-not-applied, a kept uses row
    apply-stripdb-1270.json        REAL 1.27.0 capture: 3 value-cast-applied, 1 value-cast-check, a remove row
    apply-uses-1270.json           REAL 1.27.0 capture: remove (dangling refs) + add rows
    apply-exit6-castlib-1280.json  REAL 1.28.0 capture, exit 6 (unknown castlib value keyword)
    apply-missing-fields-sample.json  HAND-WRITTEN malformed entries (its _note says which)
  Temp paths in the captures were replaced by C:\fix\. }
function Apply1270Fixture(const AName: string): string;
begin
  Result:= TFile.ReadAllText(TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), 'fixtures\apply1270\' + AName)));
end;

const
  // Fixture path prefixes: text only, compared with the engine answer's "unit" key; no file is touched.
  FIX_DIR       = 'C:\fix\';       // dl:ok hardcoded-absolute-path@8af2 -- REVIEWED 2026-10-23 text only, never opened
  FIX_DIR_MIXED = 'c:\FIX\';       // dl:ok hardcoded-absolute-path@3bb9 -- REVIEWED 2026-10-23 text only: case-insensitivity probe
  ARGS_DIR      = 'C:\a\';         // dl:ok hardcoded-absolute-path@227e -- REVIEWED 2026-10-23 text only: argument-string probe
  ARGS_RULES    = 'C:\r\Fix.rules'; // dl:ok hardcoded-absolute-path@be1d -- REVIEWED 2026-10-23 text only: argument-string probe
  FIX_UNIT_A    = FIX_DIR + 'FixUnit.pas';
  FIX_UNIT_B    = FIX_DIR + 'Second.pas';
  FIX_UNIT_C    = FIX_DIR + 'Third.pas';
  ARGS_UNIT_1   = ARGS_DIR + 'U1.pas';
  ARGS_UNIT_2   = ARGS_DIR + 'U2.pas';
  // Counts and timings the batch checks pin.
  FIXTURE_UNITS_THREE = 3;       // the readonly / unindexed captures carry three units
  CHUNK_SAMPLE_UNITS  = 4;       // LUnits length in the unlimited-chunk probe
  NO_CHUNK_LIMIT      = 0;       // pMax <= 0 means one chunk
  EXPECTED_BATCH_MAX  = 8;       // BATCH_MAX_UNITS default
  TIMEOUT_BASE_MS     = 600000;  // one unit: the single-unit timeout
  TIMEOUT_EXTRA_MS    = 120000;  // added per further unit
  TIMEOUT_EXTRA_UNITS = EXPECTED_BATCH_MAX - 1;

procedure TestBatchDecisions(var pBatch: TApplyBatch);
var
  LUnits   : TArray<string>;
  LChunks  : TArray<TArray<string>>;
  LUnitsOne: TArray<string>;
begin
  // --- BatchUnitsMatch ---
  LUnits:= [FIX_UNIT_A, FIX_UNIT_B];
  Check('batch.match.ok', BatchUnitsMatch(pBatch, LUnits));
  Check('batch.match.ok.case.insensitive', BatchUnitsMatch(pBatch, [FIX_DIR_MIXED + 'fixunit.pas', FIX_UNIT_B]));
  Check('batch.match.short', not BatchUnitsMatch(pBatch, [FIX_UNIT_A, FIX_UNIT_B, FIX_UNIT_C]));
  Check('batch.match.reordered', not BatchUnitsMatch(pBatch, [FIX_UNIT_B, FIX_UNIT_A]));
  pBatch.Units[0].UnitPath:= '';
  pBatch.Units[1].UnitPath:= '';
  Check('batch.match.no.unit.key.counts.only', BatchUnitsMatch(pBatch, ['x', 'y']) and not BatchUnitsMatch(pBatch, ['x']));
  Check('batch.match.invalid.doc', not BatchUnitsMatch(ParseApplyBatchJson('engine died', APPLY_FEATURES_ALL), []));

  // --- BatchModeFor ---
  Check('batch.mode.on', BatchModeFor(True, True, 2, ''));
  Check('batch.mode.cap.off', not BatchModeFor(False, True, 2, ''));
  Check('batch.mode.scoped.off', not BatchModeFor(True, False, 2, ''));
  Check('batch.mode.one.unit.off', not BatchModeFor(True, True, 1, '') and not BatchModeFor(True, True, 0, ''));
  Check('batch.mode.env.off', not BatchModeFor(True, True, 2, 'off') and not BatchModeFor(True, True, 2, 'OFF'));
  Check('batch.mode.env.other.on', BatchModeFor(True, True, 2, 'on') and BatchModeFor(True, True, 2, 'batch'));

  // --- BatchChunks ---
  LUnits:= ['a', 'b', 'c', 'd'];
  LChunks:= BatchChunks(LUnits, 2);
  Check('batch.chunks.exact', (Length(LChunks) = 2) and (Length(LChunks[0]) = 2) and (LChunks[0][0] = 'a')
    and (LChunks[1][1] = 'd'), IntToStr(Length(LChunks)));
  LChunks:= BatchChunks(['a', 'b', 'c'], 2);
  Check('batch.chunks.rest', (Length(LChunks) = 2) and (Length(LChunks[0]) = 2) and (Length(LChunks[1]) = 1)
    and (LChunks[1][0] = 'c'), IntToStr(Length(LChunks)));
  LUnitsOne:= nil;
  Check('batch.chunks.empty', Length(BatchChunks(LUnitsOne, EXPECTED_BATCH_MAX)) = 0);
  LChunks:= BatchChunks(LUnits, NO_CHUNK_LIMIT);
  Check('batch.chunks.max.zero', (Length(LChunks) = 1) and (Length(LChunks[0]) = CHUNK_SAMPLE_UNITS), IntToStr(Length(LChunks)));
  Check('batch.chunks.default.is.eight', BATCH_MAX_UNITS = EXPECTED_BATCH_MAX);

  // --- BatchTimeoutMs ---
  Check('batch.timeout.one', (BatchTimeoutMs(TIMEOUT_BASE_MS, 1) = TIMEOUT_BASE_MS)
    and (BatchTimeoutMs(TIMEOUT_BASE_MS, 0) = TIMEOUT_BASE_MS));
  Check('batch.timeout.eight', BatchTimeoutMs(TIMEOUT_BASE_MS, EXPECTED_BATCH_MAX)
    = TIMEOUT_BASE_MS + TIMEOUT_EXTRA_UNITS * TIMEOUT_EXTRA_MS, IntToStr(BatchTimeoutMs(TIMEOUT_BASE_MS, EXPECTED_BATCH_MAX)));
end;

procedure TestBatchEngineArgs;
begin
  // --- BatchApplyArgs (ConvRules.Engine) ---
  Check('engine.batch.args.two.units', BatchApplyArgs([ARGS_UNIT_1, ARGS_UNIT_2], ARGS_RULES, ' --db "D1" --db "D2"', '')
    = 'convert-apply --unit "' + ARGS_UNIT_1 + '" --unit "' + ARGS_UNIT_2 + '" --rules "' + ARGS_RULES
      + '" --db "D1" --db "D2" --apply --no-backup --format json',
    BatchApplyArgs([ARGS_UNIT_1, ARGS_UNIT_2], ARGS_RULES, ' --db "D1" --db "D2"', ''));
  Check('engine.batch.args.castlib', BatchApplyArgs(['U1.pas', 'U2.pas'], 'R.rules', ' --db "D"', ' --castlib "C.castlib"')
    = 'convert-apply --unit "U1.pas" --unit "U2.pas" --rules "R.rules" --db "D" --castlib "C.castlib" --apply --no-backup --format json',
    BatchApplyArgs(['U1.pas', 'U2.pas'], 'R.rules', ' --db "D"', ' --castlib "C.castlib"'));
  Check('engine.batch.args.no.only', (Pos('--only', BatchApplyArgs(['U1.pas', 'U2.pas'], 'R.rules', '', '')) = 0)
    and (Pos('--apply --no-backup', BatchApplyArgs(['U1.pas', 'U2.pas'], 'R.rules', '', '')) > 0));
  Check('engine.batch.capability.name', CAPABILITY_BATCH_UNITS = 'batch_units');

  // --- BatchUntrustedNote ---
  Check('batch.untrusted.note', BatchUntrustedNote('units[] short') = 'batch apply not trusted: units[] short',
    BatchUntrustedNote('units[] short'));
end;

procedure TestBatchFixtureEntries;
var
  LBatch: TApplyBatch;
begin
  // --- per-entry classification the batch loop relies on (real captures) ---
  LBatch:= ParseApplyBatchJson(Apply1270Fixture('batch-readonly-1330.json'), APPLY_FEATURES_ALL);
  Check('f1330.readonly.failed.entry', (Length(LBatch.Units) = FIXTURE_UNITS_THREE) and not LBatch.Units[1].Ok and not LBatch.Units[1].Refused
    and (Pos('cannot write', LBatch.Units[1].Error) > 0));
  Check('f1330.readonly.batch.exit2.counts', (LBatch.ExitCode = 2) and (LBatch.FailedCount = 1) and (LBatch.OkCount = 2)
    and not BatchContractBroken(LBatch));
  Check('f1330.inherited.retyped.in.batch', (Length(LBatch.Units) = FIXTURE_UNITS_THREE) and (Length(LBatch.Units[2].InheritedLeft) > 0)
    and IsRetypedInstance(LBatch.Units[2].InheritedLeft[0]));
  LBatch:= ParseApplyBatchJson(Apply1270Fixture('batch-gap-1330.json'), APPLY_FEATURES_ALL);
  Check('f1330.gap.both.refused', (Length(LBatch.Units) = 2) and LBatch.Units[0].Refused and LBatch.Units[1].Refused
    and (LBatch.RefusedCount = 2) and not BatchContractBroken(LBatch));
  LBatch:= ParseApplyBatchJson(Apply1270Fixture('batch-only-1330.json'), APPLY_FEATURES_ALL);
  Check('f1330.only.second.failed', (Length(LBatch.Units) = 2) and not LBatch.Units[1].Ok and not LBatch.Units[1].Refused
    and (Length(LBatch.Units[1].OnlyUnmatched) = 1) and (LBatch.Units[1].OnlyUnmatched[0] = 'Label1'));
  // Engine gap G2 (plan 2026-10-23 section 5), pinned as MEASURED on the pre-25cd99de engine:
  // a unit that is in no --db is NOT refused in a batch -- ok, zero edits, counted in ok_count.
  // The editor's Preflight refuses an unindexed unit before the run, so no loop code depends on
  // this; engine 25cd99de refuses it instead (TestBatchRunner batch.unindexed.refused.25cd99de).
  LBatch:= ParseApplyBatchJson(Apply1270Fixture('batch-unindexed-1330.json'), APPLY_FEATURES_ALL);
  Check('f1330.unindexed.ok.no.edits', (Length(LBatch.Units) = FIXTURE_UNITS_THREE) and LBatch.Units[1].Ok and (LBatch.Units[1].EditsCount = 0)
    and (LBatch.OkCount = FIXTURE_UNITS_THREE));
end;

{ B4 batch mode, pure decisions (ConvRules.ConvertBatch) and the per-unit "unit" key of
  apply-batch/1. REAL captures from the 1.33.0 pin, fixtures\apply1270\batch-*-1330.json:
  apply (FixUnit + Second written), readonly (Second.dfm read-only, DescUnit inherits
  FixForm), only (--only Label1 over 2 units), gap (index-gap refusal), unindexed (Loose.pas
  is in no --db). }
procedure TestConvertBatch;
var
  LBatch: TApplyBatch;
  LSkip : TApplyRow;
begin
  LBatch:= ParseApplyBatchJson(Apply1270Fixture('batch-apply-1330.json'), APPLY_FEATURES_ALL);
  LSkip:= ParseApplyJson(Apply1270Fixture('apply-skip-1315.json'), APPLY_FEATURES_ALL);
  Check('f1330.unit.path', (Length(LBatch.Units) = 2) and (LBatch.Units[0].UnitPath = FIX_UNIT_A)
    and (LBatch.Units[1].UnitPath = FIX_UNIT_B));
  // apply-skip-1315.json is a bare apply/1 that DOES carry the key; absence / a wrong type read ''.
  Check('f1330.unit.path.single.apply', LSkip.UnitPath <> '', LSkip.UnitPath);
  Check('f1330.unit.path.absent', (ParseApplyJson('{"schema":"apply/1","ok":true}', APPLY_FEATURES_ALL).UnitPath = '')
    and (ParseApplyJson('{"schema":"apply/1","ok":true,"unit":5}', APPLY_FEATURES_ALL).UnitPath = ''));

  TestBatchDecisions(LBatch);
  TestBatchEngineArgs;
  TestBatchFixtureEntries;

  // --- BatchOfSingle: a one-unit chunk is answered with a bare apply/1 ---
  LBatch:= BatchOfSingle('{"schema":"apply/1","unit":"C:\\fix\\A.pas","ok":true}', 0, APPLY_FEATURES_ALL);
  Check('batch.single.wrap.ok', AllOf([LBatch.Valid, LBatch.Ok, LBatch.UnitsCount = 1, LBatch.OkCount = 1, LBatch.ExitCode = 0,
    BatchUnitsMatch(LBatch, ['C:\fix\A.pas']), not BatchContractBroken(LBatch)]));  // dl:ok hardcoded-absolute-path@f3c1 -- REVIEWED 2026-10-23 text only: compared with the answer's unit key, no file is touched
  LBatch:= BatchOfSingle('{"schema":"apply/1","unit":"C:\\fix\\A.pas","ok":true}', 2, APPLY_FEATURES_ALL);
  Check('batch.single.wrap.exit.broken', LBatch.Valid and BatchContractBroken(LBatch));
  LBatch:= BatchOfSingle('{"schema":"apply/1","unit":"C:\\fix\\A.pas","ok":false,"refused":true,"reason":"no"}', 1, APPLY_FEATURES_ALL);
  Check('batch.single.wrap.refused', LBatch.Valid and (LBatch.RefusedCount = 1) and (LBatch.FailedCount = 0) and not BatchContractBroken(LBatch));
  LBatch:= BatchOfSingle('{"schema":"apply/1","unit":"C:\\fix\\A.pas","ok":false,"error":"boom"}', 2, APPLY_FEATURES_ALL);
  Check('batch.single.wrap.failed', LBatch.Valid and (LBatch.FailedCount = 1) and not BatchContractBroken(LBatch));
  Check('batch.single.wrap.unparsed', not BatchOfSingle('engine died', 1, APPLY_FEATURES_ALL).Valid);
  Check('batch.single.wrap.no.unit.key', not BatchOfSingle('{"schema":"apply/1","ok":true}', 0, APPLY_FEATURES_ALL).Valid);
  Check('batch.single.passes.batch.doc', BatchOfSingle(Apply1270Fixture('batch-apply-1330.json'), 0, APPLY_FEATURES_ALL).UnitsCount = 2);
end;

{ Engine 1.31.5 apply/1 keys the editor used to drop (B1, B3, B6, B7, B8). REAL captures,
  fixtures\apply1270\*-1315.json: apply-batch (2 units, --only Label1,Label9,Nope), apply-skip
  (descendants + three unlinked), apply-desc (inherited skipped), apply-gap (index-gap refusal). }
procedure TestApply1315Fields;
var
  LBatch: TApplyBatch;
  LRow  : TApplyRow;
  LOff  : TApplyRow;
  LConv : TConvertRow;
  LLines: string;
begin
  // --- B-batch: apply-batch/1 ---
  LBatch:= ParseApplyBatchJson(Apply1270Fixture('apply-batch-1315.json'), APPLY_FEATURES_ALL);
  Check('f1315.batch.header', LBatch.Valid and LBatch.Ok and (LBatch.ExitCode = 0) and (LBatch.UnitsCount = 2) and (LBatch.OkCount = 2)
    and (LBatch.RefusedCount = 0) and (LBatch.FailedCount = 0) and (LBatch.ClassesBuilt = 2) and (Length(LBatch.Units) = 2), BatchSummaryText(LBatch));
  Check('f1315.batch.summary', BatchSummaryText(LBatch) = 'batch: 2 unit(s) -- 2 ok, 0 refused, 0 failed; 2 class(es) built; exit 0', BatchSummaryText(LBatch));
  Check('f1315.batch.consistent', not BatchContractBroken(LBatch));
  Check('f1315.batch.single.doc.invalid', not ParseApplyBatchJson(Apply1270Fixture('apply-skip-1315.json'), APPLY_FEATURES_ALL).Valid);
  Check('f1315.batch.garbage.no.raise', not ParseApplyBatchJson('[1,2', APPLY_FEATURES_ALL).Valid and (BatchSummaryText(ParseApplyBatchJson('', APPLY_FEATURES_ALL)) = ''));
  Check('f1315.batch.bad.shapes.no.raise', ParseApplyBatchJson('{"schema":"apply-batch/1","ok":"yes","exit_code":"0","units":[1,"x",null,{"ok":true}]}', APPLY_FEATURES_ALL).Valid
    and (Length(ParseApplyBatchJson('{"schema":"apply-batch/1","units":[1,"x",null,{"ok":true}]}', APPLY_FEATURES_ALL).Units) = 1));
  // The exit contract over the counts: exit 0 with a failed unit, or exit 1 with none refused/failed.
  LBatch.FailedCount:= 1;
  Check('f1315.batch.exit0.with.failed.is.broken', BatchContractBroken(LBatch));
  LBatch.FailedCount:= 0;
  LBatch.ExitCode:= 1;
  Check('f1315.batch.exit1.all.ok.is.broken', BatchContractBroken(LBatch));
  LBatch.RefusedCount:= 1;
  Check('f1315.batch.exit1.with.refused.is.consistent', not BatchContractBroken(LBatch));

  // --- B1: only_matched / only_unmatched ---
  LBatch:= ParseApplyBatchJson(Apply1270Fixture('apply-batch-1315.json'), APPLY_FEATURES_ALL);
  LRow:= LBatch.Units[0];
  Check('f1315.only.read', (string.Join(',', LRow.OnlyMatched) = 'Label1') and (string.Join(',', LRow.OnlyUnmatched) = 'Label9,Nope'),
    string.Join(',', LRow.OnlyMatched) + ' / ' + string.Join(',', LRow.OnlyUnmatched));
  Check('f1315.only.text', ScopedMatchText(LRow) = 'converted 1 of 3 --only name(s); not found: Label9, Nope', ScopedMatchText(LRow));
  Check('f1315.only.text.second.unit', ScopedMatchText(LBatch.Units[1]) = 'converted 1 of 3 --only name(s); not found: Label1, Nope', ScopedMatchText(LBatch.Units[1]));
  Check('f1315.only.text.all.matched', ScopedMatchText(ParseApplyJson(Apply1270Fixture('apply-skip-1315.json'), APPLY_FEATURES_ALL)) = 'converted 1 of 1 --only name(s)');
  Check('f1315.only.text.unscoped.empty', ScopedMatchText(ParseApplyJson(Apply1270Fixture('apply-desc-1315.json'), APPLY_FEATURES_ALL)) = '');

  // --- B6: descendants[] on the ancestor's row, gated on descendant_warnings ---
  Check('f1315.desc.read', (Length(LRow.Descendants) = 1) and (LRow.Descendants[0].UnitName = 'DescUnit') and (LRow.Descendants[0].Name = 'Label1')
    and (LRow.Descendants[0].TypeName = 'TLabel') and (LRow.Descendants[0].Line = 4) and (LRow.Descendants[0].Reason = 'both'));
  Check('f1315.desc.note', DescendantNote(LRow) = '; 1 descendant instance(s) still on the old type: DescUnit.Label1', DescendantNote(LRow));
  Check('f1315.desc.in.row.note', Pos('DescUnit.Label1', ConvertedRowNote(LRow, True, True)) > 0, ConvertedRowNote(LRow, True, True));
  LOff:= ParseApplyJson(Apply1270Fixture('apply-skip-1315.json'), APPLY_FEATURES_ALL - [afDescendants]);
  Check('f1315.desc.gated.off', (Length(LOff.Descendants) = 0) and (DescendantNote(LOff) = ''));
  // Counted once: the descendant warnings[] line is the note's, not the manual remainder's.
  LOff:= ParseApplyJson(Apply1270Fixture('apply-skip-1315.json'), APPLY_FEATURES_ALL);
  Check('f1315.desc.not.in.remainder', string.Join('|', LOff.Remainder).Contains('descendant') = False, string.Join('|', LOff.Remainder));
  LOff:= ParseApplyJson(Apply1270Fixture('apply-skip-1315.json'), APPLY_FEATURES_ALL - [afDescendants]);
  Check('f1315.desc.gated.off.stays.in.remainder', string.Join('|', LOff.Remainder).Contains('descendant DescUnit'), string.Join('|', LOff.Remainder));

  // --- B7: unlinked[] (dropped properties), only_included[] ---
  LRow:= ParseApplyJson(Apply1270Fixture('apply-skip-1315.json'), APPLY_FEATURES_ALL);
  Check('f1315.unlinked.read', (Length(LRow.Unlinked) = 3) and (LRow.Unlinked[0].FromType = 'TLabel') and (LRow.Unlinked[0].Path = 'Hint')
    and (LRow.Unlinked[0].Sites = 1) and (LRow.Unlinked[0].Instances = 1), IntToStr(Length(LRow.Unlinked)));
  Check('f1315.unlinked.note', UnlinkedNote(LRow) = '; 3 dropped source property(ies), no #link: TLabel.Hint, TLabel.Left, TLabel.Top', UnlinkedNote(LRow));
  Check('f1315.unlinked.not.in.remainder', string.Join('|', LRow.Remainder).Contains('no #link') = False, string.Join('|', LRow.Remainder));
  Check('f1315.unlinked.remainder.keeps.reemit', Length(LRow.Remainder) = 3, string.Join('|', LRow.Remainder)); // the three 'dropped X' reemit notes
  LRow:= ParseApplyJson('{"schema":"apply/1","ok":true,"only_included":[{"name":"Child","parent":"Panel1"},7,{"name":5}],"unlinked":[3,{"path":"P","sites":"x"}],"descendants":"no"}', APPLY_FEATURES_ALL);
  Check('f1315.included.read', (Length(LRow.OnlyIncluded) = 2) and (LRow.OnlyIncluded[0].Name = 'Child') and (LRow.OnlyIncluded[0].Parent = 'Panel1') and (LRow.OnlyIncluded[1].Name = ''));
  Check('f1315.included.note', OnlyIncludedNote(LRow) = '; also converted, nested: Child in Panel1,  in ', OnlyIncludedNote(LRow));
  Check('f1315.bad.shapes.no.raise', (Length(LRow.Unlinked) = 1) and (LRow.Unlinked[0].Sites = 0) and (Length(LRow.Descendants) = 0) and (Length(LRow.OnlyMatched) = 0));
  Check('f1315.included.empty', (OnlyIncludedNote(ParseApplyJson(Apply1270Fixture('apply-skip-1315.json'), APPLY_FEATURES_ALL)) = ''));

  // --- run report lines ---
  LConv:= Default(TConvertRow);
  LConv.Book  := 'Fix.rules';
  LConv.UnitPas:= 'FixUnit.pas';
  LConv.Status:= csConverted;
  LConv.Apply := ParseApplyJson(Apply1270Fixture('apply-skip-1315.json'), APPLY_FEATURES_ALL);
  LLines:= string.Join(sLineBreak, ApplyItemReportLines(LConv));
  Check('f1315.report.unlinked', (Pos(#9 + 'dropped property' + #9, LLines) > 0) and (Pos('TLabel.Hint: no #link; dropped on 1 instance(s), 1 site(s)', LLines) > 0), LLines);
  Check('f1315.report.descendant', Pos(#9 + 'descendant left' + #9, LLines) > 0, LLines);
  LConv.Apply := ParseApplyBatchJson(Apply1270Fixture('apply-batch-1315.json'), APPLY_FEATURES_ALL).Units[0];
  LLines:= string.Join(sLineBreak, ApplyItemReportLines(LConv));
  Check('f1315.report.only.unmatched', (Pos(#9 + 'only unmatched' + #9, LLines) > 0) and (Pos('Nope', LLines) > 0), LLines);
  LConv.Status:= csRolledBack;
  Check('f1315.report.rolled.back.none', Length(ApplyItemReportLines(LConv)) = 0);

  // --- B3: index-gap refusal ---
  LRow:= ParseApplyJson(Apply1270Fixture('apply-gap-1315.json'), APPLY_FEATURES_ALL);
  Check('f1315.gap.refused', LRow.Refused and (not LRow.Ok) and (Pos('index gap', LRow.Error) > 0), LRow.Error);
  Check('f1315.gap.hint', IndexGapHint(LRow.Error) = ' -- not a book fault: reindex the project (or report the gap), then convert again', IndexGapHint(LRow.Error));
  Check('f1315.gap.hint.other.reason.none', IndexGapHint('#unuse X would leave 1 unconverted instance(s) of TTable -- unit not changed') = '');

  // --- B8: the exit contract ---
  LRow:= ParseApplyJson(Apply1270Fixture('apply-desc-1315.json'), APPLY_FEATURES_ALL);
  Check('f1315.exit.ok.exit0.fine', LRow.Ok and not ApplyExitBroken(LRow, 0));
  Check('f1315.exit.ok.exit2.broken', ApplyExitBroken(LRow, 2) and ApplyExitBroken(LRow, 1));
  Check('f1315.exit.not.ok.not.this.guard', not ApplyExitBroken(ParseApplyJson(Apply1270Fixture('apply-gap-1315.json'), APPLY_FEATURES_ALL), 1));
  Check('f1315.exit.note', ExitBrokenNote(2) = 'engine said ok but exited 2 -- against its all-or-nothing contract; restored from backup', ExitBrokenNote(2));

  // --- B10: inherited_code_unconverted (engine 1.26.7 on). DescUnit alone: the engine itself lists the code use of the
  // UNCONVERTED ancestor's field (inherited[] action skipped / ancestor_state unconverted), so the editor-side note is
  // redundant only when the engine reports BOTH inherited_retype and inherited_code_unconverted.
  LRow:= ParseApplyJson(Apply1270Fixture('apply-desc-1315.json'), APPLY_FEATURES_ALL);
  LConv:= Default(TConvertRow);
  LConv.UnitPas:= 'x\DescUnit.pas';
  LConv.Status := csConverted;
  LConv.Apply  := LRow;
  Check('f1315.codeunconv.engine.lists.it', (Length(LRow.InheritedLeft) = 1) and SameText(LRow.InheritedLeft[0].Action, 'skipped')
    and SameText(LRow.InheritedLeft[0].AncestorState, 'unconverted'));
  Check('f1315.codeunconv.note.not.due.with.both', not CodeUseNoteDue(LConv, [], True, True));
  Check('f1315.codeunconv.note.due.retype.only', CodeUseNoteDue(LConv, [], True, False));
  Check('f1315.codeunconv.note.due.neither', CodeUseNoteDue(LConv, [], False, False));
  Check('f1315.codeunconv.note.due.code.only', CodeUseNoteDue(LConv, [], False, True));
  Check('f1315.codeunconv.capability.name', CAPABILITY_INHERITED_CODE_UNCONVERTED = 'inherited_code_unconverted');
end;

{ Standing trap: every apply/1 read is type-checked and never raises. A wrong-typed
  top-level ok / edits_count / refused / reason / error, or a malformed rule_errors[] /
  string array, degrades to False / 0 / '' -- it must not cost the whole row. }
procedure TestApplyBadShapes;

  function Parse(const AJson: string; out ARow: TApplyRow): string;
  begin
    try
      ARow:= ParseApplyJson(AJson, APPLY_FEATURES_ALL);
      Result:= '';
    except
      on E: Exception do
      begin
        ARow:= Default(TApplyRow);
        Result:= E.ClassName + ': ' + E.Message;
      end;
    end; // try
  end;

var
  LRow: TApplyRow;
  LErr: string;
begin
  LErr:= Parse('{"schema":"apply/1","ok":"yes","edits_count":"3"}', LRow);
  Check('badshape.ok.string', (LErr = '') and not LRow.Ok and (LRow.EditsCount = 0) and (LRow.Error = 'convert-apply reported ok=false with no reason'), LErr + LRow.Error);
  LErr:= Parse('{"schema":"apply/1","ok":1,"edits_count":2.5}', LRow);
  Check('badshape.ok.number', (LErr = '') and not LRow.Ok and (LRow.EditsCount = 0), LErr);
  LErr:= Parse('{"schema":"apply/1","ok":null,"edits_count":null}', LRow);
  Check('badshape.ok.null', (LErr = '') and not LRow.Ok and (LRow.EditsCount = 0), LErr);
  LErr:= Parse('{"schema":"apply/1","ok":true,"edits_count":"4"}', LRow);
  Check('badshape.edits.string.ok.kept', (LErr = '') and LRow.Ok and (LRow.EditsCount = 0), LErr);
  LErr:= Parse('{"schema":"apply/1","ok":false,"refused":"true","reason":"r"}', LRow);
  Check('badshape.refused.string', (LErr = '') and not LRow.Refused and (LRow.Error = 'convert-apply reported ok=false with no reason'), LErr + LRow.Error);
  LErr:= Parse('{"schema":"apply/1","ok":false,"refused":true,"reason":5}', LRow);
  Check('badshape.reason.number', (LErr = '') and LRow.Refused and (LRow.Error = 'convert-apply refused the unit and gave no reason'), LErr + LRow.Error);
  LErr:= Parse('{"schema":"apply/1","ok":false,"refused":true,"reason":{"a":1}}', LRow);
  Check('badshape.reason.object', (LErr = '') and LRow.Refused and (LRow.Error = 'convert-apply refused the unit and gave no reason'), LErr + LRow.Error);
  LErr:= Parse('{"schema":"apply/1","ok":false,"error":7}', LRow);
  Check('badshape.error.number', (LErr = '') and (LRow.Error = 'convert-apply reported ok=false with no reason'), LErr + LRow.Error);
  LErr:= Parse('{"schema":"apply/1","ok":false,"error":"E","rule_errors":[{"line":"4","message":9}]}', LRow);
  Check('badshape.rule.error.fields', (LErr = '') and (LRow.RuleErrorCount = 1) and (LRow.Error = 'line 0: '), LErr + LRow.Error);
  LErr:= Parse('{"schema":"apply/1","ok":false,"error":"E","rule_errors":["x",{"line":3,"message":"m"}]}', LRow);
  Check('badshape.rule.error.not.object', (LErr = '') and (LRow.RuleErrorCount = 2) and (LRow.Error = 'E'), LErr + LRow.Error);
  LErr:= Parse('{"schema":"apply/1","ok":false,"error":"E","rule_errors":"x"}', LRow);
  Check('badshape.rule.errors.not.array', (LErr = '') and (LRow.RuleErrorCount = 0) and (LRow.Error = 'E'), LErr + LRow.Error);
  LErr:= Parse('{"schema":"apply/1","ok":true,"converted":"X","todos":[{"a":1},3,"t"],"warnings":7,"reemit_notes":[null]}', LRow);
  Check('badshape.string.arrays', (LErr = '') and LRow.Ok and (Length(LRow.Converted) = 0) and (string.Join('|', LRow.Remainder) = 't'),
    LErr + string.Join('|', LRow.Remainder));
end;

// The note of the first row. A function and not IfThen: IfThen computes both values, so LRows[0] of an empty list was read.
function FirstNote(const ARows: TArray<TConvertRow>): string;
begin
  Result:= if Length(ARows) > 0 then ARows[0].Note else 'no rows';
end;

{ B1/B3/B8 through the runner (fake engine seams, no real engine). }
procedure TestRunner1315;
const
  ORIG = 'unit F; interface implementation end.';
var
  Dir  : string;
  LPas : string;
  LRows: TArray<TConvertRow>;
  Index: TIndexFn;
  Scope: TScopeFn;

  function Answer(const AJson: string; ACode: Integer): TApplyOnlyFn;
  begin
    Result:= function(const AUnitPas, ARulesFile: string; const AOnly: TArray<string>; out AJson2: string): Integer
      begin
        TFile.WriteAllText(AUnitPas, 'CONVERTED', TEncoding.ASCII);
        AJson2:= AJson;
        Result:= ACode;
      end;
  end;

  function AnswerPlain(const AJson: string; ACode: Integer): TApplyFn;
  begin
    Result:= function(const AUnitPas, ARulesFile: string; out AJson2: string): Integer
      begin
        TFile.WriteAllText(AUnitPas, 'CONVERTED', TEncoding.ASCII);
        AJson2:= AJson;
        Result:= ACode;
      end;
  end;

  procedure WriteUnit;
  begin
    TFile.WriteAllText(LPas, ORIG, TEncoding.ASCII);
    TFile.WriteAllText(ChangeFileExt(LPas, '.dfm'), 'object F: TF' + sLineBreak + 'end' + sLineBreak, TEncoding.ASCII);
  end;

begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'conv1315-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    LPas:= TPath.Combine(Dir, 'F.pas');
    Index:= function(out AOutput: string): Integer
      begin
        AOutput:= '';
        Result:= 0;
      end;
    Scope:= function(const AUnitPas, ABook: string; out ANames: TArray<string>): Boolean
      begin
        ANames:= ['Label1'];
        Result:= True;
      end;
    // B8: ok=true under exit 2 -- restored, whatever the text says.
    WriteUnit;
    LRows:= RunConversionUnits([LPas], ['A.rules'], AnswerPlain('{"schema":"apply/1","ok":true,"error":"","rule_errors":[],"edits_count":1}', 2),
      Index, nil, nil);
    Check('runner1315.exit.broken.restored', (Length(LRows) = 1) and (LRows[0].Status = csFailedRestored) and (TFile.ReadAllText(LPas) = ORIG)
      and (Pos('exited 2', LRows[0].Note) > 0), FirstNote(LRows));
    // B8: the old text-only case (ok=true, exit 0, only the refusal line says so) is still handled.
    WriteUnit;
    LRows:= RunConversionUnits([LPas], ['A.rules'], AnswerPlain(HALF_OK_JSON + sLineBreak + HALF_DFM_LINE, 0), Index, nil, nil);
    Check('runner1315.text.only.legacy.restored', (Length(LRows) = 1) and (LRows[0].Status = csFailedRestored) and (TFile.ReadAllText(LPas) = ORIG)
      and (Pos('half-converted', LRows[0].Note) > 0), FirstNote(LRows));
    // B3: the index-gap refusal names the index.
    WriteUnit;
    LRows:= RunConversionUnits([LPas], ['A.rules'], AnswerPlain(Apply1270Fixture('apply-gap-1315.json'), 1), Index, nil, nil);
    Check('runner1315.gap.refused.note', (Length(LRows) = 1) and (LRows[0].Status = csRefused) and (Pos('not a book fault: reindex', LRows[0].Note) > 0),
      FirstNote(LRows));
    // B1: a scoped row says what the engine matched.
    WriteUnit;
    LRows:= RunConversionUnits([LPas], ['A.rules'], Answer(Apply1270Fixture('apply-skip-1315.json'), 0), Index, Scope, nil, nil);
    Check('runner1315.scoped.match.note', (Length(LRows) = 1) and (LRows[0].Status = csConverted) and (Pos('converted 1 of 1 --only name(s); ', LRows[0].Note) = 1)
      and (Pos('--only 1 instance(s)', LRows[0].Note) = 0), FirstNote(LRows));
    // B1: an engine that sends neither array keeps the asked-for note.
    WriteUnit;
    LRows:= RunConversionUnits([LPas], ['A.rules'], Answer('{"schema":"apply/1","ok":true,"error":"","rule_errors":[],"edits_count":1}', 0), Index, Scope, nil, nil);
    Check('runner1315.scoped.asked.fallback', (Length(LRows) = 1) and (Pos('--only 1 instance(s): Label1; ', LRows[0].Note) = 1), FirstNote(LRows));
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end;
procedure TestApply1270Items;
const
  VALUE_CASTS = 3;
  CAST_LINE   = 25;
  CAST_RULE   = 4;
  STRIP_RULE  = 300;
  DFM_LINE    = 10;
  CHECK_LINE  = 253;
  PAS_CAST    = 2; // the third value cast: the .pas literal
var
  Cast  : TApplyRow;
  Strip : TApplyRow;
  Where : Boolean;
  What  : Boolean;
begin
  Check('apply1270.features.of', ApplyFeaturesOf(['uses_reconcile', 'PAS_USES', 'glyph_stitch']) = [afUsesReconcile, afPasUses]);
  Check('apply1270.features.of.all', ApplyFeaturesOf(['cast_site_refusal', 'value_cast_strip_db', 'uses_reconcile', 'pas_uses'])
    = [afCastSiteRefusal, afValueStripDb, afUsesReconcile, afPasUses]);

  Cast:= ParseApplyJson(Apply1270Fixture('apply-cast-site-1270.json'), APPLY_FEATURES_ALL);
  Check('apply1270.cast.site.parsed', Cast.Ok and (Length(Cast.CastSites) = 1), IntToStr(Length(Cast.CastSites)));
  if Length(Cast.CastSites) = 1 then
  begin
    Where:= (Cast.CastSites[0].FileName = 'Unit1.pas') and (Cast.CastSites[0].Line = CAST_LINE) and (Cast.CastSites[0].RuleLine = CAST_RULE);
    What := (Cast.CastSites[0].Instance = 'BitBtn1') and (Cast.CastSites[0].Path = 'Glyph') and (Cast.CastSites[0].Value = 'AssignGraphic');
    Check('apply1270.cast.site.fields', Where and What and (Cast.CastSites[0].Kind = 'cast-not-applied'),
      Cast.CastSites[0].FileName + ':' + IntToStr(Cast.CastSites[0].Line) + ' rule ' + IntToStr(Cast.CastSites[0].RuleLine));
  end;
  Check('apply1270.cast.site.note', CastSiteNote(Cast) = '; 1 cast site(s) to convert by hand', CastSiteNote(Cast));
  Strip:= ParseApplyJson(Apply1270Fixture('apply-stripdb-1270.json'), APPLY_FEATURES_ALL);
  Check('apply1270.value.cast.parsed', Strip.Ok and (Length(Strip.ValueCasts) = VALUE_CASTS), IntToStr(Length(Strip.ValueCasts)));
  if Length(Strip.ValueCasts) = VALUE_CASTS then
  begin
    What := (Strip.ValueCasts[0].OldValue = '''ToolAdj.DB''') and (Strip.ValueCasts[0].Value = '''ToolAdj''');
    Where:= (Strip.ValueCasts[0].Line = DFM_LINE) and (Strip.ValueCasts[0].RuleLine = STRIP_RULE) and (Strip.ValueCasts[0].FileName = 'dmToolStats.dfm');
    Check('apply1270.value.cast.fields', What and Where, Strip.ValueCasts[0].OldValue + ' -> ' + Strip.ValueCasts[0].Value);
    Check('apply1270.value.cast.pas', (Strip.ValueCasts[PAS_CAST].FileName = 'dmToolStats.pas') and (Strip.ValueCasts[PAS_CAST].OldValue = '''ToolFldr.db'''));
  end;
  Check('apply1270.value.check.parsed', Length(Strip.ValueChecks) = 1, IntToStr(Length(Strip.ValueChecks)));
  if Length(Strip.ValueChecks) = 1 then
  begin
    Where:= (Strip.ValueChecks[0].Line = CHECK_LINE) and (Strip.ValueChecks[0].Instance = 'tblToolStats');
    Check('apply1270.value.check.fields', Where and (Strip.ValueChecks[0].OldValue = '') and (Pos('non-literal assignment', Strip.ValueChecks[0].Text) > 0));
  end;
  Check('apply1270.value.note', ValueCastNote(Strip) = '; StripDB: 3 value(s) changed, 1 to check by hand', ValueCastNote(Strip));
  Check('apply1270.value.no.cast.site', (Length(Strip.CastSites) = 0) and (CastSiteNote(Strip) = ''));
end;

procedure TestApply1270Uses;
var
  Cast : TApplyRow;
  Uses1: TApplyRow;
  Where: Boolean;
begin
  Cast:= ParseApplyJson(Apply1270Fixture('apply-cast-site-1270.json'), APPLY_FEATURES_ALL);
  // Engine 1.28.1 (940193b2 / 4785f028): '#convert trailing units emit uses add rows' -- the capture now has the cxButtons add row first, then the kept row.
  Check('apply1270.cast.uses.kept', (Length(Cast.UsesRows) = 2) and (Cast.UsesRows[1].Action = 'kept') and (Cast.UsesRows[1].UnitName = 'Vcl.Buttons'));
  Check('apply1270.cast.uses.add.convert', (Length(Cast.UsesRows) = 2) and (Cast.UsesRows[0].Action = 'add') and (Cast.UsesRows[0].UnitName = 'cxButtons') and (Cast.UsesRows[0].Section = 'interface'));
  if Length(Cast.UsesRows) = 2 then
    Check('apply1270.cast.uses.needed.by', (string.Join(',', Cast.UsesRows[1].NeededBy) = 'SpeedButton1: TSpeedButton') and (Length(Cast.UsesRows[1].Dangling) = 0),
      string.Join(',', Cast.UsesRows[1].NeededBy));
  // Engine 1.28.1 (940193b2 / 4785f028): the #convert add row counts: +1 -0.
  Check('apply1270.cast.uses.note.add.only', UsesNote(Cast) = '; uses: +1 -0 moved 0', UsesNote(Cast));
  Check('apply1270.cast.reindex', Cast.UsesReindex = 'done', Cast.UsesReindex);

  Uses1:= ParseApplyJson(Apply1270Fixture('apply-uses-1270.json'), APPLY_FEATURES_ALL);
  // Engine 1.28.1 (940193b2 / 4785f028): '#convert trailing units emit uses add rows' -- remove, add cxButtons (#convert), add Vcl.ExtCtrls (#use).
  Check('apply1270.uses.rows.parsed', (Length(Uses1.UsesRows) = 3) and (Uses1.UsesRows[0].Action = 'remove') and (Uses1.UsesRows[1].Action = 'add')
    and (Uses1.UsesRows[1].UnitName = 'cxButtons') and (Uses1.UsesRows[2].Action = 'add'),
    IntToStr(Length(Uses1.UsesRows)));
  if Length(Uses1.UsesRows) = 3 then
  begin
    Where:= (Uses1.UsesRows[2].UnitName = 'Vcl.ExtCtrls') and (Uses1.UsesRows[2].Section = 'implementation') and (Uses1.UsesRows[0].Source = 'rule');
    Check('apply1270.uses.rows.fields', Where);
    Check('apply1270.uses.dangling', (string.Join(',', Uses1.UsesRows[0].Dangling) = 'TBitBtnKind,bkOK') and (Length(Uses1.UsesRows[0].NeededBy) = 0),
      string.Join(',', Uses1.UsesRows[0].Dangling));
  end;
  Check('apply1270.uses.note', UsesNote(Uses1) = '; uses: +2 -1 moved 0', UsesNote(Uses1));
end;

procedure TestApply1270Notes;
const
  CAST_RULE  = 4;
  DFM_LINE   = 10;
  SAMPLE_ROWS = 3;
  NOTE_ORDER = '2 edit(s), 0 remaining for manual work; 1 inherited instance(s) left: ancestor Anc converted -- this instance was not retyped'
    + '; StripDB: 3 value(s) changed, 1 to check by hand; 1 cast site(s) to convert by hand; uses: +2 -1 moved 0'
    + '; glyphs: 2 stitched, 1 slot(s) dropped by rule, 1 TODO(s)';
var
  Strip : TApplyRow;
  Bad   : TApplyRow;
  Gated : TApplyRow;
  Comb  : TApplyRow;
  Old   : TApplyRow;
  Raised: string;
  Empty : Boolean;
  Kept  : Boolean;
begin
  Strip:= ParseApplyJson(Apply1270Fixture('apply-stripdb-1270.json'), APPLY_FEATURES_ALL);
  // Every part, in the runner's order: C8, then StripDB, cast sites, uses, then C10's glyph suffix.
  Comb:= Default(TApplyRow);
  Comb.Ok        := True;
  Comb.EditsCount:= 2;
  Comb.InheritedLeft:= ParseApplyJson(InheritedFixture('apply-desc-1220-n1.json'), APPLY_FEATURES_ALL).InheritedLeft;
  Comb.ValueCasts := Strip.ValueCasts;
  Comb.ValueChecks:= Strip.ValueChecks;
  Comb.CastSites  := ParseApplyJson(Apply1270Fixture('apply-cast-site-1270.json'), APPLY_FEATURES_ALL).CastSites;
  Comb.UsesRows   := ParseApplyJson(Apply1270Fixture('apply-uses-1270.json'), APPLY_FEATURES_ALL).UsesRows;
  Comb.Glyphs     := ParseApplyJson(TFile.ReadAllText(TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), 'fixtures\glyph\apply-glyphs-sample.json'))), APPLY_FEATURES_ALL).Glyphs;
  Check('apply1270.note.order', ConvertedRowNote(Comb, True, True) + GlyphNoteSuffix(Comb.Glyphs) = NOTE_ORDER, ConvertedRowNote(Comb, True, True) + GlyphNoteSuffix(Comb.Glyphs));

  // Hand-written malformed entries: kept with what is known; nothing raises.
  Raised:= '';
  try
    Bad:= ParseApplyJson(Apply1270Fixture('apply-missing-fields-sample.json'), APPLY_FEATURES_ALL);
  except
    on E: Exception do
      Raised:= E.ClassName + ': ' + E.Message;
  end;
  Check('apply1270.missing.fields.no.raise', Raised = '', Raised);
  Check('apply1270.missing.fields.cast.kept', Length(Bad.CastSites) = 1);
  if Length(Bad.CastSites) = 1 then
    Check('apply1270.missing.fields.cast.known', (Bad.CastSites[0].Line = 0) and (Bad.CastSites[0].FileName = '') and (Bad.CastSites[0].Instance = 'Btn1')
      and (Bad.CastSites[0].RuleLine = CAST_RULE));
  Check('apply1270.missing.fields.value.kept', (Length(Bad.ValueCasts) = 1) and (Length(Bad.ValueChecks) = 1));
  if (Length(Bad.ValueCasts) = 1) and (Length(Bad.ValueChecks) = 1) then
    Check('apply1270.missing.fields.value.known', (Bad.ValueCasts[0].OldValue = '') and (Bad.ValueCasts[0].RuleLine = 0) and (Bad.ValueCasts[0].Line = DFM_LINE)
      and (Bad.ValueChecks[0].Line = 0));
  Check('apply1270.missing.fields.uses', Length(Bad.UsesRows) = SAMPLE_ROWS, IntToStr(Length(Bad.UsesRows)));
  if Length(Bad.UsesRows) = SAMPLE_ROWS then
    Check('apply1270.missing.fields.uses.known', (string.Join(',', Bad.UsesRows[0].Dangling) = 'bkOK') and (Bad.UsesRows[1].Action = 'moved')
      and (Bad.UsesRows[SAMPLE_ROWS - 1].Action = '') and (Bad.UsesRows[SAMPLE_ROWS - 1].UnitName = ''));
  Check('apply1270.missing.fields.unresolved', (Length(Bad.UsesUnresolved) = 2)
    and (Bad.UsesUnresolved[0] = 'TFDQuery line 12: ambiguous (FireDAC.Comp.Client, Other.Client)') and (Bad.UsesUnresolved[1] = 'not-found'),
    string.Join(' | ', Bad.UsesUnresolved));
  Check('apply1270.missing.fields.reindex', Bad.UsesReindex = 'failed: index --project exited 3', Bad.UsesReindex);
  Check('apply1270.reindex.failed.note', UsesNote(Bad) = '; uses: +0 -1 moved 1 (reindex failed: index --project exited 3)', UsesNote(Bad));

  // An older engine: no feature, no new field, the old note byte-identical.
  Old:= ParseApplyJson(InheritedFixture('apply-desc-1262-retyped.json'), ApplyFeaturesOf([]));
  Empty:= (Length(Old.CastSites) + Length(Old.ValueCasts) + Length(Old.ValueChecks) + Length(Old.UsesRows) + Length(Old.UsesUnresolved) = 0) and (Old.UsesReindex = '');
  Check('apply1270.old.engine.unchanged', Empty and (ConvertedRowNote(Old, True, True) = '3 edit(s), 0 remaining for manual work; 1 inherited instance(s) retyped'),
    ConvertedRowNote(Old, True, True));
  Old:= ParseApplyJson(InheritedFixture('apply-desc-1220-n1.json'), APPLY_FEATURES_ALL);
  Check('apply1270.old.capture.all.features.empty', Length(Old.CastSites) + Length(Old.ValueCasts) + Length(Old.UsesRows) + Length(Old.UsesUnresolved) = 0);
  // A 1.27.0 document read without the features (the probe said no) keeps today's note.
  Gated:= ParseApplyJson(Apply1270Fixture('apply-stripdb-1270.json'), []);
  Empty:= (Length(Gated.ValueCasts) + Length(Gated.ValueChecks) + Length(Gated.UsesRows) = 0) and (Gated.UsesReindex = '');
  Kept := ConvertedRowNote(Gated, True, True) = Format('%d edit(s), %d remaining for manual work', [Gated.EditsCount, Length(Gated.Remainder)]);
  Check('apply1270.gated.no.feature', Empty and Kept, ConvertedRowNote(Gated, True, True));
  Gated:= ParseApplyJson(Apply1270Fixture('apply-stripdb-1270.json'), [afValueStripDb]);
  Check('apply1270.gated.per.feature', (Length(Gated.ValueCasts) = Length(Strip.ValueCasts)) and (Length(Gated.UsesRows) = 0));
end;

procedure TestApply1270Report;
const
  SAMPLE_REPORT = 8; // 1 cast + 1 value + 1 check + 3 uses rows + 2 unresolved
  STRIP_REPORT  = 5; // 3 value casts + 1 check + 1 uses row
  LINE_CHECK    = 3; // after the three value casts
  HEAD = 'B.rules'#9'dmToolStats.pas'#9;
var
  Row  : TConvertRow;
  Lines: TArray<string>;
  Cast : TApplyRow;
begin
  Row:= Default(TConvertRow);
  Row.Book   := 'B.rules';
  Row.UnitPas:= 'dmToolStats.pas';
  Row.Status := csConverted;
  Row.Apply  := ParseApplyJson(Apply1270Fixture('apply-stripdb-1270.json'), APPLY_FEATURES_ALL);
  Lines:= ApplyItemReportLines(Row);
  Check('apply1270.report.count', Length(Lines) = STRIP_REPORT, string.Join(' | ', Lines));
  if Length(Lines) = STRIP_REPORT then
  begin
    Check('apply1270.report.value', Lines[0] = HEAD + 'value cast'#9#9#9#9#9'dmToolStats.dfm:10 tblToolAdj.TableName: ''ToolAdj.DB'' -> ''ToolAdj''', Lines[0]);
    Check('apply1270.report.check', Lines[LINE_CHECK] = HEAD + 'value check'#9#9#9#9#9 + Row.Apply.ValueChecks[0].Text, Lines[LINE_CHECK]);
    Check('apply1270.report.uses', Lines[High(Lines)] = HEAD + 'uses remove'#9#9#9#9#9'Bde.DBTables (interface, source rule)', Lines[High(Lines)]);
  end;
  Cast:= ParseApplyJson(Apply1270Fixture('apply-cast-site-1270.json'), APPLY_FEATURES_ALL);
  Row.Apply:= Cast;
  Lines:= ApplyItemReportLines(Row);
  // Engine 1.28.1 (940193b2 / 4785f028): the cxButtons add row is a report line of its own (cast, add, kept, 5 dropped = 3 + 5).
  Check('apply1270.report.cast.count', (Length(Lines) = 3 + 5) and (Length(Cast.CastSites) = 1), string.Join(' | ', Lines));
  if (Length(Lines) = 3 + 5) and (Length(Cast.CastSites) = 1) then
    Check('apply1270.report.cast', (Lines[0] = HEAD + 'cast site'#9#9#9#9#9 + Cast.CastSites[0].Text)
      and (Lines[1] = HEAD + 'uses add'#9#9#9#9#9'cxButtons (interface, source rule)')
      and (Lines[2] = HEAD + 'uses kept'#9#9#9#9#9'Vcl.Buttons (interface, source rule); needed by: SpeedButton1: TSpeedButton'), string.Join(' | ', Lines));
  Row.Apply:= ParseApplyJson(Apply1270Fixture('apply-missing-fields-sample.json'), APPLY_FEATURES_ALL);
  Lines:= ApplyItemReportLines(Row);
  Check('apply1270.report.unresolved', (Length(Lines) = SAMPLE_REPORT) and (Lines[High(Lines)] = HEAD + 'uses unresolved'#9#9#9#9#9'not-found'),
    string.Join(' | ', Lines));
  Row.Status:= csRolledBack;
  Check('apply1270.report.rolled.back.none', Length(ApplyItemReportLines(Row)) = 0);
end;
{ Engine 1.28.0: convert-apply exits 6 for an unusable cast library -- a RUN-level
  configuration error, never a unit or book error. }
procedure TestRunnerExit6;
const
  ORIG    = 'unit U; interface implementation end.'#13#10;
  CHANGED = 'unit U; { converted } interface implementation end.'#13#10;
  OK_JSON = '{"schema":"apply/1","ok":true,"edits_count":1}';
  STOP_TEXT = 'Convert stopped: the cast library casts.castlib is unusable -- castlib bad.castlib: line 88: cast StripDB: unknown value transform "strip-dbx" (known: strip-db)';
var
  Dir  : string;
  U1   : string;
  U2   : string;
  Json6: string;
  Rows : TArray<TConvertRow>;
  Calls: TStringList;
  Index: TIndexFn;
begin
  Json6:= Apply1270Fixture('apply-exit6-castlib-1280.json');
  Dir:= TPath.Combine(TPath.GetTempPath, 'exit6-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  Calls:= TStringList.Create;
  try
    U1:= TPath.Combine(Dir, 'U1.pas');
    U2:= TPath.Combine(Dir, 'U2.pas');
    TFile.WriteAllText(U1, ORIG, TEncoding.ASCII);
    TFile.WriteAllText(TPath.ChangeExtension(U1, '.dfm'), 'object F: TF'#13#10'end'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(U2, ORIG, TEncoding.ASCII);
    Index:= function(out AOutput: string): Integer
      begin
        AOutput:= '';
        Result := 0;
      end;

    // Exit 6 on the very first apply: the run stops, nothing restored, no backup kept.
    Rows:= RunConversionUnits([U1, U2], ['A.rules', 'B.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        Calls.Add(ExtractFileName(AUnitPas) + ' ' + ARulesFile);
        AJson := Json6;
        Result:= ENGINE_EXIT_CONFIG;
      end, Index, nil, nil);
    Check('runner.exit6.castlib.config.error', (Length(Rows) = 1) and (Rows[0].Status = csConfigError) and (Calls.CommaText = '"U1.pas A.rules"'),
      Calls.CommaText + ' / ' + IntToStr(Length(Rows)));
    if Length(Rows) = 1 then
      Check('runner.exit6.note.engine.text', Pos('unknown value transform "strip-dbx"', Rows[0].Note) > 0, Rows[0].Note);
    Check('runner.exit6.no.backup', (Length(TDirectory.GetFiles(Dir, '*.BCK*')) = 0) and (TFile.ReadAllText(U1) = ORIG),
      string.Join(',', TDirectory.GetFiles(Dir, '*.BCK*')));
    Check('runner.exit6.stop.text', CastLibStopText(Rows, 'casts.castlib') = STOP_TEXT, CastLibStopText(Rows, 'casts.castlib'));
    Check('runner.exit6.stop.text.none', CastLibStopText(Rows, '') = StringReplace(STOP_TEXT, 'library casts.castlib', 'library (none)', []));
    Check('runner.exit6.not.reached', string.Join(',', NotReachedAfterStop(Rows, [U1, U2])) = U2, string.Join(',', NotReachedAfterStop(Rows, [U1, U2])));
    Check('runner.exit6.tally', (TallyRows(Rows).ConfigErrors = 1) and (TallyRows(Rows).Restored = 0) and (TallyRows(Rows).Refused = 0));
    Check('runner.exit6.status.text', ConvertStatusText(csConfigError) = 'stopped -- cast library unusable');

    // Exit 6 on the SECOND book, after the first converted the unit: restored, the first rolled back.
    Calls.Clear;
    Rows:= RunConversionUnits([U1, U2], ['A.rules', 'B.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        Calls.Add(ExtractFileName(AUnitPas) + ' ' + ARulesFile);
        if ARulesFile = 'A.rules' then
        begin
          TFile.WriteAllText(AUnitPas, CHANGED, TEncoding.ASCII);
          AJson := OK_JSON;
          Result:= 0;
        end
        else
        begin
          AJson := Json6;
          Result:= ENGINE_EXIT_CONFIG;
        end;
      end, Index, nil, nil);
    Check('runner.exit6.after.change.restored', (Length(Rows) = 2) and (Rows[0].Status = csRolledBack) and (Rows[1].Status = csConfigError)
      and (TFile.ReadAllText(U1) = ORIG) and (Calls.Count = 2), Calls.CommaText);
    // No stop: a run with no csConfigError row says nothing.
    Check('runner.exit6.no.stop.empty', (CastLibStopText(nil, 'x') = '') and (Length(NotReachedAfterStop(nil, [U1])) = 0));
  finally
    Calls.Free;
    TDirectory.Delete(Dir, True);
  end; // try
end;

{ Fix round 1: the run stop survives a failed restore, and a stop on a LATER unit's
  first book leaves that unit untouched. Fake TApplyFn throughout. }
procedure TestRunnerExit6Stops;
const
  ORIG      = 'unit U; interface implementation end.'#13#10;
  CHANGED   = 'unit U; { converted } interface implementation end.'#13#10;
  OK_JSON   = '{"schema":"apply/1","ok":true,"edits_count":1}';
  STOP_TEXT = 'Convert stopped: the cast library casts.castlib is unusable -- castlib bad.castlib: line 88: cast StripDB: unknown value transform "strip-dbx" (known: strip-db)';
  TWO_ROWS  = 2;
var
  Dir  : string;
  U1   : string;
  U2   : string;
  U3   : string;
  Json6: string;
  Rows : TArray<TConvertRow>;
  Calls: TStringList;
  Index: TIndexFn;
  Shape: Boolean;
begin
  Json6:= Apply1270Fixture('apply-exit6-castlib-1280.json');
  Index:= function(out AOutput: string): Integer
    begin
      AOutput:= '';
      Result := 0;
    end;
  Calls:= TStringList.Create;
  Dir:= TPath.Combine(TPath.GetTempPath, 'exit6b-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    U1:= TPath.Combine(Dir, 'U1.pas');
    U2:= TPath.Combine(Dir, 'U2.pas');
    U3:= TPath.Combine(Dir, 'U3.pas');
    for var LU: string in [U1, U2, U3] do
      TFile.WriteAllText(LU, ORIG, TEncoding.ASCII);

    // (a) book A changes U1 and makes it read-only, book B exits 6: the restore FAILS.
    try
      Rows:= RunConversionUnits([U1, U2, U3], ['A.rules', 'B.rules'],
        function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
        begin
          Calls.Add(ExtractFileName(AUnitPas) + ' ' + ARulesFile);
          if ARulesFile = 'A.rules' then
          begin
            TFile.WriteAllText(AUnitPas, CHANGED, TEncoding.ASCII);
            FileSetAttr(AUnitPas, faReadOnly);
            AJson := OK_JSON;
            Result:= 0;
          end
          else
          begin
            AJson := Json6;
            Result:= ENGINE_EXIT_CONFIG;
          end;
        end, Index, nil, nil);
    finally
      FileSetAttr(U1, faNormal);
    end; // try
    Shape:= (Length(Rows) = TWO_ROWS) and (Rows[1].Status = csRestoreFailed) and Rows[1].StoppedRun;
    Check('runner.exit6.restore.failed.keeps.stop', Shape and (Calls.CommaText = '"U1.pas A.rules","U1.pas B.rules"'), Calls.CommaText);
    // The report's 'Run<TAB>stopped' line and the status lead are both CastLibStopText <> ''.
    Check('runner.exit6.restore.failed.stop.text', CastLibStopText(Rows, 'casts.castlib') = STOP_TEXT, CastLibStopText(Rows, 'casts.castlib'));
    Check('runner.exit6.restore.failed.not.reached', string.Join(',', NotReachedAfterStop(Rows, [U1, U2, U3])) = U2 + ',' + U3,
      string.Join(',', NotReachedAfterStop(Rows, [U1, U2, U3])));

    // (b) U1 converted by its only book, then U2's FIRST apply exits 6.
    for var LU: string in [U1, U2, U3] do
      TFile.WriteAllText(LU, ORIG, TEncoding.ASCII);
    for var LBak: string in TDirectory.GetFiles(Dir, '*.BCK*') do
      TFile.Delete(LBak);
    Calls.Clear;
    Rows:= RunConversionUnits([U1, U2, U3], ['A.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        Calls.Add(ExtractFileName(AUnitPas));
        if SameText(AUnitPas, U1) then
        begin
          TFile.WriteAllText(AUnitPas, CHANGED, TEncoding.ASCII);
          AJson := OK_JSON;
          Result:= 0;
        end
        else
        begin
          AJson := Json6;
          Result:= ENGINE_EXIT_CONFIG;
        end;
      end, Index, nil, nil);
    Shape:= (Length(Rows) = TWO_ROWS) and (Rows[0].Status = csConverted) and (Rows[1].Status = csConfigError) and Rows[1].StoppedRun;
    Check('runner.exit6.later.unit.rows', Shape and (Calls.CommaText = 'U1.pas,U2.pas'), Calls.CommaText);
    Check('runner.exit6.later.unit.untouched', (TFile.ReadAllText(U2) = ORIG) and (Length(TDirectory.GetFiles(Dir, 'U2.pas.BCK*')) = 0)
      and (TFile.ReadAllText(U1) = CHANGED) and TFile.Exists(U1 + '.BCK1'), string.Join(',', TDirectory.GetFiles(Dir, '*.BCK*')));
    Check('runner.exit6.later.unit.stop.text', CastLibStopText(Rows, 'casts.castlib') = STOP_TEXT, CastLibStopText(Rows, 'casts.castlib'));
    Check('runner.exit6.later.unit.not.reached', string.Join(',', NotReachedAfterStop(Rows, [U1, U2, U3])) = U3,
      string.Join(',', NotReachedAfterStop(Rows, [U1, U2, U3])));
  finally
    Calls.Free;
    TDirectory.Delete(Dir, True);
  end; // try
end;

{ Fix round 1: a cast site / value check is counted ONCE -- its warnings[] line leaves
  the manual remainder (real 1.27.0 captures). }
procedure TestApply1270Remainder;
const
  CAST_REMAINDER  = 6; // 5 reemit_notes + 7 warnings - the 1 cast-site warning - the 5 unlinked warnings (UnlinkedNote's)
  STRIP_REMAINDER = 27; // 11 reemit_notes + 17 warnings - the 1 value-check warning
  CAST_ALL        = 7; // 5 reemit_notes + 7 warnings - the 5 unlinked warnings (unlinked[] is not feature-gated)
  STRIP_ALL       = 28;
var
  A: TApplyRow;
begin
  A:= ParseApplyJson(Apply1270Fixture('apply-cast-site-1270.json'), APPLY_FEATURES_ALL);
  Check('apply1270.remainder.cast.once', Length(A.Remainder) = CAST_REMAINDER, IntToStr(Length(A.Remainder)));
  Check('apply1270.remainder.cast.note', ConvertedRowNote(A, True, True) = '5 edit(s), 6 remaining for manual work; 1 cast site(s) to convert by hand; uses: +1 -0 moved 0; 5 dropped source property(ies), no #link: TBitBtn.Height, TBitBtn.Left, TBitBtn.TabOrder, TBitBtn.Top, TBitBtn.Width',
    ConvertedRowNote(A, True, True));
  Check('apply1270.remainder.cast.gated', Length(ParseApplyJson(Apply1270Fixture('apply-cast-site-1270.json'), []).Remainder) = CAST_ALL);
  A:= ParseApplyJson(Apply1270Fixture('apply-stripdb-1270.json'), APPLY_FEATURES_ALL);
  Check('apply1270.remainder.check.once', Length(A.Remainder) = STRIP_REMAINDER, IntToStr(Length(A.Remainder)));
  Check('apply1270.remainder.check.note', ConvertedRowNote(A, True, True) = '19 edit(s), 27 remaining for manual work; StripDB: 3 value(s) changed, 1 to check by hand; uses: +0 -1 moved 0',
    ConvertedRowNote(A, True, True));
  Check('apply1270.remainder.check.gated', Length(ParseApplyJson(Apply1270Fixture('apply-stripdb-1270.json'), []).Remainder) = STRIP_ALL);
end;
{ C10 E13: ParseApplyJson reads glyphs[] whenever it is present (additive, not gated);
  a missing array, a missing dropped_slots key, an unknown kind and wrongly-typed
  values never raise. }
procedure TestGlyphApplyParse;
const
  NO_SLOTS_KEY = '{"ok":true,"edits_count":1,"glyphs":[{"instance":"B","from_path":"Glyph","to_path":"X","kind":"glyph-weird","source_n":3,"alternative":"G[1]","rule_line":7,"message":"m"}]}';
  BAD_TYPES = '{"ok":true,"edits_count":1,"glyphs":[7,"x",{"instance":5,"kind":["k"],"source_n":"3","rule_line":true,"dropped_slots":"5","message":"m2"},{"dropped_slots":[2,"z",null,{"a":1},3]}]}';
  NOT_ARRAY = '{"ok":true,"edits_count":1,"glyphs":{"instance":"B"}}';
  OUTCOMES = 3;
  EDITS = 3;
  N_FOUR = 4;
  N_FIVE = 5;
  SLOT_FIVE = 5;
  SLOT_THREE = 3;
  SLOT_TWO = 2;
  LINE_TWO = 2;
  TWO_ENTRIES = 2;
var
  P    : string;
  Row  : TApplyRow;
  Texts: Boolean;
  Nums : Boolean;
begin
  P:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), 'fixtures\glyph\apply-glyphs-sample.json'));
  if not TFile.Exists(P) then
  begin
    Skip('glyph.apply.fixture', 'missing ' + P);
    Exit;
  end;
  Row:= ParseApplyJson('(loaded defaults from x)'#13#10 + TFile.ReadAllText(P) + #13#10'(loaded defaults from y)', APPLY_FEATURES_ALL);
  Check('glyph.apply.ok', Row.Ok and (Row.EditsCount = EDITS), Row.Error);
  Check('glyph.apply.count', Length(Row.Glyphs) = OUTCOMES, IntToStr(Length(Row.Glyphs)));
  if Length(Row.Glyphs) = OUTCOMES then
  begin
    Texts:= (Row.Glyphs[0].Instance = 'Btn1') and (Row.Glyphs[0].Kind = GLYPH_KIND_STITCHED) and (Row.Glyphs[0].Alternative = 'G[*/4]');
    Nums := (Row.Glyphs[0].SourceN = N_FOUR) and (Length(Row.Glyphs[0].DroppedSlots) = 0) and (Row.Glyphs[0].RuleLine = LINE_TWO);
    Check('glyph.apply.stitched', Texts and Nums);
    Check('glyph.apply.todo', (Row.Glyphs[1].Kind = 'glyph-no-alternative') and IsGlyphTodo(Row.Glyphs[1]) and (Pos('TODO written', Row.Glyphs[1].Message) > 0));
    Check('glyph.apply.dropped', (Row.Glyphs[2].SourceN = N_FIVE) and (Length(Row.Glyphs[2].DroppedSlots) = 1) and (Row.Glyphs[2].DroppedSlots[0] = SLOT_FIVE)
      and (Row.Glyphs[2].FromPath = 'Glyph') and (Row.Glyphs[2].ToPath = 'OptionsImage.Glyph'));
    Check('glyph.apply.note', GlyphNoteSuffix(Row.Glyphs) = '; glyphs: 2 stitched, 1 slot(s) dropped by rule, 1 TODO(s)', GlyphNoteSuffix(Row.Glyphs));
  end;
  Check('glyph.apply.remainder.unchanged', Length(Row.Remainder) = 1, 'todos[] still feeds Remainder');
  Row:= ParseApplyJson('{"ok":true,"edits_count":0}', APPLY_FEATURES_ALL);
  Check('glyph.apply.absent.array', Row.Ok and (Length(Row.Glyphs) = 0));
  Row:= ParseApplyJson(NO_SLOTS_KEY, APPLY_FEATURES_ALL);
  Check('glyph.apply.no.dropped.key', (Length(Row.Glyphs) = 1) and (Length(Row.Glyphs[0].DroppedSlots) = 0));
  Check('glyph.apply.unknown.kind.is.todo', (Length(Row.Glyphs) = 1) and IsGlyphTodo(Row.Glyphs[0]) and (Row.Glyphs[0].Message = 'm'));
  // R8: a wrongly-typed value degrades to its default; a non-object entry is skipped.
  Row:= ParseApplyJson(BAD_TYPES, APPLY_FEATURES_ALL);
  Check('glyph.apply.bad.types.ok', Row.Ok and (Length(Row.Glyphs) = TWO_ENTRIES), IntToStr(Length(Row.Glyphs)));
  if Length(Row.Glyphs) = TWO_ENTRIES then
  begin
    Texts:= (Row.Glyphs[0].Instance = '') and (Row.Glyphs[0].Kind = '') and (Row.Glyphs[0].Message = 'm2');
    Nums := (Row.Glyphs[0].SourceN = 0) and (Row.Glyphs[0].RuleLine = 0) and (Length(Row.Glyphs[0].DroppedSlots) = 0);
    Check('glyph.apply.bad.types.defaults', Texts and Nums);
    Check('glyph.apply.bad.slots.skipped', (Length(Row.Glyphs[1].DroppedSlots) = TWO_ENTRIES) and (Row.Glyphs[1].DroppedSlots[0] = SLOT_TWO)
      and (Row.Glyphs[1].DroppedSlots[1] = SLOT_THREE));
  end;
  Row:= ParseApplyJson(NOT_ARRAY, APPLY_FEATURES_ALL);
  Check('glyph.apply.not.array', Row.Ok and (Length(Row.Glyphs) = 0));
end;

{ C10 E12/E13: the runner's converted row carries the glyph suffix; Preflight skips a
  G-link book while the engine lacks glyph_stitch and runs it when it has it. }
procedure TestGlyphRunner;
const
  BOOKS_TWO = 2;
var
  P     : string;
  Json  : string;
  Rows  : TArray<TConvertRow>;
  Dir   : string;
  UnitP : string;
  Books : TArray<TBookEntry>;
  Pre   : TPreflight;
begin
  P:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), 'fixtures\glyph\apply-glyphs-sample.json'));
  if not TFile.Exists(P) then
  begin
    Skip('glyph.runner.fixture', 'missing ' + P);
    Exit;
  end;
  Json:= TFile.ReadAllText(P);
  Dir:= TPath.Combine(TPath.GetTempPath, 'glyphrun-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    UnitP:= TPath.Combine(Dir, 'U.pas');
    TFile.WriteAllText(UnitP, 'unit U; interface implementation end.'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'U.dfm'), 'object F: TF'#13#10'end'#13#10, TEncoding.ASCII);
    Rows:= RunConversionUnits([UnitP], [TPath.Combine(Dir, 'B.rules')],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        AJson := Json;
        Result:= 0;
      end,
      function(out AOutput: string): Integer
      begin
        AOutput:= '';
        Result := 0;
      end,
      nil, nil);
    Check('glyph.runner.one.row', Length(Rows) = 1, IntToStr(Length(Rows)));
    if Length(Rows) = 1 then
    begin
      Check('glyph.runner.converted', Rows[0].Status = csConverted, ConvertStatusText(Rows[0].Status) + ' ' + Rows[0].Note);
      Check('glyph.runner.note', Rows[0].Note = '3 edit(s), 1 remaining for manual work; glyphs: 2 stitched, 1 slot(s) dropped by rule, 1 TODO(s)', Rows[0].Note);
      Check('glyph.runner.row.glyphs', Length(Rows[0].Apply.Glyphs) = Length(ParseApplyJson(Json, APPLY_FEATURES_ALL).Glyphs));
    end;
  finally
    TDirectory.Delete(Dir, True);
  end;

  SetLength(Books, BOOKS_TWO);
  Books[0].Path    := 'b\Glyph.rules';
  Books[0].Checked := True;
  Books[0].Kind    := bkConvertOnly;
  Books[0].HasGlyph:= True;
  Books[1].Path    := 'b\Plain.rules';
  Books[1].Checked := True;
  Books[1].Kind    := bkConvertOnly;
  Books[1].HasGlyph:= False;
  Pre:= Preflight(Books, ['u\A.pas'], ['u\A.pas'], True, False);
  Check('glyph.pre.unsupported.skipped', Pre.Ok and (Length(Pre.Runnable) = 1) and (Pre.Runnable[0] = Books[1].Path), string.Join(';', Pre.Runnable));
  Check('glyph.pre.unsupported.note', (Length(Pre.Notes) = 1) and (Pre.Notes[0] = 'Glyph.rules: glyph links: engine support pending -- skipped'), string.Join(';', Pre.Notes));
  Pre:= Preflight(Books, ['u\A.pas'], ['u\A.pas'], True, True);
  Check('glyph.pre.supported.runs', Pre.Ok and (Length(Pre.Runnable) = BOOKS_TWO) and (Length(Pre.Notes) = 0), string.Join(';', Pre.Notes));
  Books[1].Checked:= False;
  Pre:= Preflight(Books, ['u\A.pas'], ['u\A.pas'], True, False);
  Check('glyph.pre.only.glyph.book.refused', (not Pre.Ok) and (Length(Pre.Problems) = 1) and (Pre.Problems[0] = 'None of the checked rule books can run (see notes).'), string.Join(';', Pre.Problems));
end;

{ C10 E11/E12/E14 (Task 6): the Convert tab's decisions -- one classification sets
  HasGlyph on first listing AND on refresh (else the glyph_stitch gate is inert), the
  checklist greys a G-link book until glyph_stitch, a castlib that does not exist is
  never recorded, and the red summary counts UNITS, not rows. }
procedure TestGlyphConvertTab;
const
  GLYPH_BOOK =
    '#convert Vcl.Buttons.TBitBtn -> cxButtons.TcxButton, cxButtons'#13#10 +
    '#link OptionsImage.Glyph <- Glyph G[*/4] : AssignGraphic'#13#10;
  PLAIN_BOOK =
    '#convert Vcl.Buttons.TBitBtn -> cxButtons.TcxButton, cxButtons'#13#10 +
    '#link Caption <- Caption'#13#10;
  MIXED_GLYPH_BOOK = '#use cxButtons'#13#10 + GLYPH_BOOK;
  UNITS_SUFFIX  = '  (unit rules: engine support pending)';
  MIXED_SUFFIX  = '  (unit rules not applied: engine)';
  TODO_UNITS    = 2;
  GLYPH_LINES   = 2;
  REPORT_COLS_GLYPH = 8; // the run report's column count (Book .. Note)
  RESTORE_LEAD  = 'RESTORE FAILED for A.pas, B.pas -- may be half-converted; restore by hand from the backups its row names. ';
var
  E   : TBookEntry;
  En  : Boolean;
  S   : string;
  Dir : string;
  Lib : string;
  Rows: TArray<TConvertRow>;
  Todo: TGlyphOutcome;
  Done: TGlyphOutcome;

  function Row(const AUnit: string; AStatus: TConvertStatus; const AGlyphs: TArray<TGlyphOutcome>): TConvertRow;
  begin
    Result:= Default(TConvertRow);
    Result.UnitPas:= AUnit;
    Result.Status := AStatus;
    Result.Apply.Glyphs:= AGlyphs;
  end;

begin
  E:= Default(TBookEntry);
  E.Path   := 'b\Glyph.rules';
  E.Checked:= True;
  E:= ClassifiedEntry(E, GLYPH_BOOK);
  Check('glyph.tab.classify.glyph', E.HasGlyph and (E.Kind = bkConvertOnly) and E.Checked and (E.Path = 'b\Glyph.rules'));
  E:= ClassifiedEntry(E, PLAIN_BOOK);
  Check('glyph.tab.classify.refresh.clears', (not E.HasGlyph) and (E.Kind = bkConvertOnly), 'a refresh must recompute HasGlyph');
  E:= ClassifiedEntry(E, MIXED_GLYPH_BOOK);
  Check('glyph.tab.classify.mixed', E.HasGlyph and (E.Kind = bkMixed));

  E:= ClassifiedEntry(Default(TBookEntry), GLYPH_BOOK);
  S:= BookListSuffix(E, True, False, En);
  Check('glyph.tab.suffix.pending', (S = GLYPH_BOOK_PENDING_SUFFIX) and (S = '  (glyph links: engine support pending)') and not En, S);
  S:= BookListSuffix(E, True, True, En);
  Check('glyph.tab.suffix.supported', (S = '') and En, S);
  E:= ClassifiedEntry(Default(TBookEntry), MIXED_GLYPH_BOOK);
  S:= BookListSuffix(E, False, False, En);
  Check('glyph.tab.suffix.mixed.both', (S = MIXED_SUFFIX + GLYPH_BOOK_PENDING_SUFFIX) and not En, S);
  S:= BookListSuffix(E, False, True, En);
  Check('glyph.tab.suffix.mixed.units.only', (S = MIXED_SUFFIX) and En, S);
  E:= ClassifiedEntry(Default(TBookEntry), '#use cxButtons'#13#10);
  S:= BookListSuffix(E, False, False, En);
  Check('glyph.tab.suffix.units.unchanged', (S = UNITS_SUFFIX) and not En, S);
  E:= ClassifiedEntry(Default(TBookEntry), '');
  S:= BookListSuffix(E, False, False, En);
  Check('glyph.tab.suffix.empty.unchanged', (S = '  (empty)') and En, S);

  Check('glyph.tab.castlib.none', ExistingCastLib('') = '');
  Dir:= TPath.Combine(TPath.GetTempPath, 'tabcastlib-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    Lib:= TPath.Combine(Dir, 'casts.castlib');
    Check('glyph.tab.castlib.missing', ExistingCastLib(Lib) = '', ExistingCastLib(Lib));
    TFile.WriteAllText(Lib, '# empty'#13#10, TEncoding.ASCII);
    Check('glyph.tab.castlib.exists', ExistingCastLib(Lib) = Lib, ExistingCastLib(Lib));
  finally
    TDirectory.Delete(Dir, True);
  end;

  Todo:= Default(TGlyphOutcome);
  Todo.Kind:= 'glyph-no-alternative';
  Done:= Default(TGlyphOutcome);
  Done.Kind:= GLYPH_KIND_STITCHED;
  Rows:= [Row('u\A.pas', csConverted, [Todo]), Row('U\a.PAS', csConverted, [Done, Todo]),
    Row('u\B.pas', csConverted, [Done]), Row('u\C.pas', csRolledBack, [Todo]),
    Row('u\D.pas', csConverted, [Todo]), Row('u\E.pas', csRefused, [Todo])];
  Check('glyph.tab.todo.units', GlyphTodoUnitCount(Rows) = TODO_UNITS, IntToStr(GlyphTodoUnitCount(Rows)));
  Check('glyph.tab.todo.none', GlyphTodoUnitCount([Row('u\B.pas', csConverted, [Done])]) = 0);
  Check('glyph.tab.todo.summary', GlyphRunSummary(GlyphTodoUnitCount(Rows)) <> '');

  // Fix round 1: RESTORE FAILED (a half-converted unit) always leads; glyph to-dos next.
  S:= RunStatusLead(['A.pas', 'B.pas'], GlyphRunSummary(1), 'Converted 1 of 2.');
  Check('glyph.tab.lead.restore.first', S = RESTORE_LEAD + GlyphRunSummary(1) + '  Converted 1 of 2.', S);
  S:= RunStatusLead([], GlyphRunSummary(1), 'Converted 1 of 2.');
  Check('glyph.tab.lead.glyph.only', S = GlyphRunSummary(1) + '  Converted 1 of 2.', S);
  S:= RunStatusLead(['A.pas', 'B.pas'], '', 'Converted 1 of 2.');
  Check('glyph.tab.lead.restore.only', S = RESTORE_LEAD + 'Converted 1 of 2.', S);
  S:= RunStatusLead([], '', 'Converted 1 of 2.');
  Check('glyph.tab.lead.body.only', S = 'Converted 1 of 2.', S);
  // editor-1270 final fix wave: a castlib stop (exit 6) follows the RESTORE FAILED lead
  // -- most severe first -- with ONE '. ', and never doubles a period it already has.
  S:= RunStatusLead(['A.pas', 'B.pas'], GlyphRunSummary(1), 'Converted 1 of 2.', 'Convert stopped: X');
  Check('convert.tab.lead.restore.before.stop', S = RESTORE_LEAD + 'Convert stopped: X. ' + GlyphRunSummary(1) + '  Converted 1 of 2.', S);
  S:= RunStatusLead([], '', 'Converted 1 of 2.', 'Convert stopped: X.');
  Check('convert.tab.lead.stop.one.period', S = 'Convert stopped: X. Converted 1 of 2.', S);

  // Final-review ruling (E13 amended): ONE report shape -- each glyph line has the
  // report's 8 columns, Status `glyph`, the outcome in the Note; converted rows only.
  Todo.Instance:= 'Btn1';
  Todo.FromPath:= 'Glyph';
  Todo.ToPath  := 'OptionsImage.Glyph';
  Todo.Message := 'matched no alternative';
  var GRow: TConvertRow:= Row('u\A.pas', csConverted, [Done, Todo]);
  GRow.Book:= 'B.rules';
  var GLines: TArray<string>:= GlyphReportLines(GRow);
  var GCols : TArray<string>:= if Length(GLines) = GLYPH_LINES then GLines[1].Split([#9]) else nil;
  Check('glyph.report.lines.count', Length(GLines) = GLYPH_LINES, IntToStr(Length(GLines)));
  Check('glyph.report.lines.shape', Length(GCols) = REPORT_COLS_GLYPH, IntToStr(Length(GCols)));
  Check('glyph.report.status.text', REPORT_STATUS_GLYPH = 'glyph', REPORT_STATUS_GLYPH);
  if Length(GCols) = REPORT_COLS_GLYPH then
    Check('glyph.report.lines.text', GLines[1] = string.Join(#9, ['B.rules', 'u\A.pas', REPORT_STATUS_GLYPH, '', '', '', '', GlyphReportNote(Todo)]), GLines[1]);
  GRow.Status:= csRolledBack;
  Check('glyph.report.lines.converted.only', Length(GlyphReportLines(GRow)) = 0);
  GRow.Status:= csConverted;
  GRow.Apply.Glyphs:= nil;
  Check('glyph.report.lines.none', Length(GlyphReportLines(GRow)) = 0);
end;

{ C10 E7/E8/E12-E14: the editor's own glyph decisions -- the live check goes through the
  ENGINE's parser (DRagLint.Convert.GlyphExpr, one parser for both), the two block-level
  rules carry the engine's wording, the count-target suggestion never guesses, and the
  note / report / summary texts are pinned verbatim. }
procedure TestGlyphDecisions;
const
  BLOCK =
    '#convert Vcl.Buttons.TBitBtn -> cxButtons.TcxButton, cxButtons'#13#10 +
    '#link OptionsImage.Glyph <- Glyph G[*/4], G[1/2]G[2/2] : AssignGraphic'#13#10 +
    '#link OptionsImage.NumGlyphs <- NumGlyphs'#13#10 +
    '#link Caption <- Caption'#13#10;
  BLOCK_TWO_IMAGES =
    '#convert A -> B'#13#10 +
    '#link Glyph1 <- Picture G[1/2]'#13#10 +
    '#link Glyph2 <- Picture G[2/2]'#13#10;
  BLOCK_NO_GLINK =
    '#convert A -> B'#13#10 +
    '#link OptionsImage.NumGlyphs <- NumGlyphs'#13#10 +
    '#link OptionsImage.Glyph <- Glyph : AssignGraphic'#13#10;
  BLOCK_CARRY_NOT_COUNT =
    '#convert A -> B'#13#10 +
    '#link OptionsImage.Glyph <- Glyph G[*/4]'#13#10 +
    '#link OptionsImage.NumGlyphs <- Spacing'#13#10;
  EXPECT_HINT = '#link OptionsImage.NumGlyphs <- NumGlyphs is a straight carry of the source glyph count -- write "#link OptionsImage.NumGlyphs <- Glyph G[count]" instead';
  N_FIVE = 5;
  N_TWO  = 2;
  LINE_IMG = 52;
  IDX_CAPTION = 3;
var
  Book : TRuleBook;
  Nodes: TArray<TRuleNode>;
  Err  : string;
  O    : TGlyphOutcome;
  P    : TGlyphOutcome;
  Line : string;
begin
  Check('glyph.check.ok', CheckGlyphExprText('G[*/4], G[1/5]G[2/5]', Err) and (Err = ''), Err);
  Check('glyph.check.empty.ok', CheckGlyphExprText('', Err) and (Err = ''));
  Check('glyph.check.syntax', (not CheckGlyphExprText('G[1/', Err)) and (Pos('column ', Err) = 1), Err);
  Check('glyph.check.range', (not CheckGlyphExprText('G[5/4]', Err)) and (Pos('column ', Err) = 1) and (Pos('5', Err) > 0), Err);
  Check('glyph.check.two.for.one.n', not CheckGlyphExprText('G[1/4], G[*/4]', Err), Err);

  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(BLOCK);
    Nodes:= Book.Nodes.ToArray;
    Check('glyph.image.link', IsImageGlyphLink(Nodes[1]) and not IsImageGlyphLink(Nodes[2]) and not IsImageGlyphLink(Nodes[IDX_CAPTION]));
    Check('glyph.image.links.from', (ImageGlyphLinksFrom(Nodes, 'glyph') = 1) and (ImageGlyphLinksFrom(Nodes, 'Caption') = 0));
    Check('glyph.count.issue.none', CountLinkIssueFor(Nodes, nil, 'Glyph', 'G[count]') = '', CountLinkIssueFor(Nodes, nil, 'Glyph', 'G[count]'));
    Check('glyph.count.issue.not.count.expr', CountLinkIssueFor(Nodes, nil, 'Caption', 'G[1/2]') = '');
    Check('glyph.count.issue.zero', CountLinkIssueFor(Nodes, nil, 'Caption', 'G[count]') = 'G[count] needs exactly one image link from Caption; found 0', CountLinkIssueFor(Nodes, nil, 'Caption', 'G[count]'));
    Check('glyph.carry.hint', StraightCountCarryHint(Nodes) = EXPECT_HINT, StraightCountCarryHint(Nodes));
    Check('glyph.suggest.one', SuggestCountTarget(['OptionsImage.Glyph', 'OptionsImage.NumGlyphs', 'Caption'], [Nodes[0], Nodes[1], Nodes[IDX_CAPTION]]) = 'OptionsImage.NumGlyphs');
    Check('glyph.suggest.already.linked', SuggestCountTarget(['OptionsImage.Glyph', 'OptionsImage.NumGlyphs'], Nodes) = '', 'NumGlyphs is already a link target');
    Check('glyph.suggest.ambiguous', SuggestCountTarget(['OptionsImage.NumGlyphs', 'Other.GlyphCount'], [Nodes[0], Nodes[1]]) = '', 'two candidates: never guess');
    Check('glyph.suggest.none', SuggestCountTarget(['Caption', 'Width'], [Nodes[0], Nodes[1]]) = '');

    Book.LoadFromString(BLOCK_TWO_IMAGES);
    Nodes:= Book.Nodes.ToArray;
    Check('glyph.count.two.image.links', CountLinkIssueFor(Nodes, nil, 'Picture', 'G[count]') = 'G[count] needs exactly one image link from Picture; found 2', CountLinkIssueFor(Nodes, nil, 'Picture', 'G[count]'));

    Book.LoadFromString(BLOCK_NO_GLINK);
    Check('glyph.carry.no.glink.silent', StraightCountCarryHint(Book.Nodes.ToArray) = '', StraightCountCarryHint(Book.Nodes.ToArray));
    Book.LoadFromString(BLOCK_CARRY_NOT_COUNT);
    Check('glyph.carry.not.count.prop', StraightCountCarryHint(Book.Nodes.ToArray) = '', StraightCountCarryHint(Book.Nodes.ToArray));
  finally
    Book.Free;
  end;

  Check('glyph.book.has', BookHasGlyphLinks(BLOCK) and BookHasGlyphLinks(BLOCK_TWO_IMAGES));
  Check('glyph.book.has.not', (not BookHasGlyphLinks(BLOCK_NO_GLINK)) and (not BookHasGlyphLinks('')));
  Check('glyph.last.segment', (LastSegment('OptionsImage.NumGlyphs') = 'NumGlyphs') and (LastSegment('Glyph') = 'Glyph') and (LastSegment('') = ''));

  O:= Default(TGlyphOutcome);
  O.Instance:= 'Btn1';
  O.FromPath:= 'Picture';
  O.ToPath:= 'OptionsImage.Glyph';
  O.Kind:= GLYPH_KIND_STITCHED;
  O.SourceN:= N_FIVE;
  O.Alternative:= 'G[1/5]G[2/5]G[3/5]G[4/5]';
  O.DroppedSlots:= [N_FIVE];
  O.RuleLine:= LINE_IMG;
  O.Message:= 'slot 5 dropped by rule line 52';
  P:= O;
  P.Instance:= 'Btn2';
  P.Kind:= 'glyph-no-alternative';
  P.SourceN:= N_TWO;
  P.Alternative:= '';
  P.DroppedSlots:= nil;
  P.Message:= 'N=2 matched no alternative; TODO written';
  Check('glyph.todo.kinds', (not IsGlyphTodo(O)) and IsGlyphTodo(P));
  Check('glyph.todo.unknown.kind', GlyphTodoCount([O, P, Default(TGlyphOutcome)]) = 2, 'an unknown / empty kind is a TODO');
  Check('glyph.note.suffix', GlyphNoteSuffix([O, P]) = '; glyphs: 1 stitched, 1 slot(s) dropped by rule, 1 TODO(s)', GlyphNoteSuffix([O, P]));
  Check('glyph.note.none', GlyphNoteSuffix(nil) = '');
  Line:= GlyphReportNote(O);
  Check('glyph.report.note', Line = 'Btn1.Picture -> OptionsImage.Glyph: glyph-stitched, N=5, G[1/5]G[2/5]G[3/5]G[4/5], dropped 5 -- slot 5 dropped by rule line 52', Line);
  Line:= GlyphReportNote(P);
  Check('glyph.report.note.todo', Line = 'Btn2.Picture -> OptionsImage.Glyph: glyph-no-alternative, N=2 -- N=2 matched no alternative; TODO written', Line);
  P.Message:= '';
  Line:= GlyphReportNote(P);
  Check('glyph.report.note.no.message', Line = 'Btn2.Picture -> OptionsImage.Glyph: glyph-no-alternative, N=2', Line);
  Check('glyph.report.note.no.tab', Pos(#9, GlyphReportNote(O)) = 0, 'the note is ONE report cell');
  Check('glyph.summary', GlyphRunSummary(2) = '2 unit(s) have glyph TODOs -- each one''s implementation section starts with the TODO line; see the report', GlyphRunSummary(2));
  Check('glyph.summary.none', GlyphRunSummary(0) = '');
end;

{ C10 Task 5: a plain Assign must never retarget a glyph link. FindLinkForFrom
  returns the FIRST link per From, so on a G-link (or a From with several links)
  AssignLink would rewrite LinkTo and silently keep the expression -- the guard
  refuses instead and names the link. A plain single link is still re-assignable. }
procedure TestGlyphAssignGuard;
const
  BLOCK =
    '#convert Vcl.Buttons.TBitBtn -> cxButtons.TcxButton, cxButtons'#13#10 +
    '#link OptionsImage.Glyph <- Glyph G[*/4], G[1/2]G[2/2] : AssignGraphic'#13#10 +
    '#link OptionsImage.NumGlyphs <- Glyph G[count]'#13#10 +
    '#link Caption <- Caption'#13#10 +
    '#link Hint <- Tag'#13#10 +
    '#link HelpKeyword <- Tag'#13#10;
  EXPECT_GLINK = 'Blocked: #link OptionsImage.Glyph <- Glyph G[*/4], G[1/2]G[2/2] is a glyph link -- change it through Mapping > Glyph expression... or the Raw DSL, or Unassign it first.';
  EXPECT_TWO   = 'Blocked: Tag has 2 #link lines in this rule -- an assign would retarget only the first; edit them in the Raw DSL.';
var
  Book : TRuleBook;
  Links: TArray<TRuleNode>;
  S    : string;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(BLOCK);
    Links:= Book.LinksForBlock(0);
    Check('glyph.assign.plain.ok', GlyphAssignBlock(Links, 'Caption') = '', GlyphAssignBlock(Links, 'Caption'));
    Check('glyph.assign.unlinked.ok', GlyphAssignBlock(Links, 'Width') = '', GlyphAssignBlock(Links, 'Width'));
    S:= GlyphAssignBlock(Links, 'glyph');
    Check('glyph.assign.glink.refused', S = EXPECT_GLINK, S);
    S:= GlyphAssignBlock(Links, 'Tag');
    Check('glyph.assign.two.links.refused', S = EXPECT_TWO, S);
    Check('glyph.assign.no.links.ok', GlyphAssignBlock(nil, 'Glyph') = '');
    // R4: the count link is not a grid row; the image link's dialog finds it by From.
    Check('glyph.count.link.found', (FindCountLink(Links, 'glyph') <> nil) and (FindCountLink(Links, 'glyph').LinkTo = 'OptionsImage.NumGlyphs'));
    Check('glyph.count.link.none', (FindCountLink(Links, 'Caption') = nil) and (FindCountLink(nil, 'Glyph') = nil));
  finally
    Book.Free;
  end;
end;

{ Final review Minor 1: the grid's cell painter and its hint ask ONE routine which rule
  nodes' marks a cell shows -- the row's link, plus in the Glyph column the From's
  G[count] link (no grid row of its own, ruling R4) -- so the hint can never name less
  than the cell paints. }
procedure TestGlyphGridMarkNodes;
const
  BLOCK =
    '#convert A -> B'#13#10 +
    '#link OptionsImage.Glyph <- Picture G[*/4]'#13#10 +
    '#link OptionsImage.NumGlyphs <- Picture G[count]'#13#10 +
    '#link Caption <- Caption'#13#10;
  IDX_COUNT   = 1;
  IDX_CAPTION = 2;
  WITH_COUNT  = 2;
var
  Book: TRuleBook;
  L   : TArray<TRuleNode>;
  R   : TArray<TRuleNode>;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(BLOCK);
    L:= Book.LinksForBlock(0);
    Check('glyph.marks.no.link', Length(GridMarkNodes(L, nil, 'Picture', True)) = 0);
    R:= GridMarkNodes(L, L[0], 'picture', True);
    Check('glyph.marks.glyph.col.adds.count.link', (Length(R) = WITH_COUNT) and (R[0] = L[0]) and (R[1] = L[IDX_COUNT]), IntToStr(Length(R)));
    R:= GridMarkNodes(L, L[0], 'Picture', False);
    Check('glyph.marks.other.col.link.only', (Length(R) = 1) and (R[0] = L[0]), IntToStr(Length(R)));
    R:= GridMarkNodes(L, L[IDX_COUNT], 'Picture', True);
    Check('glyph.marks.count.row.once', (Length(R) = 1) and (R[0] = L[IDX_COUNT]), IntToStr(Length(R)));
    R:= GridMarkNodes(L, L[IDX_CAPTION], 'Caption', True);
    Check('glyph.marks.no.count.link', (Length(R) = 1) and (R[0] = L[IDX_CAPTION]), IntToStr(Length(R)));
  finally
    Book.Free;
  end;
end;
{ C10 Task 5 fix 1: the dialog's G[count] rule must not count the link being EDITED
  as its own image link; only a count link with NO image link left is an orphan.
  Fix 2: the editor never refuses what the engine accepts -- several G[count] links
  from one From to DIFFERENT Tos are engine-valid (CheckGlyphLink counts image links
  only); only an exact duplicate (same From AND To) is refused, and the dialog never
  AUTO-creates a count link beside an existing one. }
procedure TestGlyphCountLinkEdit;
const
  ONE_IMAGE =
    '#convert A -> B'#13#10 +
    '#link OptionsImage.Glyph <- Picture G[*/4]'#13#10 +
    '#link OptionsImage.NumGlyphs <- Picture G[count]'#13#10;
  COUNT_FIRST =
    '#convert A -> B'#13#10 +
    '#link OptionsImage.NumGlyphs <- Picture G[count]'#13#10 +
    '#link OptionsImage.Glyph <- Picture G[*/4]'#13#10;
  TWO_IMAGES_COUNT =
    '#convert A -> B'#13#10 +
    '#link Glyph1 <- Picture G[1/2]'#13#10 +
    '#link Glyph2 <- Picture G[2/2]'#13#10 +
    '#link OptionsImage.NumGlyphs <- Picture G[count]'#13#10;
  COUNT_ONLY =
    '#convert A -> B'#13#10 +
    '#link OptionsImage.NumGlyphs <- Picture G[count]'#13#10;
  TWO_COUNTS =
    '#convert A -> B'#13#10 +
    '#link OptionsImage.Glyph <- Picture G[*/4]'#13#10 +
    '#link OptionsImage.NumGlyphs <- Picture G[count]'#13#10 +
    '#link Other.GlyphCount <- Picture G[count]'#13#10;
  SAME_TO =
    '#convert A -> B'#13#10 +
    '#link OptionsImage.Glyph <- Picture G[*/4]'#13#10 +
    '#link OptionsImage.NumGlyphs <- Picture G[count]'#13#10 +
    '#link OptionsImage.NumGlyphs <- Picture'#13#10;
  FOUND_0 = 'G[count] needs exactly one image link from Picture; found 0';
  DUP     = 'G[count] from Picture is already linked: #link OptionsImage.NumGlyphs <- Picture G[count]';
  IDX_THIRD = 2;
  BOOKS: array[0..3] of string = (ONE_IMAGE, COUNT_FIRST, TWO_IMAGES_COUNT, TWO_COUNTS);
  EXPRS: array[0..1] of string = ('G[count]', 'G[*/4]');
var
  Book    : TRuleBook;
  L       : TArray<TRuleNode>;
  Edited  : TRuleNode;
  N       : TRuleNode;
  Existing: TRuleNode;
  Step    : TCountLinkStep;
  Src     : string;
  Expr    : string;
  Want    : Boolean;
  Counts  : Integer;
  Worst   : Integer;
begin
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(ONE_IMAGE);
    L:= Book.LinksForBlock(0);
    Check('glyph.count.edit.self.excluded', CountLinkIssueFor(L, L[0], 'Picture', 'G[count]') = FOUND_0, CountLinkIssueFor(L, L[0], 'Picture', 'G[count]'));
    Check('glyph.count.edit.image.ok', CountLinkIssueFor(L, L[0], 'Picture', 'G[*/2]') = '');
    Check('glyph.count.find.exclude.other', FindCountLink(L, 'Picture', L[0]) = L[1]);

    Book.LoadFromString(COUNT_FIRST);
    L:= Book.LinksForBlock(0);
    Check('glyph.count.edit.count.first.ok', CountLinkIssueFor(L, L[0], 'Picture', 'G[count]') = '', CountLinkIssueFor(L, L[0], 'Picture', 'G[count]'));
    Check('glyph.count.find.exclude.self', FindCountLink(L, 'Picture', L[0]) = nil);

    Book.LoadFromString(TWO_IMAGES_COUNT);
    L:= Book.LinksForBlock(0);
    // Glyph1 -> G[count] beside a count link to ANOTHER To: engine-valid, no refusal.
    Check('glyph.count.edit.other.to.ok', CountLinkIssueFor(L, L[0], 'Picture', 'G[count]') = '', CountLinkIssueFor(L, L[0], 'Picture', 'G[count]'));
    Check('glyph.count.orphan.images.left', OrphanedCountLink(L, 'Picture') = nil);
    Check('glyph.count.orphan.one.image.left', OrphanedCountLink([L[1], L[IDX_THIRD]], 'Picture') = nil, 'unassigning one of several image links keeps the count link');

    Book.LoadFromString(COUNT_ONLY);
    L:= Book.LinksForBlock(0);
    Check('glyph.count.orphan.none.left', OrphanedCountLink(L, 'Picture') = L[0]);

    Book.LoadFromString(TWO_COUNTS);
    L:= Book.LinksForBlock(0);
    Check('glyph.count.two.tos.first.ok', CountLinkIssueFor(L, L[1], 'Picture', 'G[count]') = '', CountLinkIssueFor(L, L[1], 'Picture', 'G[count]'));
    Check('glyph.count.two.tos.second.ok', CountLinkIssueFor(L, L[IDX_THIRD], 'Picture', 'G[count]') = '', CountLinkIssueFor(L, L[IDX_THIRD], 'Picture', 'G[count]'));

    Book.LoadFromString(SAME_TO);
    L:= Book.LinksForBlock(0);
    Check('glyph.count.edit.exact.duplicate', CountLinkIssueFor(L, L[IDX_THIRD], 'Picture', 'G[count]') = DUP, CountLinkIssueFor(L, L[IDX_THIRD], 'Picture', 'G[count]'));
  finally
    Book.Free;
  end;

  Existing:= TRuleNode.Create;
  try
    Check('glyph.count.step.add', CountLinkStepFor(nil, 'G[*/4]', True) = clsAdd);
    Check('glyph.count.step.keep', CountLinkStepFor(Existing, 'G[*/4]', True) = clsNone);
    Check('glyph.count.step.remove', CountLinkStepFor(Existing, 'G[*/4]', False) = clsRemove);
    Check('glyph.count.step.none', CountLinkStepFor(nil, 'G[*/4]', False) = clsNone);
    Check('glyph.count.step.count.expr', (CountLinkStepFor(Existing, 'G[count]', False) = clsNone) and (CountLinkStepFor(nil, 'G[count]', True) = clsNone));
  finally
    Existing.Free;
  end;

  // Every edit the dialog can confirm (CountLinkIssueFor silent), on every link of
  // every fixture, with the box either way: the dialog never AUTO-adds a count link
  // when one from this From already exists after the edit (the edited link included).
  // A book may hold several count links the user wrote; the dialog adds none beside them.
  Worst:= 0;
  Book:= TRuleBook.Create;
  try
    for Src in BOOKS do
    begin
      Book.LoadFromString(Src);
      L:= Book.LinksForBlock(0);
      for Edited in L do
        for Expr in EXPRS do
          for Want in [False, True] do
          begin
            if CountLinkIssueFor(L, Edited, 'Picture', Expr) <> '' then
              Continue;
            Existing:= FindCountLink(L, 'Picture', Edited);
            Step:= CountLinkStepFor(Existing, Expr, Want);
            Counts:= 0;
            for N in L do
              if (N <> Edited) and (N.GlyphExpr = 'G[count]') then
                Inc(Counts);
            if Expr = 'G[count]' then
              Inc(Counts);
            if Step = clsRemove then
              Dec(Counts);
            // Counts = count links after the edit, before any automatic insert.
            if (Step = clsAdd) and (Counts > 0) then
              Inc(Worst);
          end;
    end;
  finally
    Book.Free;
  end;
  Check('glyph.count.never.auto.second', Worst = 0, Format('%d edit(s) auto-added a count link beside an existing one', [Worst]));
end;
{ C10 fix round 1: the block merger must see a #link's glyph expression. Once the
  expression left LinkFrom, two links to one To that differ ONLY in the expression
  compared equal and the incoming one was dropped as a duplicate. They are a
  CONFLICT (the user picks), an identical pair is still a duplicate, and two
  G-links from one FromPath to different To paths both merge in. }
procedure TestGlyphLinkMerge;
const
  HDR       = '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton'#13#10;
  LINE_ALL  = '#link OptionsImage.Glyph <- Picture G[*/4]';
  LINE_ONE  = '#link OptionsImage.Glyph <- Picture G[1/5]';
  LINE_TWO  = '#link SomeOtherGlyph <- Picture G[5/5]';
  LINE_CASE = '#link OptionsImage.Glyph <- Picture G[COUNT]';
  LINE_LOW  = '#link OptionsImage.Glyph <- Picture G[count]';
var
  Plan  : TMergePlan       ;
  Merged: TRuleBlocks      ;
  Book  : TRuleBook        ;
  Links : TArray<TRuleNode>;
  BLinks: TArray<TBlockLink>;
begin
  BLinks:= BlockLinks(SplitRulesBlocks(HDR + LINE_ALL + #13#10)[0]);
  Check('glyph.blocklinks.expr', (Length(BLinks) = 1) and (BLinks[0].LinkFrom = 'Picture') and (BLinks[0].GlyphExpr = 'G[*/4]'),
    'BlockLinks must carry the glyph expression');

  Plan:= PlanMerge(SplitRulesBlocks(HDR + LINE_ALL + #13#10), SplitRulesBlocks(HDR + LINE_ONE + #13#10));
  Check('glyph.merge.expr.differs.conflict', (Length(Plan.Items) = 1) and (Plan.Items[0].Action = maConflict),
    'links differing only in the glyph expression must not be skipped as duplicates');
  if Length(Plan.Items) = 1 then
  begin
    Check('glyph.merge.conflict.shows.expr', (Plan.Items[0].ExistingFrom = 'Picture G[*/4]') and (Plan.Items[0].IncomingFrom = 'Picture G[1/5]'),
      Plan.Items[0].ExistingFrom + ' | ' + Plan.Items[0].IncomingFrom);
    Merged:= ApplyMerge(Plan, [mrTakeIncoming]);
    Check('glyph.merge.take.incoming', JoinBlocks(Merged) = HDR + LINE_ONE + #13#10, JoinBlocks(Merged));
    Merged:= ApplyMerge(Plan, [mrKeepExisting]);
    Check('glyph.merge.keep.existing', JoinBlocks(Merged) = HDR + LINE_ALL + #13#10, JoinBlocks(Merged));
  end;

  Plan:= PlanMerge(SplitRulesBlocks(HDR + LINE_LOW + #13#10), SplitRulesBlocks(HDR + LINE_CASE + #13#10));
  Check('glyph.merge.expr.case.sensitive', (Length(Plan.Items) = 1) and (Plan.Items[0].Action = maConflict),
    'the expression compares case-SENSITIVELY, as the engine splits it');

  Plan:= PlanMerge(SplitRulesBlocks(HDR + LINE_ALL + #13#10), SplitRulesBlocks(HDR + LINE_ALL + #13#10));
  Check('glyph.merge.identical.dedup', (Length(Plan.Items) = 1) and (Plan.Items[0].Action = maSkipDuplicate),
    'an identical G-link is still a duplicate');

  Plan:= PlanMerge(SplitRulesBlocks(HDR + LINE_ALL + #13#10), SplitRulesBlocks(HDR + LINE_TWO + #13#10));
  Check('glyph.merge.two.from.same', (Length(Plan.Items) = 1) and (Plan.Items[0].Action = maMergeLink),
    'a second G-link from the same FromPath to another To merges in');
  Merged:= ApplyMerge(Plan, []);
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(JoinBlocks(Merged));
    Links:= Book.LinksForBlock(0);
    Check('glyph.merge.two.from.same.distinct',
      (Length(Links) = 2) and (Links[0].GlyphExpr = 'G[*/4]') and (Links[1].GlyphExpr = 'G[5/5]')
      and (Links[0].LinkFrom = 'Picture') and (Links[1].LinkFrom = 'Picture'),
      JoinBlocks(Merged));
  finally
    Book.Free;
  end;
end;

{ C10 E10: the engine's G-expression error marks the G-link node (so the Glyph cell
  shows [!]) and a good book marks nothing. Real captured engine text (1.21.1 pin,
  convert-validate --rules <book>, parse-only, no --db), injected as the validate
  function exactly as TestValidateScopeRun feeds its captures. }
procedure TestGlyphValidateMarks;
var
  Dir    : string;
  Bad    : string;
  Ok     : string;
  Txt    : string;
  Dropped: Integer;
  Map    : TArray<TRuleNode>;
  Fake   : TValidateFn;
  Capture: string;
  Book   : TRuleBook;
  N      : TRuleNode;
  Hits   : Integer;
  Text   : string;
begin
  Dir:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), 'fixtures\glyph'));
  if not (TFile.Exists(TPath.Combine(Dir, 'validate-glyph-bad.txt'))
    and TFile.Exists(TPath.Combine(Dir, 'validate-glyph-ok.txt'))
    and TFile.Exists(TPath.Combine(Dir, 'BitBtn-glyph-bad.rules'))
    and TFile.Exists(TPath.Combine(Dir, 'BitBtn-glyph.rules'))) then
  begin
    Skip('glyph.validate.fixture', 'missing captures under ' + Dir);
    Exit;
  end;
  Bad:= TFile.ReadAllText(TPath.Combine(Dir, 'validate-glyph-bad.txt'));
  Ok:= TFile.ReadAllText(TPath.Combine(Dir, 'validate-glyph-ok.txt'));
  Check('glyph.validate.capture.shape', Pos('G-expression column', Bad) > 0, Bad);
  Fake:= function(const AText, AFrom, ATo: string): string
    begin
      Result:= Capture;
    end;
  Book:= TRuleBook.Create;
  try
    Book.LoadFromString(TFile.ReadAllText(TPath.Combine(Dir, 'BitBtn-glyph-bad.rules')));
    Txt:= Book.SaveCompleteWithMap(Dropped, Map);
    Capture:= Bad;
    ApplyValidateMarks(Book.Nodes.ToArray, Map, nil, RunScopedValidation(Txt, nil, Fake));
    Hits:= 0;
    Text:= '';
    for N in Book.Nodes do
      if (N.Kind = rnkLink) and (N.GlyphExpr <> '') and (Length(N.Marks) > 0) and not N.Marks[0].IsWarning then
      begin
        Inc(Hits);
        Text:= N.Marks[0].Text;
      end;
    Check('glyph.validate.marks.link', Hits = 1, IntToStr(Hits));
    Check('glyph.validate.marks.text', Pos('G-expression column', Text) > 0, Text);

    Book.LoadFromString(TFile.ReadAllText(TPath.Combine(Dir, 'BitBtn-glyph.rules')));
    Txt:= Book.SaveCompleteWithMap(Dropped, Map);
    Capture:= Ok;
    ApplyValidateMarks(Book.Nodes.ToArray, Map, nil, RunScopedValidation(Txt, nil, Fake));
    Hits:= 0;
    for N in Book.Nodes do
      Hits:= Hits + Length(N.Marks);
    Check('glyph.validate.ok.no.marks', Hits = 0, IntToStr(Hits));
  finally
    Book.Free;
  end;
end;

{ C12 Task 1: the IDE convert-request file (convert-request/1) -- parse, validate
  against the editor's own project index, and the editor-capabilities/1 file.
  Every request path is a FAKE under REQ_ROOT: validation takes an injected file
  probe, so none of them is ever opened. }
const
  REQ_ROOT = 'C:\';  // dl:ok hardcoded-absolute-path@c4f0 -- REVIEWED 2026-10-06 root of FAKE request paths: validation takes an injected file probe, nothing under it is ever opened
  REQ_GOOD = '{"schema":"convert-request/1","written":"2026-10-06T14:02:11","source":"ide-menu","ide_pid":12345,' +
             '"scope":"selected","project_file":"C:\\P\\App.dproj","project_db":"C:\\P\\_D-RAG\\App.sqlite","platform":"Win64",' +
             '"units":[{"pas":"C:\\P\\U.pas","dfm":"C:\\P\\U.dfm","form_class":"TFormU",' +
             '"components":[{"name":"Label1","type":"TLabel"},{"name":"Btn1","type":"TButton"},{"name":"Label2","type":"tlabel"}]}]}';
  REQ_COMPONENTS = '"components":[{"name":"Label1","type":"TLabel"},{"name":"Btn1","type":"TButton"},{"name":"Label2","type":"tlabel"}]';
  REQ_DB           = REQ_ROOT + 'P\_D-RAG\App.sqlite';
  REQ_PROJECT_FILE = REQ_ROOT + 'P\App.dproj';
  REQ_PAS          = REQ_ROOT + 'P\U.pas';

{ ParseConvertRequest over REQ_GOOD with AFind replaced by AReplace (first match). }
function ParseEditedRequest(const AFind, AReplace: string): TRequestOutcome;
begin
  Result:= ParseConvertRequest(StringReplace(REQ_GOOD, AFind, AReplace, []));
end;

procedure TestConvertRequestParse;
const
  IDE_PID         = 12345;
  COMPONENT_COUNT = 3;
var
  O        : TRequestOutcome;
  ShapeOk  : Boolean;
  ValuesOk : Boolean;
begin
  O:= ParseConvertRequest(REQ_GOOD);
  ShapeOk := O.Ok and (O.Request.Scope = rsSelected) and (Length(O.Request.Units) = 1)
    and (Length(O.Request.Units[0].Components) = COMPONENT_COUNT);
  ValuesOk:= ShapeOk and (O.Request.Units[0].Components[1].TypeName = 'TButton') and (O.Request.IdePid = IDE_PID)
    and (O.Request.ProjectDb = REQ_DB);
  Check('request.parse.ok', ValuesOk, O.Error);
  Check('request.parse.types.distinct', string.Join(',', RequestedTypes(O.Request)) = 'TLabel,TButton');
  Check('request.parse.rules.folder.absent', O.Ok and (O.Request.RulesFolder = ''), O.Request.RulesFolder);
  O:= ParseEditedRequest('"platform":"Win64",', '"platform":"Win64","rules_folder":"C:\\R\\Books",');
  Check('request.parse.rules.folder.present', O.Ok and (O.Request.RulesFolder = REQ_ROOT + 'R\Books'), O.Error + O.Request.RulesFolder);
  O:= ParseEditedRequest('convert-request/1', 'convert-request/2');
  Check('request.parse.schema.refused', (not O.Ok) and (Pos('schema', O.Error) > 0), O.Error);
  O:= ParseEditedRequest('"scope":"selected"', '"scope":"project"');
  Check('request.parse.project.refused', (not O.Ok) and (O.Error = SCOPE_PROJECT_UNSUPPORTED), O.Error);
  O:= ParseEditedRequest('"scope":"selected"', '"scope":"all"');
  Check('request.parse.scope.unknown', (not O.Ok) and (Pos('scope', O.Error) > 0), O.Error);
  O:= ParseEditedRequest(REQ_COMPONENTS, '"components":[]');
  Check('request.parse.components.empty', (not O.Ok) and (Pos('components', O.Error) > 0), O.Error);
  O:= ParseEditedRequest('{"name":"Btn1","type":"TButton"}', '{"name":"Btn1"}');
  Check('request.parse.component.no.type', (not O.Ok) and (Pos('type', O.Error) > 0), O.Error);
  O:= ParseConvertRequest('{"schema":"convert-request/1","scope":"selected","project_file":"a","project_db":"b","units":[]}');
  Check('request.parse.units.empty', (not O.Ok) and (Pos('units', O.Error) > 0), O.Error);
  O:= ParseConvertRequest('not json at all');
  Check('request.parse.garbage', (not O.Ok) and (O.Error <> ''), O.Error);
  O:= ParseConvertRequest('[1,2]');
  Check('request.parse.root.array', (not O.Ok) and (O.Error <> ''), O.Error);
  O:= ParseEditedRequest('"platform":"Win64",', '"platform":"Win64","extra":{"x":1},');
  Check('request.parse.unknown.key.ignored', O.Ok, O.Error);

  // R8: a missing required key is refused and named.
  O:= ParseEditedRequest('"project_file":"C:\\P\\App.dproj",', '');
  Check('request.parse.project.file.missing', (not O.Ok) and (Pos('project_file', O.Error) > 0), O.Error);
  O:= ParseEditedRequest('"project_db":"C:\\P\\_D-RAG\\App.sqlite",', '');
  Check('request.parse.project.db.missing', (not O.Ok) and (Pos('project_db', O.Error) > 0), O.Error);

  // R4: a malformed shape is refused with a message, never an exception.
  O:= ParseEditedRequest('"units":[{"pas":"C:\\P\\U.pas","dfm":"C:\\P\\U.dfm","form_class":"TFormU",' + REQ_COMPONENTS + '}]',
    '"units":{"pas":"x"}');
  Check('request.parse.units.not.array', (not O.Ok) and (Pos('units', O.Error) > 0), O.Error);
  O:= ParseEditedRequest('"units":[{', '"units":[5,{');
  Check('request.parse.unit.not.object', (not O.Ok) and (Pos('unit', O.Error) > 0), O.Error);
  O:= ParseEditedRequest(REQ_COMPONENTS, '"components":"Label1"');
  Check('request.parse.components.not.array', (not O.Ok) and (Pos('components', O.Error) > 0), O.Error);
  O:= ParseEditedRequest('{"name":"Btn1","type":"TButton"}', '"Btn1"');
  Check('request.parse.component.not.object', (not O.Ok) and (Pos('component', O.Error) > 0), O.Error);
  O:= ParseEditedRequest('"type":"TButton"', '"type":7');
  Check('request.parse.component.type.wrong.type', (not O.Ok) and (Pos('type', O.Error) > 0), O.Error);
  O:= ParseEditedRequest('"project_file":"C:\\P\\App.dproj"', '"project_file":5');
  Check('request.parse.project.file.wrong.type', (not O.Ok) and (Pos('project_file', O.Error) > 0), O.Error);
  O:= ParseEditedRequest('"scope":"selected"', '"scope":["selected"]');
  Check('request.parse.scope.wrong.type', (not O.Ok) and (Pos('scope', O.Error) > 0), O.Error);
  O:= ParseEditedRequest('"ide_pid":12345', '"ide_pid":"abc"');
  Check('request.parse.ide.pid.wrong.type', (not O.Ok) and (Pos('ide_pid', O.Error) > 0), O.Error);
  O:= ParseEditedRequest('"pas":"C:\\P\\U.pas"', '"pas":{}');
  Check('request.parse.pas.wrong.type', (not O.Ok) and (Pos('pas', O.Error) > 0), O.Error);
end;

procedure TestConvertRequestValidate;
var
  O  : TRequestOutcome;
  Err: string;

  function Exists(const AAll: Boolean): TFunc<string, Boolean>;
  begin
    Result:= function(APath: string): Boolean
      begin
        Result:= AAll;
      end;
  end;

begin
  O:= ParseConvertRequest(REQ_GOOD);
  Err:= ValidateConvertRequest(O.Request, REQ_DB, REQ_PROJECT_FILE, Exists(True));
  Check('request.validate.ok', Err = '', Err);
  Err:= ValidateConvertRequest(O.Request, REQ_ROOT + 'P\_D-RAG\app.SQLITE', LowerCase(REQ_ROOT) + 'p\APP.dproj', Exists(True));
  Check('request.validate.case.insensitive', Err = '', Err);
  Err:= ValidateConvertRequest(O.Request, REQ_ROOT + 'Other\_D-RAG\Other.sqlite', REQ_ROOT + 'Other\Other.dproj', Exists(True));
  Check('request.validate.project.db.mismatch', (Pos('project index', Err) > 0) and (Pos(REQ_ROOT + 'Other\_D-RAG\Other.sqlite', Err) > 0), Err);
  // Review Focus 1: the editor's DB, but a DIFFERENT .dproj in the same folder.
  Err:= ValidateConvertRequest(O.Request, REQ_DB, REQ_ROOT + 'P\Other.dproj', Exists(True));
  Check('request.validate.project.file.mismatch', (Pos(REQ_PROJECT_FILE, Err) > 0) and (Pos(REQ_ROOT + 'P\Other.dproj', Err) > 0), Err);
  Err:= ValidateConvertRequest(O.Request, REQ_DB, REQ_PROJECT_FILE, Exists(False));
  Check('request.validate.pas.missing', Pos(REQ_PAS, Err) > 0, Err);
  O:= ParseEditedRequest('"units":[{', '"units":[{"pas":"C:\\P\\V.pas","components":[{"name":"X","type":"TX"}]},{');
  Check('request.validate.two.units', O.Ok and (Pos('one unit', ValidateConvertRequest(O.Request, REQ_DB, REQ_PROJECT_FILE, Exists(True))) > 0));
end;

procedure TestConvertRequestCaps;
var
  Dir : string;
  Caps: string;
  Cwd : string;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'c12caps-' + IntToStr(GetCurrentProcessId));
  Cwd:= GetCurrentDir;
  try
    Check('request.caps.write', WriteCapabilitiesFile(TPath.Combine(Dir, 'sub\caps.json')) = 0);
    Caps:= TFile.ReadAllText(TPath.Combine(Dir, 'sub\caps.json'));
    Check('request.caps.json', (Caps = CapabilitiesJson) and (Pos('"schema":"editor-capabilities/1"', Caps) > 0) and (Pos('"convert_request":1', Caps) > 0), Caps);
    Check('request.caps.no.bom', TFile.ReadAllBytes(TPath.Combine(Dir, 'sub\caps.json'))[0] = Ord('{'));
    // a FILE in the folder position
    Check('request.caps.write.fails', WriteCapabilitiesFile(TPath.Combine(Dir, 'sub\caps.json\inner.json')) = 1);
    // C7: a bare file name has no folder part -- written to the current folder, no CreateDirectory('').
    SetCurrentDir(TPath.Combine(Dir, 'sub'));
    Check('request.caps.write.bare.name', (WriteCapabilitiesFile('bare-caps.json') = 0) and TFile.Exists(TPath.Combine(Dir, 'sub\bare-caps.json')));
  finally
    SetCurrentDir(Cwd);
    if TDirectory.Exists(Dir) then
      TDirectory.Delete(Dir, True);
  end;
end;

{ C12 Task 2: the request resolved to a component scope over the .dfm text. }
procedure TestConvertScope;  // dl:ok cyclomatic-complexity@ffc2 -- REVIEWED 2026-10-06 an assertion list over one .dfm fixture; the count is the and-chains in Check conditions, and splitting the list would only scatter the fixture
const
  DFM = 'object FormU: TFormU' + sLineBreak +
        '  Caption = ''inherited fake: TLabel''' + sLineBreak +
        '  object Label1: TLabel' + sLineBreak + '  end' + sLineBreak +
        '  object Panel1: TPanel' + sLineBreak +
        '    object Label2: TLabel' + sLineBreak +
        '      Font.Name = ''Tahoma''' + sLineBreak + '    end' + sLineBreak +
        '    inline Frame1: TFrame1' + sLineBreak +
        '      inherited Label3: TLabel' + sLineBreak + '      end' + sLineBreak +
        '    end' + sLineBreak + '  end' + sLineBreak +
        '  object Grid1: TcxGrid' + sLineBreak +
        '    Columns = <' + sLineBreak + '      item' + sLineBreak + '        Caption = ''object Bogus: TLabel''' + sLineBreak +
        '      end>' + sLineBreak + '  end' + sLineBreak +
        '  object Btn1: TButton' + sLineBreak + '  end' + sLineBreak +
        'end' + sLineBreak;
  // An inline frame child that shares the ROOT's name: the root is excluded by depth, not by name.
  DFM_ROOT_NAME = 'object FormU: TFormU' + sLineBreak +
        '  inline Frame1: TFrame1' + sLineBreak +
        '    inherited FormU: TLabel' + sLineBreak + '    end' + sLineBreak +
        '  end' + sLineBreak + 'end' + sLineBreak;
  BINARY_DFM  = 'TPF0' + #0#1#2;
  BOOK_LABEL  = '#convert TLabel -> TStaticText' + sLineBreak + '#link Caption <- Caption' + sLineBreak;
  BOOK_BUTTON = '#convert TButton -> TcxButton' + sLineBreak;
  BOOK_BOTH   = BOOK_LABEL + sLineBreak + BOOK_BUTTON;
  REQ_SEL  = '{"schema":"convert-request/1","scope":"selected","project_file":"C:\\P\\App.dproj","project_db":"C:\\P\\_D-RAG\\App.sqlite",' +
             '"units":[{"pas":"C:\\P\\U.pas","components":[{"name":"Label1","type":"TLabel"},{"name":"Btn1","type":"TButton"},{"name":"Gone","type":"TLabel"}]}]}';
  REQ_FORM = '{"schema":"convert-request/1","scope":"form","project_file":"C:\\P\\App.dproj","project_db":"C:\\P\\_D-RAG\\App.sqlite",' +
             '"units":[{"pas":"C:\\P\\U.pas","components":[{"name":"Label1","type":"tlabel"}]}]}';
  REQ_ROOT = '{"schema":"convert-request/1","scope":"selected","project_file":"C:\\P\\App.dproj","project_db":"C:\\P\\_D-RAG\\App.sqlite",' +
             '"units":[{"pas":"C:\\P\\U.pas","components":[{"name":"FormU","type":"TFormU"}]}]}';
  REQ_DUP  = '{"schema":"convert-request/1","scope":"selected","project_file":"C:\\P\\App.dproj","project_db":"C:\\P\\_D-RAG\\App.sqlite",' +
             '"units":[{"pas":"C:\\P\\U.pas","components":[{"name":"Label1","type":"TLabel"},{"name":"Gone","type":"TLabel"},' +
             '{"name":"label1","type":"TLabel"},{"name":"GONE","type":"TLabel"}]}]}';
  DFM_PATH ='C:\P\U.dfm';  // dl:ok hardcoded-absolute-path@b501 -- REVIEWED 2026-10-06 a FAKE path in scope fixture text: BuildScope / ScopeText / ScopeMatchesUnits only compare and format it, nothing on disk is opened
  PAS_PATH = 'C:\P\U.pas';  // dl:ok hardcoded-absolute-path@94c1 -- REVIEWED 2026-10-06 a FAKE path in scope fixture text: BuildScope / ScopeText / ScopeMatchesUnits only compare and format it, nothing on disk is opened
  PAS_PATH_OTHER_CASE = 'c:\p\u.PAS';  // dl:ok hardcoded-absolute-path@728b -- REVIEWED 2026-10-06 a FAKE path in scope fixture text: BuildScope / ScopeText / ScopeMatchesUnits only compare and format it, nothing on disk is opened
  PAS_OTHER = 'C:\P\V.pas';  // dl:ok hardcoded-absolute-path@70fc -- REVIEWED 2026-10-06 a FAKE path in scope fixture text: BuildScope / ScopeText / ScopeMatchesUnits only compare and format it, nothing on disk is opened
  RULES_DIR = 'C:\R';  // dl:ok hardcoded-absolute-path@c2b2 -- REVIEWED 2026-10-06 a FAKE path in scope fixture text: BuildScope / ScopeText / ScopeMatchesUnits only compare and format it, nothing on disk is opened
  IDX_ROOT   = 0;
  IDX_LABEL1 = 1;
  IDX_FRAME1 = 4;
  IDX_LABEL3 = 5;
  IDX_LAST_FORM_HIT = 2;
  FORM_HITS = 3;
  LINE_ROOT   = 1;
  LINE_LABEL1 = 3;
  DEPTH_LABEL3 = 3; // root > Panel1 > Frame1 > Label3
var
  Inst : TArray<TDfmInstance>;
  Sc   : TConvertScope;
  Err  : string;
  Names: TArray<string>;
  Req  : TConvertRequest;

  function Join(const A: TArray<string>): string;
  begin
    Result:= string.Join(',', A);
  end;

  function InstNames(const A: TArray<TDfmInstance>): string;
  begin
    Result:= '';
    for var I: TDfmInstance in A do
      Result:= Result + I.Name + ':' + I.TypeName + ',';
  end;

begin
  Inst:= ListDfmInstances(DFM);
  Check('dfm.instances.all.depths', InstNames(Inst) = 'FormU:TFormU,Label1:TLabel,Panel1:TPanel,Label2:TLabel,Frame1:TFrame1,Label3:TLabel,Grid1:TcxGrid,Btn1:TButton,', InstNames(Inst));
  Check('dfm.instances.quoted.not.header', Pos('fake', InstNames(Inst)) = 0);
  Check('dfm.instances.collection.item.skipped', Pos('Bogus', InstNames(Inst)) = 0);
  Check('dfm.instances.opener', (Inst[IDX_FRAME1].Opener = doInline) and (Inst[IDX_LABEL3].Opener = doInherited) and (Inst[IDX_LABEL1].Opener = doObject));
  Check('dfm.instances.depth', (Inst[IDX_ROOT].Depth = 0) and (Inst[IDX_LABEL1].Depth = 1) and (Inst[IDX_LABEL3].Depth = DEPTH_LABEL3), IntToStr(Inst[IDX_LABEL3].Depth));
  Check('dfm.instances.line', (Inst[IDX_ROOT].Line = LINE_ROOT) and (Inst[IDX_LABEL1].Line = LINE_LABEL1), IntToStr(Inst[IDX_LABEL1].Line));
  Check('dfm.instances.binary', Length(ListDfmInstances(BINARY_DFM)) = 0);
  Check('dfm.instances.empty', Length(ListDfmInstances('')) = 0);

  // selected scope
  Sc:= BuildScope(ParseConvertRequest(REQ_SEL).Request, DFM, Err);
  Check('scope.selected.build', (Err = '') and (Sc.Kind = skSelected) and (Sc.UnitPas = PAS_PATH) and (Join(Sc.Types) = 'TLabel,TButton'), Err);
  Check('scope.selected.instances', InstNames(Sc.Instances) = 'Label1:TLabel,Btn1:TButton,', InstNames(Sc.Instances));
  Check('scope.selected.unknown.name', Join(Sc.NotFound) = 'Gone', Join(Sc.NotFound));
  Names:= ScopedNamesForBook(Sc, TypePairsOfText(BOOK_LABEL));
  Check('scope.selected.names.for.label.book', Join(Names) = 'Label1', Join(Names));
  Names:= ScopedNamesForBook(Sc, TypePairsOfText(BOOK_BOTH));
  Check('scope.selected.names.for.both.book', Join(Names) = 'Label1,Btn1', Join(Names));
  Names:= ScopedNamesForBook(Sc, TypePairsOfText('#convert TEdit -> TcxTextEdit' + sLineBreak));
  Check('scope.selected.names.none', Length(Names) = 0, Join(Names));
  Names:= ScopedNamesForBook(Sc, TypePairsOfText('#convert TLabel -> ' + sLineBreak));
  Check('scope.selected.names.from.only.stub', Length(Names) = 0, Join(Names));
  Check('scope.selected.text', ScopeText(Sc) = 'Scope: 2 selected component(s) on U: Label1 (TLabel), Btn1 (TButton); not found on the form: Gone', ScopeText(Sc));
  Check('scope.selected.found.no.tail', EmptyScopeTail(Sc) = '', EmptyScopeTail(Sc));
  Check('scope.selected.status', ScopeStatusText(Sc, 2) = 'Request from the IDE: convert 2 selected component(s) on U: Label1 (TLabel), Btn1 (TButton); not found on the form: Gone with 2 matching book(s) -- review and press Convert.', ScopeStatusText(Sc, 2));
  Sc:= BuildScope(ParseConvertRequest(REQ_ROOT).Request, DFM, Err);
  Check('scope.selected.root.not.instance', (Err = '') and (Length(Sc.Instances) = 0) and (Join(Sc.NotFound) = 'FormU'), Join(Sc.NotFound));
  // Fix wave Minor 1: no instance found -> no empty list before ';', and the E5 tail says so.
  Check('scope.selected.none.text', ScopeText(Sc) = 'Scope: 0 selected component(s) on U; not found on the form: FormU', ScopeText(Sc));
  Check('scope.selected.none.tail', EmptyScopeTail(Sc) = ' Also: no requested instance is on the form.', EmptyScopeTail(Sc));
  // R9: a binary or missing .dfm is refused for BOTH scopes, naming the file.
  Sc:= BuildScope(ParseConvertRequest(REQ_SEL).Request, BINARY_DFM, Err);
  Check('scope.selected.binary.refused', (Pos('binary', Err) > 0) and (Pos(DFM_PATH, Err) > 0) and (Length(Sc.Instances) = 0), Err);
  Sc:= BuildScope(ParseConvertRequest(REQ_SEL).Request, '', Err);
  Check('scope.selected.missing.refused', (Pos('missing', Err) > 0) and (Pos(DFM_PATH, Err) > 0) and (Length(Sc.Instances) = 0), Err);

  // form scope: every TLabel at any depth, inline children included, .dfm order
  Sc:= BuildScope(ParseConvertRequest(REQ_FORM).Request, DFM, Err);
  Check('scope.form.build', (Err = '') and (Sc.Kind = skForm) and (Join(Sc.Types) = 'tlabel'), Err);
  Check('scope.form.nested', InstNames(Sc.Instances) = 'Label1:TLabel,Label2:TLabel,Label3:TLabel,', InstNames(Sc.Instances));
  Check('scope.form.inline.child', (Length(Sc.Instances) = FORM_HITS) and (Sc.Instances[IDX_LAST_FORM_HIT].Opener = doInherited));
  Check('scope.form.text', ScopeText(Sc) = 'Scope: all tlabel instances on U (3 found)', ScopeText(Sc));
  Names:= ScopedNamesForBook(Sc, TypePairsOfText(BOOK_BUTTON));
  Check('scope.form.names.other.book', Length(Names) = 0, Join(Names));
  Sc:= BuildScope(ParseConvertRequest(StringReplace(REQ_FORM, '"type":"tlabel"', '"type":"TcxTreeList"', [])).Request, DFM, Err);
  Check('scope.form.none.found', (Err = '') and (Length(Sc.Instances) = 0) and (ScopeText(Sc) = 'Scope: all TcxTreeList instances on U (0 found)'), ScopeText(Sc));
  Check('scope.form.none.tail', EmptyScopeTail(Sc) = ' Also: no requested instance is on the form.', EmptyScopeTail(Sc));
  Sc:= BuildScope(ParseConvertRequest(StringReplace(REQ_FORM, '"type":"tlabel"', '"type":"TFormU"', [])).Request, DFM, Err);
  Check('scope.form.root.never.instance', (Err = '') and (Length(Sc.Instances) = 0), InstNames(Sc.Instances));
  Sc:= BuildScope(ParseConvertRequest(REQ_FORM).Request, DFM_ROOT_NAME, Err);
  Check('scope.form.root.by.depth.not.name', (Err = '') and (InstNames(Sc.Instances) = 'FormU:TLabel,'), InstNames(Sc.Instances));
  Sc:= BuildScope(ParseConvertRequest(REQ_FORM).Request, 'TPF0' + #0#1, Err);
  Check('scope.form.binary.refused', (Pos('binary', Err) > 0) and (Pos(DFM_PATH, Err) > 0) and (Length(Sc.Instances) = 0), Err);
  Sc:= BuildScope(ParseConvertRequest(REQ_FORM).Request, '', Err);
  Check('scope.form.missing.refused', (Pos('missing', Err) > 0) and (Pos(DFM_PATH, Err) > 0) and (Length(Sc.Instances) = 0), Err);

  // a name selected twice (any case) is one instance, and one not-found entry
  Sc:= BuildScope(ParseConvertRequest(REQ_DUP).Request, DFM, Err);
  Check('scope.selected.duplicate.name', (Err = '') and (InstNames(Sc.Instances) = 'Label1:TLabel,') and (Join(Sc.NotFound) = 'Gone'),
    InstNames(Sc.Instances) + ' / ' + Join(Sc.NotFound));
  // BuildScope guards its own precondition: exactly one unit, else a refusal, never a range error
  Req:= ParseConvertRequest(REQ_SEL).Request;
  Req.Units:= Req.Units + Req.Units;
  Sc:= BuildScope(Req, DFM, Err);
  Check('scope.units.two.refused', (Pos('exactly one unit', Err) > 0) and (Length(Sc.Instances) = 0), Err);
  Req.Units:= nil;
  Sc:= BuildScope(Req, DFM, Err);
  Check('scope.units.none.refused', (Pos('exactly one unit', Err) > 0) and (Length(Sc.Instances) = 0) and (Sc.UnitPas = ''), Err);

  // books, texts, unit check
  Check('scope.book.matches', BookMatchesTypes(BOOK_LABEL, ['TLABEL']) and BookMatchesTypes(BOOK_BOTH, ['TButton']) and not BookMatchesTypes(BOOK_BUTTON, ['TLabel']));
  Check('scope.book.exact.not.ancestor', not BookMatchesTypes('#convert TCustomLabel -> TX' + sLineBreak, ['TLabel']));
  Check('scope.no.book.text', NoBookText(RULES_DIR, ['TLabel', 'TButton']) = 'No book in C:\R converts TLabel, TButton -- pick the From class on the Classes tab and choose Conversion > New Conversion');
  Sc:= BuildScope(ParseConvertRequest(REQ_SEL).Request, DFM, Err);
  Check('scope.matches.units.ok', ScopeMatchesUnits(Sc, [PAS_PATH_OTHER_CASE]) = '');
  // Ruling B5/R7 (C12 Task 4): the C8 ancestor insert lists more units WITHOUT a scope
  // reset; they run whole, so a list that still holds the scope's unit is accepted.
  Check('scope.matches.units.extra.unit.whole', ScopeMatchesUnits(Sc, [PAS_OTHER, PAS_PATH]) = '', ScopeMatchesUnits(Sc, [PAS_OTHER, PAS_PATH]));
  Check('scope.matches.units.other.unit', Pos(PAS_PATH, ScopeMatchesUnits(Sc, [PAS_OTHER])) > 0);
  Check('scope.matches.units.empty', Pos(PAS_PATH, ScopeMatchesUnits(Sc, [])) > 0);
  Sc:= Default(TConvertScope);
  Check('scope.whole.unit.text', (ScopeText(Sc) = WHOLE_UNIT_SCOPE_TEXT) and (ScopeMatchesUnits(Sc, ['a', 'b']) = ''));
  Check('scope.whole.unit.no.tail', EmptyScopeTail(Sc) = '', EmptyScopeTail(Sc));

  // Fix wave Minor 2 (interim until only_matched[]): no "re-send it" when every --only
  // name is inherited or inline -- the engine leaves those to the ancestor.
  Sc:= BuildScope(ParseConvertRequest(REQ_FORM).Request, DFM, Err); // Label1/Label2 doObject, Label3 doInherited
  Check('scope.hint.all.inherited.none', UnmatchedOnlyHintFor(Sc, ['label3']) = '', UnmatchedOnlyHintFor(Sc, ['label3']));
  Check('scope.hint.mixed.kept', UnmatchedOnlyHintFor(Sc, ['Label1', 'Label3']) = UnmatchedOnlyHint(['Label1', 'Label3']), UnmatchedOnlyHintFor(Sc, ['Label1', 'Label3']));
  Check('scope.hint.unknown.kept', UnmatchedOnlyHintFor(Sc, ['Gone']) = UnmatchedOnlyHint(['Gone']), UnmatchedOnlyHintFor(Sc, ['Gone']));
end;

{ C12 Task 4: the launch decisions the .dpr and the main form make before any
  control is touched -- the project index a request launch adopts, the rules
  folder (ruling B1), the whole prepare chain, the report's Scope line and the
  run summary's out-of-scope count. Every path is FAKE (injected probes). }
procedure TestConvertRequestLaunch;  // dl:ok cyclomatic-complexity@c0ce -- REVIEWED 2026-10-06 an assertion list over one fake-probe fixture plus a one-line Row helper; the count is the and-chains in Check conditions, and splitting the list would only scatter the fixture
const
  LAUNCH_DFM = 'object FormU: TFormU' + sLineBreak + '  object Label1: TLabel' + sLineBreak + '  end' + sLineBreak +
               '  object Btn1: TButton' + sLineBreak + '  end' + sLineBreak + 'end' + sLineBreak;
  DEFAULT_DB  = REQ_ROOT + 'Default.sqlite';
  RULES_REQ   = REQ_ROOT + 'R1';
  RULES_SW    = REQ_ROOT + 'R2';
  RULES_SESS  = REQ_ROOT + 'R3';
  FORMS_DFM   = REQ_ROOT + 'P\Forms\U.dfm';
  PAIRS_RUN   = 4;
  PAIRS_OTHER = 3;
var
  F   : string;
  Err : string;
  P   : TPreparedRequest;
  Rows: TArray<TConvertRow>;
  T   : TRunTally;
  Req : string;

  function Probe(const AYes: TArray<string>; AAll: Boolean): TFunc<string, Boolean>;
  var
    LYes: TArray<string>;
  begin
    LYes:= AYes;
    Result:= function(APath: string): Boolean
      begin
        Result:= AAll or MatchText(APath, LYes);
      end;
  end;

  function Row(AStatus: TConvertStatus; const AUnit: string): TConvertRow;
  begin
    Result:= Default(TConvertRow);
    Result.Status := AStatus;
    Result.UnitPas:= AUnit;
  end;

begin
  // The project index a launch uses: explicit > the request's > the default.
  Check('launch.db.explicit.wins', AdoptedProjectDb(DEFAULT_DB, REQ_GOOD, 'X', Probe([], True)) = DEFAULT_DB);
  Check('launch.db.adopts.request', AdoptedProjectDb('', REQ_GOOD, DEFAULT_DB, Probe([REQ_DB], False)) = REQ_DB, AdoptedProjectDb('', REQ_GOOD, DEFAULT_DB, Probe([REQ_DB], False)));
  Check('launch.db.no.request', AdoptedProjectDb('', '', DEFAULT_DB, Probe([], True)) = DEFAULT_DB);
  Check('launch.db.bad.request', AdoptedProjectDb('', 'not json', DEFAULT_DB, Probe([], True)) = DEFAULT_DB);
  // Fix wave Minor 3: a request project_db that does not exist is not adopted.
  Check('launch.db.missing.not.adopted', AdoptedProjectDb('', REQ_GOOD, DEFAULT_DB, Probe([DEFAULT_DB], False)) = DEFAULT_DB,
    AdoptedProjectDb('', REQ_GOOD, DEFAULT_DB, Probe([DEFAULT_DB], False)));

  // B1: request > switch; a named folder that is missing is refused, never replaced.
  Err:= ResolveRequestRulesFolder(RULES_REQ, RULES_SW, '', ['TLabel'], Probe([], True), F);
  Check('launch.rules.request.wins', (Err = '') and (F = RULES_REQ), Err + F);
  Err:= ResolveRequestRulesFolder('', RULES_SW, '', ['TLabel'], Probe([], True), F);
  Check('launch.rules.switch.fallback', (Err = '') and (F = RULES_SW), Err + F);
  Err:= ResolveRequestRulesFolder(RULES_REQ, RULES_SW, '', ['TLabel'], Probe([RULES_SW], False), F);
  Check('launch.rules.request.missing.refused', (F = '') and StartsText('No book in ' + RULES_REQ, Err) and (Pos('does not exist', Err) > 0)
    and (Pos(RULES_SW, Err) = 0), Err);
  Err:= ResolveRequestRulesFolder('', '', '', ['TLabel', 'TButton'], Probe([], True), F);
  Check('launch.rules.none.refused', (F = '') and StartsText('No book in ', Err) and (Pos('no rules folder', Err) > 0)
    and (Pos('and no book is open', Err) > 0) and (Pos('TLabel, TButton', Err) > 0), Err);
  // Task-4 review (a): the editor's in-session folder is the THIRD candidate.
  Err:= ResolveRequestRulesFolder('', '', RULES_SESS, ['TLabel'], Probe([], True), F);
  Check('launch.rules.session.fallback', (Err = '') and (F = RULES_SESS), Err + F);
  Err:= ResolveRequestRulesFolder('', RULES_SW, RULES_SESS, ['TLabel'], Probe([], True), F);
  Check('launch.rules.switch.beats.session', (Err = '') and (F = RULES_SW), Err + F);
  Err:= ResolveRequestRulesFolder(RULES_REQ, '', RULES_SESS, ['TLabel'], Probe([RULES_SESS], False), F);
  Check('launch.rules.request.missing.not.replaced.by.session', (F = '') and StartsText('No book in ' + RULES_REQ, Err), Err);

  // The whole chain.
  Req:= StringReplace(REQ_GOOD, '"platform":"Win64",', '"platform":"Win64","rules_folder":"C:\\R1",', []);
  P:= PrepareConvertRequest(Req, TRequestEditorState.Make(REQ_DB, REQ_PROJECT_FILE, '', ''), Probe([], True), Probe([], True), FakeReader([REQ_ROOT + 'P\U.dfm'], [LAUNCH_DFM]));
  Check('launch.prepare.ok', P.Ok and (P.Error = '') and (P.Scope.Kind = skSelected) and (P.RulesFolder = RULES_REQ), P.Error);
  Check('launch.prepare.scope', (Length(P.Scope.Instances) = 2) and (Length(P.Scope.NotFound) = 1), ScopeText(P.Scope));
  P:= PrepareConvertRequest(Req, TRequestEditorState.Make(REQ_ROOT + 'Other\_D-RAG\O.sqlite', REQ_PROJECT_FILE, '', ''), Probe([], True), Probe([], True), FakeReader([], []));
  Check('launch.prepare.validate.refused', (not P.Ok) and (Pos('project index', P.Error) > 0), P.Error);
  P:= PrepareConvertRequest('{', TRequestEditorState.Make(REQ_DB, REQ_PROJECT_FILE, '', ''), Probe([], True), Probe([], True), FakeReader([], []));
  Check('launch.prepare.parse.refused', (not P.Ok) and (P.Error <> ''), P.Error);
  P:= PrepareConvertRequest(REQ_GOOD, TRequestEditorState.Make(REQ_DB, REQ_PROJECT_FILE, '', ''), Probe([], True), Probe([], True), FakeReader([REQ_ROOT + 'P\U.dfm'], [LAUNCH_DFM]));
  Check('launch.prepare.no.folder.refused', (not P.Ok) and StartsText('No book in ', P.Error), P.Error);
  P:= PrepareConvertRequest(REQ_GOOD, TRequestEditorState.Make(REQ_DB, REQ_PROJECT_FILE, RULES_SW, ''), Probe([], True), Probe([], True), FakeReader([REQ_ROOT + 'P\U.dfm'], [LAUNCH_DFM]));
  Check('launch.prepare.switch.folder', P.Ok and (P.RulesFolder = RULES_SW), P.Error);
  P:= PrepareConvertRequest(Req, TRequestEditorState.Make(REQ_DB, REQ_PROJECT_FILE, '', ''), Probe([], True), Probe([], True), FakeReader([], []));
  Check('launch.prepare.dfm.missing.refused', (not P.Ok) and (Pos('missing', P.Error) > 0) and (Pos(REQ_ROOT + 'P\U.dfm', P.Error) > 0), P.Error);
  // The request's own "dfm" is read, not the .pas sibling.
  P:= PrepareConvertRequest(StringReplace(Req, '"dfm":"C:\\P\\U.dfm"', '"dfm":"C:\\P\\Forms\\U.dfm"', []), TRequestEditorState.Make(REQ_DB, REQ_PROJECT_FILE, '', ''),
    Probe([], True), Probe([], True), FakeReader([FORMS_DFM], [LAUNCH_DFM]));
  Check('launch.prepare.reads.request.dfm', P.Ok, P.Error);
  P:= PrepareConvertRequest(REQ_GOOD, TRequestEditorState.Make(REQ_DB, REQ_PROJECT_FILE, '', RULES_SESS), Probe([], True), Probe([], True),
    FakeReader([REQ_ROOT + 'P\U.dfm'], [LAUNCH_DFM]));
  Check('launch.prepare.session.folder', P.Ok and (P.RulesFolder = RULES_SESS), P.Error);
  // Task-4 review (c): a project index that does not exist is refused before anything else is read.
  P:= PrepareConvertRequest(Req, TRequestEditorState.Make(REQ_DB, REQ_PROJECT_FILE, '', ''), Probe([REQ_PAS], False), Probe([], True),
    FakeReader([REQ_ROOT + 'P\U.dfm'], [LAUNCH_DFM]));
  Check('launch.prepare.db.missing.refused', (not P.Ok)
    and (P.Error = 'the project index ' + REQ_DB + ' does not exist -- index the project first'), P.Error);
  // Fix wave Minor 3: the request's own index is missing and was not adopted -- the
  // refusal names THAT file, not a mismatch with the editor's (existing) default.
  P:= PrepareConvertRequest(Req, TRequestEditorState.Make(DEFAULT_DB, REQ_ROOT + 'Default.dproj', '', ''), Probe([REQ_PAS, DEFAULT_DB], False), Probe([], True),
    FakeReader([REQ_ROOT + 'P\U.dfm'], [LAUNCH_DFM]));
  Check('launch.prepare.request.db.missing.named', (not P.Ok)
    and (P.Error = 'the project index ' + REQ_DB + ' does not exist -- index the project first'), P.Error);
  // Task-5 review carry: an editor with no project index says so, without a blank name.
  P:= PrepareConvertRequest(Req, TRequestEditorState.Make('', '', '', ''), Probe([], True), Probe([], True), FakeReader([REQ_ROOT + 'P\U.dfm'], [LAUNCH_DFM]));
  Check('launch.prepare.db.empty.refused', (not P.Ok)
    and (P.Error = 'the editor has no project index -- launch it with --project-db') and (Pos('  ', P.Error) = 0), P.Error);

  // Task-4 review (b): the E5 status tail -- an unindexed unit is named and Convert will refuse it.
  Check('launch.tail.indexed.empty', RequestStatusTail(REQ_PAS, [REQ_PAS], True, '') = '', RequestStatusTail(REQ_PAS, [REQ_PAS], True, ''));
  Check('launch.tail.unindexed', RequestStatusTail(REQ_PAS, [REQ_DB], True, '') =
    ' Also: ' + REQ_PAS + ' is not in the project index -- Convert will refuse.', RequestStatusTail(REQ_PAS, [REQ_DB], True, ''));
  Check('launch.tail.index.unknown', RequestStatusTail(REQ_PAS, nil, False, '') =
    ' Also: the project index could not be read, so unindexed units are not flagged.', RequestStatusTail(REQ_PAS, nil, False, ''));
  Check('launch.tail.inherit.error.first', RequestStatusTail(REQ_PAS, nil, False, 'boom') =
    ' Also: inherited instances could not be checked -- boom Also: the project index could not be read, so unindexed units are not flagged.',
    RequestStatusTail(REQ_PAS, nil, False, 'boom'));
  // Task-5 review carry: an unindexed unit is ONE cause -- the C8 analysis error it causes is not repeated.
  Check('launch.tail.unindexed.drops.inherit', RequestStatusTail(REQ_PAS, nil, True, 'boom') =
    ' Also: ' + REQ_PAS + ' is not in the project index -- Convert will refuse.', RequestStatusTail(REQ_PAS, nil, True, 'boom'));

  // E11: the report line.
  Check('launch.report.scope.whole', ScopeReportLine(Default(TConvertScope)) = 'Scope'#9'whole unit', ScopeReportLine(Default(TConvertScope)));
  P:= PrepareConvertRequest(Req, TRequestEditorState.Make(REQ_DB, REQ_PROJECT_FILE, '', ''), Probe([], True), Probe([], True), FakeReader([REQ_ROOT + 'P\U.dfm'], [LAUNCH_DFM]));
  Check('launch.report.scope.selected', ScopeReportLine(P.Scope) = 'Scope'#9'2 selected component(s) on U: Label1 (TLabel), Btn1 (TButton); not found on the form: Label2',
    ScopeReportLine(P.Scope));

  // Task-3 carry: out-of-scope pairs are counted apart and leave the denominator.
  Rows:= [Row(csConverted, 'a.pas'), Row(csOutOfScope, 'a.pas'), Row(csOutOfScope, 'a.pas'), Row(csFailedRestored, 'b.pas')];
  T:= TallyRows(Rows);
  Check('launch.tally.counts', (T.Converted = 1) and (T.OutOfScope = 2) and (T.Restored = 1) and (T.Refused = 0));
  Check('launch.summary.out.of.scope', ConvertedSummaryText(T, PAIRS_RUN) =
    'Converted 1 of 2 unit x book pair(s); 1 failed and were restored. 2 pair(s) skipped -- not in scope.', ConvertedSummaryText(T, PAIRS_RUN));
  T:= TallyRows([Row(csConverted, 'a.pas'), Row(csRestoreFailed, 'x\b.pas'), Row(csRefused, 'c.pas')]);
  Check('launch.summary.whole.unit', (ConvertedSummaryText(T, PAIRS_OTHER) = 'Converted 1 of 3 unit x book pair(s); 0 failed and were restored.')
    and (string.Join(',', T.NotRestored) = 'b.pas') and (T.Refused = 1), ConvertedSummaryText(T, PAIRS_OTHER));
end;

{ C12 Task 3 (E9-E11, runner side): the scoped unit loop with fake engine seams.
  A book with no selected instance of its From types gets csOutOfScope and NO
  engine call; a scoped book's names reach apply as --only; an all-out-of-scope
  unit keeps no backup; the engine's --only refusal gets the E10 hint; an --only
  that matched nothing stays a failure and says what was asked. }
procedure TestRunnerScope;  // dl:ok cyclomatic-complexity@db5f -- REVIEWED 2026-10-11 (re-read; 1.28.1 measures 34 and re-hashes it) one fake-seam fixture walked case by case (out of scope, --only, refusal, unmatched name, injected hint); the count is the and-chains in Check conditions, and splitting would duplicate the temp-folder fixture
const
  ORIG = 'unit F; interface implementation end.';
  OK_JSON      = '{"schema":"apply/1","ok":true,"error":"","rule_errors":[],"edits_count":2,"converted":[],"todos":[],"reemit_notes":[],"warnings":[]}';
  // measured on engine 1.22.0: an --only name that matches nothing (task-3-report.md)
  NO_MATCH_JSON = '{"schema":"apply/1","ok":false,"error":"no convertible instances found (no #convert rule matched a .dfm instance, or --only filtered everything out)",' +
                  '"refused":false,"reason":"","rule_errors":[],"edits_count":0}';
  UNKNOWN_HINT = ' -- --only asked for Label1, Label3; the form may have changed since the IDE request -- re-send it';
  REFUSED_ONLY = '{"schema":"apply/1","ok":false,"refused":true,"reason":"#unuse DBTables would leave 1 unconverted instance(s) of TTable -- unit not changed",' +
                 '"rule_errors":[],"edits_count":0}';
  TWO_ROWS = 2;
  IDX_LABEL_ROW = 1;
var
  Dir   : string;
  AllDir: string;
  LPas  : string;
  LRows : TArray<TConvertRow>;
  Calls : TArray<string>;   // "<book>|<only joined by ,>" per apply call
  Index : TIndexFn;
  Apply : TApplyOnlyFn;
  Scope : TScopeFn;
  Whole  : TScopeFn;
  Refuse : TApplyOnlyFn;
  NoMatch: TApplyOnlyFn;

  function Describe(const R: TArray<TConvertRow>): string;
  var
    L: TArray<string>;
  begin
    SetLength(L, Length(R));
    for var I: Integer:= 0 to High(R) do
      L[I]:= Format('[%s %s %s | %s]', [ExtractFileName(R[I].Book), ConvertStatusText(R[I].Status), R[I].Backup, R[I].Note]);
    Result:= string.Join(' ', L);
  end;

  // An apply that touches nothing and answers AJson with exit 1.
  function Answer(const AJson: string): TApplyOnlyFn;
  begin
    Result:= function(const AUnitPas, ARulesFile: string; const AOnly: TArray<string>; out AJson2: string): Integer
      begin
        AJson2:= AJson;
        Result:= 1;
      end;
  end;

  // The whole-unit scope: today's behaviour, no --only.
  function WholeUnit: TScopeFn;
  begin
    Result:= function(const AUnitPas, ABook: string; out ANames: TArray<string>): Boolean
      begin
        ANames:= nil;
        Result:= False;
      end;
  end;

  procedure WriteUnit(const APas: string);
  begin
    TFile.WriteAllText(APas, ORIG, TEncoding.ASCII);
    TFile.WriteAllText(ChangeFileExt(APas, '.dfm'), 'object F: TF' + sLineBreak + 'end' + sLineBreak, TEncoding.ASCII);
  end;

begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'c12scope-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    LPas:= TPath.Combine(Dir, 'F.pas');
    WriteUnit(LPas);
    Whole  := WholeUnit();
    Refuse := Answer(REFUSED_ONLY);
    NoMatch:= Answer(NO_MATCH_JSON);
    Index:= function(out AOutput: string): Integer
      begin
        AOutput:= '';
        Result:= 0;
      end;
    Apply:= function(const AUnitPas, ARulesFile: string; const AOnly: TArray<string>; out AJson: string): Integer
      begin
        Calls:= Calls + [ExtractFileName(ARulesFile) + '|' + string.Join(',', AOnly)];
        TFile.WriteAllText(AUnitPas, 'CONVERTED', TEncoding.ASCII);
        AJson := OK_JSON;
        Result:= 0;
      end;
    Scope:= function(const AUnitPas, ABook: string; out ANames: TArray<string>): Boolean
      begin
        Result:= True;
        if SameText(ExtractFileName(ABook), 'Label.rules') then
          ANames:= ['Label1', 'Label3']
        else
          ANames:= nil;
      end;
    Calls:= nil;
    LRows:= RunConversionUnits([LPas], ['Button.rules', 'Label.rules'], Apply, Index, Scope, nil, nil);
    var LNoBackup: Boolean:= (Length(LRows) = TWO_ROWS) and (LRows[0].Backup = '') and (LRows[0].BackupDfm = '');
    Check('runner.scope.out.of.scope.no.call', LNoBackup and (LRows[0].Status = csOutOfScope)
      and (LRows[0].Note = 'no in-scope instance of this book''s From types on the unit') and (Length(Calls) = 1), Describe(LRows) + string.Join(';', Calls));
    Check('runner.scope.only.reaches.apply', (Length(Calls) = 1) and (Calls[0] = 'Label.rules|Label1,Label3'), string.Join(';', Calls));
    Check('runner.scope.converted.note', (Length(LRows) = TWO_ROWS) and (LRows[IDX_LABEL_ROW].Status = csConverted)
      and (LRows[IDX_LABEL_ROW].Note = '--only 2 instance(s): Label1, Label3; 2 edit(s), 0 remaining for manual work'), Describe(LRows));
    Check('runner.scope.status.text', ConvertStatusText(csOutOfScope) = 'skipped -- not in scope');

    // whole-unit scope function: today's behaviour, no --only, the plain note
    WriteUnit(LPas);
    Calls:= nil;
    LRows:= RunConversionUnits([LPas], ['Button.rules'], Apply, Index,
      Whole, nil, nil);
    Check('runner.scope.whole.unit', (Length(Calls) = 1) and (Calls[0] = 'Button.rules|') and (Length(LRows) = 1) and (LRows[0].Status = csConverted)
      and (LRows[0].Note = '2 edit(s), 0 remaining for manual work'), Describe(LRows));

    // every book out of scope: no backup survives, the unit is untouched (own folder, B4)
    AllDir:= TPath.Combine(Dir, 'allout');
    TDirectory.CreateDirectory(AllDir);
    WriteUnit(TPath.Combine(AllDir, 'F.pas'));
    Calls:= nil;
    LRows:= RunConversionUnits([TPath.Combine(AllDir, 'F.pas')], ['Button.rules'], Apply, Index, Scope, nil, nil);
    Check('runner.scope.all.out.drops.backup', (Length(LRows) = 1) and (LRows[0].Status = csOutOfScope) and (Length(Calls) = 0)
      and (TFile.ReadAllText(TPath.Combine(AllDir, 'F.pas')) = ORIG) and (Length(TDirectory.GetFiles(AllDir, 'F.*.BCK*')) = 0), Describe(LRows));

    // the engine's --only refusal gets no hint
    WriteUnit(LPas);
    LRows:= RunConversionUnits([LPas], ['Label.rules'],
      Refuse, Index, Scope, nil, nil);
    Check('runner.scope.refused.hint', (Length(LRows) = 1) and (LRows[0].Status = csRefused)
      and (Pos(' -- convert all ', LRows[0].Note) = 0) and (Pos('--only asked for', LRows[0].Note) = 0), Describe(LRows));
    // an unscoped refusal never gets the hint: the reason is not about a scope
    WriteUnit(LPas);
    LRows:= RunConversionUnits([LPas], ['Label.rules'],
      Refuse, Index,
      Whole, nil, nil);
    Check('runner.scope.unscoped.refusal.no.hint', (Length(LRows) = 1) and (LRows[0].Status = csRefused) and (Pos(' -- convert all ', LRows[0].Note) = 0), Describe(LRows));
    // an --only that matched nothing stays a failure (restored), and says what was asked
    WriteUnit(LPas);
    LRows:= RunConversionUnits([LPas], ['Label.rules'],
      NoMatch, Index, Scope, nil, nil);
    Check('runner.scope.unknown.name.hint', (Length(LRows) = 1) and (LRows[0].Status = csFailedRestored) and LRows[0].Note.EndsWith(UNKNOWN_HINT)
      and (TFile.ReadAllText(LPas) = ORIG), Describe(LRows));
    // Fix wave Minor 2: the job binds the hint to its scope; an empty tail drops it.
    WriteUnit(LPas);
    LRows:= RunConversionUnits([LPas], ['Label.rules'],
      NoMatch, Index, Scope, nil, nil, False, False,
      function(const AOnly: TArray<string>): string
      begin
        Result:= '';
      end);
    Check('runner.scope.hint.injected.empty', (Length(LRows) = 1) and (LRows[0].Status = csFailedRestored) and (Pos('re-send', LRows[0].Note) = 0)
      and (TFile.ReadAllText(LPas) = ORIG), Describe(LRows));
    WriteUnit(LPas);
    LRows:= RunConversionUnits([LPas], ['Label.rules'],
      function(const AUnitPas, ARulesFile: string; out AJson: string): Integer
      begin
        AJson:= NO_MATCH_JSON;
        Result:= 1;
      end, Index, nil, nil);
    Check('runner.scope.unscoped.no.match.no.hint', (Length(LRows) = 1) and (LRows[0].Status = csFailedRestored) and (Pos('--only asked', LRows[0].Note) = 0), Describe(LRows));
    // An engine 1.25.1+ edit-set refusal with edits_count 0 on a scoped run is NOT an
    // unmatched --only name: no "re-send it" hint (apply-guard fix wave, item 1).
    WriteUnit(LPas);
    LRows:= RunConversionUnits([LPas], ['Label.rules'],
      Answer('{"schema":"apply/1","ok":false,"error":"refused 3 edit(s) to F.dfm -- overlapping delete ranges (an engine defect) -- unit not changed, nothing written",' +
        '"refused":false,"reason":"","rule_errors":[],"edits_count":0}'), Index, Scope, nil, nil);
    Check('runner.editset.scoped.no.hint', (Length(LRows) = 1) and (Pos('re-send', LRows[0].Note) = 0) and (Pos('--only asked', LRows[0].Note) = 0)
      and (Pos('engine refused the unit as an engine defect', LRows[0].Note) > 0), Describe(LRows));
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end;

{ C12 Task 3, ruling B5: the scope binds the request's unit ONLY, and the job's
  scope function (ScopedNamesForBookFile) turns an unreadable book into NO name. }
procedure TestScopeForUnit;
const
  LABEL_BOOK = '#convert TLabel -> TStaticText' + sLineBreak;
  EDIT_BOOK  = '#convert TEdit -> TcxTextEdit' + sLineBreak;
var
  Sc      : TConvertScope;
  Inst    : TDfmInstance;
  Names   : TArray<string>;
  BookDir : string;
  BookPath: string;
begin
  Inst:= Default(TDfmInstance);
  Inst.Name    := 'Label1';
  Inst.TypeName:= 'TLabel';
  Sc:= Default(TConvertScope);
  Sc.Kind     := skSelected;
  Sc.UnitPas  := 'P\U.pas'; // relative: ScopedNamesForUnit expands both sides alike
  Sc.Instances:= [Inst];
  Check('scope.unit.own.unit.scoped', ScopedNamesForUnit(Sc, 'p\u.PAS', LABEL_BOOK, Names) and (string.Join(',', Names) = 'Label1'), string.Join(',', Names));
  Check('scope.unit.own.unit.other.book', ScopedNamesForUnit(Sc, 'P\U.pas', EDIT_BOOK, Names) and (Length(Names) = 0), string.Join(',', Names));
  Check('scope.unit.other.unit.whole', not ScopedNamesForUnit(Sc, 'P\V.pas', LABEL_BOOK, Names) and (Length(Names) = 0));
  Check('scope.unit.whole.unit.scope', not ScopedNamesForUnit(Default(TConvertScope), 'P\U.pas', LABEL_BOOK, Names) and (Length(Names) = 0));
  // the job's scope function reads the BOOK FILE: an unreadable book scopes to no name
  // (an out-of-scope row), never to a whole-unit apply
  BookDir:= TPath.Combine(TPath.GetTempPath, 'c12book-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(BookDir);
  try
    BookPath:= TPath.Combine(BookDir, 'Label.rules');
    TFile.WriteAllText(BookPath, LABEL_BOOK, TEncoding.ASCII);
    Check('scope.book.file.read', ScopedNamesForBookFile(Sc, 'P\U.pas', BookPath, Names) and (string.Join(',', Names) = 'Label1'), string.Join(',', Names));
    Check('scope.book.file.unreadable.out.of.scope', ScopedNamesForBookFile(Sc, 'P\U.pas', TPath.Combine(BookDir, 'Missing.rules'), Names) and (Length(Names) = 0),
      string.Join(',', Names));
    Check('scope.book.file.other.unit.whole', not ScopedNamesForBookFile(Sc, 'P\V.pas', TPath.Combine(BookDir, 'Missing.rules'), Names) and (Length(Names) = 0));
  finally
    TDirectory.Delete(BookDir, True);
  end; // try
end;

{ C12 Task 3: --only against the REAL engine (spec E9). Two labels, the book
  converts TLabel, --only names one: that one converts, the other stays. Then
  MEASURES what the engine does with a name that matches no instance (feeds the
  engine ask N3) -- the outcome is printed as a MEASURE line, and only the
  no-edit part is asserted. Fixture conventions copied from TestConvertRunnerLive. }
procedure TestRunnerLiveOnly;
const
  JSON_HEAD_CHARS = 600;
var
  Exe, Dir, Db, Dpr, Pas, Dfm, Book, Output, LJson, LDfm, LPasText: string;
  Eng  : TEngineAdapter;
  LCode: Integer;
  LRow : TApplyRow;  // dl:ok duplicate-code@3a3a -- REVIEWED 2026-10-06 the live-runner prologue (ResolveExe / Skip / temp Dir / fixture paths) is copied from TestConvertRunnerLive on purpose (controller ruling R5); the .dpr writer is already shared (WriteFixDpr)
begin
  Exe:= ResolveExe;
  if (Exe = '') or not TFile.Exists(LibWin64) then
  begin
    Skip('runner.live.only', 'exe or library-Win64 absent');
    Exit;
  end;
  Dir:= TPath.Combine(TPath.GetTempPath, 'convrunner-only-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    Dpr := TPath.Combine(Dir, 'Fix.dpr');
    Pas := TPath.Combine(Dir, 'FixUnit.pas');
    Dfm := TPath.Combine(Dir, 'FixUnit.dfm');
    Book:= TPath.Combine(Dir, 'Fix.rules');
    Db  := TPath.Combine(Dir, 'Fix.sqlite');
    WriteFixDpr(Dpr);
    TFile.WriteAllText(Pas, 'unit FixUnit;' + sLineBreak + sLineBreak + 'interface' + sLineBreak + sLineBreak + 'uses' + sLineBreak +
      '  Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, System.Classes;' + sLineBreak + sLineBreak + 'type' + sLineBreak +
      '  TFixForm = class(TForm)' + sLineBreak + '    Label1: TLabel;' + sLineBreak + '    Label2: TLabel;' + sLineBreak + '  end;' + sLineBreak + sLineBreak +
      'var' + sLineBreak + '  FixForm: TFixForm;' + sLineBreak + sLineBreak + 'implementation' + sLineBreak + sLineBreak + '{$R *.dfm}' + sLineBreak + sLineBreak +
      'end.' + sLineBreak, TEncoding.ASCII);
    TFile.WriteAllText(Dfm, 'object FixForm: TFixForm' + sLineBreak + '  Left = 0' + sLineBreak + '  Top = 0' + sLineBreak + '  Caption = ''Fix''' + sLineBreak +
      '  object Label1: TLabel' + sLineBreak + '    Left = 8' + sLineBreak + '    Top = 8' + sLineBreak + '    Caption = ''one''' + sLineBreak + '  end' + sLineBreak +
      '  object Label2: TLabel' + sLineBreak + '    Left = 8' + sLineBreak + '    Top = 32' + sLineBreak + '    Caption = ''two''' + sLineBreak + '  end' + sLineBreak +
      'end' + sLineBreak, TEncoding.ASCII);
    TFile.WriteAllText(Book, '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls' + sLineBreak + '#link Caption <- Caption' + sLineBreak +
      '#link Left <- Left' + sLineBreak + '#link Top <- Top' + sLineBreak, TEncoding.ASCII);
    Eng:= TEngineAdapter.Create(Exe, [Db, LibWin64]);
    try
      Check('runner.live.only.index', Eng.IndexProject(Dpr, Db, Output) = 0, Output);
      LCode:= Eng.ApplyConversion(Pas, Book, [Db, LibWin64], ['Label1'], LJson);
      LRow := ParseApplyJson(LJson, APPLY_FEATURES_ALL);
      LDfm := TFile.ReadAllText(Dfm);
      Check('runner.live.only.converts.named', (LCode = 0) and LRow.Ok and (Pos('Label1: TStaticText', LDfm) > 0), Copy(LJson, 1, JSON_HEAD_CHARS));
      Check('runner.live.only.leaves.other', Pos('Label2: TLabel', LDfm) > 0, LDfm);
      LPasText:= TFile.ReadAllText(Pas);
      Check('runner.live.only.pas.partial', (Pos('Label1: TStaticText', LPasText) > 0) and (Pos('Label2: TLabel', LPasText) > 0), LPasText);
      // convert-apply patches at the index's line ranges: reindex the changed unit first (R5)
      Check('runner.live.only.reindex', Eng.IndexProject(Dpr, Db, Output) = 0, Output);
      // MEASURED FOR N3 -- the outcome goes into the task report, whatever it is:
      LCode:= Eng.ApplyConversion(Pas, Book, [Db, LibWin64], ['NoSuchName'], LJson);
      LRow := ParseApplyJson(LJson, APPLY_FEATURES_ALL);
      Writeln(Format('MEASURE runner.live.only.unknown.name: exit=%d ok=%s refused=%s edits=%d remaining=%d reason=%s',
        [LCode, BoolToStr(LRow.Ok, True), BoolToStr(LRow.Refused, True), LRow.EditsCount, Length(LRow.Remainder), LRow.Error]));
      Writeln('MEASURE runner.live.only.unknown.name.json: ', StringReplace(Copy(LJson, 1, JSON_HEAD_CHARS), sLineBreak, ' ', [rfReplaceAll]));
      Check('runner.live.only.unknown.name.no.edit', Pos('Label2: TLabel', TFile.ReadAllText(Dfm)) > 0);
    finally
      Eng.Free;
    end; // try
  finally
    TDirectory.Delete(Dir, True);
  end; // try
end; // procedure

{ Work list over apply/1 pas_uses[] (editor-1270 Task 3). Real capture
    fixtures\apply1270\apply-pas-uses-1270.json (its _note gives the command and the
    engine sha): 2 unmapped, 1 not-rewritten, 1 mapped, 1 same-name, 2 global-dangling
    on Unit1.pas, engine order Caption, Click, Kind, NumGlyphs, Spacing, bkOK, TBitBtnKind. }
const
  WORK_FIX_DIR   = 'C:\fix\';  // dl:ok hardcoded-absolute-path@416c -- REVIEWED 2026-10-11 text only: the Work list tests touch no file
  WORK_REAL_ROWS = 7;
  WORK_PAIR_N    = 2;  // unmapped rows, global rows, mapped + same-name rows in the real capture
  WORK_KIND_ROW  = 2;  // Rows[] index of BitBtn1.Kind (unmapped, line 28)
  WORK_KIND_LINE = 28;
  WORK_SHOWN_N   = 5;  // the real capture's work rows (and its BitBtn1 rows)
  WORK_RUN_OLD   = 1;
  WORK_RUN_NEW   = 2;

function WorkRow(const AUnit, AInstance, AMember, AStatus: string; ARunId: Integer = WORK_RUN_OLD): TPasUseRow;
begin
  Result:= Default(TPasUseRow);
  Result.RunId   := ARunId;
  Result.UnitPas := AUnit;
  Result.Instance:= AInstance;
  Result.Member  := AMember;
  Result.Status  := AStatus;
end;

function WorkKeys(const ARows: TArray<TPasUseRow>): string;
var
  LParts: TArray<string>;
begin
  LParts:= nil;
  for var LRow: TPasUseRow in ARows do
    LParts:= LParts + [LRow.Member];
  Result:= string.Join(',', LParts);
end;

function StatusCount(const ARows: TArray<TPasUseRow>; const AStatus: string): Integer;
begin
  Result:= 0;
  for var LRow: TPasUseRow in ARows do
    if LRow.Status = AStatus then
      Inc(Result);
end;

function WorkRealRows: TArray<TPasUseRow>;
begin
  Result:= ParseApplyJson(Apply1270Fixture('apply-pas-uses-1270.json'), APPLY_FEATURES_ALL).PasUses;
end;

procedure TestWorkListParse;
var
  Rows : TArray<TPasUseRow>;
  Kind : TPasUseRow;
  Glob : TArray<string>;
  Who  : Boolean;
  Where: Boolean;
  Count: Boolean;
begin
  // worklist.parse.real -- through ParseApplyJson, gated on afPasUses.
  Rows := WorkRealRows;
  Count:= (StatusCount(Rows, PAS_USE_UNMAPPED) = WORK_PAIR_N) and (StatusCount(Rows, PAS_USE_GLOBAL_DANGLING) = WORK_PAIR_N);
  Who  := (StatusCount(Rows, PAS_USE_NOT_REWRITTEN) = 1) and (StatusCount(Rows, PAS_USE_MAPPED) = 1) and (StatusCount(Rows, PAS_USE_SAME_NAME) = 1);
  Check('worklist.parse.real', (Length(Rows) = WORK_REAL_ROWS) and Count and Who, IntToStr(Length(Rows)) + ' rows: ' + WorkKeys(Rows));
  if Length(Rows) = WORK_REAL_ROWS then
  begin
    Kind := Rows[WORK_KIND_ROW];
    Who  := (Kind.Instance = 'BitBtn1') and (Kind.Member = 'Kind') and (Kind.FromType = 'TBitBtn') and (Kind.ToType = 'TPanel');
    Where:= (Kind.DeclaringUnit = 'Vcl.Buttons') and (Kind.DeclaredIn = 'TBitBtn') and (Kind.UnitPas = 'Unit1.pas');
    Count:= (Length(Kind.Lines) = 1) and (Kind.Lines[0] = WORK_KIND_LINE) and (Kind.Count = 1);
    Check('worklist.parse.real.fields', Who and Where and Count and (Kind.Kind = 'property'), Kind.Member + ' ' + Kind.UnitPas);
    Check('worklist.member.row', string.Join('|', RowDisplay(Kind)) = 'Unit1.pas|BitBtn1|TBitBtn -> TPanel|Kind|property|unmapped|28|Vcl.Buttons.TBitBtn',
      string.Join('|', RowDisplay(Kind)));
  end;
  Check('worklist.parse.gated', Length(ParseApplyJson(Apply1270Fixture('apply-pas-uses-1270.json'), [afUsesReconcile]).PasUses) = 0);
  Who  := StatusCount(ParseApplyJson(Apply1270Fixture('apply-cast-site-1270.json'), APPLY_FEATURES_ALL).PasUses, PAS_USE_CAST_REFUSED) = 1;
  Where:= StatusCount(ParseApplyJson(Apply1270Fixture('apply-uses-1270.json'), APPLY_FEATURES_ALL).PasUses, PAS_USE_GLOBAL_DANGLING) = WORK_PAIR_N;
  Check('worklist.parse.other.captures', Who and Where);

  // worklist.global.row -- instance '' renders as a global.
  Glob:= nil;
  for var LRow: TPasUseRow in Rows do
    if LRow.Member = 'bkOK' then
      Glob:= RowDisplay(LRow);
  // Engine 1.28.2 (59d101d1): the capture now classifies bkOK as kind enum-value.
  Check('worklist.global.row', string.Join('|', Glob) = 'Unit1.pas|' + WORK_GLOBAL_INSTANCE + '|' + WORK_GLOBAL_PAIR + '|bkOK|enum-value|global-dangling|26|Vcl.Buttons',
    string.Join('|', Glob));
  Check('worklist.columns', string.Join('|', WorkColumns) = 'Unit|Instance|From -> To|Member|Kind|Status|Lines|Declared in', string.Join('|', WorkColumns));
end;

procedure TestWorkListSortFilter;
var
  Sorted: TArray<TPasUseRow>;
  Mixed : TArray<TPasUseRow>;
  Filter: TWorkFilter;
  Work  : Boolean;
  Plain : Boolean;
begin
  // worklist.sort.order -- status rank, then unit, globals last within a unit, then member.
  Sorted:= WorkRealRows;
  SortRows(Sorted);
  Check('worklist.sort.order', WorkKeys(Sorted) = 'Kind,NumGlyphs,bkOK,TBitBtnKind,Spacing,Click,Caption', WorkKeys(Sorted));
  Mixed:= [WorkRow('B.pas', '', 'G1', PAS_USE_UNMAPPED), WorkRow('B.pas', 'X', 'Z9', PAS_USE_UNMAPPED),
    WorkRow('A.pas', 'X', 'Y', 'brand-new-status'), WorkRow('a.pas', '', 'G0', PAS_USE_UNMAPPED),
    WorkRow('A.pas', 'X', 'Y', PAS_USE_CAST_REFUSED), WorkRow('A.pas', 'b', 'M', PAS_USE_UNMAPPED)];
  SortRows(Mixed);
  Check('worklist.sort.globals.last.unknown.last', WorkKeys(Mixed) = 'M,G0,Z9,G1,Y,Y', WorkKeys(Mixed));
  Check('worklist.sort.unknown.status.last', (Length(Mixed) > 0) and (Mixed[High(Mixed)].Status = 'brand-new-status'));

  // worklist.filter.default.work.only
  Check('worklist.filter.default.work.only', WorkKeys(FilterRows(Sorted, DefaultWorkFilter)) = 'Kind,NumGlyphs,bkOK,TBitBtnKind,Spacing',
    WorkKeys(FilterRows(Sorted, DefaultWorkFilter)));
  Check('worklist.default.statuses', string.Join(',', DefaultWorkFilter.Statuses) = 'unmapped,global-dangling,cast-refused,not-rewritten,' + WORK_STATUS_OTHER);
  Check('worklist.filter.entries', string.Join(',', WorkFilterEntries) = 'unmapped,global-dangling,cast-refused,not-rewritten,same-name,mapped,(other)');
  Check('worklist.statuses.six', string.Join(',', WorkStatuses) = 'unmapped,global-dangling,cast-refused,not-rewritten,same-name,mapped');
  Work := IsWorkStatus('UNMAPPED') and IsWorkStatus(PAS_USE_NOT_REWRITTEN);
  Plain:= not IsWorkStatus(PAS_USE_SAME_NAME) and not IsWorkStatus('brand-new-status');
  Check('worklist.is.work', Work and Plain);
  Work := (WorkStyleOf(PAS_USE_UNMAPPED) = wsBoldRed) and (WorkStyleOf(PAS_USE_GLOBAL_DANGLING) = wsBoldRed);
  Plain:= (WorkStyleOf(PAS_USE_CAST_REFUSED) = wsBold) and (WorkStyleOf(PAS_USE_NOT_REWRITTEN) = wsBold) and (WorkStyleOf(PAS_USE_MAPPED) = wsPlain);
  Check('worklist.style', Work and Plain);

  // worklist.filter.unit -- one run over two units.
  Mixed:= [WorkRow(WORK_FIX_DIR + 'A.pas', 'X', 'Y', PAS_USE_UNMAPPED), WorkRow(WORK_FIX_DIR + 'B.pas', 'X', 'Z', PAS_USE_MAPPED),
    WorkRow(WORK_FIX_DIR + 'a.PAS', '', 'G', PAS_USE_GLOBAL_DANGLING)];
  Filter:= Default(TWorkFilter);
  Filter.UnitPas:= WORK_FIX_DIR + 'A.pas';
  Check('worklist.filter.unit', WorkKeys(FilterRows(Mixed, Filter)) = 'Y,G', WorkKeys(FilterRows(Mixed, Filter)));
  Check('worklist.filter.all', WorkKeys(FilterRows(Mixed, Default(TWorkFilter))) = 'Y,Z,G');
  Check('worklist.units', string.Join(',', WorkUnits(Mixed)) = WORK_FIX_DIR + 'A.pas,' + WORK_FIX_DIR + 'B.pas', string.Join(',', WorkUnits(Mixed)));

  // worklist.filter.text -- member or instance, case-insensitive; globals too.
  Filter:= Default(TWorkFilter);
  Filter.Text:= 'glyph';
  Check('worklist.filter.text', WorkKeys(FilterRows(Sorted, Filter)) = 'NumGlyphs', WorkKeys(FilterRows(Sorted, Filter)));
  Filter.Text:= 'BITBTN1';
  Check('worklist.filter.text.instance', Length(FilterRows(Sorted, Filter)) = WORK_SHOWN_N, WorkKeys(FilterRows(Sorted, Filter)));
  Filter.Text:= 'K';
  Filter.Statuses:= [PAS_USE_GLOBAL_DANGLING];
  Check('worklist.filter.text.and.status', WorkKeys(FilterRows(Sorted, Filter)) = 'bkOK,TBitBtnKind', WorkKeys(FilterRows(Sorted, Filter)));

  // Fix round 1: a status outside the six is never invisible; nothing checked shows nothing.
  Mixed:= [WorkRow('A.pas', 'X', 'New', 'brand-new-status'), WorkRow('A.pas', 'X', 'Blank', ''),
    WorkRow('A.pas', 'X', 'Map', PAS_USE_MAPPED), WorkRow('A.pas', 'X', 'Un', PAS_USE_UNMAPPED)];
  Check('worklist.filter.other.default.shown', WorkKeys(FilterRows(Mixed, DefaultWorkFilter)) = 'New,Blank,Un', WorkKeys(FilterRows(Mixed, DefaultWorkFilter)));
  Check('worklist.filter.other.only', WorkKeys(FilterRows(Mixed, WorkFilterOf([WORK_STATUS_OTHER], '', ''))) = 'New,Blank',
    WorkKeys(FilterRows(Mixed, WorkFilterOf([WORK_STATUS_OTHER], '', ''))));
  Check('worklist.filter.none.checked.empty', Length(FilterRows(Mixed, WorkFilterOf(nil, '', ''))) = 0, WorkKeys(FilterRows(Mixed, WorkFilterOf(nil, '', ''))));
  Check('worklist.filter.of.fields', (WorkFilterOf([PAS_USE_MAPPED], 'A.pas', '  x ').Text = 'x') and (WorkFilterOf([PAS_USE_MAPPED], 'A.pas', '').UnitPas = 'A.pas'));
end;

procedure TestWorkListSummaryMerge;
const
  BAD_JSON = '[1, "x", null, {"member":"M1","status":"unmapped","lines":"12","count":"3"},'
    + ' {"member":"M2","instance":7,"lines":[5,"a",7],"count":2,"status":["x"]}, []]';
  BAD_DOC  = '{"schema":"apply/1","ok":true,"pas_uses":{"member":"x"}}';
  // Fix round 1: numbers that are not Integers (TJSONNumber.AsInt RAISES on these).
  BAD_NUMS = '[{"member":"F","lines":[12.5, 1e3, 99999999999, 4],"count":12.5},'
    + ' {"member":"E","lines":1e3,"count":1e3}, {"member":"H","lines":[4],"count":99999999999}]';
  NUM_LINE = 4;
  NUM_ROWS = 3;
  BAD_RUN  = 3;
  BAD_LINE = 7;
var
  Rows  : TArray<TPasUseRow>;
  Arr   : TJSONArray;
  Bad   : TArray<TPasUseRow>;
  Nums  : TArray<TPasUseRow>;
  Raised: Boolean;
  Kept  : Boolean;
  Lines : Boolean;
  Merged: TArray<TPasUseRow>;
begin
  Rows:= WorkRealRows;
  Check('worklist.summary.counts', WorkListSummary(Rows) = '5 to work on (2 unmapped, 2 global, 0 cast-refused, 1 not-rewritten), 2 mapped / same-name',
    WorkListSummary(Rows));
  Check('worklist.summary.empty.rows', WorkListSummary(nil) = '0 to work on (0 unmapped, 0 global, 0 cast-refused, 0 not-rewritten), 0 mapped / same-name',
    WorkListSummary(nil));
  Check('worklist.summary.no.converted', WorkListSummary(nil, wlsNoConverted) = 'no work list (no unit converted)', WorkListSummary(nil, wlsNoConverted));
  Check('worklist.summary.no.capability', WorkListSummary(Rows, wlsNoCapability) = 'no work list (engine has no pas_uses)', WorkListSummary(Rows, wlsNoCapability));
  Check('worklist.summary.no.run', WorkListSummary(nil, wlsNoRun) = WORK_NO_RUN);
  Check('worklist.summary.other.counted', WorkListSummary([WorkRow('A.pas', 'X', 'N', 'brand-new-status'), WorkRow('A.pas', 'X', 'B', ''),
    WorkRow('A.pas', 'X', 'U', PAS_USE_UNMAPPED)]) = '1 to work on (1 unmapped, 0 global, 0 cast-refused, 0 not-rewritten), 0 mapped / same-name, 2 other',
    WorkListSummary([WorkRow('A.pas', 'X', 'N', 'brand-new-status'), WorkRow('A.pas', 'X', 'B', ''), WorkRow('A.pas', 'X', 'U', PAS_USE_UNMAPPED)]));

  // worklist.bad.json.no.raise -- non-objects skipped, wrong types read as nothing.
  Raised:= False;
  Bad   := nil;
  Nums  := nil;
  try
    Arr:= TJSONObject.ParseJSONValue(BAD_JSON) as TJSONArray;
    try
      Bad:= ParsePasUses(Arr, 'U.pas', BAD_RUN);
    finally
      Arr.Free;
    end; // try
    Check('worklist.bad.json.doc.no.raise', (ParseApplyJson(BAD_DOC, APPLY_FEATURES_ALL).Ok) and (Length(ParseApplyJson(BAD_DOC, APPLY_FEATURES_ALL).PasUses) = 0));
    Check('worklist.bad.json.nil.array', Length(ParsePasUses(nil, 'U.pas', WORK_RUN_OLD)) = 0);
    Arr:= TJSONObject.ParseJSONValue(BAD_NUMS) as TJSONArray;
    try
      Nums:= ParsePasUses(Arr, 'U.pas', WORK_RUN_OLD);
    finally
      Arr.Free;
    end; // try
  except
    on Exception do
      Raised:= True; // catch-and-check: the next Check fails when anything raised
  end; // try
  Check('worklist.bad.json.no.raise', (not Raised) and (Length(Bad) = WORK_PAIR_N), IntToStr(Length(Bad)));
  Check('worklist.json.numbers.no.raise', (not Raised) and (Length(Nums) = NUM_ROWS), IntToStr(Length(Nums)));
  if Length(Nums) = NUM_ROWS then
  begin
    Kept := (Length(Nums[0].Lines) = 1) and (Nums[0].Lines[0] = NUM_LINE) and (Nums[0].Count = 1);
    Lines:= (Length(Nums[1].Lines) = 0) and (Nums[1].Count = 0) and (Nums[High(Nums)].Count = 1);
    Check('worklist.json.numbers.skipped', Kept and Lines, Format('%d lines, count %d / %d', [Length(Nums[0].Lines), Nums[0].Count, Nums[High(Nums)].Count]));
  end;
  if Length(Bad) = WORK_PAIR_N then
  begin
    Kept := (Bad[0].Member = 'M1') and (Bad[0].Status = PAS_USE_UNMAPPED) and (Bad[0].UnitPas = 'U.pas') and (Bad[0].RunId = BAD_RUN);
    Lines:= (Length(Bad[0].Lines) = 0) and (Bad[0].Count = 0);
    Check('worklist.bad.json.kept', Kept and Lines);
    Lines:= (Length(Bad[1].Lines) = WORK_PAIR_N) and (Bad[1].Lines[1] = BAD_LINE) and (Bad[1].Count = WORK_PAIR_N);
    Check('worklist.bad.json.lines.numbers.only', Lines and (Bad[1].Instance = '') and (Bad[1].Status = ''));
    Check('worklist.bad.json.renders', Length(RowDisplay(Bad[0])) = Length(WorkColumns));
  end;

  // worklist.replace.on.new.run -- a new run never mixes with the old one.
  Merged:= MergeRun([WorkRow('A.pas', 'X', 'Old1', PAS_USE_UNMAPPED), WorkRow('A.pas', 'X', 'Old2', PAS_USE_UNMAPPED)],
    [WorkRow('A.pas', 'X', 'New1', PAS_USE_UNMAPPED, WORK_RUN_NEW)], WORK_RUN_NEW);
  Check('worklist.replace.on.new.run', WorkKeys(Merged) = 'New1', WorkKeys(Merged));
  Check('worklist.replace.on.empty.run', Length(MergeRun([WorkRow('A.pas', 'X', 'Old1', PAS_USE_UNMAPPED)], nil, WORK_RUN_NEW)) = 0);
  Merged:= MergeRun(nil, [WorkRow('A.pas', 'X', 'Stale', PAS_USE_UNMAPPED), WorkRow('A.pas', 'X', 'New', PAS_USE_UNMAPPED, WORK_RUN_NEW)], WORK_RUN_NEW);
  Check('worklist.replace.drops.stale.rows', WorkKeys(Merged) = 'New', WorkKeys(Merged));
end;

{ C-2 (owner decision): a Convert refused before it ran keeps the previous Work list and
  says so on the summary. MarkRefused / WorkRunSummary / RunUnitLabel are pure. }
procedure TestWorkListRefused;
var
  Run : TWorkRun;
  Kept: TWorkRun;
  When: TDateTime;
begin
  When:= EncodeDate(2026, 10, 19) + EncodeTime(14, 5, 9, 0);
  Run:= Default(TWorkRun);
  Run.RunId    := 4;
  Run.State    := wlsRows;
  Run.Rows     := [WorkRow('A.pas', 'X', 'Kind', PAS_USE_UNMAPPED, 4)];
  Run.UnitLabel:= 'A.pas';
  Run.At       := When;
  Check('worklist.refused.label.none', RunUnitLabel(nil) = '');
  Check('worklist.refused.label.one', RunUnitLabel(['C:\p\U1.pas']) = 'U1.pas', RunUnitLabel(['C:\p\U1.pas']));
  Check('worklist.refused.label.many', RunUnitLabel(['C:\p\U1.pas', 'C:\p\U2.pas', 'C:\p\U3.pas']) = 'U1.pas +2 more', RunUnitLabel(['C:\p\U1.pas', 'C:\p\U2.pas', 'C:\p\U3.pas']));
  Check('worklist.refused.not.stale.by.default', (not Run.Refused) and (WorkRunSummary(Run) = WorkListSummary(Run.Rows, wlsRows)), WorkRunSummary(Run));
  Kept:= MarkRefused(Run);
  Check('worklist.refused.keeps.rows', Kept.Refused and (Length(Kept.Rows) = 1) and (Kept.Rows[0].Member = 'Kind') and (Kept.RunId = 4) and (Kept.State = wlsRows));
  Check('worklist.refused.summary', WorkRunSummary(Kept) = WorkListSummary(Run.Rows, wlsRows) + ' -- from the previous run (A.pas, 2026-10-19 14:05:09); the last Convert was refused', WorkRunSummary(Kept));
  Kept:= MarkRefused(Kept);
  Check('worklist.refused.idempotent', Kept.Refused and (Length(Kept.Rows) = 1));
  Run.UnitLabel:= '';
  Run.At       := 0;
  Check('worklist.refused.unknown.parts', Pos('(unknown unit, time unknown); the last Convert was refused', WorkRunSummary(MarkRefused(Run))) > 0, WorkRunSummary(MarkRefused(Run)));
  // With no earlier run there is nothing to call stale.
  Kept:= Default(TWorkRun);
  Kept.State:= wlsNoRun;
  Check('worklist.refused.no.run.unchanged', (not MarkRefused(Kept).Refused) and (WorkRunSummary(MarkRefused(Kept)) = WORK_NO_RUN), WorkRunSummary(MarkRefused(Kept)));
  // A run without capability / converted units is a run too: refused says so.
  Kept.State:= wlsNoConverted;
  Check('worklist.refused.no.converted', Pos(WORK_NO_CONVERTED + ' -- from the previous run', WorkRunSummary(MarkRefused(Kept))) = 1, WorkRunSummary(MarkRefused(Kept)));
end;

procedure TestWorkListRunGoTo;
const
  RUN_A      = 4;
  RUN_B      = 5;
  CONV_ROWS  = 3;  // converted, failed-restored, a second converted book on the same unit
  STOP_ROWS  = 2;  // converted, then the castlib stop
  LINE_COUNT = 40;
  SHORT_FILE = 10;
var
  Pas  : TApplyRow;
  Conv : TArray<TConvertRow>;
  Run  : TWorkRun;
  Row  : TPasUseRow;
  GoTo1: TWorkGoTo;
  Unit1: string;
  Only : Boolean;
begin
  // WorkRunOf -- converted rows only, stamped, exact repeats once; the two empty states.
  Pas  := ParseApplyJson(Apply1270Fixture('apply-pas-uses-1270.json'), APPLY_FEATURES_ALL);
  Unit1:= WORK_FIX_DIR + 'Unit1.pas';
  SetLength(Conv, CONV_ROWS);
  Conv[0].UnitPas:= Unit1;
  Conv[0].Status := csConverted;
  Conv[0].Apply  := Pas;
  Conv[1].UnitPas:= WORK_FIX_DIR + 'Unit2.pas';
  Conv[1].Status := csFailedRestored;
  Conv[1].Apply  := Pas;
  Conv[High(Conv)].UnitPas:= Unit1; // a second book on Unit1 reporting the same rows
  Conv[High(Conv)].Status := csConverted;
  Conv[High(Conv)].Apply  := Pas;
  Run:= WorkRunOf(Conv, RUN_A, True);
  Check('worklist.run.of.converted', (Run.State = wlsRows) and (Run.RunId = RUN_A) and (Length(Run.Rows) = WORK_REAL_ROWS), IntToStr(Length(Run.Rows)));
  if Length(Run.Rows) > 0 then
    Check('worklist.run.of.stamped', (Run.Rows[0].UnitPas = Unit1) and (Run.Rows[0].RunId = RUN_A));
  Check('worklist.run.of.no.capability', WorkRunOf(Conv, RUN_A, False).State = wlsNoCapability);
  Conv[0].Status:= csRolledBack;
  Conv[High(Conv)].Status:= csRefused;
  Run:= WorkRunOf(Conv, RUN_B, True);
  Check('worklist.run.of.no.converted', (Run.State = wlsNoConverted) and (Length(Run.Rows) = 0) and (WorkListSummary(Run.Rows, Run.State) = WORK_NO_CONVERTED));

  // worklist.run.of.stopped -- a castlib stop (exit 6) on Unit2 keeps Unit1's converted rows.
  Conv:= nil;
  SetLength(Conv, STOP_ROWS);
  Conv[0].UnitPas:= Unit1;
  Conv[0].Status := csConverted;
  Conv[0].Apply  := Pas;
  Conv[High(Conv)].UnitPas   := WORK_FIX_DIR + 'Unit2.pas';
  Conv[High(Conv)].Status    := csConfigError;
  Conv[High(Conv)].StoppedRun:= True;
  Conv[High(Conv)].Apply     := Pas;
  Run := WorkRunOf(Conv, RUN_B, True);
  Only:= (Run.State = wlsRows) and (Length(Run.Rows) = WORK_REAL_ROWS);
  for var LRow: TPasUseRow in Run.Rows do
    Only:= Only and (LRow.UnitPas = Unit1);
  Check('worklist.run.of.stopped', Only, IntToStr(Length(Run.Rows)) + ' rows');

  // WorkGoTo -- double-click: copy, missing file, past EOF, no line.
  if Length(Pas.PasUses) <> WORK_REAL_ROWS then
    Exit;
  Row:= Pas.PasUses[WORK_KIND_ROW];
  Row.UnitPas:= Unit1;
  GoTo1:= WorkGoTo(Row, True, LINE_COUNT);
  Check('worklist.goto.copy', GoTo1.Ok and (GoTo1.Clip = Unit1 + '(28)') and (GoTo1.Status = 'Copied Unit1.pas(28) to the clipboard -- line 28'),
    GoTo1.Clip + ' / ' + GoTo1.Status);
  GoTo1:= WorkGoTo(Row, False, 0);
  Check('worklist.goto.missing.file', (not GoTo1.Ok) and (GoTo1.Status = Unit1 + ' not found') and (GoTo1.Clip = ''), GoTo1.Status);
  GoTo1:= WorkGoTo(Row, True, SHORT_FILE);
  Check('worklist.goto.past.eof', (not GoTo1.Ok) and (GoTo1.Status = Unit1 + ' has only 10 line(s) -- line 28 is past its end (the file changed since the run)'),
    GoTo1.Status);
  Row.Lines:= nil;
  GoTo1:= WorkGoTo(Row, True, LINE_COUNT);
  Check('worklist.goto.no.line', GoTo1.Ok and (GoTo1.Clip = Unit1) and (Pos('no line', GoTo1.Status) > 0), GoTo1.Status);
end;

{ editor-1270 final fix wave: engine 1.28.2 pas_uses_resolution. The Work list never
    shows a guessed declaring unit as fact. REAL capture
    fixtures\apply1270\apply-pas-uses-resolution-1282.json (its _note: a BARE TLabel book
    on a unit whose uses clause names no StdCtrls unit): Caption same-name and WordWrap
    unmapped, both ambiguous between FMX.StdCtrls and Vcl.StdCtrls, kind ''. The other
    resolutions are HAND-WRITTEN rows to the same contract (RES_JSON). }
procedure TestWorkListResolution;
const
  RES_JSON = '[{"member":"A","kind":"property","declaring_unit":"Vcl.StdCtrls","declared_in":"TLabel","status":"unmapped","resolution":"class-not-found"},'
    + ' {"member":"B","kind":"","declaring_unit":"Vcl.StdCtrls","declared_in":"TLabel","status":"unmapped","resolution":"member-not-found"},'
    + ' {"member":"C","kind":"","declaring_unit":"Vcl.StdCtrls","declared_in":"TLabel","status":"unmapped","resolution":"kind-unknown"},'
    + ' {"member":"D","kind":"property","declaring_unit":"Vcl.StdCtrls","declared_in":"TLabel","status":"mapped","resolution":"resolved"},'
    + ' {"member":"E","declaring_unit":"Vcl.StdCtrls","status":"unmapped","resolution":"brand-new","candidates":["X",5,"Y",null,true]},'
    + ' {"member":5,"kind":1.5,"status":"unmapped","resolution":7,"candidates":"Vcl.StdCtrls"}]';
  // The 1.28.2 capture of the ambiguous case (a bare TLabel book on a unit with no StdCtrls in uses), kept verbatim: the 1.33.0 engine infers
  // Vcl.StdCtrls.TLabel from the .dfm (1.28.3, e6f97f7d) and no longer reproduces it from the Fix project.
  AMBIG_JSON = '[{"instance":"Label1","from_type":"TLabel","to_type":"TPanel","member":"Caption","kind":"","visibility":"","declaring_unit":"","declared_in":"","status":"same-name","lines":[24],"count":1,"resolution":"ambiguous","candidates":["FMX.StdCtrls","Vcl.StdCtrls"]},'
    + '{"instance":"Label1","from_type":"TLabel","to_type":"TPanel","member":"WordWrap","kind":"","visibility":"","declaring_unit":"","declared_in":"","status":"unmapped","lines":[25],"count":1,"resolution":"ambiguous","candidates":["FMX.StdCtrls","Vcl.StdCtrls"]}]';
  RES_CLASS    = 0;
  RES_MEMBER   = 1;
  RES_KIND     = 2;
  RES_RESOLVED = 3;
  RES_OTHER    = 4;
  RES_NUMBER   = 5;
  RES_ROWS     = 6;
  REAL_ROWS    = 2;
  COL_KIND     = 4;
  COL_DECLARED = 7;
  KEY_ROWS     = 2;
var
  Real  : TArray<TPasUseRow>;
  Amb   : TArray<TPasUseRow>;
  Gated : TArray<TPasUseRow>;
  Res   : TArray<TPasUseRow>;
  Arr   : TJSONArray;
  Raised: Boolean;
  Shown : string;
  Conv  : TArray<TConvertRow>;
  Twin  : TPasUseRow;
begin
  // worklist.resolution.resolved -- the real capture: the engine resolved the declaring unit.
  Real:= ParseApplyJson(Apply1270Fixture('apply-pas-uses-resolution-1282.json'), APPLY_FEATURES_ALL).PasUses;
  Shown:= if Length(Real) = REAL_ROWS then string.Join('|', RowDisplay(Real[High(Real)])) else IntToStr(Length(Real)) + ' rows';
  // Engine 1.28.2 (59d101d1) resolution / 1.28.3 (e6f97f7d) convert-class-inferred: on the 1.33.0 pin the real capture RESOLVES (kind property, Vcl.StdCtrls.TLabel).
  Check('worklist.resolution.resolved', Shown = 'Unit1.pas|Label1|TLabel -> TPanel|WordWrap|property|unmapped|25|Vcl.StdCtrls.TLabel', Shown);
  Check('worklist.resolution.resolved.fields', (Length(Real) = REAL_ROWS) and (Real[0].Resolution = 'resolved') and (Length(Real[0].Candidates) = 0)
    and (Real[0].DeclaringUnit = 'Vcl.StdCtrls'));
  // The ambiguous shape, from the verbatim 1.28.2 rows (AMBIG_JSON).
  Arr:= TJSONObject.ParseJSONValue(AMBIG_JSON) as TJSONArray;
  try
    Amb:= ParsePasUses(Arr, 'Unit1.pas', WORK_RUN_OLD);
  finally
    Arr.Free;
  end; // try
  Shown:= if Length(Amb) = REAL_ROWS then string.Join('|', RowDisplay(Amb[High(Amb)])) else IntToStr(Length(Amb)) + ' rows';
  Check('worklist.resolution.ambiguous', Shown = 'Unit1.pas|Label1|TLabel -> TPanel|WordWrap|(unknown)|unmapped|25|ambiguous: FMX.StdCtrls, Vcl.StdCtrls', Shown);
  Check('worklist.resolution.ambiguous.fields', (Length(Amb) = REAL_ROWS) and (Amb[0].Resolution = PAS_RES_AMBIGUOUS)
    and (string.Join(',', Amb[0].Candidates) = 'FMX.StdCtrls,Vcl.StdCtrls'));

  // worklist.resolution.gated.off -- an engine without pas_uses_resolution: resolution and candidates cleared (kind / declaring unit are plain fields).
  Gated:= ParseApplyJson(Apply1270Fixture('apply-pas-uses-resolution-1282.json'), [afPasUses]).PasUses;
  Shown:= if Length(Gated) = REAL_ROWS then string.Join('|', RowDisplay(Gated[High(Gated)])) else IntToStr(Length(Gated)) + ' rows';
  Check('worklist.resolution.gated.off', (Shown = 'Unit1.pas|Label1|TLabel -> TPanel|WordWrap|property|unmapped|25|Vcl.StdCtrls.TLabel') and (Length(Gated) = REAL_ROWS)
    and (Gated[0].Resolution = '') and (Length(Gated[0].Candidates) = 0), Shown);

  Raised:= False;
  Res   := nil;
  try
    Arr:= TJSONObject.ParseJSONValue(RES_JSON) as TJSONArray;
    try
      Res:= ParsePasUses(Arr, 'U.pas', WORK_RUN_OLD);
    finally
      Arr.Free;
    end; // try
  except
    on Exception do
      Raised:= True; // catch-and-check: the next Check fails when anything raised
  end; // try
  Check('worklist.resolution.parse', (not Raised) and (Length(Res) = RES_ROWS), IntToStr(Length(Res)));
  if Length(Res) <> RES_ROWS then
    Exit;
  Check('worklist.resolution.class.not.found', (RowDisplay(Res[RES_CLASS])[COL_DECLARED] = '(class not found)')
    and (RowDisplay(Res[RES_CLASS])[COL_KIND] = 'property'), RowDisplay(Res[RES_CLASS])[COL_DECLARED]);
  Check('worklist.resolution.member.not.found', DeclaredInText(Res[RES_MEMBER]) = '(member not found)', DeclaredInText(Res[RES_MEMBER]));
  Shown:= string.Join('|', RowDisplay(Res[RES_KIND]));
  Check('worklist.resolution.kind.unknown.not.fact', (DeclaredInText(Res[RES_KIND]) = '(kind unknown)')
    and (RowDisplay(Res[RES_KIND])[COL_KIND] = '(unknown)') and (Pos('Vcl.StdCtrls', Shown) = 0), Shown);
  Check('worklist.resolution.resolved.fact', DeclaredInText(Res[RES_RESOLVED]) = 'Vcl.StdCtrls.TLabel', DeclaredInText(Res[RES_RESOLVED]));
  Check('worklist.resolution.other.word', (DeclaredInText(Res[RES_OTHER]) = '(brand-new)') and (string.Join(',', Res[RES_OTHER].Candidates) = 'X,Y'),
    DeclaredInText(Res[RES_OTHER]) + ' / ' + string.Join(',', Res[RES_OTHER].Candidates));
  // worklist.json.number.not.string -- TJSONNumber descends from TJSONString: 5 is not a name.
  Check('worklist.json.number.not.string', (Res[RES_NUMBER].Member = '') and (Res[RES_NUMBER].Kind = '') and (Res[RES_NUMBER].Resolution = '')
    and (Length(Res[RES_NUMBER].Candidates) = 0), Res[RES_NUMBER].Member + '/' + Res[RES_NUMBER].Kind + '/' + Res[RES_NUMBER].Resolution);

  // worklist.run.of.key.resolution -- two books on one unit naming different candidates are two rows.
  if Length(Real) <> REAL_ROWS then
    Exit;
  Twin:= Real[0];
  Twin.Candidates:= ['Vcl.StdCtrls'];
  SetLength(Conv, KEY_ROWS);
  Conv[0].UnitPas:= WORK_FIX_DIR + 'Unit1.pas';
  Conv[0].Status := csConverted;
  Conv[0].Apply.PasUses:= [Real[0]];
  Conv[High(Conv)].UnitPas:= Conv[0].UnitPas;
  Conv[High(Conv)].Status := csConverted;
  Conv[High(Conv)].Apply.PasUses:= [Twin];
  Check('worklist.run.of.key.resolution', Length(WorkRunOf(Conv, WORK_RUN_NEW, True).Rows) = KEY_ROWS, IntToStr(Length(WorkRunOf(Conv, WORK_RUN_NEW, True).Rows)));
end;

{ qualify_fixes[] fixtures (engine 1.31.5, convert_qualify_fix):
    qualify/apply-qualify-both-1315.json      REAL capture: a refused row (outcome inferred + refused, M1 pair on one line)
    qualify/apply-qualify-inferred-1315.json  REAL capture: a converted row with one inferred fix }
function QualifyFixture(const AName: string): string;
begin
  Result:= TFile.ReadAllText(TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), 'fixtures\qualify\' + AName)));
end;

function QualifyBothRow: TApplyRow;
begin
  Result:= ParseApplyJson(QualifyFixture('apply-qualify-both-1315.json'), [afQualifyFix]);
end;

function QualifyInferredRow: TApplyRow;
begin
  Result:= ParseApplyJson(QualifyFixture('apply-qualify-inferred-1315.json'), [afQualifyFix]);
end;

// One fix as a single comparable line: line|current|name|side|outcome|chosen|inference|alternative|suggestion count.
function QualifyFixSig(const AFix: TQualifyFix): string;
begin
  Result:= Format('%d|%s|%s|%s|%s|%s|%s|%s|%d', [AFix.RuleLine, AFix.Current, AFix.Name, AFix.Side, AFix.Outcome, AFix.Chosen,
    AFix.Inference, AFix.Alternative, Length(AFix.Suggestions)]);
end;

// One suggestion as a single comparable line: replacement|candidate|why|alternative.
function QualifySugSig(const ASug: TQualifySuggestion): string;
begin
  Result:= Format('%s|%s|%s|%s', [ASug.Replacement, ASug.Candidate, ASug.Why, ASug.Alternative]);
end;

procedure TestQualifyParseBoth(const ABoth: TApplyRow);
const
  FIX0_SIG = '1|#convert TLabel -> TSolo|TLabel|from|inferred|Vcl.StdCtrls.TLabel|the project framework VCL (Fix.dproj)|add Vcl.StdCtrls to the unit''s uses|2';
  FIX1_SIG = '1|#convert TLabel -> TSolo|TSolo|to|refused|||#use LibA|2';
  SUG00    = '#convert Vcl.StdCtrls.TLabel -> TSolo|Vcl.StdCtrls.TLabel|inferred from the project framework VCL (Fix.dproj)|add Vcl.StdCtrls to the unit''s uses';
  SUG01    = '#convert FMX.StdCtrls.TLabel -> TSolo|FMX.StdCtrls.TLabel|framework mismatch: the project is VCL (Fix.dproj)|add FMX.StdCtrls to the unit''s uses';
  SUG10    = '#convert TLabel -> LibA.TSolo|LibA.TSolo|not in the unit''s uses|#use LibA';
  SUG11    = '#convert TLabel -> LibB.TSolo|LibB.TSolo|not in the unit''s uses|#use LibB';
begin
  Check('qualify.both.fix0', (QualifyFixSig(ABoth.QualifyFixes[0]) = FIX0_SIG)
    and (QualifySugSig(ABoth.QualifyFixes[0].Suggestions[0]) = SUG00)
    and (QualifySugSig(ABoth.QualifyFixes[0].Suggestions[1]) = SUG01), QualifyFixSig(ABoth.QualifyFixes[0]));
  Check('qualify.both.fix1', (QualifyFixSig(ABoth.QualifyFixes[1]) = FIX1_SIG)
    and (QualifySugSig(ABoth.QualifyFixes[1].Suggestions[0]) = SUG10)
    and (QualifySugSig(ABoth.QualifyFixes[1].Suggestions[1]) = SUG11), QualifyFixSig(ABoth.QualifyFixes[1]));
end;

procedure TestQualifyParse;
const
  MALFORMED  = '{"ok":true,"qualify_fixes":[7,{"rule_line":"x","current":5,"suggestions":[3,{"candidate":"A.T"}]}]}';
  NO_KEY     = '{"ok":true,"edits_count":0}';
  BOTH_FIXES = 2;
  INF_EDITS  = 5;
  INF_CURRENT = '#convert TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls';
  INF_REPLACE = '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls';
var
  Both : TApplyRow;
  Inf  : TApplyRow;
  Bad  : TApplyRow;
begin
  Check('qualify.features.of', ApplyFeaturesOf(['CONVERT_QUALIFY_FIX']) = [afQualifyFix]);
  Check('qualify.features.of.none', not (afQualifyFix in ApplyFeaturesOf(['pas_uses'])));
  Both:= QualifyBothRow;
  Check('qualify.both.count', Length(Both.QualifyFixes) = BOTH_FIXES, IntToStr(Length(Both.QualifyFixes)));
  Check('qualify.both.refused', (not Both.Ok) and Both.Refused);
  if Length(Both.QualifyFixes) = BOTH_FIXES then
    TestQualifyParseBoth(Both)
  else
  begin
    Check('qualify.both.fix0', False, 'no fixes');
    Check('qualify.both.fix1', False, 'no fixes');
  end;
  Inf:= QualifyInferredRow;
  Check('qualify.inferred.count', (Length(Inf.QualifyFixes) = 1) and Inf.Ok and (Inf.EditsCount = INF_EDITS), IntToStr(Length(Inf.QualifyFixes)));
  Check('qualify.inferred.fix0', (Length(Inf.QualifyFixes) = 1) and (Inf.QualifyFixes[0].Side = 'from')
    and (Inf.QualifyFixes[0].Current = INF_CURRENT) and (Inf.QualifyFixes[0].Suggestions[0].Replacement = INF_REPLACE));
  Check('qualify.gated.off', (Length(ParseApplyJson(QualifyFixture('apply-qualify-both-1315.json'), []).QualifyFixes) = 0)
    and ParseApplyJson(QualifyFixture('apply-qualify-both-1315.json'), []).Refused);
  Bad:= ParseApplyJson(MALFORMED, [afQualifyFix]);
  Check('qualify.malformed', (Length(Bad.QualifyFixes) = 1) and (Bad.QualifyFixes[0].RuleLine = 0) and (Bad.QualifyFixes[0].Current = '')
    and (Length(Bad.QualifyFixes[0].Suggestions) = 1) and (Bad.QualifyFixes[0].Suggestions[0].Candidate = 'A.T'));
  Check('qualify.absent', (Length(ParseApplyJson(NO_KEY, [afQualifyFix]).QualifyFixes) = 0) and (Length(Both.QualifyFixes) = BOTH_FIXES));
end;

procedure TestQualifyNotes;
const
  COLS    = 8;
  COL_ST  = 2;
  COL_NOTE = 7;
  LINE_A  = 'line 1 from TLabel inferred Vcl.StdCtrls.TLabel (the project framework VCL (Fix.dproj)) -- replace with: '
    + '#convert Vcl.StdCtrls.TLabel -> TSolo | #convert FMX.StdCtrls.TLabel -> TSolo; or: add Vcl.StdCtrls to the unit''s uses';
  LINE_B  = 'line 1 to TSolo refused -- replace with: #convert TLabel -> LibA.TSolo | #convert TLabel -> LibB.TSolo; or: #use LibA';
var
  Both : TApplyRow;
  Row  : TConvertRow;
  Lines: TArray<string>;
  Cols1: TArray<string>;
  Cols2: TArray<string>;
begin
  Both:= QualifyBothRow;
  Check('qualify.note.two', QualifyFixNote(Both) = '; 2 #convert side(s) to qualify', QualifyFixNote(Both));
  Check('qualify.note.one', QualifyFixNote(QualifyInferredRow) = '; 1 #convert side(s) to qualify');
  Check('qualify.note.none', QualifyFixNote(ParseApplyJson(QualifyFixture('apply-qualify-both-1315.json'), [])) = '');
  Row:= Default(TConvertRow);
  Row.Book   := 'Fix.rules';
  Row.UnitPas:= 'FixUnit.pas';
  Row.Status := csRefused;
  Row.Apply  := Both;
  Lines:= QualifyReportLines(Row);
  Check('qualify.report.lines', Length(Lines) = 2, IntToStr(Length(Lines)));
  if Length(Lines) = 2 then
  begin
    Cols1:= Lines[0].Split([#9]);
    Cols2:= Lines[1].Split([#9]);
    Check('qualify.report.cols', (Length(Cols1) = COLS) and (Length(Cols2) = COLS) and (Cols1[COL_ST] = 'qualify') and (Cols2[COL_ST] = 'qualify'));
    Check('qualify.report.line1', (Length(Cols1) = COLS) and (Cols1[COL_NOTE] = LINE_A), Lines[0]);
    Check('qualify.report.line2', (Length(Cols2) = COLS) and (Cols2[COL_NOTE] = LINE_B), Lines[1]);
  end
  else
  begin
    Check('qualify.report.cols', False);
    Check('qualify.report.line1', False);
    Check('qualify.report.line2', False);
  end;
  Row.Apply:= ParseApplyJson('{"ok":true}', [afQualifyFix]);
  Check('qualify.report.none', Length(QualifyReportLines(Row)) = 0);
end;

function QualifyPickOf(const AFix: TQualifyFix; const ACandidate: string): TQualifyPick;
begin
  Result.Fix      := AFix;
  Result.Candidate:= ACandidate;
end;

procedure TestQualifyFix;
const
  CRLF    = #13#10;
  HDR     = '#convert TLabel -> TSolo';
  AFTER_A = '#convert Vcl.StdCtrls.TLabel -> TSolo';
  AFTER_B = '#convert Vcl.StdCtrls.TLabel -> LibA.TSolo';
  MARKED  = 1;
  LINE_3  = 3;
  LINE_4  = 4;
var
  Books : TObjectList<TRuleBook>;
  BookFix  : string;
  BookOther: string;
  Both  : TApplyRow;
  Inf   : TApplyRow;
  F0    : TQualifyFix;
  F1    : TQualifyFix;
  Book  : TRuleBook;
  Tgt   : TQualifyTarget;
  Out1  : TQualifyOutcome;
  Outs  : TArray<TQualifyOutcome>;
  Snap  : string;
  Wrong : TQualifyFix;
  FixB  : TQualifyFix;
  FixR  : TQualifyFix;

  // The status text for a book kept in a sub-folder: only the file name may show.
  function StatusOf(const AOutcomes: TArray<TQualifyOutcome>): string;
  begin
    Result:= QualifyStatusText(TPath.Combine('books', 'Fix.rules'), AOutcomes);
  end;

  function Make(const AText: string): TRuleBook;
  begin
    Result:= TRuleBook.Create;
    Books.Add(Result);
    Result.LoadFromString(AText);
  end;

begin
  Books:= TObjectList<TRuleBook>.Create(True);
  try
    Both:= QualifyBothRow;
    Inf := QualifyInferredRow;
    if (Length(Both.QualifyFixes) < 2) or (Length(Inf.QualifyFixes) < 1) then
    begin
      Check('qualify.fixtures.loaded', False);
      Exit;
    end;
    F0:= Both.QualifyFixes[0];
    F1:= Both.QualifyFixes[1];

    Book:= Make(HDR + CRLF + '#link Caption <- Caption');
    Tgt:= FindQualifyTarget(Book, F0);
    Check('qualify.target.by.line', (Tgt.State = qtFound) and (Tgt.NodeIndex = 0), IntToStr(Ord(Tgt.State)) + ' ' + Tgt.Reason);
    // Two headers read the same: only the recorded line tells them apart (by text it is ambiguous).
    Book:= Make(HDR + CRLF + '#link A <- B' + CRLF + HDR);
    Wrong:= F0;
    Wrong.RuleLine:= LINE_3;
    Tgt:= FindQualifyTarget(Book, Wrong);
    Check('qualify.target.by.line.dup', (Tgt.State = qtFound) and (Tgt.NodeIndex = 2), IntToStr(Ord(Tgt.State)) + ' ' + Tgt.Reason);
    Tgt:= FindQualifyTarget(Book, F0);
    Check('qualify.target.by.line.first', (Tgt.State = qtFound) and (Tgt.NodeIndex = 0), IntToStr(Ord(Tgt.State)) + ' ' + Tgt.Reason);
    Book:= Make('#depth 3' + CRLF + HDR);
    Tgt:= FindQualifyTarget(Book, F0);
    Check('qualify.target.by.text', (Tgt.State = qtFound) and (Tgt.NodeIndex = 1), IntToStr(Ord(Tgt.State)) + ' ' + Tgt.Reason);
    Book:= Make('#depth 3' + CRLF + HDR + CRLF + '#link A <- B' + CRLF + HDR);
    Tgt:= FindQualifyTarget(Book, F0);
    Check('qualify.target.ambiguous', (Tgt.State = qtAmbiguous) and (Pos('lines 2, 4', Tgt.Reason) > 0), Tgt.Reason);
    Book:= Make('#convert TLabel -> TOther');
    Tgt:= FindQualifyTarget(Book, F0);
    Check('qualify.target.stale', (Tgt.State = qtStale) and (Pos('no longer reads', Tgt.Reason) > 0), Tgt.Reason);
    Wrong:= F0;
    Wrong.Name:= 'TNope';
    Tgt:= FindQualifyTarget(Make(HDR), Wrong);
    Check('qualify.target.wrong.side', Tgt.State = qtWrongSide, Tgt.Reason);
    Tgt:= FindQualifyTarget(Make('#link A <- B'), F0);
    Check('qualify.target.not.convert', Tgt.State = qtStale);

    Book:= Make(HDR + CRLF + '#link Caption <- Caption');
    Book.Nodes[1].Marks:= [Default(TRuleMark)];
    Book.Nodes[0].Marks:= [Default(TRuleMark)];
    Snap:= Book.Snapshot;
    Out1:= ApplyQualifyPick(Book, QualifyPickOf(F0, 'Vcl.StdCtrls.TLabel'));
    Check('qualify.apply.from', Out1.Applied and (Out1.Before = HDR) and (Out1.After = AFTER_A) and Book.Nodes[0].Dirty
      and (Length(Book.Nodes[0].Marks) = 0), Out1.Before + ' / ' + Out1.After + ' / ' + Out1.Reason);
    Check('qualify.apply.other.side.kept', Book.Nodes[0].ToType = 'TSolo');
    Check('qualify.apply.marks.header.only', (Length(Book.Nodes[1].Marks) = MARKED) and (Length(Book.Nodes[0].Marks) = 0));
    Check('qualify.apply.dirty', (Book.Snapshot <> Snap) and (Make(HDR + CRLF + '#link Caption <- Caption').Snapshot = Make(HDR + CRLF + '#link Caption <- Caption').Snapshot));
    Out1:= ApplyQualifyPick(Book, QualifyPickOf(F0, 'Vcl.StdCtrls.TLabel'));
    Check('qualify.apply.twice', (not Out1.Applied) and (Pos('already qualified', Out1.Reason) > 0), Out1.Reason);

    Book:= Make(HDR);
    Outs:= ApplyQualifyPicks(Book, [QualifyPickOf(F0, 'Vcl.StdCtrls.TLabel'), QualifyPickOf(F1, 'LibA.TSolo')]);
    Check('qualify.apply.to.after.from', (Length(Outs) = 2) and Outs[0].Applied and Outs[1].Applied and (Outs[1].After = AFTER_B)
      and (Book.Nodes[0].FromType = 'Vcl.StdCtrls.TLabel'), Outs[1].Reason);
    Book:= Make(HDR);
    Out1:= ApplyQualifyPick(Book, QualifyPickOf(F1, 'LibA.TSolo'));
    Check('qualify.apply.from.kept', Out1.Applied and (Book.Nodes[0].FromType = 'TLabel') and (Out1.After = '#convert TLabel -> LibA.TSolo'), Out1.After);

    Book:= Make('#convert TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls');
    Out1:= ApplyQualifyPick(Book, QualifyPickOf(Inf.QualifyFixes[0], 'Vcl.StdCtrls.TLabel'));
    Check('qualify.apply.keeps.units', Out1.Applied and (Out1.After = Inf.QualifyFixes[0].Suggestions[0].Replacement), Out1.After + ' / ' + Out1.Reason);

    Out1:= ApplyQualifyPick(Make(HDR), QualifyPickOf(F1, ''));
    Check('qualify.apply.no.pick', (not Out1.Applied) and (Out1.Reason = 'pick a candidate for line 1 to TSolo'), Out1.Reason);

    Check('qualify.default.inferred', DefaultCandidateIndex(F0) = 0);
    Check('qualify.default.refused', DefaultCandidateIndex(F1) = -1);
    // A refused fix that still carries a Chosen naming a listed suggestion: only the outcome gate says no.
    FixR:= F0;
    FixR.Outcome:= 'refused';
    Check('qualify.default.refused.chosen', (FixR.Chosen <> '') and (DefaultCandidateIndex(FixR) = -1));
    Check('qualify.preview.union', QualifyPreviewText(HDR, [QualifyPickOf(F0, 'Vcl.StdCtrls.TLabel'), QualifyPickOf(F1, 'LibA.TSolo')]) = AFTER_B,
      QualifyPreviewText(HDR, [QualifyPickOf(F0, 'Vcl.StdCtrls.TLabel'), QualifyPickOf(F1, 'LibA.TSolo')]));
    Check('qualify.preview.nopick', QualifyPreviewText(HDR, [QualifyPickOf(F1, '')]) = HDR);
    Check('qualify.row.text', (QualifyFixRowText(F0) = 'line 1  from  TLabel  inferred -> Vcl.StdCtrls.TLabel') and (QualifyFixRowText(F1) = 'line 1  to  TSolo  refused'),
      QualifyFixRowText(F0) + ' | ' + QualifyFixRowText(F1));
    Check('qualify.candidate.text', QualifyCandidateText(F1.Suggestions[0]) = 'LibA.TSolo    { not in the unit''s uses }', QualifyCandidateText(F1.Suggestions[0]));

    Book:= Make(HDR);
    Outs:= ApplyQualifyPicks(Book, [QualifyPickOf(F0, 'Vcl.StdCtrls.TLabel'), QualifyPickOf(F1, 'LibA.TSolo')]);
    Check('qualify.status.applied', StatusOf(Outs)
      = 'Qualified 2 #convert side(s) in Fix.rules (line 1) -- not saved: File > Save, then Convert again', StatusOf(Outs));
    Book:= Make(HDR);
    Outs:= ApplyQualifyPicks(Book, [QualifyPickOf(F0, 'Vcl.StdCtrls.TLabel'), QualifyPickOf(F1, '')]);
    Check('qualify.status.skipped', EndsText('; 1 skipped: pick a candidate for line 1 to TSolo', StatusOf(Outs)), StatusOf(Outs));
    // The host must not apply picks to a book other than the run's (LoadFile leaves the old one open when the file is gone).
    BookFix  := TPath.Combine('books', 'Fix.rules');
    BookOther:= TPath.Combine('books', 'Other.rules');
    Check('qualify.book.open.same', QualifyBookIsOpen(BookFix, UpperCase(BookFix)));
    Check('qualify.book.open.other', not QualifyBookIsOpen(BookOther, BookFix));
    Check('qualify.book.open.none', not QualifyBookIsOpen('', BookFix));
    Check('qualify.book.missing.text', QualifyBookMissingText(BookFix) = 'Qualify cancelled -- could not open the run''s book: Fix.rules', QualifyBookMissingText(BookFix));
    // The re-target path (same header, second side) keeps the side check: a fix whose name is not on that side is refused.
    Book:= Make(HDR);
    FixB:= F1;
    FixB.Name:= 'TNope';
    Outs:= ApplyQualifyPicks(Book, [QualifyPickOf(F0, 'Vcl.StdCtrls.TLabel'), QualifyPickOf(FixB, 'LibA.TNope')]);
    Check('qualify.apply.retarget.wrong.side', (Length(Outs) = 2) and Outs[0].Applied and (not Outs[1].Applied)
      and (Pos('not "TNope"', Outs[1].Reason) > 0) and (Book.Nodes[0].ToType = 'TSolo'), Outs[1].Reason);
    // A refused pick (Applied False) must NOT be a re-target source even though it carries a NodeIndex: pick 0 is refused
    // as already qualified (NodeIndex 0), so pick 1 on the same line goes through ApplyQualifyPick and is refused the same way,
    // not ApplyAt(0) (which would say the from side reads the qualified name).
    Book:= Make('#convert Vcl.StdCtrls.TLabel -> TSolo');
    Outs:= ApplyQualifyPicks(Book, [QualifyPickOf(F0, 'Vcl.StdCtrls.TLabel'), QualifyPickOf(F0, 'Vcl.StdCtrls.TLabel')]);
    Check('qualify.apply.retarget.skips.refused', (Length(Outs) = 2) and (not Outs[0].Applied) and (not Outs[1].Applied)
      and (Outs[0].NodeIndex = 0) and (Pos('already qualified', Outs[1].Reason) > 0), Outs[1].Reason);
    // Q08: the refused pick 0 (from side already qualified) carries NodeIndex 0, but pick 1 is the OTHER side of the same
    // stale line. Were a refused outcome a re-target source, ApplyAt(0) would qualify the to side of a header the run never saw;
    // only an APPLIED outcome may be one, so pick 1 goes through FindQualifyTarget and is refused as stale, the book untouched.
    Book:= Make('#convert Vcl.StdCtrls.TLabel -> TSolo');
    Outs:= ApplyQualifyPicks(Book, [QualifyPickOf(F0, 'Vcl.StdCtrls.TLabel'), QualifyPickOf(F1, 'LibA.TSolo')]);
    Check('qualify.apply.retarget.requires.applied', (Length(Outs) = 2) and (not Outs[0].Applied) and (Outs[0].NodeIndex = 0)  // dl:ok boolean-expression-complexity@41d8 -- REVIEWED 2026-10-27 one Check asserts a single expected outcome shape; splitting the condition would obscure it
      and (not Outs[1].Applied) and (Outs[1].NodeIndex = -1) and (Pos('no longer reads', Outs[1].Reason) > 0)
      and (Book.Nodes[0].ToType = 'TSolo') and (not Book.Nodes[0].Dirty), Outs[1].Reason + ' / ' + Book.Nodes[0].ToType);
    // Two different headers: the lines are listed, plural.
    Book:= Make(HDR + CRLF + '#link A <- B' + CRLF + '#link C <- D' + CRLF + '#convert TButton -> TSolo');
    FixB:= F0;
    FixB.RuleLine:= LINE_4;
    FixB.Current := '#convert TButton -> TSolo';
    FixB.Name    := 'TButton';
    Outs:= ApplyQualifyPicks(Book, [QualifyPickOf(F0, 'Vcl.StdCtrls.TLabel'), QualifyPickOf(FixB, 'Vcl.StdCtrls.TButton')]);
    Check('qualify.status.plural', ContainsText(StatusOf(Outs), 'Qualified 2 #convert side(s) in Fix.rules (lines 1, 4) --'), StatusOf(Outs));
    Outs:= ApplyQualifyPicks(Make(HDR), [QualifyPickOf(F0, ''), QualifyPickOf(F1, '')]);
    Check('qualify.status.none', StartsText('Nothing qualified in Fix.rules', StatusOf(Outs)), StatusOf(Outs));
  finally
    FreeAndNil(Books);
  end;
end;

{ D4: the `#use <Unit>` alternative of a `to` side, applied as a book edit. }
procedure TestQualifyUse;
const
  CRLF = #13#10;
  HDR  = '#convert TLabel -> TSolo';
  VCL  = 'Vcl.StdCtrls.TLabel';
  USE_A = '#use LibA';
var
  Books: TObjectList<TRuleBook>;
  Both : TApplyRow;
  F0   : TQualifyFix;
  F1   : TQualifyFix;
  Book : TRuleBook;
  Outs : TArray<TQualifyOutcome>;
  UseA : TQualifyPick;
  UseB : TQualifyPick;
  Stat : string;

  function Make(const AText: string): TRuleBook;
  begin
    Result:= TRuleBook.Create;
    Books.Add(Result);
    Result.LoadFromString(AText);
  end;

  function UsePick(const AFix: TQualifyFix; const AUnit: string): TQualifyPick;
  begin
    Result:= QualifyPickOf(AFix, '');
    Result.UseUnit:= AUnit;
  end;

begin
  Books:= TObjectList<TRuleBook>.Create(True);
  try
    Both:= QualifyBothRow;
    if Length(Both.QualifyFixes) < 2 then
    begin
      Check('qualify.use.fixtures.loaded', False);
      Exit;
    end;
    F0:= Both.QualifyFixes[0];
    F1:= Both.QualifyFixes[1];
    Check('qualify.use.unit.to', QualifyUseUnit(F1, F1.Alternative) = 'LibA', QualifyUseUnit(F1, F1.Alternative));
    Check('qualify.use.unit.to.second', QualifyUseUnit(F1, F1.Suggestions[1].Alternative) = 'LibB');
    Check('qualify.use.unit.from.never', (QualifyUseUnit(F0, F0.Alternative) = '') and (QualifyUseUnit(F0, '#use LibA') = ''),
      QualifyUseUnit(F0, '#use LibA'));
    Check('qualify.use.unit.lenient', (QualifyUseUnit(F1, '  #USE   LibA ') = 'LibA'));
    Check('qualify.use.unit.shapes', (QualifyUseUnit(F1, '') = '') and (QualifyUseUnit(F1, '#use') = '') and (QualifyUseUnit(F1, '#use A B') = '')
      and (QualifyUseUnit(F1, 'add LibA to the unit''s uses') = '') and (QualifyUseUnit(F1, '#useful LibA') = ''));
    Check('qualify.use.preview', QualifyUsePreviewText('LibA') = 'will add to the book: #use LibA (the #convert line stays as it is)', QualifyUsePreviewText('LibA'));

    // The header pick is found by text; the #use goes in before the first header and shifts it.
    UseA:= UsePick(F1, 'LibA');
    Book:= Make('#depth 3' + CRLF + HDR + CRLF + '#link A <- B');
    Outs:= ApplyQualifyPicks(Book, [QualifyPickOf(F0, VCL), UseA]);
    Check('qualify.use.applied', (Length(Outs) = 2) and Outs[0].Applied and Outs[1].Applied and (Outs[1].UseUnit = 'LibA') and (Outs[1].After = USE_A),
      Outs[1].Reason);
    Check('qualify.use.node', (Book.Nodes.Count = 4) and (Book.Nodes[1].Kind = rnkUse) and (Book.Nodes[1].UseUnit = 'LibA') and Book.Nodes[1].Dirty
      and (Outs[1].NodeIndex = 1), IntToStr(Book.Nodes.Count));
    Check('qualify.use.shifts.header', (Outs[0].NodeIndex = 2) and (Book.Nodes[2].Kind = rnkConvert) and (Book.Nodes[2].FromType = VCL), IntToStr(Outs[0].NodeIndex));
    Check('qualify.use.header.untouched', (Book.Nodes[2].ToType = 'TSolo'));
    // Two uses: both land ahead of the header, in pick order; the earlier use keeps its index.
    Book:= Make(HDR);
    UseB:= UsePick(F1, 'LibB');
    Outs:= ApplyQualifyPicks(Book, [QualifyPickOf(F0, VCL), UseA, UseB]);
    Check('qualify.use.two', (Book.Nodes.Count = 3) and (Book.Nodes[0].UseUnit = 'LibA') and (Book.Nodes[1].UseUnit = 'LibB') and (Book.Nodes[2].Kind = rnkConvert)
      and (Outs[0].NodeIndex = 2) and (Outs[1].NodeIndex = 0) and (Outs[2].NodeIndex = 1), IntToStr(Outs[2].NodeIndex));
    // A book with no header: appended.
    Book:= Make('#link A <- B');
    Outs:= ApplyQualifyPicks(Book, [UseA]);
    Check('qualify.use.no.header', Outs[0].Applied and (Book.Nodes.Count = 2) and (Book.Nodes[1].Kind = rnkUse), Outs[0].Reason);
    // Already there: refused, nothing inserted.
    Book:= Make('#use liba' + CRLF + HDR);
    Outs:= ApplyQualifyPicks(Book, [UseA]);
    Check('qualify.use.duplicate', (not Outs[0].Applied) and (Outs[0].NodeIndex = 0) and (Pos('already', Outs[0].Reason) > 0) and (Book.Nodes.Count = 2), Outs[0].Reason);
    Book:= Make(HDR);
    Outs:= ApplyQualifyPicks(Book, [UseA, UseA]);
    Check('qualify.use.duplicate.in.call', Outs[0].Applied and (not Outs[1].Applied) and (Book.Nodes.Count = 2), Outs[1].Reason);
    // A candidate wins over a use on the same pick.
    UseB:= QualifyPickOf(F1, 'LibA.TSolo');
    UseB.UseUnit:= 'LibA';
    Book:= Make(HDR);
    Outs:= ApplyQualifyPicks(Book, [UseB]);
    Check('qualify.use.candidate.wins', Outs[0].Applied and (Outs[0].UseUnit = '') and (Book.Nodes.Count = 1) and (Book.Nodes[0].ToType = 'LibA.TSolo'), Outs[0].Reason);
    // No candidate and no use is still the old refusal.
    Outs:= ApplyQualifyPicks(Make(HDR), [QualifyPickOf(F1, '')]);
    Check('qualify.use.none', (not Outs[0].Applied) and (Pos('pick a candidate', Outs[0].Reason) > 0), Outs[0].Reason);

    Book:= Make(HDR);
    Outs:= ApplyQualifyPicks(Book, [UseA]);
    Stat:= QualifyStatusText('books\Fix.rules', Outs);
    Check('qualify.use.status.only', Stat = 'Added #use LibA to Fix.rules -- not saved: File > Save, then Convert again', Stat);
    Book:= Make(HDR);
    Outs:= ApplyQualifyPicks(Book, [QualifyPickOf(F0, VCL), UseA, UseB]);
    Stat:= QualifyStatusText('books\Fix.rules', Outs);
    Check('qualify.use.status.mixed', Stat = 'Qualified 2 #convert side(s) in Fix.rules (line 2) -- not saved: File > Save, then Convert again; added #use LibA', Stat);
    Book:= Make('#use LibA' + CRLF + HDR);
    Outs:= ApplyQualifyPicks(Book, [UseA]);
    Stat:= QualifyStatusText('books\Fix.rules', Outs);
    Check('qualify.use.status.duplicate', StartsText('Nothing qualified in Fix.rules: ', Stat) and (Pos('already', Stat) > 0), Stat);
  finally
    FreeAndNil(Books);
  end;
end;

function BookFixesOf(const ABook: string; const AFixes: TArray<TQualifyFix>): TQualifyBookFixes;
begin
  Result.Book := ABook;
  Result.Fixes:= AFixes;
end;

{ D6: Qualify all -- a run's fixes grouped per book, and the loop's pure decisions. }
procedure TestQualifyAll;
const
  CRLF = #13#10;
  HDR  = '#convert TLabel -> TSolo';
var
  Both  : TApplyRow;
  Inf   : TApplyRow;
  F0    : TQualifyFix;
  F1    : TQualifyFix;
  Groups: TArray<TQualifyBookFixes>;
  Other : TQualifyFix;
  BookA : TRuleBook;
  BookB : TRuleBook;
  Outs  : TArray<TQualifyOutcome>;
begin
  Both:= QualifyBothRow;
  Inf := QualifyInferredRow;
  if (Length(Both.QualifyFixes) < 2) or (Length(Inf.QualifyFixes) < 1) then
  begin
    Check('qualify.all.fixtures.loaded', False);
    Exit;
  end;
  F0:= Both.QualifyFixes[0];
  F1:= Both.QualifyFixes[1];
  // Three units against book A (the same two fixes each), one against B, a bookless row, a fixless row.
  Groups:= GroupQualifyFixes([BookFixesOf('c:\b\A.rules', [F0, F1]), BookFixesOf('c:\b\B.rules', [F0]), BookFixesOf('C:\B\a.RULES', [F0, F1]),
    BookFixesOf('', [F0]), BookFixesOf('c:\b\C.rules', nil), BookFixesOf('c:\b\A.rules', [F0, F1])]);
  Check('qualify.all.group.books', (Length(Groups) = 2) and (Groups[0].Book = 'c:\b\A.rules') and (Groups[1].Book = 'c:\b\B.rules'),
    IntToStr(Length(Groups)));
  Check('qualify.all.group.dedupe', (Length(Groups) = 2) and (Length(Groups[0].Fixes) = 2) and (Length(Groups[1].Fixes) = 1),
    IntToStr(Length(Groups[0].Fixes)));
  Check('qualify.all.group.order', (Length(Groups[0].Fixes) = 2) and (Groups[0].Fixes[0].Side = 'from') and (Groups[0].Fixes[1].Side = 'to'));
  // A different line, side or name is a different fix.
  Other:= F0;
  Other.RuleLine:= 4;
  Groups:= GroupQualifyFixes([BookFixesOf('A.rules', [F0, Other, F1])]);
  Check('qualify.all.group.distinct', (Length(Groups) = 1) and (Length(Groups[0].Fixes) = 3), IntToStr(Length(Groups[0].Fixes)));
  Other:= F0;
  Other.Name:= 'TLABEL';
  Other.Side:= 'FROM';
  Groups:= GroupQualifyFixes([BookFixesOf('A.rules', [F0, Other])]);
  Check('qualify.all.group.case', (Length(Groups) = 1) and (Length(Groups[0].Fixes) = 1), IntToStr(Length(Groups[0].Fixes)));
  // The first row's fix wins (its suggestions are kept).
  Other:= F0;
  Other.Suggestions:= nil;
  Groups:= GroupQualifyFixes([BookFixesOf('A.rules', [F0]), BookFixesOf('A.rules', [Other])]);
  Check('qualify.all.group.first.wins', (Length(Groups) = 1) and (Length(Groups[0].Fixes[0].Suggestions) = 2));
  Check('qualify.all.group.none', (Length(GroupQualifyFixes(nil)) = 0) and (Length(GroupQualifyFixes([BookFixesOf('A.rules', nil)])) = 0));

  // Two books, two edits: the grouped fixes apply to each book on its own.
  Groups:= GroupQualifyFixes([BookFixesOf('A.rules', [F0, F1]), BookFixesOf('B.rules', [F0, F1]), BookFixesOf('A.rules', [F0, F1])]);
  BookA:= TRuleBook.Create;
  BookB:= TRuleBook.Create;
  try
    BookA.LoadFromString(HDR + CRLF + '#link A <- B');
    BookB.LoadFromString(HDR);
    Outs:= ApplyQualifyPicks(BookA, [QualifyPickOf(Groups[0].Fixes[0], 'Vcl.StdCtrls.TLabel'), QualifyPickOf(Groups[0].Fixes[1], 'LibA.TSolo')]);
    Check('qualify.all.apply.a', (Length(Outs) = 2) and Outs[0].Applied and Outs[1].Applied and (BookA.Nodes[0].Emit = '#convert Vcl.StdCtrls.TLabel -> LibA.TSolo'));
    Outs:= ApplyQualifyPicks(BookB, [QualifyPickOf(Groups[1].Fixes[0], 'Vcl.StdCtrls.TLabel'), QualifyPickOf(Groups[1].Fixes[1], 'LibB.TSolo')]);
    Check('qualify.all.apply.b', (Length(Outs) = 2) and Outs[0].Applied and Outs[1].Applied and (BookB.Nodes[0].Emit = '#convert Vcl.StdCtrls.TLabel -> LibB.TSolo'));
  finally
    BookA.Free;
    BookB.Free;
  end;

  Check('qualify.all.notsaved.text', QualifyNotSavedText = 'Qualify cancelled -- the open book was not saved', QualifyNotSavedText);
  Check('qualify.all.aborted.notsaved', QualifyIsAborted(QualifyNotSavedText));
  Check('qualify.all.aborted.missing', QualifyIsAborted(QualifyBookMissingText('c:\b\A.rules')));
  Check('qualify.all.aborted.not', (not QualifyIsAborted('Qualified 2 #convert side(s) in A.rules (line 1) -- not saved: File > Save, then Convert again'))
    and (not QualifyIsAborted('Nothing qualified in A.rules: line 1 no longer reads "x"')) and (not QualifyIsAborted('')));
  Check('qualify.all.status.done', QualifyAllStatusText(['s1', 's2'], 2, False) = 'Qualify all (2 of 2 book(s)): s1 | s2', QualifyAllStatusText(['s1', 's2'], 2, False));
  Check('qualify.all.status.stopped', QualifyAllStatusText(['s1'], 3, True) = 'Qualify all (1 of 3 book(s), stopped): s1', QualifyAllStatusText(['s1'], 3, True));
  Check('qualify.all.status.stopped.none', QualifyAllStatusText(nil, 2, True) = 'Qualify all (0 of 2 book(s), stopped)', QualifyAllStatusText(nil, 2, True));
end;

{ Standing trap: Delphi 13's GetValue<T> / TryGetValue<T> CONVERT across JSON types ("3" -> 3, 1 -> True, 5 -> '5').
  Every engine JSON read in ConvRules.Engine is type-checked: a wrong-typed member reads as absent. One bad shape per read. }
procedure TestEngineJsonShapes;
const
  PROP_BAD = '{"qname":5,"root_type":true,"truncated":"true","properties":[{"path":7,"type":1,"declared_in":false,"kind":2,'
    + '"is_class_typed":1,"is_writable":"false","visibility":3,"member_kind":4}]}';
  PROP_OK  = '{"qname":"Q","root_type":"R","truncated":true,"properties":[{"path":"p","type":"t","declared_in":"d","kind":"k",'
    + '"is_class_typed":true,"is_writable":false,"visibility":"v","member_kind":"m"}]}';
  SQL_TRUNC = '{"rows":[["a"]],"truncated":1}';
  SQL_BAD  = '{"rows":[["a"]],"stale":1,"stale_files":"3"}';
  SQL_OK   = '{"rows":[["a"]],"stale":true,"stale_files":3}';
  SYM_BAD  = '[{"kind":5,"name":true,"qualified_name":1,"file":2,"start_line":"3","end_line":"4"}]';
  SYM_OK   = '[{"kind":"k","name":"n","qualified_name":"q","file":"f","start_line":3,"end_line":4}]';
  SYM_LINE = 3;
  SYM_END  = 4;
  STALE_N  = 3;
var
  Tree  : TProptree;
  Leaf  : TPropLeaf;
  Ans   : TSqlAnswer;
  Syms  : TArray<TQuerySymbol>;
  Sym   : TQuerySymbol;
  Okay  : Boolean;
begin
  // ParseProptreeJson: root qname / root_type / truncated, then each leaf's path ... member_kind.
  Tree:= ParseProptreeJson(PROP_BAD);
  Check('engjson.proptree.qname.number', Tree.Qname = '', Tree.Qname);
  Check('engjson.proptree.root_type.bool', Tree.RootType = '', Tree.RootType);
  Check('engjson.proptree.truncated.string', not Tree.Truncated);
  Okay:= Length(Tree.Leaves) = 1;
  Check('engjson.proptree.leaf.kept', Okay);
  if Okay then
  begin
    Leaf:= Tree.Leaves[0];
    Check('engjson.proptree.path.number', Leaf.Path = '', Leaf.Path);
    Check('engjson.proptree.type.number', Leaf.TypeName = '', Leaf.TypeName);
    Check('engjson.proptree.declared_in.bool', Leaf.DeclaredIn = '', Leaf.DeclaredIn);
    Check('engjson.proptree.kind.number', Leaf.Kind = '', Leaf.Kind);
    Check('engjson.proptree.is_class_typed.number', not Leaf.IsClassType);
    Check('engjson.proptree.is_writable.string.keeps.default', Leaf.IsWritable);
    Check('engjson.proptree.visibility.number', Leaf.Visibility = '', Leaf.Visibility);
    Check('engjson.proptree.member_kind.number.defaults', Leaf.MemberKind = 'property', Leaf.MemberKind);
  end;
  // Positive control: the same keys with the right types are read.
  Tree:= ParseProptreeJson(PROP_OK);
  Check('engjson.proptree.control', (Tree.Qname = 'Q') and (Tree.RootType = 'R') and Tree.Truncated and (Length(Tree.Leaves) = 1)
    and (Tree.Leaves[0].Path = 'p') and (Tree.Leaves[0].TypeName = 't') and (Tree.Leaves[0].DeclaredIn = 'd') and (Tree.Leaves[0].Kind = 'k')
    and Tree.Leaves[0].IsClassType and (not Tree.Leaves[0].IsWritable) and (Tree.Leaves[0].Visibility = 'v') and (Tree.Leaves[0].MemberKind = 'm'));

  // ParseSqlRows: truncated / stale / stale_files.
  Okay:= ParseSqlRows(SQL_TRUNC, Ans);
  Check('engjson.sql.truncated.number.not.truncated', Okay);
  Okay:= ParseSqlRows(SQL_BAD, Ans);
  Check('engjson.sql.bad.shapes.still.rows', Okay and (Length(Ans.Rows) = 1));
  Check('engjson.sql.stale.number', not Ans.Stale);
  Check('engjson.sql.stale_files.string', Ans.StaleFiles = 0, IntToStr(Ans.StaleFiles));
  Okay:= ParseSqlRows(SQL_OK, Ans);
  Check('engjson.sql.control', Okay and Ans.Stale and (Ans.StaleFiles = STALE_N));

  // ParseQuerySymbols: kind / name / qualified_name / file / start_line / end_line.
  Syms:= ParseQuerySymbols(SYM_BAD);
  Okay:= Length(Syms) = 1;
  Check('engjson.query.row.kept', Okay);
  if Okay then
  begin
    Sym:= Syms[0];
    Check('engjson.query.kind.number', Sym.Kind = '', Sym.Kind);
    Check('engjson.query.name.bool', Sym.Name = '', Sym.Name);
    Check('engjson.query.qualified_name.number', Sym.QualifiedName = '', Sym.QualifiedName);
    Check('engjson.query.file.number', Sym.FilePath = '', Sym.FilePath);
    Check('engjson.query.start_line.string', Sym.StartLine = 0, IntToStr(Sym.StartLine));
    Check('engjson.query.end_line.string', Sym.EndLine = 0, IntToStr(Sym.EndLine));
  end;
  Syms:= ParseQuerySymbols(SYM_OK);
  Check('engjson.query.control', (Length(Syms) = 1) and (Syms[0].Kind = 'k') and (Syms[0].Name = 'n') and (Syms[0].QualifiedName = 'q')
    and (Syms[0].FilePath = 'f') and (Syms[0].StartLine = SYM_LINE) and (Syms[0].EndLine = SYM_END));

  // ParseOutlineClassNames: kind / name.
  Check('engjson.outline.name.number', Length(ParseOutlineClassNames('[{"kind":"class","name":5}]')) = 0);
  Check('engjson.outline.kind.number', Length(ParseOutlineClassNames('[{"kind":5,"name":"TX"}]')) = 0);
  Check('engjson.outline.control', string.Join(',', ParseOutlineClassNames('[{"kind":"class","name":"TX"}]')) = 'TX');

  // ParseUnitFileJson (ResolveUnitFile's reader): kind / file.
  Check('engjson.unitfile.file.number', ParseUnitFileJson('[{"kind":"unit","file":5}]') = '', ParseUnitFileJson('[{"kind":"unit","file":5}]'));
  Check('engjson.unitfile.control', ParseUnitFileJson('[{"kind":"class","file":"x.pas"},{"kind":"unit","file":"u.pas"}]') = 'u.pas');
end;

{ B9 (engine 1.26.5): `#warn <FromPath> "<text>"` and `#check-ref <ToPath> <Class>.<Prop>[, ...]`.
  Both are BLOCK-scoped like every property rule (a copy before the first #convert applies in every block, by
  position only), so they are NOT in BlockFile's FILE_SCOPE_DIRECTIVES: a body line stays with its #convert. Before
  the typed kinds they parsed as rnkUnknown and round-tripped through Raw, so the typed-field checks (kind, path,
  text, targets, validity, Dirty rebuild) are what these tests add. }
procedure TestWarnCheckRefDirectives;
const
  WARN_TEXT  = 'index <value> must exist on table {TableName} in the target database';
  WARN_LINE  = '#warn IndexName "' + WARN_TEXT + '"';
  REF_LINE   = '#check-ref ConnectionName TDatabase.DatabaseName, TFDConnection.ConnectionName';
  REF_TWO    = 2;
  NODE_WARN  = 1;
  NODE_REF   = 2;
  BLOCKS_N   = 3;
var
  B     : TRuleBook;
  N     : TRuleNode;
  Body  : TArray<TRuleNode>;
  Src   : string;
  Blocks: TRuleBlocks;
begin
  B:= TRuleBook.Create;
  try
    N:= B.ParseLine(WARN_LINE);
    try
      Check('warn.parse.kind', N.Kind = rnkWarn);
      Check('warn.parse.path', N.WarnPath = 'IndexName', N.WarnPath);
      Check('warn.parse.text', N.WarnText = WARN_TEXT, N.WarnText);
      Check('warn.parse.valid', N.WarnValid);
      Check('warn.emit.untouched.is.raw', N.Emit = WARN_LINE);
      N.Dirty:= True;
      Check('warn.emit.dirty.rebuilds', N.Emit = WARN_LINE, N.Emit);
    finally
      N.Free;
    end;
    // The text runs from the FIRST to the LAST double quote (no escaping).
    N:= B.ParseLine('#warn P "say "hi" now"');
    try
      Check('warn.parse.text.inner.quotes', (N.WarnPath = 'P') and (N.WarnText = 'say "hi" now') and N.WarnValid, N.WarnText);
    finally
      N.Free;
    end;
    // Directive names are case-insensitive; odd spacing survives untouched and is normalised only when Dirty.
    N:= B.ParseLine('#WARN   P    "x"');
    try
      Check('warn.parse.case.spacing', (N.Kind = rnkWarn) and (N.WarnPath = 'P') and (N.WarnText = 'x') and (N.Emit = '#WARN   P    "x"'));
      N.Dirty:= True;
      Check('warn.emit.dirty.normalises', N.Emit = '#warn P "x"', N.Emit);
    finally
      N.Free;
    end;
    // Malformed (the engine's validator says `#warn needs <FromPath> "<text>"`): still a warn node, flagged, Raw kept.
    for var LBad: string in ['#warn', '#warn OnlyPath', '#warn P no quotes here', '#warn P "unterminated', '#warn "just text"'] do
    begin
      N:= B.ParseLine(LBad);
      try
        Check('warn.parse.invalid.' + LBad, (N.Kind = rnkWarn) and (not N.WarnValid) and (N.Emit = LBad), N.WarnPath + '|' + N.WarnText);
      finally
        N.Free;
      end;
    end;
    // Look-alikes are not it.
    N:= B.ParseLine('#warning x "y"');
    try
      Check('warn.prefix.not.matched', N.Kind = rnkUnknown);
    finally
      N.Free;
    end;

    N:= B.ParseLine(REF_LINE);
    try
      Check('checkref.parse.kind', N.Kind = rnkCheckRef);
      Check('checkref.parse.path', N.CheckRefPath = 'ConnectionName', N.CheckRefPath);
      Check('checkref.parse.targets', (Length(N.CheckRefTargets) = REF_TWO) and (N.CheckRefTargets[0] = 'TDatabase.DatabaseName')
        and (N.CheckRefTargets[1] = 'TFDConnection.ConnectionName'));
      Check('checkref.parse.valid', N.CheckRefValid);
      Check('checkref.emit.untouched.is.raw', N.Emit = REF_LINE);
      N.Dirty:= True;
      Check('checkref.emit.dirty.rebuilds', N.Emit = REF_LINE, N.Emit);
    finally
      N.Free;
    end;
    N:= B.ParseLine('#CHECK-REF  P   A.B,C.D  ');
    try
      Check('checkref.parse.case.spacing', (N.Kind = rnkCheckRef) and (N.CheckRefPath = 'P') and (Length(N.CheckRefTargets) = REF_TWO)
        and (N.CheckRefTargets[1] = 'C.D') and N.CheckRefValid);
      N.Dirty:= True;
      Check('checkref.emit.dirty.normalises', N.Emit = '#check-ref P A.B, C.D', N.Emit);
    finally
      N.Free;
    end;
    // Malformed: no path, no target, or a target that is not <Class>.<Prop>.
    for var LBad: string in ['#check-ref', '#check-ref P', '#check-ref P NoDot', '#check-ref P A.B, NoDot', '#check-ref P .Prop', '#check-ref P Class.'] do
    begin
      N:= B.ParseLine(LBad);
      try
        Check('checkref.parse.invalid.' + LBad, (N.Kind = rnkCheckRef) and (not N.CheckRefValid) and (N.Emit = LBad), N.CheckRefPath);
      finally
        N.Free;
      end;
    end;
    N:= B.ParseLine('#check-reference P A.B');
    try
      Check('checkref.prefix.not.matched', N.Kind = rnkUnknown);
    finally
      N.Free;
    end;
  finally
    B.Free;
  end; // try

  // Book round trip, block ownership, and BlockFile scope: a preamble copy, then a body that carries both lines.
  Src:= '#warn Preamble "applies in every block"'#13#10 + '#convert A.TFrom -> B.TTo'#13#10 + WARN_LINE + #13#10 + REF_LINE + #13#10
    + '#link P <- Q'#13#10 + '#remove Stale'#13#10;
  B:= TRuleBook.Create;
  try
    B.LoadFromString(Src);
    Check('warnref.book.roundtrip', B.SaveToString = Src, B.SaveToString);
    Check('warnref.book.kinds', (B.Nodes[0].Kind = rnkWarn) and (B.Nodes[NODE_WARN + 1].Kind = rnkWarn) and (B.Nodes[NODE_REF + 1].Kind = rnkCheckRef));
    Body:= B.NodesInBlock(1);
    Check('warnref.book.owned.by.block', (Length(Body) >= REF_TWO) and (B.Nodes[NODE_WARN + 1].Kind = rnkWarn), IntToStr(Length(Body)));
    Check('warnref.book.warn.only.block.maps.nothing', not TRuleBook.BlockMapsSomething([B.Nodes[NODE_WARN + 1], B.Nodes[NODE_REF + 1]]));
    // Dirty the whole book: every typed line rebuilds to the same bytes.
    for N in B.Nodes do
      N.Dirty:= True;
    Check('warnref.book.dirty.rebuild', B.SaveToString = Src, B.SaveToString);
  finally
    B.Free;
  end; // try

  Blocks:= SplitRulesBlocks(Src);
  Check('warnref.blockfile.blocks', Length(Blocks) = BLOCKS_N, IntToStr(Length(Blocks)));
  if Length(Blocks) = BLOCKS_N then
  begin
    Check('warnref.blockfile.preamble.holds.warn', (Blocks[0].Kind = rbkPreamble) and (Pos('#warn Preamble', Blocks[0].RawText) > 0));
    Check('warnref.blockfile.body.keeps.both', (Blocks[1].Kind = rbkConvert) and (Pos(WARN_LINE, Blocks[1].RawText) > 0) and (Pos(REF_LINE, Blocks[1].RawText) > 0)
      and (Pos('#remove', Blocks[1].RawText) = 0));
    Check('warnref.blockfile.tail.only.remove', (Blocks[2].Kind = rbkTrailing) and (Pos('#remove Stale', Blocks[2].RawText) > 0)
      and (Pos('#warn', Blocks[2].RawText) = 0) and (Pos('#check-ref', Blocks[2].RawText) = 0));
  end;
end;

{ B9: the shipped BDE book carries the engine's reference checks and a #warn, every one
  well-formed and byte-identical through parse + emit (also with every node dirty). }
procedure TestBdeBookWarnCheckRef;
const
  REF_EXPECT = '#check-ref ConnectionName TDatabase.DatabaseName, TFDConnection.ConnectionName';
  REFS_WANT  = 3;  // TTable, TQuery, TStoredProc: each links ConnectionName <- DatabaseName
  WARNS_WANT = 1;  // TTable IndexName
var
  P, Text: string;
  B      : TRuleBook;
  N      : TRuleNode;
  Refs, Warns, Bad: Integer;
begin
  P:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..\..\convrules\BDE-to-FireDAC.rules'));
  if not TFile.Exists(P) then
  begin
    Skip('bde.warnref', 'BDE-to-FireDAC.rules not found: ' + P);
    Exit;
  end;
  Text:= TFile.ReadAllText(P, TEncoding.ASCII);
  B:= TRuleBook.Create;
  try
    B.LoadFromString(Text);
    Refs := 0;
    Warns:= 0;
    Bad  := 0;
    for N in B.Nodes do
    begin
      if N.Kind = rnkCheckRef then
      begin
        Inc(Refs);
        if (not N.CheckRefValid) or (N.Emit <> REF_EXPECT) then
          Inc(Bad);
      end
      else if N.Kind = rnkWarn then
      begin
        Inc(Warns);
        if not N.WarnValid then
          Inc(Bad);
      end;
    end;
    Check('bde.warnref.check-ref.count', Refs = REFS_WANT, IntToStr(Refs));
    Check('bde.warnref.warn.count', Warns = WARNS_WANT, IntToStr(Warns));
    Check('bde.warnref.all.valid', Bad = 0, IntToStr(Bad));
    Check('bde.warnref.roundtrip', B.SaveToString = Text);
    for N in B.Nodes do
      if N.Kind in [rnkWarn, rnkCheckRef] then
        N.Dirty:= True;
    Check('bde.warnref.dirty.rebuild', B.SaveToString = Text);
  finally
    B.Free;
  end; // try
end;

procedure TestQualifyRunner;
const
  ORIG = 'unit U;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + 'end.' + sLineBreak;
var
  Dir  : string;
  Rows : TArray<TConvertRow>;
  Index: TIndexFn;

  // One unit, one book, the engine answering AJson with exit code AExit.
  function RunOne(const AName, AJson: string; AExit: Integer): TArray<TConvertRow>;
  var
    LPas: string;
  begin
    LPas:= TPath.Combine(Dir, AName);
    TFile.WriteAllText(LPas, ORIG, TEncoding.ASCII);
    Result:= RunConversionUnits([LPas], ['A.rules'],
      function(const AUnitPas, ARulesFile: string; out AJsonOut: string): Integer
      begin
        AJsonOut:= AJson;
        Result  := AExit;
      end, Index, nil, nil);
  end;

  function Shown(const ARows: TArray<TConvertRow>): string;
  begin
    Result:= IntToStr(Length(ARows)) + ' ' + (if Length(ARows) > 0 then ConvertStatusText(ARows[0].Status) + ': ' + ARows[0].Note else '');
  end;

begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'convrunner-qualify-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    Index:= function(out AOutput: string): Integer
      begin
        AOutput:= '';
        Result := 0;
      end;
    Rows:= RunOne('Q1.pas', QualifyFixture('apply-qualify-both-1315.json'), 1);
    Check('qualify.runner.refused.note', (Length(Rows) = 1) and (Rows[0].Status = csRefused)
      and EndsText('; 2 #convert side(s) to qualify', Rows[0].Note) and (Length(Rows[0].Apply.QualifyFixes) = 2), Shown(Rows));
    Rows:= RunOne('Q2.pas', QualifyFixture('apply-qualify-inferred-1315.json'), 0);
    Check('qualify.runner.converted.note', (Length(Rows) = 1) and (Rows[0].Status = csConverted)
      and EndsText('; 1 #convert side(s) to qualify', Rows[0].Note), Shown(Rows));
    Check('qualify.runner.report.converted', (Length(Rows) = 1) and (Length(QualifyReportLines(Rows[0])) = 1));
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

{ Converter C-minors, group A: apply/1 Unparsed flag (A2), pairs reached (A3), the
  report-line order (A4), one Work list row per use (A5). }
procedure TestConverterMinorsA;
const
  NO_MATCH_JSON = '{"schema":"apply/1","ok":false,"error":"no convertible instances found (no #convert rule matched a .dfm instance, or --only filtered everything out)",' +
                  '"refused":false,"reason":"","rule_errors":[],"edits_count":0}';
  BOOKS_N   = 2;
  UNITS_N   = 3;
  ALL_PAIRS = 6;
  STOP_PAIRS = 4;
  LINE_FIRST = 10;
  LINE_LATER = 12;
  STATUS_COL = 2;
  ORDER_N    = 3;
var
  Row    : TApplyRow;
  Dir    : string;
  LPas   : string;
  LRows  : TArray<TConvertRow>;
  Tally  : TRunTally;
  Conv   : TConvertRow;
  Lines  : TArray<string>;
  Statuses: string;
  Two    : TArray<TConvertRow>;
  Run    : TWorkRun;
  UseA   : TPasUseRow;
  UseB   : TPasUseRow;
  Hits   : TArray<TPasUseRow>;
begin
  // A2 -- the Unparsed flag, with a positive control (a real answer is not Unparsed).
  Row:= ParseApplyJson('FATAL: something', APPLY_FEATURES_ALL);
  Check('apply.unparsed.flag', Row.Unparsed and not Row.Ok);
  Row:= ParseApplyJson(NO_MATCH_JSON, APPLY_FEATURES_ALL);
  Check('apply.parsed.flag', (not Row.Unparsed) and (not Row.Ok) and (Row.EditsCount = 0));
  Dir:= TPath.Combine(TPath.GetTempPath, 'cmina2-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    LPas:= TPath.Combine(Dir, 'F.pas');
    TFile.WriteAllText(LPas, 'unit F; interface implementation end.', TEncoding.ASCII);
    TFile.WriteAllText(ChangeFileExt(LPas, '.dfm'), 'object F: TF' + sLineBreak + 'end' + sLineBreak, TEncoding.ASCII);
    var LIndex: TIndexFn:= function(out AOutput: string): Integer
      begin
        AOutput:= '';
        Result:= 0;
      end;
    var LScope: TScopeFn:= function(const AUnitPas, ABook: string; out ANames: TArray<string>): Boolean
      begin
        ANames:= ['Label1'];
        Result:= True;
      end;
    // Unparseable engine output on a scoped run: the failure stands, no --only hint.
    var LFatal: TApplyOnlyFn:= function(const AUnitPas, ARulesFile: string; const AOnly: TArray<string>; out AJson: string): Integer
      begin
        AJson:= 'FATAL: x';
        Result:= 1;
      end;
    var LNoMatch: TApplyOnlyFn:= function(const AUnitPas, ARulesFile: string; const AOnly: TArray<string>; out AJson: string): Integer
      begin
        AJson:= NO_MATCH_JSON;
        Result:= 1;
      end;
    LRows:= RunConversionUnits([LPas], ['Label.rules'], LFatal, LIndex, LScope, nil, nil);
    Check('runner.scoped.unparsed.no.hint', (Length(LRows) = 1) and (LRows[0].Status = csFailedRestored) and (Pos('--only asked', LRows[0].Note) = 0)
      and (Pos('FATAL', LRows[0].Note) > 0), LRows[0].Note);
    // Positive control: an unmatched name on the same scoped run still carries the hint.
    LRows:= RunConversionUnits([LPas], ['Label.rules'], LNoMatch, LIndex, LScope, nil, nil);
    Check('runner.scoped.unmatched.keeps.hint', (Length(LRows) = 1) and (Pos('--only asked', LRows[0].Note) > 0), LRows[0].Note);
  finally
    TDirectory.Delete(Dir, True);
  end; // try

  // A3 -- the pairs a run could reach.
  Check('pairs.reached.all', PairsReached(BOOKS_N, UNITS_N, 0) = ALL_PAIRS);
  Check('pairs.reached.stop', PairsReached(BOOKS_N, UNITS_N, 1) = STOP_PAIRS);
  Check('pairs.reached.none', PairsReached(BOOKS_N, UNITS_N, UNITS_N + 1) = 0);
  Tally:= Default(TRunTally);
  Tally.Converted:= 1;
  Check('summary.after.stop', ConvertedSummaryText(Tally, PairsReached(BOOKS_N, UNITS_N, 1)).StartsWith('Converted 1 of 4 '), ConvertedSummaryText(Tally, STOP_PAIRS));

  // A4 -- the report lines of a row read in note order: inherited, cast, glyph.
  Conv:= Default(TConvertRow);
  Conv.Book   := 'B.rules';
  Conv.UnitPas:= 'U.pas';
  Conv.Status := csConverted;
  Conv.Apply.InheritedLeft:= [Default(TInheritedLeft)];
  Conv.Apply.InheritedLeft[0].Name:= 'Inh1';
  Conv.Apply.CastSites:= [Default(TApplyItem)];
  Conv.Apply.Glyphs   := [Default(TGlyphOutcome)];
  Lines:= RowReportLines(Conv, True, True);
  Statuses:= '';
  for var LLine: string in Lines do
    Statuses:= Statuses + '|' + LLine.Split([#9])[STATUS_COL];
  Check('report.row.order', (Length(Lines) = ORDER_N) and (Statuses = '|' + REPORT_STATUS_INHERITED_LEFT + '|' + REPORT_STATUS_CAST_SITE + '|' + REPORT_STATUS_GLYPH), Statuses);
  Conv.Status:= csRolledBack;
  Check('report.row.rolledback.empty', Length(RowReportLines(Conv, True, True)) = 0);

  // A5 -- two books, one unit, the same use at shifted lines: ONE row, the later lines.
  UseA:= Default(TPasUseRow);
  UseA.Member := 'Caption';
  UseA.Kind   := 'property';
  UseA.Status := PAS_USE_UNMAPPED;
  UseA.Lines  := [LINE_FIRST];
  UseB:= UseA;
  UseB.Lines := [LINE_LATER];
  SetLength(Two, 2);
  Two[0].UnitPas:= 'U.pas';
  Two[0].Status := csConverted;
  Two[0].Apply.PasUses:= [UseA];
  Two[1].UnitPas:= 'U.pas';
  Two[1].Status := csConverted;
  Two[1].Apply.PasUses:= [UseB];
  Run:= WorkRunOf(Two, 1, True);
  Check('workrun.two.books.one.row', (Length(Run.Rows) = 1) and (Length(Run.Rows[0].Lines) = 1) and (Run.Rows[0].Lines[0] = LINE_LATER), IntToStr(Length(Run.Rows)));
  // Positive control: a different status is a different use -- two rows.
  UseB.Status:= PAS_USE_GLOBAL_DANGLING;
  Two[1].Apply.PasUses:= [UseB];
  Hits:= WorkRunOf(Two, 1, True).Rows;
  Check('workrun.different.status.two.rows', Length(Hits) = 2, IntToStr(Length(Hits)));
end;

{ Converter C-minors, group B: a blank required request value says "blank", an absent one "missing" (B1). }
procedure TestConverterMinorsB;
var
  O: TRequestOutcome;
begin
  O:= ParseEditedRequest('"project_file":"C:\\P\\App.dproj"', '"project_file":"   "');
  Check('request.blank.required', (not O.Ok) and (Pos('project_file', O.Error) > 0) and (Pos('is blank', O.Error) > 0) and (Pos('is missing', O.Error) = 0), O.Error);
  O:= ParseEditedRequest('"project_file":"C:\\P\\App.dproj",', '');
  Check('request.absent.required', (not O.Ok) and (Pos('project_file', O.Error) > 0) and (Pos('is missing', O.Error) > 0) and (Pos('is blank', O.Error) = 0), O.Error);
end;

{ Converter C-minors, group C: ConvOptionHint shows an option's Detail (C1). }
procedure TestConverterMinorsC;
var
  Opt : TConvOption;
  Opts: TArray<TConvOption>;
begin
  Opt:= Default(TConvOption);
  Opt.ToType:= 'string';
  Opt.Kind  := ckValue;
  Opt.Detail:= 'value transform: strip-db';
  Check('convcat.hint.value', ConvOptionHint(Opt) = 'string -- value transform: strip-db', ConvOptionHint(Opt));
  Opt.ToType:= 'TdxSmartGlyph';
  Opt.Kind  := ckClass;
  Opt.Detail:= '{dst}.Assign({src});';
  Check('convcat.hint.class', ConvOptionHint(Opt) = 'TdxSmartGlyph -- {dst}.Assign({src});', ConvOptionHint(Opt));
  Opts:= ConversionsFor('Integer', nil, nil);
  Check('convcat.hint.identity', (Length(Opts) > 0) and (Opts[0].Kind = ckIdentity) and (ConvOptionHint(Opts[0]) = 'Integer -- same type -- no cast'),
    if Length(Opts) > 0 then ConvOptionHint(Opts[0]) else 'no options');
  Opt.Detail:= '';
  Check('convcat.hint.empty', ConvOptionHint(Opt) = '', ConvOptionHint(Opt));
end;

{ Converter C-minors, group D: OfferButtons -- "Yes to all" / "No to all" only while more
  prompts follow (D3). }
procedure TestConverterMinorsD;
const
  MANY_LEFT = 5;
begin
  Check('offer.buttons.single', OfferButtons(0) = [mbYes, mbNo]);
  Check('offer.buttons.many', OfferButtons(1) = [mbYes, mbYesToAll, mbNo, mbNoToAll]);
  Check('offer.buttons.many.more', OfferButtons(MANY_LEFT) = [mbYes, mbYesToAll, mbNo, mbNoToAll]);
end;

{ Converter C-minors, C-3: the depth combo shows NO selection on a broken or duplicated
  #depth, so any pick -- 5 included -- fires and repairs the book. }
procedure TestConverterMinorsDepth;
const
  CRLF       = #13#10;
  PICK_FIVE  = 5;
  PICK_THREE = 3;
var
  B: TRuleBook;
begin
  B:= TRuleBook.Create;
  try
    B.LoadFromString('#unuse OldUnitZ' + CRLF);
    Check('depth.combo.index.absent', B.DepthComboIndex = BOOK_DEPTH_DEFAULT - BOOK_DEPTH_MIN, IntToStr(B.DepthComboIndex));
    B.LoadFromString('#depth 3' + CRLF);
    Check('depth.combo.index.valid', B.DepthComboIndex = PICK_THREE - BOOK_DEPTH_MIN, IntToStr(B.DepthComboIndex));
    B.LoadFromString('#depth deep' + CRLF);
    Check('depth.combo.index.invalid.none', B.DepthComboIndex = -1, IntToStr(B.DepthComboIndex));
    Check('depth.pick.five.on.invalid.repairs', B.DepthPickWrites(PICK_FIVE));
    B.SetDepth(PICK_FIVE);
    Check('depth.invalid.repaired.one.line', (B.DepthState = bdsValid) and (B.Depth = PICK_FIVE)
      and (Pos('deep', B.Snapshot) = 0) and (B.Snapshot = '#depth 5' + CRLF), B.Snapshot);
    B.LoadFromString('#depth 2' + CRLF + '#depth 9' + CRLF);
    Check('depth.combo.index.duplicate.none', B.DepthComboIndex = -1, IntToStr(B.DepthComboIndex));
    B.SetDepth(PICK_FIVE);
    Check('depth.duplicate.repaired.one.line', (B.DepthState = bdsValid) and (B.Snapshot = '#depth 5' + CRLF), B.Snapshot);
    Check('depth.combo.index.repaired', B.DepthComboIndex = PICK_FIVE - BOOK_DEPTH_MIN, IntToStr(B.DepthComboIndex));
  finally
    B.Free;
  end; // try
end;

{ Converter C-minors, review fix 1: a --form start-up error survives only a request that fails. }
{ STARTUP: the library unit list (one multi-GB `sql` read on the main thread) loads only
  for harvested rows the user is looking at -- never for a Destination edit losing focus
  with nothing harvested, nor for the Convert tab feeding the harvest behind its back. }
procedure TestClassifyDeferred;
begin
  Check('classify.deferred.empty.offscreen', ClassifyDeferred(0, False), '(nothing harvested, Unit Rules not shown)');
  Check('classify.deferred.empty.onscreen', ClassifyDeferred(0, True), '(Destination edit left with nothing harvested: no library read)');
  Check('classify.deferred.rows.offscreen', ClassifyDeferred(3, False), '(Convert tab Add...: rows wait for the Unit Rules tab)');
  Check('classify.now.rows.onscreen', not ClassifyDeferred(3, True), '(rows on screen are classified at once)');
  Check('classify.pending.note', Pos('Unit Rules tab', CLASSIFY_PENDING_NOTE) > 0, '(the deferral is said, never silent)');
end;

{ ConvRules.InputGate (N7/N11) -- the one queue filter of the main window: while the
  editor is busy (an engine wait, an hourglass section's nested pump) a click or a
  command for the main form is refused and reported, never run inside the pump and
  never queued; the progress window, dialogs and non-input messages always pass. }
procedure TestInputGate;
begin
  Check('gate.win32.keys', (GATE_WM_KEYFIRST = WM_KEYFIRST) and (GATE_WM_KEYLAST = WM_KEYLAST)
    and (GATE_WM_COMMAND = WM_COMMAND) and (GATE_BM_CLICK = BM_CLICK));
  Check('gate.win32.mouse', (GATE_WM_MOUSEMOVE = WM_MOUSEMOVE) and (GATE_WM_LBUTTONDOWN = WM_LBUTTONDOWN)
    and (GATE_WM_LBUTTONDBLCLK = WM_LBUTTONDBLCLK) and (GATE_WM_MOUSELAST = WM_MOUSELAST));
  Check('gate.win32.nc', (GATE_WM_NCMOUSEMOVE = WM_NCMOUSEMOVE) and (GATE_WM_NCMOUSELAST = WM_NCXBUTTONDBLCLK));
  Check('gate.busy.wait', EditorBusy(1, False), '(the 400 ms before the window shows counts too)');
  Check('gate.busy.hourglass', EditorBusy(0, True));
  Check('gate.idle', not EditorBusy(0, False));
  // chainform: a command posted to the main form while one of its modal dialogs is up (Rule
  // chains) is refused, not run re-entrantly inside that dialog's message loop.
  Check('gate.filter.modal', GateBusy(0, False, False), '(a modal window disables the main form: its queued commands are refused)');
  Check('gate.filter.idle', not GateBusy(0, False, True), '(idle, main form enabled)');
  Check('gate.filter.wait', GateBusy(1, False, True) and GateBusy(0, True, True), '(EditorBusy still counts)');
  Check('gate.filter.query.unchanged', not EditorBusy(0, False), '(the Busy query the drivers wait on does NOT count a modal)');
  // DRV-2b: the lost-command notice waits for the OPERATION, never for the editor to be the active application.
  Check('gate.notice.idle.due', not LostNoticeDeferred(0, False, True, False), '(idle main form, whatever application is active: the notice is due)');
  Check('gate.notice.wait', LostNoticeDeferred(1, False, True, False), '(an engine wait still runs)');
  Check('gate.notice.menu', LostNoticeDeferred(0, True, True, False), '(a menu is open)');
  Check('gate.notice.modal', LostNoticeDeferred(0, False, False, False), '(a modal window disables the main form)');
  Check('gate.notice.hourglass', LostNoticeDeferred(0, False, True, True), '(an hourglass section runs)');
  // N11: the second Add... (a posted BM_CLICK) and its WM_COMMAND form; N7: Convert.
  Check('gate.bmclick.refused', GateVerdict(BM_CLICK, True, True) = gvRefuse);
  Check('gate.command.refused', GateVerdict(WM_COMMAND, True, True) = gvRefuse, '(a button notification or a menu item)');
  Check('gate.lbutton.refused', GateVerdict(WM_LBUTTONDOWN, True, True) = gvRefuse);
  Check('gate.dblclk.refused', GateVerdict(WM_LBUTTONDBLCLK, True, True) = gvRefuse);
  Check('gate.key.dropped', (GateVerdict(WM_KEYDOWN, True, True) = gvDrop) and (GateVerdict(WM_CHAR, True, True) = gvDrop)
    and (GateVerdict(WM_SYSKEYDOWN, True, True) = gvDrop));
  Check('gate.mouse.dropped', (GateVerdict(WM_LBUTTONUP, True, True) = gvDrop) and (GateVerdict(WM_RBUTTONDOWN, True, True) = gvDrop)
    and (GateVerdict(WM_MOUSEWHEEL, True, True) = gvDrop) and (GateVerdict(WM_MOUSEHWHEEL, True, True) = gvDrop));
  Check('gate.nc.dropped', (GateVerdict(WM_NCLBUTTONDOWN, True, True) = gvDrop) and (GateVerdict(WM_NCXBUTTONDBLCLK, True, True) = gvDrop),
    '(a title-bar or menu-bar press is not a command to report)');
  Check('gate.hover.passes', (GateVerdict(WM_MOUSEMOVE, True, True) = gvPass) and (GateVerdict(WM_NCMOUSEMOVE, True, True) = gvPass));
  Check('gate.paint.passes', (GateVerdict(WM_PAINT, True, True) = gvPass) and (GateVerdict(WM_TIMER, True, True) = gvPass)
    and (GateVerdict(WM_USER + 1, True, True) = gvPass));
  Check('gate.other.window.passes', (GateVerdict(BM_CLICK, True, False) = gvPass) and (GateVerdict(WM_KEYDOWN, True, False) = gvPass),
    '(Cancel and Esc on the progress window, a message box, the Open dialog)');
  Check('gate.idle.passes', (GateVerdict(BM_CLICK, False, True) = gvPass) and (GateVerdict(WM_COMMAND, False, True) = gvPass)
    and (GateVerdict(WM_KEYDOWN, False, True) = gvPass));
  // R6: a left press on a selection control is swallowed quietly; a command still reported.
  Check('gate.sel.listbox.dropped', GateVerdictFor(WM_LBUTTONDOWN, True, True, 'ListBox') = gvDrop, 'a list selection is not a command');
  Check('gate.sel.dblclk.dropped', (GateVerdictFor(WM_LBUTTONDBLCLK, True, True, 'SysListView32') = gvDrop)
    and (GateVerdictFor(WM_LBUTTONDOWN, True, True, 'SysTreeView32') = gvDrop) and (GateVerdictFor(WM_LBUTTONDOWN, True, True, 'ComboBox') = gvDrop));
  Check('gate.sel.button.refused', (GateVerdictFor(WM_LBUTTONDOWN, True, True, 'Button') = gvRefuse)
    and (GateVerdictFor(WM_LBUTTONDOWN, True, True, '') = gvRefuse), 'unknown target stays a command');
  Check('gate.sel.command.refused', (GateVerdictFor(BM_CLICK, True, True, 'ListBox') = gvRefuse)
    and (GateVerdictFor(WM_COMMAND, True, True, 'ListBox') = gvRefuse), 'only the press is softened');
  Check('gate.sel.idle.passes', (GateVerdictFor(WM_LBUTTONDOWN, False, True, 'ListBox') = gvPass)
    and (GateVerdictFor(WM_LBUTTONDOWN, True, False, 'ListBox') = gvPass));
  Check('gate.sel.vcl.names', (GateVerdictFor(WM_LBUTTONDOWN, True, True, 'TListBox') = gvDrop) and (GateVerdictFor(WM_LBUTTONDOWN, True, True, 'TCheckListBox') = gvDrop)
    and (GateVerdictFor(WM_LBUTTONDOWN, True, True, 'TComboBox') = gvDrop) and (GateVerdictFor(WM_LBUTTONDOWN, True, True, 'TListView') = gvDrop)
    and (GateVerdictFor(WM_LBUTTONDOWN, True, True, 'TEdit') = gvDrop) and (GateVerdictFor(WM_LBUTTONDOWN, True, True, 'TcxGrid') = gvDrop), 'GetClassName of a VCL control is the Delphi class name');
  Check('gate.sel.vcl.button', (GateVerdictFor(WM_LBUTTONDOWN, True, True, 'TButton') = gvRefuse) and (GateVerdictFor(WM_LBUTTONDOWN, True, True, 'TcxButton') = gvRefuse));
  Check('gate.sel.class', IsSelectionClass('listbox') and not IsSelectionClass('Button') and not IsSelectionClass(''));
  Check('gate.name.add', CommandName('&Add...') = 'Add', CommandName('&Add...'));
  Check('gate.name.amp', CommandName('Save && close') = 'Save & close', CommandName('Save && close'));
  Check('gate.name.plain', CommandName('Delete') = 'Delete', CommandName('Delete'));
  Check('gate.name.empty', (CommandName('') = LOST_COMMAND_UNNAMED) and (LOST_COMMAND_UNNAMED = 'The click'), CommandName(''));
  Check('gate.status', LostCommandStatus('2 source unit(s) listed.', 'Add', 'Checking 1 source unit(s) for inherited instances')
    = '2 source unit(s) listed. | Add was NOT run: it was clicked while the editor was busy (Checking 1 source unit(s) for inherited instances). Click it again.',
    LostCommandStatus('2 source unit(s) listed.', 'Add', 'Checking 1 source unit(s) for inherited instances'));
  Check('gate.status.empty', LostCommandStatus('', 'Delete', 'Reading the classes of A.pas ...')
    = 'Delete was NOT run: it was clicked while the editor was busy (Reading the classes of A.pas ...). Click it again.',
    LostCommandStatus('', 'Delete', 'Reading the classes of A.pas ...'));
  Check('gate.status.convert.n1', LostCommandStatus('x', 'Convert', 'Validating') = LostConvertClickStatus('x', 'Validating'),
    '(one text for a lost Convert, however it was lost)');
  Check('gate.title.wait', BusyTitleFor('Checking 1 source unit(s)', 'Adding ...') = 'Checking 1 source unit(s)', '(the progress window names the work first)');
  Check('gate.title.status', BusyTitleFor('', ' Reading the classes of A.pas ... ') = 'Reading the classes of A.pas ...');
  Check('gate.title.unknown', (BusyTitleFor('', '  ') = BUSY_TITLE_UNKNOWN) and (BUSY_TITLE_UNKNOWN = 'another operation'));
end;

{ gateleak (2026-10-27): RunNativeDialog, the one re-entrancy guard of every native common
  dialog (Add..., File > Open / Save As, the Unit Rules browses, the curation dialogs). Their
  native loops never call Application.OnMessage, so the queue filter cannot refuse a command
  posted meanwhile; the second dialog-opening command must not run while one is up. }
procedure TestNativeDialogGuard;
var
  LUpInside, LInnerRan, LInnerResult, LRaised: Boolean;
begin
  Check('native.result.true', RunNativeDialog(function: Boolean begin Result:= True; end));
  Check('native.result.false', not RunNativeDialog(function: Boolean begin Result:= False; end));
  Check('native.idle', not NativeDialogUp, '(nothing is up between runs)');
  LUpInside:= False; LInnerRan:= False; LInnerResult:= True;
  RunNativeDialog(function: Boolean
    begin
      LUpInside:= NativeDialogUp;
      LInnerResult:= RunNativeDialog(function: Boolean begin LInnerRan:= True; Result:= True; end);
      Result:= True;
    end);
  Check('native.up.inside', LUpInside, '(the dialog is up while AExecute runs)');
  Check('native.nested.not.run', not LInnerRan, '(a second dialog-opening command under the first runs nothing)');
  Check('native.nested.false', not LInnerResult, '(and reads as cancelled)');
  Check('native.down.after', not NativeDialogUp);
  LRaised:= False;
  try
    RunNativeDialog(function: Boolean begin raise Exception.Create('dialog failed'); end);
  except
    on Exception do
      LRaised:= True;
  end;
  Check('native.raise.propagates', LRaised);
  Check('native.raise.clears', not NativeDialogUp, '(a raising dialog does not lock every later one)');
  Check('native.runs.again', RunNativeDialog(function: Boolean begin Result:= True; end));
end;

{ dlggap (2026-10-28): RunNativeDialog stops only a SECOND dialog. A command that opens none (a
  posted Save / Convert / Delete) was dispatched by the dialog's own native loop and ran under it.
  NativeLoopVerdict is the filter the editor's WH_GETMESSAGE hook applies inside those loops. }
procedure TestNativeLoopGate;
const
  WM_PAINT_ = $000F;
  WM_TIMER_ = $0113;
begin
  Check('native.loop.idle.passes', NativeLoopVerdict(GATE_WM_COMMAND, False, True, '') = gvPass,
    '(no dialog up: Application.OnMessage owns the VCL pumps)');
  Check('native.loop.command.refused', NativeLoopVerdict(GATE_WM_COMMAND, True, True, '') = gvRefuse,
    '(a posted Save / Convert / menu item for the editor under a dialog)');
  Check('native.loop.bmclick.refused', NativeLoopVerdict(GATE_BM_CLICK, True, True, 'TButton') = gvRefuse,
    '(a posted Delete button click)');
  Check('native.loop.command.listbox.refused', NativeLoopVerdict(GATE_WM_COMMAND, True, True, 'TListBox') = gvRefuse,
    '(a command stays a command whatever the class)');
  Check('native.loop.dialog.input.passes', NativeLoopVerdict(GATE_WM_COMMAND, True, False, 'Button') = gvPass,
    '(the dialog''s own buttons work)');
  Check('native.loop.dialog.key.passes', NativeLoopVerdict(GATE_WM_KEYFIRST, True, False, 'Edit') = gvPass);
  Check('native.loop.key.dropped', NativeLoopVerdict(GATE_WM_KEYFIRST, True, True, '') = gvDrop);
  Check('native.loop.selection.dropped', NativeLoopVerdict(GATE_WM_LBUTTONDOWN, True, True, 'TListBox') = gvDrop);
  Check('native.loop.press.refused', NativeLoopVerdict(GATE_WM_LBUTTONDOWN, True, True, 'TButton') = gvRefuse);
  Check('native.loop.paint.passes', NativeLoopVerdict(WM_PAINT_, True, True, '') = gvPass);
  Check('native.loop.timer.passes', NativeLoopVerdict(WM_TIMER_, True, True, '') = gvPass,
    '(the notice timer runs; LostNoticeDeferred holds it while the editor is disabled)');
  Check('native.loop.notice', LostCommandStatus('', 'Save', NATIVE_DIALOG_BUSY_TITLE)
    = 'Save was NOT run: it was clicked while the editor was busy (a file or folder dialog was open). Click it again.');
  Check('native.loop.notice.deferred', LostNoticeDeferred(0, False, False, False),
    '(under the dialog the editor is disabled: the notice waits until it closes)');
end;procedure TestConverterMinorsStartup;
const
  FORM_ERR = '--form "X.pas" does not exist.';
  REQ_STATUS = 'Request from the IDE: convert 1 selected component(s)';
  REQ_REFUSED = 'Convert request r.json refused: no book';
begin
  Check('startup.error.request.ok.shows.own.status', StartupErrorStatus(FORM_ERR, REQ_STATUS, True) = '');
  Check('startup.error.request.failed.keeps.both', StartupErrorStatus(FORM_ERR, REQ_REFUSED, False) = FORM_ERR + ' ' + REQ_REFUSED);
  Check('startup.error.none.leaves.status', StartupErrorStatus('', REQ_REFUSED, False) = '');
end;

{ R2 (owner design 2026-10-25): the capability probe's pure decisions -- version first,
  which case the wait question names, how info --json is read, what the status says,
  and that only a real answer is cached for the session. The adapter half runs against
  an engine path that does not exist (no engine is started, no DB is read). }
procedure TestCapabilityProbeVersions;
const
  VERSION_OUT = '(loaded defaults from C:\Projects\.drag-lint.json)' + sLineBreak + 'drag-lint 1.33.0-alpha' + sLineBreak;
  V1330: TEngineVersion = (Major: 1; Minor: 33; Patch: 0);
var
  V, W : TEngineVersion;
begin
  // --- version first: the token after "drag-lint " on its own line ---
  Check('probe.version.text', EngineVersionText(VERSION_OUT) = '1.33.0-alpha', EngineVersionText(VERSION_OUT));
  Check('probe.version.text.none', (EngineVersionText('') = '') and (EngineVersionText('(loaded defaults from x)') = ''));
  Check('probe.version.parse', TryParseEngineVersion('1.33.0-alpha', V) and (V.Major = V1330.Major) and (V.Minor = V1330.Minor) and (V.Patch = V1330.Patch));
  Check('probe.version.parse.bad', not TryParseEngineVersion('', V) and not TryParseEngineVersion('1.28', V)
    and not TryParseEngineVersion('alpha', V) and not TryParseEngineVersion('1..3', V));
  // Numeric, never lexical: 1.28.10 is newer than 1.28.3, 1.3.0 older than 1.28.3.
  Check('probe.version.compare', TryParseEngineVersion('1.28.10', V) and TryParseEngineVersion('1.28.3', W)
    and (CompareEngineVersions(V, W) > 0) and (CompareEngineVersions(W, V) < 0) and (CompareEngineVersions(W, W) = 0));
  Check('probe.version.compare.minor', TryParseEngineVersion('1.3.0', V) and TryParseEngineVersion('1.28.3', W)
    and (CompareEngineVersions(V, W) < 0));
  Check('probe.version.compare.major', TryParseEngineVersion('2.0.0', V) and TryParseEngineVersion('1.99.99', W)
    and (CompareEngineVersions(V, W) > 0));
  // --- which case: against REQUIRED_ENGINE_VERSION (1.28.3, convert_qualify_fix) ---
  Check('probe.required.is.qualify.fix', REQUIRED_ENGINE_VERSION = '1.28.3');
  Check('probe.case.ok', (ProbeCaseFor('1.33.0-alpha') = pcVersionOk) and (ProbeCaseFor(REQUIRED_ENGINE_VERSION) = pcVersionOk)
    and (ProbeCaseFor('1.28.3-alpha') = pcVersionOk));
  Check('probe.case.too.old', (ProbeCaseFor('1.28.2-alpha') = pcVersionTooOld) and (ProbeCaseFor('1.20.6') = pcVersionTooOld));
  Check('probe.case.unknown', (ProbeCaseFor('') = pcVersionUnknown) and (ProbeCaseFor('garbage') = pcVersionUnknown));
end;

procedure TestFieldRefsGate;
begin
  Check('ndgate.min.version', FIELD_REFS_MIN_ENGINE_VERSION = '1.35.1');
  Check('ndgate.ok.at.min', FieldRefsGateNote('1.35.1-alpha') = '');
  Check('ndgate.ok.newer', (FieldRefsGateNote('1.36.0-alpha') = '') and (FieldRefsGateNote('2.0.0') = ''));
  Check('ndgate.old.says.so', (FieldRefsGateNote('1.35.0-alpha') <> '') and (FieldRefsGateNote('1.28.3') <> ''));
  Check('ndgate.old.names.versions', ContainsText(FieldRefsGateNote('1.35.0-alpha'), '1.35.0-alpha') and ContainsText(FieldRefsGateNote('1.35.0-alpha'), '1.35.1'));
  Check('ndgate.unknown.is.not.trusted', (FieldRefsGateNote('') <> '') and (FieldRefsGateNote('garbage') <> ''));
end;

procedure TestCapabilityProbeAnswers;
const
  INFO_OUT = '(loaded defaults)' + sLineBreak + '{"schema":"info/1","version":"1.33.0-alpha","capabilities":{"pas_uses":true,"cli_verbs":61,"batch_units":true,"glyph_stitch":false}}';
  NO_ENGINE_DIR = 'no-such-dir-r2'; // under %TEMP%: a folder that must NOT exist, so the adapter cannot start it
  EXIT_OK = 0;
  EXIT_FAIL = 2;
  CAPS_IN_INFO_OUT = 2;
var
  Caps: TArray<string>;
  LOut: string;
begin
  // --- info --json: an answer (even with no capabilities) vs no answer ---
  Check('probe.info.answer', TryParseInfoCapabilities(INFO_OUT, Caps) and (Length(Caps) = CAPS_IN_INFO_OUT)
    and MatchText('pas_uses', Caps) and MatchText('batch_units', Caps) and not MatchText('glyph_stitch', Caps));
  Check('probe.info.old.engine.is.answer', TryParseInfoCapabilities('{"schema":"info/1"}', Caps) and (Length(Caps) = 0));
  Check('probe.info.no.answer', not TryParseInfoCapabilities('', Caps) and not TryParseInfoCapabilities('error: busy', Caps)
    and not TryParseInfoCapabilities('{not json', Caps) and (Length(Caps) = 0));
  Check('probe.info.engine.reader.agrees', Length(ParseCapabilityNames(INFO_OUT)) = CAPS_IN_INFO_OUT);
  // --- outcome: a real answer wins; else gave-up vs failed ---
  Check('probe.outcome.answered', (ProbeOutcomeFor(EXIT_OK, True, False) = poAnswered) and (ProbeOutcomeFor(EXIT_OK, True, True) = poAnswered));
  Check('probe.outcome.not.waited', ProbeOutcomeFor(ENGINE_OUTCOME_CANCELLED, False, True) = poNotWaited);
  Check('probe.outcome.failed', (ProbeOutcomeFor(EXIT_FAIL, True, False) = poFailed) and (ProbeOutcomeFor(EXIT_OK, False, False) = poFailed)
    and (ProbeOutcomeFor(ENGINE_OUTCOME_TIMEOUT, False, False) = poFailed));
  // --- cached only when answered: the old code cached EVERY outcome (FProbed:= True) ---
  Check('probe.cached.answered.only', ProbeIsCached(poAnswered) and not ProbeIsCached(poFailed) and not ProbeIsCached(poNotWaited));
  // --- the adapter half: an engine that cannot start is a FAILED probe, not "no capabilities" ---
  var LEngine: TEngineAdapter:= TEngineAdapter.Create(TPath.Combine(TPath.Combine(TPath.GetTempPath, NO_ENGINE_DIR), 'drag-lint.exe'), nil);
  try
    var LVerCode: Integer:= LEngine.VersionOutput(nil, LOut);
    Check('probe.adapter.version.no.engine', (LVerCode <> EXIT_OK) and (ProbeCaseFor(EngineVersionText(LOut)) = pcVersionUnknown), IntToStr(LVerCode));
    var LInfoCode: Integer:= LEngine.InfoOutput(nil, LOut);
    var LOutcome: TProbeOutcome:= ProbeOutcomeFor(LInfoCode, TryParseInfoCapabilities(LOut, Caps), False);
    Check('probe.adapter.info.no.engine.failed', (LInfoCode <> EXIT_OK) and (LOutcome = poFailed) and not ProbeIsCached(LOutcome), IntToStr(LInfoCode));
  finally
    LEngine.Free;
  end; // try
end;

procedure TestCapabilityProbeTexts;
var
  LText: string;
begin
  // --- the question names the case ---
  LText:= WaitQuestionText(pcVersionOk, '1.33.0-alpha');
  Check('probe.question.ok', ContainsText(LText, '1.33.0-alpha') and ContainsText(LText, 'still') and ContainsText(LText, 'Keep waiting?')
    and ContainsText(LText, REDUCED_FEATURES_TEXT) and not ContainsText(LText, 'older'), LText);
  LText:= WaitQuestionText(pcVersionTooOld, '1.27.0');
  Check('probe.question.too.old', ContainsText(LText, '1.27.0') and ContainsText(LText, 'older than') and ContainsText(LText, REQUIRED_ENGINE_VERSION)
    and ContainsText(LText, 'Keep waiting?'), LText);
  LText:= WaitQuestionText(pcVersionUnknown, '');
  Check('probe.question.unknown', ContainsText(LText, 'did not report its version') and ContainsText(LText, 'Keep waiting?'), LText);
  // --- status: reduced mode says so plainly, and that it comes back ---
  LText:= ProbeStatusText(poNotWaited, pcVersionOk, '1.33.0-alpha');
  Check('probe.status.not.waited', ContainsText(LText, 'capability check did not finish') and ContainsText(LText, REDUCED_FEATURES_TEXT)
    and ContainsText(LText, 'come back on the next check'), LText);
  LText:= ProbeStatusText(poFailed, pcVersionUnknown, '');
  Check('probe.status.failed', ContainsText(LText, 'capability check failed') and ContainsText(LText, REDUCED_FEATURES_TEXT)
    and ContainsText(LText, 'come back on the next check') and not ContainsText(LText, 'engine support pending'), LText);
  LText:= ProbeStatusText(poAnswered, pcVersionTooOld, '1.27.0');
  Check('probe.status.answered.too.old', ContainsText(LText, '1.27.0') and ContainsText(LText, 'older than') and ContainsText(LText, REQUIRED_ENGINE_VERSION), LText);
  Check('probe.status.answered.ok.silent', (ProbeStatusText(poAnswered, pcVersionOk, '1.33.0') = '') and (ProbeStatusText(poAnswered, pcVersionUnknown, '') = ''));
end;

procedure TestCapabilityProbe;
begin
  TestCapabilityProbeVersions;
  TestFieldRefsGate;
  TestCapabilityProbeAnswers;
  TestCapabilityProbeTexts;
end;

{$I inc\EncodingLevelTests.inc}
{$I inc\EncodingReadersTests.inc}
{$I inc\EncodingEngineTests.inc}
{$I inc\EncodingApplyTests.inc}
{$I inc\EncodingTabTests.inc}
{$I inc\EncodingPreRunTests.inc}
{$I inc\OpenedStatusTests.inc}
{$I inc\EncodingBookPlacesTests.inc}
{$I inc\RunnerDecisionTests.inc}
{$I inc\MigrateTests.inc}
{$I inc\RuleChainTests.inc}
{$I inc\AncestorGraphTests.inc}

begin
  try
    if ResolveExe <> '' then
      Writeln('engine: ', ResolveExe)
    else
      Writeln('engine: (none) -- ', GEngineWhy);
    TestReFindCorpusLoads;
    TestReFindCorpusReconstructs;
    TestConversionLibraryLoads;
    TestConversionLibraryReconstructs;
    TestConversionLibraryRemovesAreSafe;
    TestConversionLibraryNearMissNotIgnored;
    TestBlockSplitRulesRoundTrip;
    TestBlockSplitTrailing;
    TestBlockOpsSelection;
    TestBlockOpsSelectionCorpus;
    TestApplyIntegrity;
    TestApplyIntegrityCorpus;
    TestWorkingSetSelection;
    TestWorkingSetSelectionCorpus;
    TestTagDirective;
    TestCatalogTags;
    TestBlockSplitCastLibRoundTrip;
    TestBlockLabel;
    TestBlockOpsSplit;
    TestBlockOpsEnablement;
    TestMergeSkipsDuplicate;
    TestMergeReportsConflict;
    TestMergeAllowsFanOut;
    TestMergeAppendsUnmatchedBlock;
    TestComposePrecedence;
    TestBackupRotation;
    TestBackupFailureAborts;
    TestComposedFileValidates;
    TestMergeOtherLines;
    TestConcatBlocksPure;
    TestMergeConflictOrdinals;
    TestWorkingSetOps;
    TestWorkingSetSyncFromText;
    TestGrammarGuard;
    TestCastLibMergeRefused;
    TestDuplicateHeaders;
    TestScanDfm;
    TestScanDfmSkipRobustness;
    TestScanPasAndMatch;
    TestScanPasEndOfTextSafety;
    TestComputeUsage;
    TestScanPasReceiverAndComments;
    TestScanDfmInstanceNames;
    TestScanUsesClauses;
    TestScanUsesClausesLimits;
    TestScanUsesClausesSections;
    TestScanClassesDeclared;
    TestPlatform;
    TestUnitDirectives;
    TestUnitSets;
    TestDeclaringUnit;
    TestEngineSetDbs;
    TestPlatformRescope;
    TestRoundTrip;
    TestParseKinds;
    TestCastGuard;
    TestBlockHelpers;
    TestEditReemit;
    TestCastClassifier;
    TestCastLibParse;
    TestCastLibTolerant;
    TestClassCastFor;
    TestCastLibFile;
    TestClassCastLinkRoundTrip;
    TestUnknownTypeInference;
    TestProptreeParse;
    TestProptreeNoise;
    TestProptreeNotObject;
    TestProptree2Fields;
    TestSaveComplete;
    TestBookDepth;
    TestConvertFromOnly;
    TestPickerDatasource;
    TestFillFromUnit;
    TestProptreeBareClass;
    TestProptree2Live;
    TestThemeModel;
    TestPropCellText;
    TestPlatformDefaults;
    TestEngineTimeoutHeadroom;
    TestProptreeRefsAsLeavesLive;
    TestResolveHardFailureIsReported;
    TestControlTypesFromNonProjectUnit;
  TestConvCatalog;
  TestConvCatalogValueCast;
  TestConvCatalogTFileNameStripDB;
    TestAcceptanceTcxButtonToPool;
    TestQueryLocationParse;
    TestQuerySymbolTieBreak;
    TestEnumMembersParse;
    TestGoToDefinitionLive;
    TestMappingRules;
    TestMappingRoundTrip;
    TestMappingWhenWithoutSets;
    TestMappingEmit;
    TestSaveCompleteKeepsApplyOnly;
    TestBlockMapsSomething;
    TestSaveCompleteKeepsIgnoreOnly;
    TestReplaceMapping;
    TestMappingValidation;
    TestMappingBadLiteral;
    TestMappingIssueSeverity;
    TestMappingFold;
    TestMappingDivergentWhenFrom;
    TestMappingGridHooks;
    TestFormTypesScan;
    TestSkipList;
    TestFormTypesFilter;
    TestApplySkipMarks;
    TestClassRowModel;
    TestSelectedRowMapping;
    TestFormTypeRendering;
    TestDescribeOutlineOutcome;
    TestRuleCatalogParse;
    TestRulesForType;
    TestRuleCatalogIndex;
    TestRuleCatalogDuplicates;
    TestSameBookDups;
    TestMappingCatalog;
    TestHeaderIndexFor;
    TestAtomFileNaming;
    TestRuleCatalogRealFolder;
    TestSuggestEnumPairs;
    TestOutlineClassNames;
    TestScratchDbPath;
    TestOutlineClassesLive;
    TestMissingUnitNodes;
    TestUnitPickFilter;
    TestUnitPickMulti;
    TestBookSnapshot;
    TestConvertRun;
    TestConvertSourceRow;
    TestConvertRunner;
    TestConvertRunnerFaults;
    TestRunSteps;
    TestRunStepText;
    TestBatchStepText;
    TestBatchRunner;
    TestRunnerDecisions;
    TestRestorePoint;
    TestJobRunsBatched;
    TestBatchSplit;
    TestMixedRun;
    TestReindexProject;
    TestConvertRunnerLive;
    TestInheritanceScan;
    TestInheritancePairs;
    TestInheritanceWalk;
    TestInheritanceDecisions;
    TestInheritanceWalkEdges;
    TestInheritanceCodeUses;
    TestClassLookup;
    TestClassLookupLive;
    TestInheritedApply;
    TestInheritedActions;
    TestInheritedCodeUnconverted;
    TestInheritedCodeMapped;
    TestInheritedRunLive;
    TestCodeRefs;
    TestCodeRefsLive;
    TestInheritanceTabAnalysis;
    TestInheritanceTabR4;
    TestInheritedStateTexts;
    TestInheritanceTabDiskAndStale;
    TestInheritanceTabGate;
    TestUnitPickPlatform;
    TestStatusRows;
    TestUnitListSql;
    TestListUnitsPerDb;
    TestUsesHarvestText;
    TestDprMembers;
    TestHarvestMergeAndFlag;
    TestProjectSettings;
    TestProjectFileForDb;
    TestHarvestFiles;
    TestUnitResolver;
    TestUnitResolverDisk;
    TestUnitMask;
    TestFilterHarvestRows;
    TestDestPlatformLabel;
    TestEngineProgress;
    TestEngineArgsAndCaps;
    TestCapabilityProbeTimeout;
    TestAnsiChunkDecode;
    TestOutputEncoding;
    TestStartupProbeDue;
    TestRunCaptureStreaming;
    TestProptreeCancelState;
    TestChooseTestEngine;
    TestStdoutSeparateFromStderr;
    TestProptreeResolveInRunner;
    TestRunInLongCall;
    TestResolveCache;
    TestValidateParse;
    TestValidate1262Note;
    TestValidateScopeBlocks;
    TestValidateScopeRun;
    TestValidatePairCache;
    TestValidateTextStreams;
    TestValidateScopeCancel;
    TestGlyphLinkParse;
    TestGlyphDecisions;
    TestGlyphAssignGuard;
    TestGlyphCountLinkEdit;
    TestGlyphGridMarkNodes;
    TestGlyphCastLibArgs;
    TestGlyphApplyParse;
    TestGlyphRunner;
    TestGlyphValidateMarks;
    TestGlyphLinkMerge;
    TestGlyphConvertTab;
    TestConvertRequestParse;
    TestConvertRequestValidate;
    TestConvertRequestCaps;
    TestConvertScope;
    TestConvertRequestLaunch;
    TestRunnerScope;
    TestScopeForUnit;
    TestRunnerLiveOnly;
    TestApply1270Items;
  TestApply1315Fields;
  TestConvertBatch;
  TestApplyBadShapes;
  TestEngineJsonShapes;
  TestWarnCheckRefDirectives;
  TestBdeBookWarnCheckRef;
  TestRunner1315;
    TestApply1270Uses;
    TestApply1270Notes;
    TestApply1270Report;
    TestRunnerExit6;
    TestRunnerExit6Stops;
    TestApply1270Remainder;
    TestWorkListParse;
    TestWorkListSortFilter;
    TestWorkListSummaryMerge;
  TestWorkListRefused;
    TestWorkListRunGoTo;
    TestWorkListResolution;
    TestQualifyParse;
    TestQualifyNotes;
    TestQualifyFix;
    TestQualifyUse;
    TestQualifyAll;
    TestQualifyRunner;
    TestConverterMinorsA;
    TestConverterMinorsB;
    TestConverterMinorsC;
    TestConverterMinorsD;
    TestConverterMinorsDepth;
    TestConverterMinorsStartup;
    TestInputGate;
    TestNativeDialogGuard;
    TestNativeLoopGate;
    TestClassifyDeferred;
    TestCapabilityProbe;
    TestEncodingLevels;
    TestEncodingReaders;
    TestEncodingEngine;
    TestEncodingApply;
    TestEncodingTab;
    TestEncodingPreRun;
    TestOpenedStatusText;
    TestEncodingBookPlaces;
    TestMigrateModel;
    TestMigrateBdeTail;
    TestDataDbBook;
    TestMigrateBlocks;
    TestMigrateApply;
    TestMigrateNotes;
    TestMigrateWorkList;
    TestMigrateDecisions;
    TestMigrateTabHandoff;
    TestMigrateReviewMinors;
    TestMigrateFollowups;
    TestRuleChainsDetect;
    TestRuleChainsTexts;
    TestRuleChainsMarks;
    TestRuleChainsMerge;
    TestRuleChainsSplit;
    TestRuleChainsUi;
    TestAncestorFromTypes;
    TestAncestorGraphWalk;
    TestAnalyzeAncestors;
    TestAncestorChainUnion;
    TestAncestorOrder;
    TestUnindexedAncestors;
    TestMissingAncestorsBlock;
    TestAmbiguousAncestors;
    TestLibraryFailedVclRoots;

    FreeAndNil(GParseBook);

    Writeln('');
    Writeln(Format('model-tests: %d pass / %d fail / %d skip / %d total', [GPass, GFail, GSkip, GPass + GFail + GSkip]));
    if GFail > 0 then
      Halt(1);
  except
    on E: Exception do
    begin
      Writeln('EXCEPTION: ', E.ClassName, ': ', E.Message);
      Halt(2);
    end;
  end; // try
end. // begin
