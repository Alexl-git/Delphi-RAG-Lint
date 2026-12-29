unit DLT.V313index.UnitAlias;

/// <summary>The unit aliases of a project (DCC_UnitAlias, -A, UnitAliases=) decide which file a uses entry means.</summary>
/// <remarks>Before 2.13 `uses Old` with Old=uReal had no file, and a call into that unit was not certain. Category v313index.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V313index.CommonUQ;

type
  /// <summary>Small programs whose unit uMain uses Old, where Old is an alias of uReal.</summary>
  [TestFixture]
  [Category('v313index')]
  TUnitAliasTest = class(TIndexUQTest)
  strict private
    procedure WriteProject(const pFolder, pName, pUnit, pAliases: string);
    function TargetOf(const pUser: string; const pName: string = 'Old'): string;
    function CallState: string;
  public
    /// <summary>Writes uReal and uMain.</summary>
    [Setup] procedure Setup; override;
    /// <summary>The alias of a .dproj: the entry has the file, the unit is indexed, the call through it is certain.</summary>
    [Test] procedure Dproj_Links;
    /// <summary>The alias of a program without a .dproj.</summary>
    /// <param name="pFile">The options file.</param>
    /// <param name="pText">Its text.</param>
    [Test]
    [TestCase('Dof', 'App.dof#[Compiler]|UnitAliases=WinTypes=Windows;Old=uReal', '#')]
    [TestCase('Cfg', 'App.cfg#-AWinTypes=Windows;Old=uReal', '#')]
    procedure OldOptions_Link(const pFile, pText: string);
    /// <summary>Control: without the alias the entry stays open.</summary>
    [Test] procedure NoAlias_StaysOpen;
    /// <summary>Two programs in one index: only the entry of the one that has the alias gets the file.</summary>
    [Test] procedure SecondProject_StaysOpen;
    /// <summary>A unit of two programs that mean different things by the name stays open.</summary>
    [Test] procedure SharedUnit_Disagreement_StaysOpen;
    /// <summary>A unit of two programs with the same alias is linked.</summary>
    [Test] procedure SharedUnit_Agreement_Links;
    /// <summary>The alias wins over a unit of that name, as with dcc32.</summary>
    [Test] procedure Alias_BeforeAUnitOfThatName;
    /// <summary>Two configurations of one .dproj with different targets decide nothing.</summary>
    [Test] procedure TwoConfigurations_StayOpen;
    /// <summary>The aliases every .dproj has from Delphi itself: WinTypes is Winapi.Windows.</summary>
    [Test] procedure Dproj_HasTheAliasesOfDelphi;
    /// <summary>The target of an alias is found through the short name too: WinProcs=Windows.</summary>
    [Test] procedure ShortTarget_IsFound;
    /// <summary>An alias added to the .dproj, changed and taken out again: each next run answers like a new index.</summary>
    [Test] procedure ChangedAlias_NextRun;
    /// <summary>The parent of a class comes through the alias, and a third unit calls the inherited method: it follows a changed alias.</summary>
    [Test] procedure ChangedAlias_InheritedCall;
    /// <summary>Control: a run after no change reads no unit again and keeps the link.</summary>
    [Test] procedure Unchanged_UpToDate;
  end;

implementation

uses
  System.SysUtils;

const
  REAL_UNIT = 'unit uReal;|interface|procedure RealCall;|implementation|procedure RealCall; begin end;|end.';
  { a second RealCall that uMain does not use: only the uses clause tells the two apart }
  OTHER_UNIT = 'unit uOther;|interface|procedure RealCall;|implementation|procedure RealCall; begin end;|end.';
  USER_UNIT = 'unit %s;|interface|uses Old;|procedure Go;|implementation|procedure Go; begin RealCall; end;|end.';
  DPROJ = '<Project><PropertyGroup><MainSource>%s.dpr</MainSource>%s</PropertyGroup></Project>';
  ALIAS_TAG = '<DCC_UnitAlias>%s;$(DCC_UnitAlias)</DCC_UnitAlias>';
  ALIAS_OLD = 'Old=uReal';
  OPEN_ENTRY = '(open)';

{ pAliases '' = a .dproj without the setting }
procedure TUnitAliasTest.WriteProject(const pFolder, pName, pUnit, pAliases: string);
begin
  Write(Format('src\%s%s.dpr', [pFolder, pName]), Format('program %s;|uses uOther, %s;|begin|  Go;|end.', [pName, pUnit]));
  Write(Format('src\%s%s.dproj', [pFolder, pName]), Format(DPROJ, [pName, if pAliases = '' then '' else Format(ALIAS_TAG, [pAliases])]));
end;

{ The file name of the unit the entry pName of the unit pUser is linked to. }
function TUnitAliasTest.TargetOf(const pUser, pName: string): string;
begin
  Result:= Values(Format('SELECT COALESCE(REPLACE(t.path, RTRIM(t.path, REPLACE(t.path, ''\'', '''')), ''''), ''%s'') AS v FROM unit_uses u ' +
    'JOIN files f ON f.id = u.file_id LEFT JOIN files t ON t.id = u.target_file_id WHERE f.path LIKE ''%%\%s.pas'' AND u.unit_name = ''%s''',
    [OPEN_ENTRY, pUser, pName]));
end;

{ target and confidence of the call in uMain.Go }
function TUnitAliasTest.CallState: string;
begin
  Result:= Values('SELECT s.qualified_name || '' '' || e.confidence AS v FROM call_edges e JOIN refs r ON r.id = e.ref_id ' +
    'JOIN symbols s ON s.id = e.target_symbol_id WHERE r.name_text = ''RealCall''');
end;

procedure TUnitAliasTest.Setup;
begin
  inherited Setup;
  Write('src\uReal.pas', REAL_UNIT);
  Write('src\uOther.pas', OTHER_UNIT);
  Write('src\uMain.pas', Format(USER_UNIT, ['uMain']));
end;

procedure TUnitAliasTest.Dproj_Links;
begin
  WriteProject('', 'App', 'uMain', ALIAS_OLD);
  Index('App.dproj');
  Assert.AreEqual('uReal.pas', TargetOf('uMain'));
  Assert.AreEqual('uReal.RealCall certain', CallState);
end;

procedure TUnitAliasTest.OldOptions_Link(const pFile, pText: string);
begin
  Write('src\App.dpr', 'program App;|uses uOther, uMain;|begin|  Go;|end.');
  Write('src\' + pFile, pText);
  Index('App.dpr');
  Assert.AreEqual('uReal.pas', TargetOf('uMain'));
  Assert.AreEqual('uReal.RealCall certain', CallState);
end;

procedure TUnitAliasTest.NoAlias_StaysOpen;
begin
  WriteProject('', 'App', 'uMain', '');
  Index;
  Assert.AreEqual(OPEN_ENTRY, TargetOf('uMain'));
end;

procedure TUnitAliasTest.SecondProject_StaysOpen;
begin
  WriteProject('', 'App', 'uMain', ALIAS_OLD);
  WriteProject('', 'Second', 'uUser2', '');
  Write('src\uUser2.pas', Format(USER_UNIT, ['uUser2']));
  Index;
  Assert.AreEqual('uReal.pas', TargetOf('uMain'));
  Assert.AreEqual(OPEN_ENTRY, TargetOf('uUser2'));
end;

procedure TUnitAliasTest.SharedUnit_Disagreement_StaysOpen;
begin
  WriteProject('', 'App', 'uMain', ALIAS_OLD);
  WriteProject('', 'Second', 'uMain', 'Old=uOther');
  Index;
  Assert.AreEqual(OPEN_ENTRY, TargetOf('uMain'));
end;

procedure TUnitAliasTest.SharedUnit_Agreement_Links;
begin
  WriteProject('', 'App', 'uMain', ALIAS_OLD);
  WriteProject('', 'Second', 'uMain', 'Old=UREAL');
  Index;
  Assert.AreEqual('uReal.pas', TargetOf('uMain'));
end;

procedure TUnitAliasTest.Alias_BeforeAUnitOfThatName;
begin
  Write('src\Old.pas', 'unit Old;|interface|implementation|end.');
  WriteProject('', 'App', 'uMain', ALIAS_OLD);
  Index;
  Assert.AreEqual('uReal.pas', TargetOf('uMain'));
end;

procedure TUnitAliasTest.TwoConfigurations_StayOpen;
begin
  Write('src\App.dpr', 'program App;|uses uOther, uMain;|begin|  Go;|end.');
  Write('src\App.dproj', Format(DPROJ, ['App', '</PropertyGroup><PropertyGroup Condition="''$(Cfg_1)''!=''''">' + Format(ALIAS_TAG, [ALIAS_OLD]) +
    '</PropertyGroup><PropertyGroup Condition="''$(Cfg_2)''!=''''">' + Format(ALIAS_TAG, ['Old=uOther'])]));
  Index;
  Assert.AreEqual(OPEN_ENTRY, TargetOf('uMain'));
end;

procedure TUnitAliasTest.Dproj_HasTheAliasesOfDelphi;
begin
  Write('src\Winapi.Windows.pas', 'unit Winapi.Windows;|interface|implementation|end.');
  Write('src\uMain.pas', 'unit uMain;|interface|uses WinTypes;|procedure Go;|implementation|procedure Go; begin end;|end.');
  WriteProject('', 'App', 'uMain', '');
  Index;
  Assert.AreEqual('Winapi.Windows.pas', TargetOf('uMain', 'WinTypes'));
end;

procedure TUnitAliasTest.ShortTarget_IsFound;
begin
  Write('src\Winapi.Windows.pas', 'unit Winapi.Windows;|interface|implementation|end.');
  Write('src\uMain.pas', 'unit uMain;|interface|uses WinProcs;|procedure Go;|implementation|procedure Go; begin end;|end.');
  Write('src\App.dpr', 'program App;|uses uOther, uMain;|begin|  Go;|end.');
  Write('src\App.dof', '[Compiler]|UnitAliases=WinTypes=Windows;WinProcs=Windows');
  Index;
  Assert.AreEqual('Winapi.Windows.pas', TargetOf('uMain', 'WinProcs'));
end;

procedure TUnitAliasTest.ChangedAlias_NextRun;
begin
  WriteProject('', 'App', 'uMain', '');
  Index;
  var Before: string:= CallState;
  Assert.AreEqual(OPEN_ENTRY, TargetOf('uMain'), 'no alias');
  WriteProject('', 'App', 'uMain', ALIAS_OLD);
  Index;
  Assert.AreEqual('uReal.pas', TargetOf('uMain'), 'added');
  Assert.AreEqual('uReal.RealCall certain', CallState, 'added');
  WriteProject('', 'App', 'uMain', 'Old=uOther');
  Index;
  Assert.AreEqual('uOther.pas', TargetOf('uMain'), 'changed');
  Assert.AreEqual('uOther.RealCall certain', CallState, 'changed');
  WriteProject('', 'App', 'uMain', '');
  Index;
  Assert.AreEqual(OPEN_ENTRY, TargetOf('uMain'), 'taken out');
  Assert.AreEqual(Before, CallState, 'taken out');
end;

procedure TUnitAliasTest.ChangedAlias_InheritedCall;
const
  PARENT = 'unit %s;|interface|type|  TParent = class|    procedure Work;|  end;|implementation|procedure TParent.Work; begin end;|end.';
  CALLED = 'SELECT s.qualified_name AS v FROM refs r JOIN call_edges e ON e.ref_id = r.id ' +
    'JOIN symbols s ON s.id = e.target_symbol_id WHERE r.name_text = ''Work''';
begin
  Write('src\uReal.pas', Format(PARENT, ['uReal']));
  Write('src\uOther.pas', Format(PARENT, ['uOther']));
  Write('src\uMain.pas', 'unit uMain;|interface|uses Old;|type|  TChild = class(TParent)|  end;|procedure Go;|implementation|procedure Go; begin end;|end.');
  Write('src\uUser.pas', 'unit uUser;|interface|uses uMain;|procedure Do1(pChild: TChild);|implementation|procedure Do1(pChild: TChild); begin pChild.Work; end;|end.');
  WriteProject('', 'App', 'uMain, uUser', ALIAS_OLD);
  Index;
  Assert.AreEqual('uReal.TParent.Work', Values(CALLED));
  WriteProject('', 'App', 'uMain, uUser', 'Old=uOther');
  Index;
  Assert.AreEqual('uOther.TParent.Work', Values(CALLED), 'changed');
end;

procedure TUnitAliasTest.Unchanged_UpToDate;
begin
  WriteProject('', 'App', 'uMain', ALIAS_OLD);
  Index;
  var Said: string:= Index;
  Assert.Contains(Said, 'stage: calls -- skipped');
  Assert.AreEqual('uReal.pas', TargetOf('uMain'));
  Assert.AreEqual('uReal.RealCall certain', CallState);
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitAliasTest);

end.
