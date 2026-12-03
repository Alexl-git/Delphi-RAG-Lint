unit DLT.T2c3.Collections;

/// <summary>`convert-apply` and collection properties: item links carry the collection with its
/// items, an unmentioned collection is dropped loudly (reemit note, N-of-M warning, unlinked[]), and
/// item links that cannot be honoured (different item class) are reported even under #ignore.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_collections.ps1 (8 of 9 checks -> 8 tests, same
/// expectations; fixtures areas\t2c3\fixtures\collections plus three generated data modules). NOT
/// twinned: LOAD1 (Delphi DfmLoadCheck driver, spawns the compiler); see TWINNED.txt. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_collections.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3CollectionsTest = class
  strict private
    FWork: string;
    FDb: string;
    FR: TCARuns;
    FCarryDfm: string;
    FCarryIgnDfm: string;
    procedure NewUnit(const pName: string);
    procedure Go(const pKey, pUnit, pRules: string; const pExtra: array of string);
    function Items(const pText: string): Integer;
    function NoteCount(const pKey, pPattern: string): Integer;
    function WarnCount(const pKey, pPattern: string): Integer;
  public
    /// <summary>Stages the fixtures, indexes and runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>A1: dry run: a reemit note says Defs is carried with its items.</summary>
    [Test] procedure A1_CarriedNote;
    /// <summary>A2: no dropped / unlinked report for Defs.</summary>
    [Test] procedure A2_NoDroppedReport;
    /// <summary>A3: --apply: the TDstSet block carries Defs with all 3 items.</summary>
    [Test] procedure A3_ApplyCarriesItems;
    /// <summary>A4: item links and #ignore Defs: the item links win.</summary>
    [Test] procedure A4_ItemLinksBeatIgnore;
    /// <summary>B1: an unmentioned collection is dropped loudly.</summary>
    [Test] procedure B1_DroppedLoudly;
    /// <summary>C1: different item classes: not carried, a note names Idx and both types.</summary>
    [Test] procedure C1_NotCarriedNote;
    /// <summary>C2: counted although the block says #ignore Idx.</summary>
    [Test] procedure C2_CountedUnderIgnore;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir;

const
  SET_NAME = 'collections';

procedure TDLT2c3CollectionsTest.NewUnit(const pName: string);
begin
  TCA.Write(TPath.Combine(FWork, pName + '.pas'), 'unit ' + pName + ';'#10#10'interface'#10#10'uses'#10'  System.Classes, LibA;'#10#10'type'#10 +
    '  T' + pName + ' = class(TDataModule)'#10'    ds: TSrcSet;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10);
  TCA.Write(TPath.Combine(FWork, pName + '.dfm'), 'object ' + pName + ': T' + pName + #10'  object ds: TSrcSet'#10'    Caption = ''c'''#10 +
    '    Defs = <'#10'      item'#10'        Name = ''ID'''#10'        Size = 4'#10'      end'#10'      item'#10'        Name = ''Title'''#10 +
    '        Size = 40'#10'      end'#10'      item'#10'        Name = ''Code'''#10'        Size = 8'#10'      end>'#10'  end'#10'end'#10);
end;

procedure TDLT2c3CollectionsTest.Go(const pKey, pUnit, pRules: string; const pExtra: array of string);
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', TPath.Combine(FWork, pUnit), '--rules', TPath.Combine(FWork, pRules), '--db', FDb];
  for var E: string in pExtra do
    Args:= Args + [E];
  FR.Run(pKey, Args, FWork);
end;

function TDLT2c3CollectionsTest.Items(const pText: string): Integer;
begin
  Result:= TCA.RxCount(pText, '(?m)^\s*item\s*$');
end;

function TDLT2c3CollectionsTest.NoteCount(const pKey, pPattern: string): Integer;
begin
  Result:= 0;
  for var N: string in TCA.Pluck(FR.J(pKey), 'reemit_notes', '') do
    if TCA.Rx(N, pPattern) then
      Inc(Result);
end;

function TDLT2c3CollectionsTest.WarnCount(const pKey, pPattern: string): Integer;
begin
  Result:= 0;
  for var N: string in TCA.Pluck(FR.J(pKey), 'warnings', '') do
    if TCA.Rx(N, pPattern) then
      Inc(Result);
end;

procedure TDLT2c3CollectionsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-collections');
  FR:= TCARuns.Create;
  TCA.Put(FWork, SET_NAME, ['LibA.pas', 'LibB.pas', 'IdxDM.pas', 'IdxDM.dfm', 'carry.rules', 'carryign.rules', 'drop.rules', 'idx.rules']);
  NewUnit('CarryDM');
  NewUnit('CarryIgnDM');
  NewUnit('DropDM');
  FDb:= TPath.Combine(FWork, 'fx.sqlite');
  FR.Run('index', ['index', FWork, '--db', FDb], FWork);
  Go('A1', 'CarryDM.pas', 'carry.rules', ['--format', 'json']);
  Go('A3', 'CarryDM.pas', 'carry.rules', ['--apply', '--no-backup']);
  FCarryDfm:= TCA.Text(TPath.Combine(FWork, 'CarryDM.dfm'));
  Go('A4', 'CarryIgnDM.pas', 'carryign.rules', ['--apply', '--no-backup']);
  FCarryIgnDfm:= TCA.Text(TPath.Combine(FWork, 'CarryIgnDM.dfm'));
  Go('B1', 'DropDM.pas', 'drop.rules', ['--format', 'json']);
  Go('C1', 'IdxDM.pas', 'idx.rules', ['--format', 'json']);
end;

procedure TDLT2c3CollectionsTest.TearDownFixture;
begin
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3CollectionsTest.V_IndexBuilt;
begin
  Assert.AreEqual(0, FR.Code('index'), FR.Out('index'));
  Assert.IsTrue(TFile.Exists(FDb), 'fx.sqlite exists');
end;

procedure TDLT2c3CollectionsTest.A1_CarriedNote;
begin
  Assert.AreEqual(0, FR.Code('A1'), FR.Out('A1'));
  Assert.IsNotNull(FR.J('A1'), 'json parses');
  Assert.AreEqual(1, NoteCount('A1', 'collection Defs carried, items unchanged'), FR.Out('A1'));
end;

procedure TDLT2c3CollectionsTest.A2_NoDroppedReport;
begin
  Assert.AreEqual(0, NoteCount('A1', 'dropped Defs'), TCA.Join(TCA.Pluck(FR.J('A1'), 'reemit_notes', ''), ' | '));
  Assert.AreEqual('0', TCA.Str(FR.J('A1'), 'unlinked_source_properties'), 'unlinked_source_properties');
end;

procedure TDLT2c3CollectionsTest.A3_ApplyCarriesItems;
begin
  Assert.AreEqual(0, FR.Code('A3'), FR.Out('A3'));
  Assert.IsTrue(TCA.Rx(FCarryDfm, 'object ds: TDstSet'), FCarryDfm);
  Assert.AreEqual(3, Items(FCarryDfm), FCarryDfm);  // dl:ok magic-literal@f311 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  Assert.IsTrue(TCA.Rx(FCarryDfm, 'Name = ''Code''') and TCA.Rx(FCarryDfm, 'Size = 40'), FCarryDfm);
end;

procedure TDLT2c3CollectionsTest.A4_ItemLinksBeatIgnore;
begin
  Assert.AreEqual(0, FR.Code('A4'), FR.Out('A4'));
  Assert.AreEqual(3, Items(FCarryIgnDfm), FCarryIgnDfm);  // dl:ok magic-literal@b885 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
end;

procedure TDLT2c3CollectionsTest.B1_DroppedLoudly;
begin
  Assert.AreEqual(0, FR.Code('B1'), FR.Out('B1'));
  Assert.IsNotNull(FR.J('B1'), 'json parses');
  Assert.AreEqual(1, NoteCount('B1', '^ds: dropped Defs$'), FR.Out('B1'));
  Assert.AreEqual(1, WarnCount('B1', 'TSrcSet\.Defs: no #link carries it -- dropped on 1 of 1 converted instance'), FR.Out('B1'));
  Assert.AreEqual('1', TCA.Str(FR.J('B1'), 'unlinked_source_properties'), 'unlinked_source_properties');
  var N: Integer:= 0;
  for var P: string in TCA.Pluck(FR.J('B1'), 'unlinked', 'path') do
    if P = 'Defs' then
      Inc(N);
  Assert.AreEqual(1, N, 'unlinked[] entries with path Defs');
end;

procedure TDLT2c3CollectionsTest.C1_NotCarriedNote;
begin
  Assert.AreEqual(0, FR.Code('C1'), FR.Out('C1'));
  Assert.IsNotNull(FR.J('C1'), 'json parses');
  var N: Integer:= 0;
  for var S: string in TCA.Pluck(FR.J('C1'), 'reemit_notes', '') do
    if TCA.Rx(S, 'collection Idx') and TCA.Rx(S, 'TMyDefs') and TCA.Rx(S, 'TOtherDefs') and TCA.Rx(S, 'NOT carried, 1 item') then
      Inc(N);
  Assert.AreEqual(1, N, FR.Out('C1'));
end;

procedure TDLT2c3CollectionsTest.C2_CountedUnderIgnore;
begin
  Assert.AreEqual(1, NoteCount('C1', '^ds: dropped Idx$'), FR.Out('C1'));
  Assert.AreEqual('1', TCA.Str(FR.J('C1'), 'unlinked_source_properties'), 'unlinked_source_properties');
  Assert.AreEqual(1, WarnCount('C1', 'TSrcSet\.Idx: no #link carries it -- dropped on 1 of 1'), FR.Out('C1'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3CollectionsTest);

end.
