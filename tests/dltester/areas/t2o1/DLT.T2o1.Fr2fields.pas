unit DLT.T2o1.Fr2fields;

/// <summary>Twin of run_v161_FR2FIELDS.ps1 (lane FR2-FIELDS, schema 7): non-data dataset fields (lookup, calc, internal-calc, aggregate) with ALL their DFM properties in `repo read-dfm` (F1-F7: LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS, schema-6 repository) and `repo write-dfm` (W1-W7: the lookup wired to the STORED dataset although two datasets read UNITS, the property lines in the lookup / calc / aggregate blocks, the round trip, an unknown FIELD_PROPS line warned and not written, a stored dataset that is not in the form).</summary>
/// <remarks>Same checks and expectations as the runner (16 checks). Fixtures: tests\fixtures\fieldrepo\fr2fields (copied per scenario). The engine runs in-process (TDLEngine), stdout and stderr merged as the runner's 2&gt;&amp;1 with CRLF read as LF. Repositories and backups are scratch files. Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_FR2FIELDS.ps1 twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1Fr2fieldsTest = class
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
    procedure O1Fr2fieldsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir;

const
  Latin1CodePage = 28591;

type
  /// <summary>Exit code and merged output of one verb run.</summary>
  TRun = record
    Code: Integer;
    Out: string;
    /// <summary>Whether the output holds the text.</summary>
    function Has(const pText: string): Boolean;
  end;

function TRun.Has(const pText: string): Boolean;
begin
  Result:= Out.Contains(pText);
end;

/// <summary>Runs one engine verb; the output has LF line ends.</summary>
function Run(pFx: TC4Fx; const pArgs: array of string): TRun;
begin
  var R: TDLRunResult:= TDLEngine.Run(pArgs, pFx.Work);
  Result.Code:= R.ExitCode;
  Result.Out:= R.Both.Replace(#13#10, #10);
end;

/// <summary>Runs repo read-dfm (dfm to repo).</summary>
function ReadDfm(pFx: TC4Fx; const pDfm, pRepo: string; pApply: Boolean = False): TRun;
begin
  var A: TArray<string>:= ['repo', 'read-dfm', '--repo', pRepo, '--dfm', pDfm, '--direction', 'dfm-to-repo'];
  if pApply then
    A:= A + ['--apply'];
  Result:= Run(pFx, A);
end;

/// <summary>Runs repo write-dfm (repo to dfm) of qryItems, all names.</summary>
function WriteDfm(pFx: TC4Fx; const pDfm, pRepo: string; pApply: Boolean = False): TRun;
begin
  var A: TArray<string>:= ['repo', 'write-dfm', '--repo', pRepo, '--dfm', pDfm, '--direction', 'repo-to-dfm', '--dataset', 'qryItems', '--names', 'all'];
  if pApply then
    A:= A + ['--apply'];
  Result:= Run(pFx, A);
end;

/// <summary>The text after "-> " of the insert line of one DL_FIELDS_INFO key; empty when absent.</summary>
function LineOf(const pRun: TRun; const pKey: string): string;
begin
  var M: TMatch:= TRegEx.Match(pRun.Out, '^\[\d+\] insert DL_FIELDS_INFO ' + TRegEx.Escape(pKey) + ':  -> (.*)$', [roMultiLine]);
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

/// <summary>A file's text decoded as Latin-1.</summary>
function Latin1Text(const pPath: string): string;
begin
  var Enc: TEncoding:= TEncoding.GetEncoding(Latin1CodePage);
  try
    Result:= TFile.ReadAllText(pPath, Enc);
  finally
    Enc.Free;
  end;
end;

/// <summary>The DFM block of one component: from its object line to the end at the same indentation.</summary>
function BlockOf(const pText, pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '^( *)object ' + TRegEx.Escape(pName) + ':.*?^\1end\r?$', [roMultiLine, roSingleLine]);
  Result:= (if M.Success then M.Value else '');
end;

/// <summary>Occurrences of a text.</summary>
function CountOf(const pText, pWhat: string): Integer;
begin
  Result:= C4Occ(pText, pWhat);
end;

/// <summary>The text backup of a repository.</summary>
function Backup(pFx: TC4Fx; const pRepo: string): string;
begin
  var F: string:= pFx.P('bk-' + TDLWorkDir.UniqueTag + '.txt');
  Run(pFx, ['repo', 'backup', '--repo', pRepo, '--output', F]);
  Result:= Latin1Text(F);
end;

/// <summary>Restores pText as the backup of a new repository file.</summary>
function RestoreFrom(pFx: TC4Fx; const pText, pTo: string): TRun;
begin
  var F: string:= pFx.P('ed-' + TDLWorkDir.UniqueTag + '.txt');
  TFile.WriteAllText(F, pText, TEncoding.ASCII);
  Result:= Run(pFx, ['repo', 'restore', '--repo', pTo, '--in', F]);
end;

/// <summary>A copy of the fixture forms in a new scratch sub folder.</summary>
function Forms(pFx: TC4Fx; const pName: string): string;
begin
  pFx.CopyFixture('tests\fixtures\fieldrepo\fr2fields', pName);
  Result:= pFx.P(pName);
end;

procedure TDLT2o1Fr2fieldsTest.SetupFixture;  // dl:ok cyclomatic-complexity@7368 -- REVIEWED 2026-12-04 DTEST2o: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state; REVIEWED 2026-12-16 v169 INT-ROLL8: fixture rewrites follow repository schema 11; still one check per FRec.Add
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2ofr2fields');
  try
    var F1: string:= Forms(Fx, 'f1');
    var X: string:= Fx.P('x.dlrepo');
    Run(Fx, ['repo', 'init', '--repo', X]);
    var R: TRun:= ReadDfm(Fx, TPath.Combine(F1, 'uItems.dfm'), X);
    var Lk: string:= LineOf(R, 'ITEMS|UNITNAME');
    var Calc: string:= LineOf(R, 'ITEMS|TOTAL');
    var Agg: string:= LineOf(R, 'ITEMS|SUMQ');
    FRec.Add('F1 lookup: LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS', Lk.Contains('LOOKUP_DATASET=qryUnits2; LOOKUP_CACHE=1; FIELD_PROPS=ReadOnly = True\r\nTag = 7;') and Lk.EndsWith('DESTTABLE=UNITS'), 'exit=' + IntToStr(R.Code) + ' [' + Lk + ']'#10 + R.Out);
    // 1.62 ORM3-FILL OQ3 caption rule: a label equal to the derived default caption (TOTAL -> Total) is not planned, so DISPLAY_LABEL=Total is absent
    FRec.Add('F2 calc: FIELD_PROPS without DisplayLabel and OnGetText', Calc.Contains('FIELD_PROPS=ProviderFlags = []\r\nTag = 3') and not TRegEx.IsMatch(Calc, 'DISPLAY_LABEL=(?!Total)') and
      not TRegEx.IsMatch(Calc, 'FIELD_PROPS=[^;]*(DisplayLabel|OnGetText)'), '[' + Calc + ']');
    FRec.Add('F3 aggregate: FIELD_PROPS lines, Expression stays in CALC_BODY', Agg.Contains('FIELD_PROPS=Active = True\r\nVisible = True\r\nGroupingLevel = 1\r\nIndexName = ''ixUnit''') and
      Agg.Contains('CALC_BODY=SUM(QTY)') and not TRegEx.IsMatch(Agg, 'FIELD_PROPS=[^;]*Expression'), '[' + Agg + ']');
    var Qty: string:= LineOf(R, 'ITEMS|QTY');
    FRec.Add('F4 a data field: FIELD_PROPS = its other stated lines (1.67 TT-1 part B), LOOKUP_* only on the lookup', (Qty <> '') and Qty.EndsWith('FIELD_PROPS=Required = True') and not Qty.Contains('LOOKUP_') and not Calc.Contains('LOOKUP_') and not Agg.Contains('LOOKUP_'),
      '[' + Qty + '] [' + Calc + '] [' + Agg + ']');
    var Ap: TRun:= ReadDfm(Fx, TPath.Combine(F1, 'uItems.dfm'), X, True);
    var R2: TRun:= ReadDfm(Fx, TPath.Combine(F1, 'uItems.dfm'), X);
    var Bk: string:= Backup(Fx, X);
    FRec.Add('F5 apply; a second read has no change; the backup holds the cells', (Ap.Code = 0) and R2.Has('direction dfm-to-repo, 0 changes') and Bk.Contains('LOOKUP_DATASET=qryUnits2') and
      TRegEx.IsMatch(Bk, '^LOOKUP_CACHE=1\r?$', [roMultiLine]), Ap.Out + #10 + R2.Out);
    var Dfm6: string:= TPath.Combine(F1, 'uItems.dfm');
    TFile.WriteAllText(Dfm6, Latin1Text(Dfm6).Replace('LookupCache = True', 'LookupCache = False'), TEncoding.ASCII);
    var R3: TRun:= ReadDfm(Fx, Dfm6, X);
    FRec.Add('F6 LookupCache False: update LOOKUP_CACHE 1 -> 0, checked', TRegEx.IsMatch(R3.Out, '^\[\d+\] update DL_FIELDS_INFO ITEMS\|UNITNAME LOOKUP_CACHE: 1 -> 0$', [roMultiLine]) and
      R3.Has('direction dfm-to-repo, 1 changes, 0 blocked, 0 unchecked'), R3.Out);
    // a schema-6 repository: the backup of an empty one, version lines set to 6, restored into a new file
    var E7: string:= Fx.P('e7.dlrepo');
    Run(Fx, ['repo', 'init', '--repo', E7]);
    var T6: string:= Backup(Fx, E7);
    T6:= TRegEx.Replace(T6, '^#DLREPO 15', '#DLREPO 6', [roMultiLine]);
    T6:= TRegEx.Replace(T6, '^META_VALUE=15', 'META_VALUE=6', [roMultiLine]);
    T6:= TRegEx.Replace(T6, '^#end DL_(GRID_CONTAINERS|TABLES_INFO|INDICES|INDEX_SEGMENTS|ENUM_TYPES|DATASET_HOMES|FIELD_PROVENANCE|GRID_VIEW_EVENTS|DATASET_ORIGINS|EVENT_SIDES|DATASET_EVENTS) 0\r?\n', '', [roMultiLine]);
    var V6: string:= Fx.P('v6.dlrepo');
    var Rs: TRun:= RestoreFrom(Fx, T6, V6);
    var I6: TRun:= Run(Fx, ['repo', 'info', '--repo', V6]);
    var F7: string:= Forms(Fx, 'f7');
    var R6: TRun:= ReadDfm(Fx, TPath.Combine(F7, 'uItems.dfm'), V6, True);
    FRec.Add('F7a the fixture repository is schema 6', (Rs.Code = 0) and TRegEx.IsMatch(I6.Out, 'schema[^\n]*\b6\b'), Rs.Out + #10 + I6.Out);
    FRec.Add('F7b schema 6: read-dfm applies, one warning, no schema-7 cell', (R6.Code = 0) and (CountOf(R6.Out, 'run repo migrate --apply') = 1) and
      R6.Has('warning: the repository is schema 6: the lookup dataset, lookup cache and other properties of 3 non-data fields are not read') and not TRegEx.IsMatch(R6.Out, 'LOOKUP_DATASET|FIELD_PROPS'), R6.Out);

    // ---- write-dfm
    var W1: string:= Forms(Fx, 'w1');
    var Y: string:= Fx.P('y.dlrepo');
    Run(Fx, ['repo', 'init', '--repo', Y]);
    ReadDfm(Fx, TPath.Combine(W1, 'uItems.dfm'), Y, True);
    var Dst: string:= TPath.Combine(W1, 'uDst.dfm');
    var P: TRun:= WriteDfm(Fx, Dst, Y);
    FRec.Add('W1 the lookup is wired to the stored dataset (two datasets read UNITS)', TRegEx.IsMatch(P.Out, '^\[\d+\] insert uDst\.dfm qryItemsUNITNAME:  -> TStringField;[^\n]*LookupDataSet = qryUnits2', [roMultiLine]) and not P.Has('2 datasets read UNITS'), P.Out);
    var Wp: TRun:= WriteDfm(Fx, Dst, Y, True);
    var T: string:= Latin1Text(Dst);
    var Bl: string:= BlockOf(T, 'qryItemsUNITNAME');
    var Bc: string:= BlockOf(T, 'qryItemsTOTAL');
    var Ba: string:= BlockOf(T, 'qryItemsSUMQ');
    FRec.Add('W2 lookup block: LookupDataSet, LookupCache, ReadOnly, Tag', (Wp.Code = 0) and Bl.Contains('LookupDataSet = qryUnits2') and Bl.Contains('LookupCache = True') and Bl.Contains('ReadOnly = True') and Bl.Contains('Tag = 7'),
      'exit=' + IntToStr(Wp.Code) + #10 + Wp.Out);
    FRec.Add('W3 calc block: ProviderFlags and Tag', Bc.Contains('ProviderFlags = []') and Bc.Contains('Tag = 3') and Bc.Contains('FieldKind = fkCalculated'), Bc);
    FRec.Add('W4 aggregate block: GroupingLevel, IndexName, Active; Visible once', Ba.Contains('GroupingLevel = 1') and Ba.Contains('IndexName = ''ixUnit''') and Ba.Contains('Active = True') and
      (CountOf(Ba, 'Visible = True') = 1) and Ba.Contains('Expression = ''SUM(QTY)'''), Ba);
    var Rr: TRun:= ReadDfm(Fx, Dst, Y);
    FRec.Add('W5 round trip: no change of a non-data row of ITEMS', (Rr.Code = 0) and not TRegEx.IsMatch(Rr.Out, '^\[\d+\] (insert|update) DL_FIELDS_INFO ITEMS\|(UNITNAME|TOTAL|SUMQ)', [roMultiLine]), Rr.Out);

    // W6: an unknown property line in FIELD_PROPS of TOTAL
    var W6: string:= Forms(Fx, 'w6');
    var Z: string:= Fx.P('z.dlrepo');
    var Src: string:= Backup(Fx, Y);
    var At: Integer:= Src.IndexOf('[DL_FIELDS_INFO ITEMS|TOTAL]');
    var Anchor: string:= 'FIELD_PROPS:'#13#10' |ProviderFlags';
    var Ins: Integer:= (if At < 0 then -1 else Src.IndexOf(Anchor, At));
    if Ins >= 0 then
      Src:= Src.Substring(0, Ins + Length('FIELD_PROPS:'#13#10)) + ' |Bogus = 1\r'#13#10 + Src.Substring(Ins + Length('FIELD_PROPS:'#13#10));
    var Rz: TRun:= RestoreFrom(Fx, Src, Z);
    if Rz.Code <> 0 then
      FRec.Add('W6 setup: the edited repository is restored', False, Rz.Out);
    var Bz: string:= Backup(Fx, Z);
    var Q: TRun:= WriteDfm(Fx, TPath.Combine(W6, 'uDst.dfm'), Z, True);
    var Tq: string:= BlockOf(Latin1Text(TPath.Combine(W6, 'uDst.dfm')), 'qryItemsTOTAL');
    FRec.Add('W6a the edited repository holds the unknown line', TRegEx.IsMatch(Bz, 'FIELD_PROPS:\r\n \|Bogus = 1\\r\r\n \|ProviderFlags'), Bz);
    FRec.Add('W6b negative: an unknown FIELD_PROPS line is not written, warned; the field and its other lines are', (Q.Code = 0) and (Tq <> '') and not Tq.Contains('Bogus') and Tq.Contains('Tag = 3') and
      TRegEx.IsMatch(Q.Out, 'warning: [^\n]*qryItemsTOTAL[^\n]*Bogus[^\n]*not written'), Q.Out + #10'---'#10 + Tq);

    // W7: a stored LOOKUP_DATASET the form does not have
    var W7: string:= Forms(Fx, 'w7');
    var V: string:= Fx.P('v.dlrepo');
    RestoreFrom(Fx, Backup(Fx, Y).Replace('LOOKUP_DATASET=qryUnits2', 'LOOKUP_DATASET=qryNowhere'), V);
    var Q7: TRun:= WriteDfm(Fx, TPath.Combine(W7, 'uDst.dfm'), V);
    FRec.Add('W7 positive control: a stored dataset not in the form leaves the 1.60 rule, named', TRegEx.IsMatch(Q7.Out, 'insert uDst\.dfm qryItemsUNITNAME:[^\n]*\n  BLOCKED: 2 datasets read UNITS: qryUnits qryUnits2') and Q7.Has('qryNowhere'), Q7.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2o1Fr2fieldsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1Fr2fieldsTest.O1Fr2fieldsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1Fr2fieldsCheck', ['F1 lookup: LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS', 'F2 calc: FIELD_PROPS without DisplayLabel and OnGetText',
    'F3 aggregate: FIELD_PROPS lines, Expression stays in CALC_BODY', 'F4 a data field: FIELD_PROPS = its other stated lines (1.67 TT-1 part B), LOOKUP_* only on the lookup',
    'F5 apply; a second read has no change; the backup holds the cells', 'F6 LookupCache False: update LOOKUP_CACHE 1 -> 0, checked', 'F7a the fixture repository is schema 6',
    'F7b schema 6: read-dfm applies, one warning, no schema-7 cell', 'W1 the lookup is wired to the stored dataset (two datasets read UNITS)', 'W2 lookup block: LookupDataSet, LookupCache, ReadOnly, Tag',
    'W3 calc block: ProviderFlags and Tag', 'W4 aggregate block: GroupingLevel, IndexName, Active; Visible once', 'W5 round trip: no change of a non-data row of ITEMS',
    'W6a the edited repository holds the unknown line', 'W6b negative: an unknown FIELD_PROPS line is not written, warned; the field and its other lines are',
    'W7 positive control: a stored dataset not in the form leaves the 1.60 rule, named']);
  TDUnitX.RegisterTestFixture(TDLT2o1Fr2fieldsTest);

end.
