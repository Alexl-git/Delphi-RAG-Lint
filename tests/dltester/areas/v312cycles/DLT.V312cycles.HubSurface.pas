unit DLT.V312cycles.HubSurface;

/// <summary>`cycles --fix --hub-surface --apply` on hubs of different shape, really compiled: a plan called mechanical builds and cuts the
/// circle, and a hub that cannot be helped is refused in the plan with the reason.</summary>
/// <remarks>Each test changes a copy of tests\fixtures\cyclefix\hubsurface, builds it by hand first (the shape itself is sound) and applies the
/// plan. The tests hold a TT4eDcc slot and pass with a SKIP text without rsvars.bat. Category v312cycles.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One shape of the hub unit for each test.</summary>
  [TestFixture]
  [Category('v312cycles')]
  TDLTV312cyclesHubSurfaceTest = class
  strict private
    FTemp, FSaid: string;
    function Hub(const pName: string): string;
    procedure ChangeIn(const pUnit, pFrom, pTo: string);
    procedure Change(const pFrom, pTo: string);
    procedure Apply;
    procedure CheckApplied;
    procedure CheckRefused(const pKind, pWhy: string);
    function CanBuild: Boolean;
  public
    /// <summary>Copies the fixture.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The fixture as it is: a hub of TComponent with a uses clause.</summary>
    [Test] procedure Control_IsApplied;
    /// <summary>The interface section has no uses clause: it gets one.</summary>
    /// <param name="pAfterWord">What stands behind the word `interface`.</param>
    [Test]
    [TestCase('Plain', '')]
    [TestCase('Comment', ' // uses nothing')]
    [TestCase('Directive', ' {$WARN SYMBOL_PLATFORM OFF}')]
    procedure NoUsesClause_IsApplied(const pAfterWord: string);
    /// <summary>The only uses clause of the interface stands in a branch of $IFDEF: refused, a unit written there is not always seen.</summary>
    [Test] procedure UsesClauseUnderACondition_IsRefused;
    /// <summary>A hub class that cannot implement an interface, or that counts its references, is refused.</summary>
    /// <param name="pHead">The words behind `THubMain =`.</param>
    /// <param name="pBase">The base class the reason names.</param>
    [Test]
    [TestCase('NoBase', 'class,TObject')]
    [TestCase('Object', 'class(TObject),TObject')]
    [TestCase('Interfaced', 'class(TInterfacedObject),TInterfacedObject')]
    procedure BaseCannotImplement_IsRefused(const pHead, pBase: string);
    /// <summary>TInterfacedPersistent has the methods and does not count: applied.</summary>
    [Test] procedure InterfacedPersistent_IsApplied;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.Temp;

const
  HUB_FIXTURE = 'tests\fixtures\cyclefix\hubsurface';
  HUB_UNIT = 'HubMain.pas';
  HUB_PROJECT = 'HubSurface.dproj';
  SURFACE_UNIT = 'HubMain.Hub.pas';
  SKIP_TEXT = 'SKIP: no rsvars.bat';
  CLASS_HEAD = 'class(TComponent)';
  USES_CLAUSE = 'uses'#13#10'  System.Classes, System.SysUtils;'#13#10;
  IMPL_USES = '  HubSpokeA, HubSpokeB, HubSpokeC;';

function TDLTV312cyclesHubSurfaceTest.Hub(const pName: string): string;
begin
  Result:= TPath.Combine(TPath.Combine(FTemp, 'hub'), pName);
end;

procedure TDLTV312cyclesHubSurfaceTest.Setup;
begin
  FTemp:= TDLTemp.NewTestDir('v312cycles', 'HubSurface');
  TDirectory.Copy(TDLPaths.Repo(HUB_FIXTURE), TPath.Combine(FTemp, 'hub'));
end;

procedure TDLTV312cyclesHubSurfaceTest.TearDown;
begin
  TDLTemp.DeleteTree(FTemp);
end;

function TDLTV312cyclesHubSurfaceTest.CanBuild: Boolean;
begin
  Result:= TT4eDcc.Available;
  if not Result then
    Assert.Pass(SKIP_TEXT);
end;

procedure TDLTV312cyclesHubSurfaceTest.ChangeIn(const pUnit, pFrom, pTo: string);
begin
  var Text:= TFile.ReadAllText(Hub(pUnit));
  Assert.Contains(Text, pFrom, 'control: the fixture has the text');
  TFile.WriteAllText(Hub(pUnit), Text.Replace(pFrom, pTo), TEncoding.ASCII);
end;

procedure TDLTV312cyclesHubSurfaceTest.Change(const pFrom, pTo: string);
begin
  ChangeIn(HUB_UNIT, pFrom, pTo);
end;

{ A shape that does not build by itself would make the refusal of the plan worth nothing. }
procedure TDLTV312cyclesHubSurfaceTest.Apply;
begin
  Assert.Contains(TT4eDcc.MsBuild(Hub(HUB_PROJECT), 'Debug', 'Win64').StdOut, 'BUILD_EXITCODE=0', 'control: the shape builds before');
  var Db:= TPath.Combine(FTemp, 'h.sqlite');
  TDLEngine.Run(['index', '--project', Hub(HUB_PROJECT), '--db', Db, '--library-db', 'none'], FTemp);
  FSaid:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['cycles', '--fix', '--hub-surface', '--cycle', '1', '--apply', '--project', Hub(HUB_PROJECT), '--db', Db,
    '--library-db', 'none', '--platform', 'win64', '--rsvars', T4E_RSVARS], FTemp).Both;
end;

procedure TDLTV312cyclesHubSurfaceTest.CheckApplied;
begin
  Assert.Contains(FSaid, 'compile ok');
  Assert.Contains(FSaid, 'Verified: ');
  Assert.IsTrue(TFile.Exists(Hub(SURFACE_UNIT)), FSaid);
  Assert.Contains(TT4eDcc.MsBuild(Hub(HUB_PROJECT), 'Debug', 'Win64').StdOut, 'BUILD_EXITCODE=0', 'the result builds');
end;

procedure TDLTV312cyclesHubSurfaceTest.CheckRefused(const pKind, pWhy: string);
begin
  Assert.Contains(FSaid, pKind);
  Assert.Contains(FSaid, pWhy);
  Assert.DoesNotContain(FSaid, 'mechanical');
  Assert.IsFalse(TFile.Exists(Hub(SURFACE_UNIT)), FSaid);
end;

procedure TDLTV312cyclesHubSurfaceTest.Control_IsApplied;
begin
  if not CanBuild then
    Exit;
  Apply;
  CheckApplied;
end;

procedure TDLTV312cyclesHubSurfaceTest.NoUsesClause_IsApplied(const pAfterWord: string);
begin
  if not CanBuild then
    Exit;
  { the class keeps TComponent, so its units are named in full: nothing of the interface needs a clause but the types below }
  Change('interface'#13#10#13#10 + USES_CLAUSE, 'interface' + pAfterWord + #13#10#13#10);
  Change(CLASS_HEAD, 'class(THubBase)');
  Change('    Log: TStringList;', '    Log: THubLog;');
  Change('(AOwner: TComponent); override', '');
  Change('type'#13#10'  THubMain', 'type'#13#10 +
    '  THubLog = class'#13#10'    Text: string;'#13#10'    procedure Add(const pLine: string);'#13#10'    function Count: Integer;'#13#10'  end;'#13#10#13#10 +
    '  THubBase = class'#13#10'  public'#13#10'    function QueryInterface(const IID: TGUID; out Obj): HRESULT; stdcall;'#13#10 +
    '    function _AddRef: Integer; stdcall;'#13#10'    function _Release: Integer; stdcall;'#13#10'  end;'#13#10#13#10'  THubMain');
  Change(IMPL_USES, IMPL_USES.Replace(';', ', System.SysUtils;') + #13#10#13#10 +
    'procedure THubLog.Add(const pLine: string);'#13#10'begin'#13#10'  Text:= Text + pLine + sLineBreak;'#13#10'end;'#13#10#13#10 +
    'function THubLog.Count: Integer;'#13#10'begin'#13#10'  Result:= Length(Text);'#13#10'end;'#13#10#13#10 +
    'function THubBase.QueryInterface(const IID: TGUID; out Obj): HRESULT;'#13#10'begin'#13#10 +
    '  Result:= if GetInterface(IID, Obj) then S_OK else E_NOINTERFACE;'#13#10'end;'#13#10#13#10 +
    'function THubBase._AddRef: Integer;'#13#10'begin'#13#10'  Result:= -1;'#13#10'end;'#13#10#13#10 +
    'function THubBase._Release: Integer;'#13#10'begin'#13#10'  Result:= -1;'#13#10'end;');
  Change('(AOwner: TComponent)', '');
  Change('Create(AOwner)', 'Create');
  Change('Log:= TStringList.Create', 'Log:= THubLog.Create');
  Change('Create(nil)', 'Create');
  { a type of the hub itself keeps the edge, so no spoke reads the log }
  ChangeIn('HubSpokeA.pas', '  HubMainForm.Log.Add(''A counter='' + IntToStr(HubMainForm.Counter));'#13#10, '');
  ChangeIn('HubSpokeC.pas', 'hubMainForm.log.Add(''C '' + BoolToStr(HubMainForm.Ready, True))', 'hubMainForm.Note(''C '' + BoolToStr(HubMainForm.Ready, True), 0)');
  Apply;
  CheckApplied;
end;

procedure TDLTV312cyclesHubSurfaceTest.UsesClauseUnderACondition_IsRefused;
begin
  if not CanBuild then
    Exit;
  Change(USES_CLAUSE, '{$IFDEF MSWINDOWS}'#13#10 + USES_CLAUSE + '{$ENDIF}'#13#10);
  Apply;
  CheckRefused('manual-edit', '$IFDEF');
end;

procedure TDLTV312cyclesHubSurfaceTest.BaseCannotImplement_IsRefused(const pHead, pBase: string);
begin
  if not CanBuild then
    Exit;
  Change(CLASS_HEAD, pHead);
  Change('(AOwner: TComponent); override', '');
  Change('(AOwner: TComponent)', '');
  Change('Create(AOwner)', 'Create');
  Change('Create(nil)', 'Create');
  Apply;
  CheckRefused('hub-class-base', 'descends from ' + pBase);
end;

procedure TDLTV312cyclesHubSurfaceTest.InterfacedPersistent_IsApplied;
begin
  if not CanBuild then
    Exit;
  Change(CLASS_HEAD, 'class(TInterfacedPersistent)');
  Change('(AOwner: TComponent); override', '');
  Change('(AOwner: TComponent)', '');
  Change('Create(AOwner)', 'Create');
  Change('Create(nil)', 'Create');
  Apply;
  CheckApplied;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312cyclesHubSurfaceTest);

end.