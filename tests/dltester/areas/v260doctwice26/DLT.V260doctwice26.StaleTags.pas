unit DLT.V260doctwice26.StaleTags;

/// <summary>DOCTWICE26: a stale engine-written returns or exception tag is reported when the facts block passes only through an
/// exemption of doc-engine-refresh, and the exemptions stay silent when the tags are current.</summary>
/// <remarks>Category v260doctwice26. Found by the independent read of the FPFIX26-5 removals: 35 of 4,054 places. Every test
/// writes its own source tree and removes it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One documented unit whose comment is then changed to what an older engine or older code left behind.</summary>
  [TestFixture]
  [Category('v260doctwice26')]
  TDLV260Doctwice26StaleTagsTest = class
  strict private
    FWork: string;
    FSrc : string;
    FDb  : string;
    FUnit: string;
    procedure Index;
    procedure Change(const pPattern, pNew: string);
    procedure DropProof;
    procedure UnqualifyCallee;
    procedure AddSibling;
    function Rows: string;
    procedure FixClearsIt;
  public
    /// <summary>Indexes and documents the unit; a fresh comment has no finding.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>RED: the Observed list lacks the last value, and the block lacks only the effect-free line.</summary>
    [Test] procedure ShortObservedListFires;
    /// <summary>Control: the block lacks the effect-free line, the returns tag is current: no finding.</summary>
    [Test] procedure MissingProofAloneIsSilent;
    /// <summary>Control: hand-written returns text beside the missing effect-free line: no finding.</summary>
    [Test] procedure HandReturnsIsSilent;
    /// <summary>Control: a comment without a returns tag beside the missing effect-free line: no finding.</summary>
    [Test] procedure AbsentReturnsIsSilent;
    /// <summary>RED: the exception a callee raises has no tag, and the block names that callee without its unit.</summary>
    [Test] procedure MissingExceptionFires;
    /// <summary>Control: the callee is named without its unit, the exception tag is there: no finding.</summary>
    [Test] procedure UnqualifiedCalleeAloneIsSilent;
    /// <summary>RED: an engine-written tag for an exception nobody raises, and only a sibling link of the block differs.</summary>
    [Test] procedure StaleExceptionFires;
    /// <summary>Control: only a sibling link of the block differs: no finding.</summary>
    [Test] procedure SiblingAloneIsSilent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  NL = #13#10;
  RULE = 'doc-engine-refresh';
  PROG = 'program ProjS;' + NL + 'uses' + NL + '  uStale in ''uStale.pas'';' + NL + 'begin' + NL + 'end.' + NL;
  CODE = 'unit uStale;' + NL + 'interface' + NL + 'uses System.SysUtils;' + NL + 'type' + NL + '  EStale = class(Exception);' + NL +
    '  TMany = class' + NL + '  public' + NL + '    procedure Bravo;' + NL + '    procedure Charlie;' + NL + '    procedure Delta;' + NL +
    '    procedure Echo;' + NL + '    procedure Foxtrot;' + NL + '    procedure Golf;' + NL + '    procedure Hotel;' + NL + '  end;' + NL +
    'function NameOf(pA: Integer): string;' + NL + 'procedure Thrower(pA: Integer);' + NL + 'procedure Passer(pA: Integer);' + NL +
    'procedure UseAll(pMany: TMany);' + NL + 'implementation' + NL +
    'procedure TMany.Bravo; begin end;' + NL + 'procedure TMany.Charlie; begin end;' + NL + 'procedure TMany.Delta; begin end;' + NL +
    'procedure TMany.Echo; begin end;' + NL + 'procedure TMany.Foxtrot; begin end;' + NL + 'procedure TMany.Golf; begin end;' + NL +
    'procedure TMany.Hotel; begin end;' + NL +
    'function NameOf(pA: Integer): string;' + NL + 'begin' + NL + '  case pA of' + NL + '    0: Result:= ''zero'';' + NL +
    '    1: Result:= ''one'';' + NL + '    2: Result:= ''two'';' + NL + '  else Result:= ''many'';' + NL + '  end;' + NL + 'end;' + NL +
    'procedure Thrower(pA: Integer);' + NL + 'begin' + NL + '  if pA < 0 then raise EStale.Create(''below zero'');' + NL + 'end;' + NL +
    'procedure Passer(pA: Integer);' + NL + 'begin' + NL + '  Thrower(pA);' + NL + 'end;' + NL +
    'procedure UseAll(pMany: TMany);' + NL + 'begin' + NL + '  pMany.Hotel;' + NL + '  WriteLn(NameOf(1));' + NL + 'end;' + NL + 'end.' + NL;
  { the line `/// ...` that holds the text between the two halves }
  LINE_OF = '[^\n]*%s[^\n]*\n';

procedure TDLV260Doctwice26StaleTagsTest.Setup;
begin
  FWork:= TD1.NewWork('v260doctwice26s', FSrc);
  FDb  := TPath.Combine(FWork, 'a.sqlite');
  FUnit:= TPath.Combine(FSrc, 'uStale.pas');
  TD1.Put(TPath.Combine(FSrc, 'ProjS.dpr'), PROG);
  TD1.Put(FUnit, CODE);
  Index;
  Assert.AreEqual(0, TD1.Spawn(['document', '--unit', FUnit, '--db', FDb, '--apply'], FWork).ExitCode, 'document --apply');
  Index;
  Assert.AreEqual('', Rows, 'precondition: a fresh comment has no finding');
end;

procedure TDLV260Doctwice26StaleTagsTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV260Doctwice26StaleTagsTest.Index;
begin
  Assert.AreEqual(0, TD1.Spawn(['index', '--project', TPath.Combine(FSrc, 'ProjS.dpr'), '--db', FDb], FWork).ExitCode, 'index');
end;

{ Replaces the first match of pPattern in the unit; there must be one. }
procedure TDLV260Doctwice26StaleTagsTest.Change(const pPattern, pNew: string);
begin
  var Text: string:= TD1.Get(FUnit);
  Assert.IsTrue(TRegEx.IsMatch(Text, pPattern), 'precondition: ' + pPattern + ' in ' + Text);
  TD1.Put(FUnit, TRegEx.Create(pPattern).Replace(Text, pNew, 1));
end;

{ NameOf's block as an engine before the effect analysis wrote it. }
procedure TDLV260Doctwice26StaleTagsTest.DropProof;
begin
  Change('(Observed:(?:(?!function NameOf)[\s\S])*?)' + Format(LINE_OF, ['Effect-free \(proven\)']), '$1');
end;

{ Passer's block as an older engine wrote it: the callee without its unit, and without its link. }
procedure TDLV260Doctwice26StaleTagsTest.UnqualifyCallee;
begin
  Change('Calls: uStale\.Thrower', 'Calls: Thrower');
  Change(Format(LINE_OF, ['<seealso cref="uStale\.Thrower"/>']), '');
end;

{ A new method takes a place in the capped list of its siblings. }
procedure TDLV260Doctwice26StaleTagsTest.AddSibling;
begin
  Change('  public\r\n', '  public'#13#10'    procedure Able;'#13#10);
  Change('implementation\r\n', 'implementation'#13#10'procedure TMany.Able; begin end;'#13#10);
end;

{ The doc-engine-refresh lines of a lint-all; '' = none. The run itself must have worked. }
function TDLV260Doctwice26StaleTagsTest.Rows: string;
begin
  var Found: TArray<string>:= nil;
  var Text: string:= TD1.Spawn(['lint-all', '--db', FDb, '--rule', RULE], FWork).Both;
  Assert.IsTrue(TD1.M(Text, '\d+ finding'), 'lint-all ran: ' + Text);
  for var L: string in TD1.Lines(Text) do
  begin
    if TD1.M(L, 'uStale\.pas:\d+:\d+.*' + RULE) then
    begin
      Found:= Found + [L.Trim];
    end;
  end;
  Result:= string.Join(NL, Found);
end;

{ What the finding asks for clears it. }
procedure TDLV260Doctwice26StaleTagsTest.FixClearsIt;
begin
  Assert.AreEqual(0, TD1.Spawn(['document', '--unit', FUnit, '--db', FDb, '--apply'], FWork).ExitCode, 'document --apply');
  Index;
  Assert.AreEqual('', Rows, 'the documenter clears the finding');
end;

procedure TDLV260Doctwice26StaleTagsTest.ShortObservedListFires;
begin
  DropProof;
  Change('; ''many''', '');
  Index;
  Assert.Contains(Rows, 'out of date: <returns>');
  FixClearsIt;
end;

procedure TDLV260Doctwice26StaleTagsTest.MissingProofAloneIsSilent;
begin
  DropProof;
  Index;
  Assert.AreEqual('', Rows);
end;

procedure TDLV260Doctwice26StaleTagsTest.HandReturnsIsSilent;
begin
  Change('<returns>[^\n]*Observed[^\n]*</returns>', '<returns>The English name.</returns>');
  Index;
  Assert.AreEqual(0, TD1.Spawn(['document', '--unit', FUnit, '--db', FDb, '--apply'], FWork).ExitCode, 'document --apply');
  Change('(The English name(?:(?!function NameOf)[\s\S])*?)' + Format(LINE_OF, ['Effect-free \(proven\)']), '$1');
  Index;
  Assert.AreEqual('', Rows);
end;

procedure TDLV260Doctwice26StaleTagsTest.AbsentReturnsIsSilent;
begin
  DropProof;
  Change(Format(LINE_OF, ['<returns>[^\n]*Observed']), '');
  Index;
  Assert.AreEqual('', Rows);
end;

procedure TDLV260Doctwice26StaleTagsTest.MissingExceptionFires;
begin
  UnqualifyCallee;
  Change(Format(LINE_OF, ['<exception cref="EStale">[^\n]*via uStale\.Thrower']), '');
  Index;
  Assert.Contains(Rows, 'out of date: <exception cref="EStale">');
  FixClearsIt;
end;

procedure TDLV260Doctwice26StaleTagsTest.UnqualifiedCalleeAloneIsSilent;
begin
  UnqualifyCallee;
  Index;
  Assert.AreEqual('', Rows);
end;

procedure TDLV260Doctwice26StaleTagsTest.StaleExceptionFires;
begin
  AddSibling;
  Change('( +)/// <remarks>(?=(?:(?!procedure)[\s\S])*procedure Hotel;)',
    '$1/// <exception cref="EStale"><!-- drag-lint:auto exc -->gone</exception>'#13#10'$1/// <remarks>');
  Index;
  Assert.Contains(Rows, 'out of date: <exception cref="EStale">');
  FixClearsIt;
end;

procedure TDLV260Doctwice26StaleTagsTest.SiblingAloneIsSilent;
begin
  AddSibling;
  Index;
  Assert.AreEqual('', Rows);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260Doctwice26StaleTagsTest);

end.
