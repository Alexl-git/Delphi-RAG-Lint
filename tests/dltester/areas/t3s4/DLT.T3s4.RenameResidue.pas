unit DLT.T3s4.RenameResidue;

/// <summary>Twin of run_rename_residue.ps1 (PARTIAL, 34 of its 44 checks). E-RENAME-RESIDUE (wave 147): default / indexed property element types (`Bag[0].X`, `Bag.Items[0].X`, descendants of TObjectList&lt;T&gt;), ResolveTypeNameToSymbol with two types of a name in scope (unit qualifier, own unit, last unit of the uses clause, split sections decline) and a library receiver static type.</summary>
/// <remarks>NOT twinned (10 checks, they build the fixture with msbuild): "fixture compiles untouched", "fixture prints", and for the four sound cases c1 .. c4 "apply: through the gate, exit 0" and "stdout identical to the untouched build". The sound cases are applied with DRAGLINT_RENAME_TEST_UNGATED=1 for that one spawn (no compile gate; the same edits), so the runner's text checks stay. The three "the fact" checks and the 15 binding checks read the index of the untouched fixture copy. Spawned hermetic engine. Category t3s4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_residue.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s4')]
  TDLT3s4RenameResidueTest = class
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
    procedure T1RenameResidueCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s4.Common;

const
  ITEM_KIND = 'ResTypes.TItem.Kind';
  BINDINGS: array[0..14] of TBindRow = (
    (Name: 'default property'; Literal: '''default '', Bag[0]'; RefName: 'Kind'; Expected: ITEM_KIND; FileName: 'ResUse.pas'),
    (Name: 'indexed property'; Literal: '''items '', Bag.Items[0]'; RefName: 'Kind'; Expected: ITEM_KIND; FileName: 'ResUse.pas'),
    (Name: 'own indexed property'; Literal: 'Result:= Items[0].Kind'; RefName: 'Kind'; Expected: ITEM_KIND; FileName: 'ResTypes.pas'),
    (Name: 'inherited default'; Literal: '''inherited '', Child[0]'; RefName: 'Kind'; Expected: ITEM_KIND; FileName: 'ResUse.pas'),
    (Name: 'non-default indexed'; Literal: 'Shelf.Slots[0].Kind'; RefName: 'Kind'; Expected: ITEM_KIND; FileName: 'ResUse.pas'),
    (Name: 'property then default'; Literal: 'Shelf.Bag[0].Kind'; RefName: 'Kind'; Expected: ITEM_KIND; FileName: 'ResUse.pas'),
    (Name: 'list descendant'; Literal: '''descendant '', List[0].Kind'; RefName: 'Kind'; Expected: ITEM_KIND; FileName: 'ResUse.pas'),
    (Name: 'list descendant 2'; Literal: 'List[0].Capacity'; RefName: 'Capacity'; Expected: 'ResTypes.TItem.Capacity'; FileName: 'ResUse.pas'),
    (Name: 'last unit wins'; Literal: 'Last.OnlyB:= 2'; RefName: 'OnlyB'; Expected: 'ResB.TPair.OnlyB'; FileName: 'ResUse.pas'),
    (Name: 'last unit wins 2'; Literal: 'Last.Kind:= 1'; RefName: 'Kind'; Expected: 'ResB.TPair.Kind'; FileName: 'ResUse.pas'),
    (Name: 'unit qualifier'; Literal: 'First.OnlyA:= 4'; RefName: 'OnlyA'; Expected: 'ResA.TPair.OnlyA'; FileName: 'ResUse.pas'),
    (Name: 'unit qualifier 2'; Literal: 'First.Kind:= 3'; RefName: 'Kind'; Expected: 'ResA.TPair.Kind'; FileName: 'ResUse.pas'),
    (Name: 'own unit wins'; Literal: 'Own.Kind:= 8'; RefName: 'Kind'; Expected: 'ResLocal.TPair.Kind'; FileName: 'ResLocal.pas'),
    (Name: 'qualifier past own unit'; Literal: 'Used.Kind:= 9'; RefName: 'Kind'; Expected: 'ResA.TPair.Kind'; FileName: 'ResLocal.pas'),
    (Name: 'p2 split sections decline'; Literal: 'Split.Spare:= 10'; RefName: 'Spare'; Expected: ''; FileName: 'ResSplit.pas'));

/// <summary>The runner's Dir-Of: the directives text of one property symbol.</summary>
function DirOf(var pRun: TRnRun; const pLab: TRnLab; const pQ: string): string;
begin
  Result:= TT3s4.OneCell(pRun.Fx, pLab.Db, 'SELECT COALESCE(directives, '''') AS d FROM symbols WHERE qualified_name = ''' + pQ + ''' AND kind = ''property''', 'd');  // dl:ok sql-injection-concat@caf6 -- REVIEWED 2026-12-05 DTEST3: the query text is built from constant fixture names and run by the read-only engine sql verb on a scratch DB
end;

procedure TDLT3s4RenameResidueTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s4residue');
  try
    var Run: TRnRun:= Default(TRnRun);
    Run.Fx:= Fx;
    Run.Rec:= FRec;
    Run.FixtureRel:= 'tests\fixtures\refactor\rename_residue';
    Run.Project:= 'ResRen.dproj';
    Run.Lib:= TT3s4.MakeLib(Fx);
    var Base: TRnLab:= TT3s4.RunLab(Run);
    FRec.Add('default indexed property: directives "indexed default"', DirOf(Run, Base, 'ResTypes.TBag.Items') = 'indexed default', DirOf(Run, Base, 'ResTypes.TBag.Items'));
    FRec.Add('indexed property: directives "indexed"', DirOf(Run, Base, 'ResTypes.TShelf.Slots') = 'indexed', DirOf(Run, Base, 'ResTypes.TShelf.Slots'));
    FRec.Add('plain property: no directive', DirOf(Run, Base, 'ResTypes.TShelf.Bag') = '', DirOf(Run, Base, 'ResTypes.TShelf.Bag'));
    TT3s4.BindChecks(Run, Base, BINDINGS);

    var L: TRnLab:= TT3s4.Sound(Run, 'c1 TItem.Kind', 'ResTypes.TItem.Kind', 'KindX', 9);
    var U: string:= TT3s4.Txt(L.Root + '\ResUse.pas');
    FRec.Add('c1 every element read is rewritten', TT3s4.HasAll(U, ['Bag[0].KindX', 'Bag.Items[0].KindX', 'Child[0].KindX', 'Shelf.Slots[0].KindX', 'Shelf.Bag[0].KindX', 'List[0].KindX']) and
      TT3s4.Txt(L.Root + '\ResTypes.pas').Contains('Items[0].KindX'), U);
    FRec.Add('p1 c1 the TPair Kinds stay', U.Contains('Last.Kind:= 1') and U.Contains('First.Kind:= 3'), U);

    L:= TT3s4.Sound(Run, 'c2 ResB.TPair.Kind', 'ResB.TPair.Kind', 'KindB', 3);
    U:= TT3s4.Txt(L.Root + '\ResUse.pas');
    var Lo: string:= TT3s4.Txt(L.Root + '\ResLocal.pas');
    FRec.Add('c2 the last-listed unit''s reads move', U.Contains('Last.KindB:= 1') and U.Contains('''pairs '', Last.KindB'), U);
    FRec.Add('p1 c2 ResA / ResLocal Kind stays', U.Contains('First.Kind:= 3') and Lo.Contains('Own.Kind:= 8') and Lo.Contains('Used.Kind:= 9'), U + Lo);

    L:= TT3s4.Sound(Run, 'c3 ResLocal.TPair.Kind', 'ResLocal.TPair.Kind', 'KindL', 3);
    Lo:= TT3s4.Txt(L.Root + '\ResLocal.pas');
    FRec.Add('c3 own TPair moves, the qualified one stays', Lo.Contains('Own.KindL:= 8') and Lo.Contains('Used.Kind:= 9'), Lo);

    L:= TT3s4.Sound(Run, 'c4 TItem.Capacity', 'ResTypes.TItem.Capacity', 'Room', 3);
    U:= TT3s4.Txt(L.Root + '\ResUse.pas');
    FRec.Add('c4 the element read moves', U.Contains('List[0].Room'), U);
    FRec.Add('p3 c4 the library receiver stays', U.Contains('Lines.Capacity:= 4') and U.Contains('''library '', Lines.Capacity'), U);

    TT3s4.Refused(Run, 'p2 split-section TPair.Spare', 'ResB.TPair.Spare', 'Spare2', 'ambiguous-type', Run.Lib, False);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s4RenameResidueTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s4RenameResidueTest.T1RenameResidueCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameResidueCheck', TT3s4.BindIds(BINDINGS) + ['default indexed property: directives "indexed default"', 'indexed property: directives "indexed"',
    'plain property: no directive',
    'c1 TItem.Kind plan: every occurrence decided', 'c1 TItem.Kind plan: at least 9 edits', 'c1 every element read is rewritten', 'p1 c1 the TPair Kinds stay',
    'c2 ResB.TPair.Kind plan: every occurrence decided', 'c2 ResB.TPair.Kind plan: at least 3 edits', 'c2 the last-listed unit''s reads move', 'p1 c2 ResA / ResLocal Kind stays',
    'c3 ResLocal.TPair.Kind plan: every occurrence decided', 'c3 ResLocal.TPair.Kind plan: at least 3 edits', 'c3 own TPair moves, the qualified one stays',
    'c4 TItem.Capacity plan: every occurrence decided', 'c4 TItem.Capacity plan: at least 3 edits', 'c4 the element read moves', 'p3 c4 the library receiver stays',
    'p2 split-section TPair.Spare plan names [ambiguous-type]']);
  TDUnitX.RegisterTestFixture(TDLT3s4RenameResidueTest);

end.
