unit DLT.T2c3.LinkCarry;

/// <summary>`convert-apply` / `convert-reemit` carry the leaves of a class-typed container under a
/// parent #link when both sides have the same type (Font.Name carried, noted with the parent rule
/// line), while an explicit leaf link wins over "carried", an #ignore wins over the carry and a
/// type mismatch (Glyph.Kind) carries nothing and is reported dropped.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_link_carry.ps1 (index, 12 text checks, 7 json
/// checks, 6 reemit checks = 26 checks -> 26 tests, same expectations; fixtures
/// areas\t2c3\fixtures\link_carry). Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_link_carry.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@e489 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c3')]
  TDLT2c3LinkCarryTest = class
  strict private
    FWork: string;
    FFix: string;
    FR: TCARuns;
    FNotes: string;
    FReemit: TCARuns;
    function KindItems(const pKind: string): TArray<string>;
  public
    /// <summary>Stages the fixtures, indexes and runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorders and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure Index_Exit0;
    /// <summary>dry-run exits 0.</summary>
    [Test] procedure T01_DryRunExit0;
    /// <summary>Font.Name is carried into the block.</summary>
    [Test] procedure T02_FontNameCarried;
    /// <summary>Font.Size lands too (explicit leaf link).</summary>
    [Test] procedure T03_FontSizeLands;
    /// <summary>Font.Color does NOT land (explicit #ignore wins).</summary>
    [Test] procedure T04_FontColorIgnored;
    /// <summary>Glyph.Kind does NOT land (different types carry nothing).</summary>
    [Test] procedure T05_GlyphKindNotLanded;
    /// <summary>ReemitNotes says Font.Name carried, citing line 2 and TFontX.</summary>
    [Test] procedure T06_NoteCarried;
    /// <summary>ReemitNotes does NOT call Font.Size carried.</summary>
    [Test] procedure T07_NoteSizeNotCarried;
    /// <summary>ReemitNotes reports Glyph.Kind dropped.</summary>
    [Test] procedure T08_NoteGlyphDropped;
    /// <summary>No Font leaf is reported dropped.</summary>
    [Test] procedure T09_NoFontDropped;
    /// <summary>No Font.Name in the unlinked warning.</summary>
    [Test] procedure T10_NoFontNameWarning;
    /// <summary>The unlinked warning names TOldBtn.Glyph.Kind.</summary>
    [Test] procedure T11_GlyphKindWarning;
    /// <summary>No defaults-may-diverge note.</summary>
    [Test] procedure T12_NoDefaultsDiverge;
    /// <summary>json parses.</summary>
    [Test] procedure J01_JsonParses;
    /// <summary>Exactly ONE sub-leaf-carried item.</summary>
    [Test] procedure J02_OneCarriedItem;
    /// <summary>Its path is Font.Name.</summary>
    [Test] procedure J03_CarriedPath;
    /// <summary>Its rule_line is 2.</summary>
    [Test] procedure J04_CarriedRuleLine;
    /// <summary>Its field is reemit_notes.</summary>
    [Test] procedure J05_CarriedField;
    /// <summary>unmapped-property items are exactly [Glyph.Kind].</summary>
    [Test] procedure J06_UnmappedOnlyGlyph;
    /// <summary>items.length equals the sum of the six arrays.</summary>
    [Test] procedure J07_ItemsSum;
    /// <summary>convert-reemit json parses.</summary>
    [Test] procedure R01_ReemitParses;
    /// <summary>report.carried has one entry.</summary>
    [Test] procedure R02_OneCarried;
    /// <summary>carried[0] is Font.Name to Font.Name, rule line 2, type TFontX.</summary>
    [Test] procedure R03_CarriedEntry;
    /// <summary>report.dropped is [Glyph.Kind].</summary>
    [Test] procedure R04_Dropped;
    /// <summary>report.ignored is [Font.Color].</summary>
    [Test] procedure R05_Ignored;
    /// <summary>The emitted dfm has Font.Name as a DOTTED line.</summary>
    [Test] procedure R06_DottedLine;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.WorkDir;

const
  SET_NAME = 'link_carry';

function TDLT2c3LinkCarryTest.KindItems(const pKind: string): TArray<string>;
begin
  Result:= nil;
  var A: TJSONValue:= TCA.Node(FR.J('json'), 'items');
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if TCA.Str(E, 'kind') = pKind then
        Result:= Result + [TCA.Str(E, 'path') + '|' + TCA.Str(E, 'rule_line') + '|' + TCA.Str(E, 'field')];
end;

procedure TDLT2c3LinkCarryTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-linkcarry');
  FR:= TCARuns.Create;
  FReemit:= TCARuns.Create;
  FFix:= TPath.Combine(FWork, 'fixture');
  TDirectory.CreateDirectory(FFix);
  TCA.PutAs(FFix, SET_NAME, 'v_SharedUnit', 'SharedUnit.pas');
  TCA.PutAs(FFix, SET_NAME, 'v_OldUnit', 'OldUnit.pas');
  TCA.PutAs(FFix, SET_NAME, 'v_NewUnit', 'NewUnit.pas');
  TCA.PutAs(FFix, SET_NAME, 'v_FormPas', 'UForm.pas');
  TCA.PutAs(FFix, SET_NAME, 'v_FormDfm', 'UForm.dfm');
  var Rules: string:= TPath.Combine(FWork, 'rules.txt');
  TCA.PutAs(FWork, SET_NAME, 'v_Rules', 'rules.txt');
  var Db: string:= TPath.Combine(FWork, 'carry.sqlite');
  FR.Run('index', ['index', FFix, '--db', Db], FWork);
  FR.Run('text', ['convert-apply', '--unit', 'UForm.pas', '--rules', Rules, '--db', Db], FFix);
  FR.Run('json', ['convert-apply', '--unit', 'UForm.pas', '--rules', Rules, '--db', Db, '--format', 'json'], FFix);
  var NotesM: TMatch:= TRegEx.Match(FR.Out('text'), '(?m)^ReemitNotes:([\s\S]*?)(\r?\n\r?\n|\z)');
  FNotes:= if NotesM.Success then NotesM.Groups[1].Value else '';  // no ReemitNotes block: the notes checks fail on ''
  var Block: string:= TPath.Combine(FWork, 'block.dfm');
  TCA.PutAs(FWork, SET_NAME, 'v_blockPath', 'block.dfm');
  FReemit.Run('rr', ['convert-reemit', '--from', 'OldUnit.TOldBtn', '--to', 'NewUnit.TNewBtn', '--rules', Rules, '--from-block', Block, '--db', Db], FWork);
end;

procedure TDLT2c3LinkCarryTest.TearDownFixture;
begin
  FReemit.Free;
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3LinkCarryTest.Index_Exit0;
begin
  Assert.AreEqual(0, FR.Code('index'), FR.Out('index'));
end;

procedure TDLT2c3LinkCarryTest.T01_DryRunExit0;
begin
  Assert.AreEqual(0, FR.Code('text'), FR.Out('text'));
end;

procedure TDLT2c3LinkCarryTest.T02_FontNameCarried;
begin
  Assert.IsTrue(TCA.Rx(FR.Out('text'), 'Font\.Name\s*=\s*''Tahoma'''), FR.Out('text'));
end;

procedure TDLT2c3LinkCarryTest.T03_FontSizeLands;
begin
  Assert.IsTrue(TCA.Rx(FR.Out('text'), 'Font\.Size\s*=\s*9'), FR.Out('text'));
end;

procedure TDLT2c3LinkCarryTest.T04_FontColorIgnored;
begin
  Assert.IsFalse(TCA.Rx(FR.Out('text'), 'Font\.Color'), FR.Out('text'));
end;

procedure TDLT2c3LinkCarryTest.T05_GlyphKindNotLanded;
begin
  Assert.IsFalse(TCA.Rx(FR.Out('text'), 'Glyph\.Kind\s*='), FR.Out('text'));
end;

procedure TDLT2c3LinkCarryTest.T06_NoteCarried;
begin
  Assert.IsTrue(TCA.Rx(FNotes, 'carried Font\.Name -> Font\.Name .*line 2.*TFontX'), FNotes);
end;

procedure TDLT2c3LinkCarryTest.T07_NoteSizeNotCarried;
begin
  Assert.IsFalse(TCA.Rx(FNotes, 'carried Font\.Size'), FNotes);
end;

procedure TDLT2c3LinkCarryTest.T08_NoteGlyphDropped;
begin
  Assert.IsTrue(TCA.Rx(FNotes, 'dropped Glyph\.Kind'), FNotes);
end;

procedure TDLT2c3LinkCarryTest.T09_NoFontDropped;
begin
  Assert.IsFalse(TCA.Rx(FNotes, 'dropped Font\.'), FNotes);
end;

procedure TDLT2c3LinkCarryTest.T10_NoFontNameWarning;
begin
  Assert.IsFalse(TCA.Rx(FR.Out('text'), 'TOldBtn\.Font\.Name: no #link'), FR.Out('text'));
end;

procedure TDLT2c3LinkCarryTest.T11_GlyphKindWarning;
begin
  Assert.IsTrue(TCA.Rx(FR.Out('text'), 'TOldBtn\.Glyph\.Kind: no #link'), FR.Out('text'));
end;

procedure TDLT2c3LinkCarryTest.T12_NoDefaultsDiverge;
begin
  Assert.IsFalse(TCA.Rx(FR.Out('text'), 'defaults may diverge'), FR.Out('text'));
end;

procedure TDLT2c3LinkCarryTest.J01_JsonParses;
begin
  Assert.IsNotNull(FR.J('json'), FR.Out('json'));
end;

procedure TDLT2c3LinkCarryTest.J02_OneCarriedItem;
begin
  var N: Integer:= Length(KindItems('sub-leaf-carried'));
  Assert.AreEqual(1, N, FR.Out('json'));
end;

procedure TDLT2c3LinkCarryTest.J03_CarriedPath;
begin
  var C: TArray<string>:= KindItems('sub-leaf-carried');
  Assert.IsTrue((Length(C) = 1) and C[0].StartsWith('Font.Name|'), TCA.Join(C, ';'));
end;

procedure TDLT2c3LinkCarryTest.J04_CarriedRuleLine;
begin
  var C: TArray<string>:= KindItems('sub-leaf-carried');
  Assert.IsTrue((Length(C) = 1) and C[0].Contains('|2|'), TCA.Join(C, ';'));
end;

procedure TDLT2c3LinkCarryTest.J05_CarriedField;
begin
  var C: TArray<string>:= KindItems('sub-leaf-carried');
  Assert.IsTrue((Length(C) = 1) and C[0].EndsWith('|reemit_notes'), TCA.Join(C, ';'));
end;

procedure TDLT2c3LinkCarryTest.J06_UnmappedOnlyGlyph;
begin
  var D: TArray<string>:= KindItems('unmapped-property');
  var Paths: string:= '';
  for var S: string in D do
    Paths:= Paths + IfThen(Paths = '', '', ',') + S.Substring(0, S.IndexOf('|'));
  Assert.AreEqual('Glyph.Kind', Paths, 'unmapped paths');
end;

procedure TDLT2c3LinkCarryTest.J07_ItemsSum;
begin
  var J: TJSONValue:= FR.J('json');
  var Sum: Integer:= TCA.Count(J, 'converted') + TCA.Count(J, 'access_sites') + TCA.Count(J, 'creator_sites') +
    TCA.Count(J, 'todos') + TCA.Count(J, 'reemit_notes') + TCA.Count(J, 'warnings');
  Assert.AreEqual(Sum, TCA.Count(J, 'items'), 'items vs sum of the six arrays');
end;

procedure TDLT2c3LinkCarryTest.R01_ReemitParses;
begin
  Assert.IsNotNull(FReemit.J('rr'), FReemit.Out('rr'));
end;

procedure TDLT2c3LinkCarryTest.R02_OneCarried;
begin
  Assert.AreEqual(1, TCA.Count(FReemit.J('rr'), 'report.carried'), FReemit.Out('rr'));
end;

procedure TDLT2c3LinkCarryTest.R03_CarriedEntry;
begin
  var J: TJSONValue:= FReemit.J('rr');
  Assert.IsTrue((TCA.Str(J, 'report.carried[0].fromPath') = 'Font.Name') and (TCA.Str(J, 'report.carried[0].toPath') = 'Font.Name') and
    (TCA.Str(J, 'report.carried[0].ruleLine') = '2') and (TCA.Str(J, 'report.carried[0].type') = 'TFontX'), FReemit.Out('rr'));
end;

procedure TDLT2c3LinkCarryTest.R04_Dropped;
begin
  Assert.AreEqual('Glyph.Kind', TCA.Join(TCA.Pluck(FReemit.J('rr'), 'report.dropped', ''), ','));
end;

procedure TDLT2c3LinkCarryTest.R05_Ignored;
begin
  Assert.AreEqual('Font.Color', TCA.Join(TCA.Pluck(FReemit.J('rr'), 'report.ignored', ''), ','));
end;

procedure TDLT2c3LinkCarryTest.R06_DottedLine;
begin
  var Dfm: string:= TCA.Str(FReemit.J('rr'), 'dfm');
  Assert.IsTrue(TCA.Rx(Dfm, '(?m)^\s*Font\.Name = ''Tahoma''') and not TCA.Rx(Dfm, '(?m)^\s*object Font\s*$'), Dfm);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3LinkCarryTest);

end.
