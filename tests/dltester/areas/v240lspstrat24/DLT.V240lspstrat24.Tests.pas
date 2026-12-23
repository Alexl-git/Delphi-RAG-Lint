unit DLT.V240lspstrat24.Tests;

/// <summary>2.4 LSPSTRAT24: tests of the doubtful-site stratifier (DLT.V240lspstrat24.Strata) and the per-stratum restatement of
/// the hover answers. Category v240lspstrat24.</summary>
/// <remarks>Hermetic: fixture lines only. One optional test reads a measurement from the files named by the environment variables
/// DL_LSPSTRAT_SITES (TSV: path, line, col, name per site) and DL_LSPSTRAT_FACTS (TSV: path, line, col, outcome, name, member,
/// owner per stored fact), requires every site stratified and writes the per-stratum table to DL_LSPSTRAT_OUT; it passes
/// without a measurement when the variables are unset.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The stratifier and the restated counts.</summary>
  [TestFixture]
  [Category('v240lspstrat24')]
  TDLV240LspStratTest = class
  public
    /// <summary>Each receiver shape of the fixture lines lands in its own stratum (positive controls).</summary>
    [Test] procedure T1_EachShapeLandsInItsStratum;
    /// <summary>Control: a site the source cannot place is ssUnknown and AllSitesStratified fails on it.</summary>
    [Test] procedure T2_UnknownShapeFailsTheTest;
    /// <summary>Control: a dropped site (the counts add up to less than the sites given) fails AllSitesStratified.</summary>
    [Test] procedure T3_ADroppedSiteFails;
    /// <summary>Sites that share one (line, col) are each counted: the 12-of-390 regression, where the fact table's key collapsed them.</summary>
    [Test] procedure T4_SitesSharingAPositionAreEachCounted;
    /// <summary>The restated table of a real measurement: every site stratified; written to DL_LSPSTRAT_OUT when set.</summary>
    [Test] procedure T5_MeasuredSitesAreAllStratified;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.SysUtils,
  DLT.V240lspstrat24.Strata;

const
  ENV_SITES = 'DL_LSPSTRAT_SITES';
  ENV_FACTS = 'DL_LSPSTRAT_FACTS';
  ENV_OUT   = 'DL_LSPSTRAT_OUT';
  FIELD_PATH = 0;
  FIELD_LINE = 1;
  FIELD_COL  = 2;
  FIELD_NAME = 3;
  FACT_OUTCOME = 3;
  FACT_MEMBER  = 5;
  FACT_FIELDS  = 6;
  SITE_FIELDS  = 4;

function Src: TArray<string>;
begin
  Result:= TArray<string>.Create(
    '  TB:= Vcl.Graphics.TBitmap.Create;',                         // 1  plain
    '  S:= (Sender as TButton).Caption;',                          // 2  cast (as)
    '  DumpLayout(TdxLayoutControl(Components[ci]).Name);',        // 3  cast (type cast)
    '  L:= TList<Integer>.Create;',                                // 4  generic (name carries the arguments)
    '  R.Name:= (vname + '' '' + Cols[0]).Trim;',                  // 5  expr (parenthesised receiver)
    '  Reading_Array.Data[ReadingCount].pedal:= True;',            // 6  expr (indexed receiver)
    '  for var P in Passes.ToArray + [K] do',                      // 7  for-in (synthetic enumerator site)
    '  with Q do',                                                 // 8  with header
    '    Open;',                                                   // 9  inside the with body
    'procedure Next;',                                         // 10 ends the with
    '  X:= Y;');                                                   // 11 plain
end;

procedure TDLV240LspStratTest.T1_EachShapeLandsInItsStratum;
var
  L: TArray<string>;

  function At(pLine: Integer; const pSub: string): Integer;
  begin
    Result:= Pos(pSub, L[pLine - 1]);
  end;

begin
  L:= Src;
  Assert.AreEqual(StratumName(ssPlain),   StratumName(ClassifySite(L, 1, At(1, 'Create'), 'Create')),  'plain: unit-qualified type call');
  Assert.AreEqual(StratumName(ssCast),    StratumName(ClassifySite(L, 2, At(2, 'Caption'), 'Caption')), 'cast: as');
  Assert.AreEqual(StratumName(ssCast),    StratumName(ClassifySite(L, 3, At(3, '.Name') + 1, 'Name')),    'cast: type cast');
  Assert.AreEqual(StratumName(ssGeneric), StratumName(ClassifySite(L, 4, At(4, 'TList'), 'TList')),    'generic: name carries the arguments');
  Assert.AreEqual(StratumName(ssGeneric), StratumName(ClassifySite(L, 4, At(4, 'Create'), 'Create')),  'generic: receiver carries the arguments');
  Assert.AreEqual(StratumName(ssExpr),    StratumName(ClassifySite(L, 5, At(5, 'Trim'), 'Trim')),    'expr: parenthesised receiver');
  Assert.AreEqual(StratumName(ssExpr),    StratumName(ClassifySite(L, 6, At(6, 'pedal'), 'pedal')),   'expr: indexed receiver');
  Assert.AreEqual(StratumName(ssForIn),   StratumName(ClassifySite(L, 7, At(7, 'Passes'), 'MoveNext')), 'for-in: the name is not at the column');
  Assert.AreEqual(StratumName(ssWith),    StratumName(ClassifySite(L, 9, At(9, 'Open'), 'Open')),     'with: inside the body');
  Assert.AreEqual(StratumName(ssPlain),   StratumName(ClassifySite(L, 11, At(11, 'Y'), 'Y')),       'plain: no receiver shape, after the with ended');
end;

procedure TDLV240LspStratTest.T2_UnknownShapeFailsTheTest;
var
  L : TArray<string>;
  C : TStrataCounts;
  S : TSiteStratum;
begin
  L:= Src;
  Assert.AreEqual(StratumName(ssUnknown), StratumName(ClassifySite(L, 99, 1, 'X')),     'line outside the file');
  Assert.AreEqual(StratumName(ssUnknown), StratumName(ClassifySite(L, 11, 99, 'Y')),    'column outside the line');
  Assert.AreEqual(StratumName(ssUnknown), StratumName(ClassifySite(L, 11, 1, 'Y')),     'name not at the column (source moved)');
  for S:= Low(TSiteStratum) to High(TSiteStratum) do C[S]:= 0;
  C[ssPlain]:= 2;
  C[ssUnknown]:= 1;
  Assert.IsFalse(AllSitesStratified(C, 3), 'one unknown site must fail');
  C[ssUnknown]:= 0;
  Assert.IsTrue(AllSitesStratified(C, 2), 'positive control: no unknown and the counts add up');
end;

procedure TDLV240LspStratTest.T3_ADroppedSiteFails;
var
  C: TStrataCounts;
  S: TSiteStratum;
begin
  for S:= Low(TSiteStratum) to High(TSiteStratum) do C[S]:= 0;
  C[ssCast]:= 1;
  C[ssPlain]:= 1;
  Assert.IsFalse(AllSitesStratified(C, 3), 'three sites given, two counted');
  Assert.IsTrue(AllSitesStratified(C, 2), 'positive control');
end;

procedure TDLV240LspStratTest.T4_SitesSharingAPositionAreEachCounted;
var
  L: TArray<string>;
  C: TStrataCounts;
  S: TSiteStratum;
  I: Integer;
const
  NAMES: array[0..2] of string = ('GetEnumerator', 'MoveNext', 'Current');
begin
  L:= Src;
  for S:= Low(TSiteStratum) to High(TSiteStratum) do C[S]:= 0;
  for I:= Low(NAMES) to High(NAMES) do
    Inc(C[ClassifySite(L, 7, Pos('Passes', L[6]), NAMES[I])]);
  Assert.AreEqual(3, C[ssForIn], 'three sites at one position, all counted');
  Assert.IsTrue(AllSitesStratified(C, 3), 'three of three');
end;

procedure TDLV240LspStratTest.T5_MeasuredSitesAreAllStratified;
var
  SitesFile, FactsFile, OutFile: string;
  Files  : TDictionary<string, TArray<string>>;
  Facts  : TDictionary<string, TArray<string>>;
  Sites  : TList<TArray<string>>;
  Share  : TDictionary<string, Integer>;
  F      : TArray<string>;
  Ln     : string;
  Row    : TArray<string>;
  Lines  : TArray<string>;
  Key    : string;
  Stratum: TSiteStratum;
  Counts : TStrataCounts;
  Outc   : array[TSiteStratum, 0..5] of Integer;   // agree, other-symbol, shared-position, null, error, no fact
  Report    : TStringList;
  N, K   : Integer;
  Col    : Integer;
begin
  SitesFile:= GetEnvironmentVariable(ENV_SITES);
  FactsFile:= GetEnvironmentVariable(ENV_FACTS);
  OutFile:= GetEnvironmentVariable(ENV_OUT);
  if (SitesFile = '') or (FactsFile = '') or not TFile.Exists(SitesFile) or not TFile.Exists(FactsFile) then
  begin
    Assert.Pass('SKIP: no measurement files named by ' + ENV_SITES + ' / ' + ENV_FACTS);
    Exit;
  end;
  Files:= TDictionary<string, TArray<string>>.Create;
  Facts:= TDictionary<string, TArray<string>>.Create;
  Sites:= TList<TArray<string>>.Create;
  Share:= TDictionary<string, Integer>.Create;
  Report:= TStringList.Create;
  try
    for Ln in TFile.ReadAllLines(FactsFile) do
    begin
      Row:= Ln.Split([#9]);
      if Length(Row) >= FACT_FIELDS then
        Facts.AddOrSetValue(LowerCase(Row[FIELD_PATH] + '|' + Row[FIELD_LINE] + '|' + Row[FIELD_COL]), Row);
    end;
    for Ln in TFile.ReadAllLines(SitesFile) do
    begin
      Row:= Ln.Split([#9]);
      if Length(Row) < SITE_FIELDS then Continue;
      Sites.Add(Row);
      Key:= LowerCase(Row[FIELD_PATH] + '|' + Row[FIELD_LINE] + '|' + Row[FIELD_COL]);
      if Share.TryGetValue(Key, N) then Share[Key]:= N + 1 else Share.Add(Key, 1);
    end;
    for Stratum:= Low(TSiteStratum) to High(TSiteStratum) do
    begin
      Counts[Stratum]:= 0;
      for K:= 0 to 5 do Outc[Stratum, K]:= 0;
    end;
    for Row in Sites do
    begin
      if not Files.TryGetValue(LowerCase(Row[FIELD_PATH]), Lines) then
      begin
        if TFile.Exists(Row[FIELD_PATH]) then Lines:= TFile.ReadAllLines(Row[FIELD_PATH]) else Lines:= nil;
        Files.Add(LowerCase(Row[FIELD_PATH]), Lines);
      end;
      Col:= StrToIntDef(Row[FIELD_COL], 0);
      Stratum:= ClassifySite(Lines, StrToIntDef(Row[FIELD_LINE], 0), Col, Row[FIELD_NAME]);
      Inc(Counts[Stratum]);
      Key:= LowerCase(Row[FIELD_PATH] + '|' + Row[FIELD_LINE] + '|' + Row[FIELD_COL]);
      if not Facts.TryGetValue(Key, F) then Inc(Outc[Stratum, 5])
      else if SameText(F[FACT_OUTCOME], 'null') then Inc(Outc[Stratum, 3])
      else if not SameText(F[FACT_OUTCOME], 'answered') then Inc(Outc[Stratum, 4])
      else if SameText(F[FACT_MEMBER], Row[FIELD_NAME]) then Inc(Outc[Stratum, 0])
      else if Share[Key] > 1 then Inc(Outc[Stratum, 2])
      else Inc(Outc[Stratum, 1]);
    end;
    Report.Add('stratum' + #9 + 'sites' + #9 + 'agree' + #9 + 'other-symbol' + #9 + 'shared-position' + #9 + 'null' + #9 + 'error' + #9 + 'no-fact');
    for Stratum:= Low(TSiteStratum) to High(TSiteStratum) do
      Report.Add(StratumName(Stratum) + #9 + IntToStr(Counts[Stratum]) + #9 + IntToStr(Outc[Stratum, 0]) + #9 + IntToStr(Outc[Stratum, 1]) +
        #9 + IntToStr(Outc[Stratum, 2]) + #9 + IntToStr(Outc[Stratum, 3]) + #9 + IntToStr(Outc[Stratum, 4]) + #9 + IntToStr(Outc[Stratum, 5]));
    Report.Add('total' + #9 + IntToStr(Sites.Count));
    if OutFile <> '' then
      TFile.WriteAllText(OutFile, Report.Text);
    Assert.IsTrue(AllSitesStratified(Counts, Sites.Count),
      Format('%d of %d sites stratified, %d unknown', [Sites.Count - Counts[ssUnknown], Sites.Count, Counts[ssUnknown]]));
  finally
    Report.Free;
    Share.Free;
    Sites.Free;
    Facts.Free;
    Files.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240LspStratTest);

end.
