unit DLT.V260fpfix265.DocRefresh;

/// <summary>FPFIX26-5: doc-engine-refresh reports a changed fact, not a changed spelling, and two projects that
/// document one unit do not undo each other's `Registered as:` line.</summary>
/// <remarks>Category v260fpfix265. Judged on 14,000 findings (FPJUDGE26): 4,014 doc-engine-refresh findings sat on
/// blocks whose `Registered as:` line repeats an entry (engines before 1.54) or lacks the 2.1 unit list. Every test
/// writes its own source tree and removes it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The managed facts block against the index, by spelling and by content.</summary>
  [TestFixture]
  [Category('v260fpfix265')]
  TDLV260Fpfix265DocRefreshTest = class
  strict private
    FWork: string;
    FSrc : string;
    FDb  : string;
    FUnit: string;
    procedure Index(const pProgram, pDb: string);
    procedure Document(const pDb: string);
    procedure DocumentMike(const pDb: string);
    function BlockOf(const pName: string): string;
    procedure SetWiring(const pText: string);
    function RefreshRows(const pDb: string): string;
    function KidInProjB(const pDirective: string): string;
    procedure StoreCallee(const pName: string);
    procedure ProveBravo;
  public
    /// <summary>Two programs over one shared unit; ProjA registers the class in two units, ProjB in none.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>RED: a repeated entry without the unit list states the same registration: no finding.</summary>
    [Test] procedure OldSpellingIsNoFinding;
    /// <summary>Control (JUDGE-1): another interface in the comment than in the code fires.</summary>
    [Test] procedure OtherInterfaceFires;
    /// <summary>Control: another lifetime fires.</summary>
    [Test] procedure OtherLifetimeFires;
    /// <summary>Control: a unit list the code does not confirm fires.</summary>
    [Test] procedure WrongUnitListFires;
    /// <summary>Control (JUDGE-1): with the old spelling AND a caller the block does not name, the finding stays.</summary>
    [Test] procedure MissingCallerFires;
    /// <summary>The writer cleans the old spelling once; a second `document --apply` changes nothing.</summary>
    [Test] procedure RefreshIsStable;
    /// <summary>RED: ProjB (no registration) keeps what ProjA wrote, so A, B, A leaves the bytes of the first run.</summary>
    [Test] procedure TwoProjectsDoNotUndoEachOther;
    /// <summary>Control: a registration that ProjA itself dropped is reported by ProjA and leaves the comment.</summary>
    [Test] procedure DroppedRegistrationIsRemoved;
    /// <summary>RED: a new method that only pushes a sibling out of the capped seealso list is no finding.</summary>
    [Test] procedure NewSiblingIsNoFinding;
    /// <summary>Control: a seealso naming a sibling that was renamed away fires.</summary>
    [Test] procedure RenamedSiblingFires;
    /// <summary>RED: ProjB does not compile the base class's unit: the stored Overrides line is no finding there and
    /// survives ProjB's `document`.</summary>
    [Test] procedure OverridesOfUnheldUnitIsKept;
    /// <summary>Control: the same line on a method that lost its override directive fires and is removed.</summary>
    [Test] procedure OverridesWithoutDirectiveFires;
    /// <summary>RED: a block written before the engine proved routines effect-free lacks that line; nothing in it is wrong.</summary>
    [Test] procedure MissingProofIsNoFinding;
    /// <summary>Control: a stored proof on a routine that now writes a field fires.</summary>
    [Test] procedure LostProofFires;
    /// <summary>RED: a callee stored without its unit, and without the see-also link that came with it, is no finding.</summary>
    [Test] procedure UnqualifiedCalleeIsNoFinding;
    /// <summary>Control: a stored bare callee the routine does not call fires.</summary>
    [Test] procedure OtherCalleeFires;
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
  WIRED = 'IThing (transient) in uRegOne, uRegTwo';
  PROG_A = 'program ProjA;' + NL + 'uses' + NL + '  uThing in ''uThing.pas'',' + NL + '  uRegOne in ''uRegOne.pas'',' + NL +
    '  uRegTwo in ''uRegTwo.pas'',' + NL + '  uCall in ''uCall.pas'';' + NL + 'begin' + NL + 'end.' + NL;
  PROG_B = 'program ProjB;' + NL + 'uses' + NL + '  uThing in ''uThing.pas'';' + NL + 'begin' + NL + 'end.' + NL;
  THING = 'unit uThing;' + NL + 'interface' + NL + 'type' + NL +
    '  IThing = interface' + NL + '    [''{2F1B6A1E-6D9C-4C3A-9A55-0B0C1D2E3F51}'']' + NL + '    procedure Mike;' + NL + '  end;' + NL +
    '  TThing = class(TInterfacedObject, IThing)' + NL + '  public' + NL +
    '    procedure Bravo;' + NL + '    procedure Charlie;' + NL + '    procedure Delta;' + NL + '    procedure Echo;' + NL +
    '    procedure Foxtrot;' + NL + '    procedure Golf;' + NL + '    procedure Mike;' + NL + '  end;' + NL +
    'implementation' + NL +
    'procedure TThing.Bravo; begin end;' + NL + 'procedure TThing.Charlie; begin end;' + NL + 'procedure TThing.Delta; begin end;' + NL +
    'procedure TThing.Echo; begin end;' + NL + 'procedure TThing.Foxtrot; begin end;' + NL + 'procedure TThing.Golf; begin end;' + NL +
    'procedure TThing.Mike; begin end;' + NL + 'end.' + NL;
  REG = 'unit %s;' + NL + 'interface' + NL + 'procedure Reg%0:s;' + NL + 'implementation' + NL + 'uses Spring.Container, uThing;' + NL +
    'procedure Reg%0:s;' + NL + 'begin' + NL + '  GlobalContainer.RegisterType<TThing>.Implements<IThing>.AsTransient;' + NL + 'end;' + NL + 'end.' + NL;
  CALL = 'unit uCall;' + NL + 'interface' + NL + 'procedure CallMike(pThing: TObject);' + NL + 'implementation' + NL + 'uses uThing;' + NL +
    'procedure CallMike(pThing: TObject);' + NL + 'begin' + NL + '  TThing(pThing).Mike;' + NL + 'end;' + NL + 'end.' + NL;
  RULE = 'doc-engine-refresh';
  PROOF = 'Effect-free (proven)';

procedure TDLV260Fpfix265DocRefreshTest.Setup;
begin
  FWork:= TD1.NewWork('v260fpfix265', FSrc);
  FDb  := TPath.Combine(FWork, 'a.sqlite');
  FUnit:= TPath.Combine(FSrc, 'uThing.pas');
  TD1.Put(TPath.Combine(FSrc, 'ProjA.dpr'), PROG_A);
  TD1.Put(TPath.Combine(FSrc, 'ProjB.dpr'), PROG_B);
  TD1.Put(FUnit, THING);
  TD1.Put(TPath.Combine(FSrc, 'uRegOne.pas'), Format(REG, ['uRegOne']));
  TD1.Put(TPath.Combine(FSrc, 'uRegTwo.pas'), Format(REG, ['uRegTwo']));
  TD1.Put(TPath.Combine(FSrc, 'uCall.pas'), CALL);
  Index('ProjA.dpr', FDb);
  Document(FDb);
  Assert.Contains(BlockOf('Mike'), 'Registered as: ' + WIRED, 'precondition: both units are named');
  Assert.Contains(BlockOf('Mike'), 'uCall.CallMike', 'precondition: the caller is named');
  Assert.AreEqual('', RefreshRows(FDb), 'precondition: a fresh comment has no finding');
end;

procedure TDLV260Fpfix265DocRefreshTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV260Fpfix265DocRefreshTest.Index(const pProgram, pDb: string);
begin
  Assert.AreEqual(0, TD1.Spawn(['index', '--project', TPath.Combine(FSrc, pProgram), '--db', pDb], FWork).ExitCode, 'index ' + pProgram);
end;

procedure TDLV260Fpfix265DocRefreshTest.Document(const pDb: string);
begin
  Assert.AreEqual(0, TD1.Spawn(['document', '--unit', FUnit, '--db', pDb, '--apply'], FWork).ExitCode, 'document --apply');
end;

{ The same for one method alone, so that no other block of the unit names a unit of ProjA. }
procedure TDLV260Fpfix265DocRefreshTest.DocumentMike(const pDb: string);
begin
  Assert.AreEqual(0, TD1.Spawn(['document', '--qname', 'uThing.TThing.Mike', '--db', pDb, '--apply'], FWork).ExitCode, 'document --qname --apply');
end;

{ The comment above method pName of the unit's class (an interface above it may declare the same name). }
function TDLV260Fpfix265DocRefreshTest.BlockOf(const pName: string): string;
begin
  var Text: string:= TD1.Get(FUnit);
  Result:= TD1.BlockAbove(TD1.Lines(Text.Substring(Text.IndexOf(' = class('))), '^\s*procedure ' + pName + ';');
end;

{ Every `Registered as:` line of the unit rewritten to pText, then ProjA indexed again. }
procedure TDLV260Fpfix265DocRefreshTest.SetWiring(const pText: string);
begin
  TD1.Put(FUnit, TRegEx.Replace(TD1.Get(FUnit), 'Registered as: [^<]*<', 'Registered as: ' + pText + '<'));
  Index('ProjA.dpr', FDb);
end;

{ The doc-engine-refresh lines of a lint-all over pDb; '' = none. The run itself must have worked. }
function TDLV260Fpfix265DocRefreshTest.RefreshRows(const pDb: string): string;
begin
  Result:= '';
  var Text: string:= TD1.Spawn(['lint-all', '--db', pDb, '--rule', RULE], FWork).Both;
  Assert.IsTrue(TD1.M(Text, '\d+ finding'), 'lint-all ran: ' + Text);
  for var L: string in TD1.Lines(Text) do
    if TD1.M(L, 'uThing\.pas:\d+:\d+.*' + RULE) then Result:= Result + L.Trim + NL;
end;

procedure TDLV260Fpfix265DocRefreshTest.OldSpellingIsNoFinding;
begin
  SetWiring('IThing (transient), IThing (transient)');
  Assert.AreEqual('', RefreshRows(FDb));
end;

procedure TDLV260Fpfix265DocRefreshTest.OtherInterfaceFires;
begin
  SetWiring('IOther (transient), IOther (transient)');
  Assert.Contains(RefreshRows(FDb), RULE);
end;

procedure TDLV260Fpfix265DocRefreshTest.OtherLifetimeFires;
begin
  SetWiring('IThing (singleton)');
  Assert.Contains(RefreshRows(FDb), RULE);
end;

procedure TDLV260Fpfix265DocRefreshTest.WrongUnitListFires;
begin
  SetWiring('IThing (transient) in uRegOne, uCall');
  Assert.Contains(RefreshRows(FDb), RULE);
end;

procedure TDLV260Fpfix265DocRefreshTest.MissingCallerFires;
begin
  TD1.Put(FUnit, TRegEx.Replace(TD1.Get(FUnit), '[^\n]*Called from: uCall\.CallMike[^\n]*\n', ''));
  SetWiring('IThing (transient), IThing (transient)');
  Assert.IsFalse(BlockOf('Mike').Contains('CallMike'), 'the caller line was taken out');
  var Rows: string:= RefreshRows(FDb);
  Assert.Contains(Rows, RULE);
  Assert.AreEqual(1, Integer(Length(TD1.Lines(Rows.Trim))), 'only Mike, whose block lacks the caller: ' + Rows);
end;

procedure TDLV260Fpfix265DocRefreshTest.RefreshIsStable;
begin
  SetWiring('IThing (transient), IThing (transient)');
  Document(FDb);
  Assert.Contains(BlockOf('Mike'), 'Registered as: ' + WIRED);
  var First: string:= TD1.Get(FUnit);
  Index('ProjA.dpr', FDb);
  Document(FDb);
  Assert.AreEqual(First, TD1.Get(FUnit));
end;

procedure TDLV260Fpfix265DocRefreshTest.TwoProjectsDoNotUndoEachOther;
begin
  { no caller and no user of the class outside the registrations: nothing but the unit list shows the other project }
  TD1.Put(TPath.Combine(FSrc, 'uCall.pas'), CALL.Replace('TThing(pThing).Mike;', ''));
  TD1.Put(FUnit, THING);
  Index('ProjA.dpr', FDb);
  DocumentMike(FDb);
  var ByA: string:= TD1.Get(FUnit);
  Assert.Contains(ByA, 'Registered as: ' + WIRED);
  var DbB: string:= TPath.Combine(FWork, 'b.sqlite');
  Index('ProjB.dpr', DbB);
  Assert.AreEqual('', RefreshRows(DbB), 'ProjB cannot call a registration of units it does not hold stale');
  DocumentMike(DbB);
  Assert.Contains(BlockOf('Mike'), WIRED, 'ProjB keeps the registration');
  Index('ProjA.dpr', FDb);
  DocumentMike(FDb);
  var AfterA: string:= TD1.Get(FUnit);
  Index('ProjB.dpr', DbB);
  DocumentMike(DbB);
  Assert.AreEqual(AfterA, TD1.Get(FUnit), 'the second round changes nothing');
end;

procedure TDLV260Fpfix265DocRefreshTest.DroppedRegistrationIsRemoved;
begin
  for var U: string in ['uRegOne', 'uRegTwo'] do
    TD1.Put(TPath.Combine(FSrc, U + '.pas'), TRegEx.Replace(Format(REG, [U]), '\s*GlobalContainer[^\n]*', ''));  // dl:ok regex-created-in-loop@ac6c -- REVIEWED 2026-12-24 SELFLZ26: two fixture units, rewritten once per test
  Index('ProjA.dpr', FDb);
  Assert.Contains(RefreshRows(FDb), RULE);
  Document(FDb);
  Assert.IsFalse(TD1.Get(FUnit).Contains('Registered as'), 'the units are held and register nothing');
end;

procedure TDLV260Fpfix265DocRefreshTest.NewSiblingIsNoFinding;
begin
  Assert.Contains(BlockOf('Mike'), 'uThing.TThing.Foxtrot"/>', 'precondition: the fifth sibling is listed');
  Assert.IsFalse(BlockOf('Mike').Contains('uThing.TThing.Golf"/>'), 'precondition: the list is capped');
  { Alpha sorts first, so it takes a slot and pushes the last one out }
  TD1.Put(FUnit, TD1.Get(FUnit).Replace('  public' + NL, '  public' + NL + '    procedure Alpha;' + NL)
    .Replace('procedure TThing.Bravo; begin', 'procedure TThing.Alpha; begin end;' + NL + 'procedure TThing.Bravo; begin'));
  Index('ProjA.dpr', FDb);
  Assert.AreEqual('', RefreshRows(FDb));
end;

procedure TDLV260Fpfix265DocRefreshTest.RenamedSiblingFires;
begin
  TD1.Put(FUnit, TRegEx.Replace(TD1.Get(FUnit), '(procedure (?:TThing\.)?)Bravo;', '$1Bruno;'));
  Index('ProjA.dpr', FDb);
  Assert.Contains(BlockOf('Mike'), 'uThing.TThing.Bravo"/>', 'precondition: the comment still names Bravo');
  Assert.Contains(RefreshRows(FDb), RULE);
end;

{ The class of uThing derived from a base in a unit only ProjA lists, documented by ProjA, its directive then
  replaced by pDirective, and indexed by ProjB. Returns ProjB's index. }
function TDLV260Fpfix265DocRefreshTest.KidInProjB(const pDirective: string): string;
const
  BASE = 'unit uBase;' + NL + 'interface' + NL + 'type' + NL + '  TBase = class' + NL + '  public' + NL +
    '    procedure Run; virtual;' + NL + '  end;' + NL + 'implementation' + NL + 'procedure TBase.Run; begin end;' + NL + 'end.' + NL;
  KID = 'unit uThing;' + NL + 'interface' + NL + 'uses uBase;' + NL + 'type' + NL + '  TKid = class(TBase)' + NL + '  public' + NL +
    '    procedure Run; override;' + NL + '  end;' + NL + 'implementation' + NL + 'procedure TKid.Run; begin end;' + NL + 'end.' + NL;
begin
  TDirectory.CreateDirectory(TPath.Combine(FSrc, 'base'));
  TD1.Put(TPath.Combine(FSrc, 'base\uBase.pas'), BASE);
  TD1.Put(TPath.Combine(FSrc, 'ProjA.dpr'), 'program ProjA;' + NL + 'uses' + NL + '  uBase in ''base\uBase.pas'',' + NL +
    '  uThing in ''uThing.pas'';' + NL + 'begin' + NL + 'end.' + NL);
  TD1.Put(FUnit, KID);
  Index('ProjA.dpr', FDb);
  Document(FDb);
  Assert.Contains(BlockOf('Run'), 'Overrides: uBase.TBase.Run', 'precondition: ProjA names the base method');
  TD1.Put(FUnit, TD1.Get(FUnit).Replace('Run; override;', 'Run;' + pDirective));
  Result:= TPath.Combine(FWork, 'b.sqlite');
  Index('ProjB.dpr', Result);
end;

procedure TDLV260Fpfix265DocRefreshTest.OverridesOfUnheldUnitIsKept;
begin
  var DbB: string:= KidInProjB(' override;');
  var ByA: string:= TD1.Get(FUnit);
  Assert.AreEqual('', RefreshRows(DbB));
  Document(DbB);
  Assert.AreEqual(ByA, TD1.Get(FUnit), 'ProjB changes nothing');
end;

procedure TDLV260Fpfix265DocRefreshTest.OverridesWithoutDirectiveFires;
begin
  var DbB: string:= KidInProjB('');
  Assert.Contains(RefreshRows(DbB), RULE);
  Document(DbB);
  Assert.IsFalse(BlockOf('Run').Contains('Overrides:'), 'the line is gone');
end;

{ Bravo as a function the engine proves effect-free, documented. A one-line body gets no verdict. }
procedure TDLV260Fpfix265DocRefreshTest.ProveBravo;
begin
  TD1.Put(FUnit, THING.Replace('    procedure Bravo;', '    function Bravo: Integer;')
    .Replace('procedure TThing.Bravo; begin end;', 'function TThing.Bravo: Integer;' + NL + 'begin' + NL + '  Result:= 7;' + NL + 'end;'));
  Index('ProjA.dpr', FDb);
  Document(FDb);
  Assert.Contains(TD1.Get(FUnit), PROOF, 'precondition: the present engine writes the line');
end;

procedure TDLV260Fpfix265DocRefreshTest.MissingProofIsNoFinding;
begin
  ProveBravo;
  TD1.Put(FUnit, TRegEx.Replace(TD1.Get(FUnit), '[^\n]*Effect-free \(proven\)[^\n]*\n', ''));
  Index('ProjA.dpr', FDb);
  Assert.AreEqual('', RefreshRows(FDb));
end;

procedure TDLV260Fpfix265DocRefreshTest.LostProofFires;
begin
  ProveBravo;
  TD1.Put(FUnit, TD1.Get(FUnit).Replace('implementation' + NL, 'var' + NL + '  GCount: Integer;' + NL + 'implementation' + NL)
    .Replace('Result:= 7;', 'GCount:= 7;' + NL + '  Result:= 7;'));
  Assert.Contains(TD1.Get(FUnit), 'GCount:= 7', 'the body was changed');
  Index('ProjA.dpr', FDb);
  Assert.Contains(RefreshRows(FDb), RULE);
end;

{ Golf calls the unit's routine Alfa; its stored block then names the callee pName, and no see-also link of Alfa. }
procedure TDLV260Fpfix265DocRefreshTest.StoreCallee(const pName: string);  // dl:ok method-order@7cb8 -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  TD1.Put(FUnit, THING.Replace('implementation' + NL, 'procedure Alfa;' + NL + 'implementation' + NL + 'procedure Alfa; begin end;' + NL)
    .Replace('TThing.Golf; begin end;', 'TThing.Golf; begin Alfa; end;'));
  Index('ProjA.dpr', FDb);
  Document(FDb);
  Assert.Contains(BlockOf('Golf'), 'Calls: uThing.Alfa', 'precondition: the callee is written with its unit');
  var Text: string:= TRegEx.Replace(TD1.Get(FUnit), '[^\n]*<seealso cref="uThing\.Alfa"/>[^\n]*\n', '');
  TD1.Put(FUnit, Text.Replace('Calls: uThing.Alfa', 'Calls: ' + pName));
  Index('ProjA.dpr', FDb);
end;

procedure TDLV260Fpfix265DocRefreshTest.UnqualifiedCalleeIsNoFinding;
begin
  StoreCallee('Alfa');
  Assert.AreEqual('', RefreshRows(FDb));
end;

procedure TDLV260Fpfix265DocRefreshTest.OtherCalleeFires;
begin
  StoreCallee('Zulu');
  Assert.Contains(RefreshRows(FDb), RULE);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260Fpfix265DocRefreshTest);

end.
