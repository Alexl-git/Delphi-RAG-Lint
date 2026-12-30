unit DLT.V314renunit.Write;

/// <summary>2.13 RENUNIT314: `rename --kind unit --apply` with real builds, and its undo.</summary>
/// <remarks>Category v314renunit. The tests that build hold a TT4eDcc slot and pass (SKIP text) without rsvars.bat.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V314renunit.Lab;

type
  /// <summary>The written rename of a unit.</summary>
  [TestFixture]
  [Category('v314renunit')]
  TDLV314RenameUnitWriteTest = class
  strict private
    FLab: TRenUnitLab;
    procedure Apply(const pTo: string; const pMore: TArray<string> = nil);
    function Undo(const pName: string): string;
  public
    /// <summary>A project of its own, and an undo store of its own.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes both.</summary>
    [TearDown] procedure TearDown;
    /// <summary>All files change, the old ones are gone, the project was built before and after, and one undo gives every byte back.</summary>
    /// <param name="pTo">The new name.</param>
    /// <param name="pUndoBy">The file that the undo names.</param>
    [Test]
    [TestCase('another scope, undo by the new file', 'Store.Sales.Orders,src\Store.Sales.Orders.pas')]
    [TestCase('no scope, undo by the old file', 'Sales,src\Shop.Orders.pas')]
    [TestCase('only upper and lower case', 'SHOP.orders,Buyer.pas')]
    procedure ApplyAndUndo(const pTo, pUndoBy: string);
    /// <summary>A package with the unit in its contains clause.</summary>
    [Test] procedure Package;
    /// <summary>Two projects: both are changed and both are built.</summary>
    [Test] procedure TwoProjects;
    /// <summary>When the build after the change fails, every file is as before and there is nothing to undo.</summary>
    [Test] procedure FailedBuild_PutsEverythingBack;
    /// <summary>The undo is refused when a file with the old name exists again or a file was changed since; nothing is written.</summary>
    /// <param name="pOldFile">True: the old name exists; False: a file was changed.</param>
    [Test]
    [TestCase('the old name exists', 'True')]
    [TestCase('a changed file', 'False')]
    procedure UndoRefused(pOldFile: Boolean);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Engine,
  DLT.T4e.Dcc;

const
  STORE_VARIABLE = 'DRAGLINT_LAST_CHANGE_DIR';
  BREAK_VARIABLE = 'DRAGLINT_GATE_TEST_BREAK';
  SKIP_TEXT = 'SKIP the build half: no rsvars.bat';

procedure TDLV314RenameUnitWriteTest.Setup;
begin
  FLab:= TRenUnitLab.Create;
  SetEnvironmentVariable(STORE_VARIABLE, PChar(FLab.P('undo-store')));
end;

procedure TDLV314RenameUnitWriteTest.TearDown;
begin
  SetEnvironmentVariable(STORE_VARIABLE, nil);
  SetEnvironmentVariable(BREAK_VARIABLE, nil);
  FreeAndNil(FLab);
end;

procedure TDLV314RenameUnitWriteTest.Apply(const pTo: string; const pMore: TArray<string>);
begin
  if not TT4eDcc.Available then Assert.Pass(SKIP_TEXT);
  FLab.Index;
  var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local -- the reference IS the held compiler slot
  try
    FLab.Rename(pTo, ['--apply'] + pMore);
  finally
    Held:= nil;
  end;
end;

function TDLV314RenameUnitWriteTest.Undo(const pName: string): string;
begin
  var Ran:= TDLEngine.Run(['undo-change', '--in', FLab.P(pName)], FLab.Work);
  Result:= Ran.ExitCode.ToString + ' ' + Ran.Both;
end;

procedure TDLV314RenameUnitWriteTest.ApplyAndUndo(const pTo, pUndoBy: string);
begin
  var Before:= FLab.Snapshot;
  try
    Apply(pTo);
    Assert.AreEqual(0, FLab.LastExit, FLab.LastText);
    for var Extension in ['.pas', '.dfm', '.inc'] do
    begin
      var Names:= TDirectory.GetFiles(FLab.P('src'), '*' + Extension);
      Assert.AreEqual<Integer>(1, Length(Names), 'one file ' + Extension);
      Assert.AreEqual(pTo + Extension, ExtractFileName(Names[0]), False);
    end;
    Assert.StartsWith('unit ' + pTo + ';', FLab.Get('src\' + pTo + '.pas'), False);
    Assert.Contains(FLab.Get('Buyer.pas'), '{ the shop } ' + pTo + ';', False);
    Assert.Contains(FLab.Get('App.dproj'), 'src\' + pTo + '.pas"', False);
    Assert.Contains(FLab.Get('App.dpr'), pTo + ' in ''src\' + pTo + '.pas''', False);
    var Answer:= Undo(pUndoBy);
    Assert.StartsWith('0 ', Answer);
    Assert.AreEqual('', FLab.Differences(Before), Answer);
  finally
    Before.Free;
  end;
end;

procedure TDLV314RenameUnitWriteTest.Package;
begin
  FLab.Put('App.dpk', 'package App;^^{$R *.res}^{$IMPLICITBUILD OFF}^^requires^  rtl;^^contains^  Shop.Orders in ''src\Shop.Orders.pas'' {OrderData: TDataModule},^  Buyer in ''Buyer.pas'';^^end.^');
  FLab.Change('App.dproj', 'App.dpr', 'App.dpk');
  FLab.Change('App.dproj', '<AppType>Console', '<AppType>Package');
  TFile.Delete(FLab.P('App.dpr'));
  var Before:= FLab.Snapshot;
  try
    Apply(NEW_UNIT);
    Assert.AreEqual(0, FLab.LastExit, FLab.LastText);
    Assert.Contains(FLab.Get('App.dpk'), 'contains^  Store.Sales.Orders in ''src\Store.Sales.Orders.pas'' {OrderData');
    Assert.StartsWith('0 ', Undo('App.dpk'));
    Assert.AreEqual('', FLab.Differences(Before));
  finally
    Before.Free;
  end;
end;

procedure TDLV314RenameUnitWriteTest.TwoProjects;
begin
  FLab.Put('Tool.dpr', 'program Tool;^{$APPTYPE CONSOLE}^uses^  Shop.Orders in ''src\Shop.Orders.pas'';^{$R *.res}^begin^  Writeln(Total(1));^end.^');
  FLab.Put('Tool.dproj', FLab.Get('App.dproj').Replace('App.dpr', 'Tool.dpr'));
  Apply(NEW_UNIT, ['--also-project', FLab.P('Tool.dproj')]);
  Assert.AreEqual(0, FLab.LastExit, FLab.LastText);
  Assert.Contains(FLab.LastText, 'built 2 project(s)');
  Assert.Contains(FLab.Get('Tool.dpr'), 'Store.Sales.Orders in ''src\Store.Sales.Orders.pas''');
end;

procedure TDLV314RenameUnitWriteTest.FailedBuild_PutsEverythingBack;
begin
  var Before:= FLab.Snapshot;
  try
    SetEnvironmentVariable(BREAK_VARIABLE, '1');
    Apply(NEW_UNIT);
    Assert.AreEqual(1, FLab.LastExit, FLab.LastText);
    Assert.Contains(FLab.LastText, 'compile-error');
    Assert.AreEqual('', FLab.Differences(Before));
    Assert.IsFalse(Undo('Buyer.pas').StartsWith('0 '), 'nothing to undo');
  finally
    Before.Free;
  end;
end;

procedure TDLV314RenameUnitWriteTest.UndoRefused(pOldFile: Boolean);
begin
  Apply(NEW_UNIT);
  Assert.AreEqual(0, FLab.LastExit, FLab.LastText);
  if pOldFile then FLab.Put('src\Shop.Orders.dfm', 'mine^') else FLab.Change('Buyer.pas', '  Data:= nil;', '  Data:= nil; // later');
  var Before:= FLab.Snapshot;
  try
    var Answer:= Undo('src\Store.Sales.Orders.pas');
    Assert.IsFalse(Answer.StartsWith('0 '), Answer);
    Assert.AreEqual('', FLab.Differences(Before));
  finally
    Before.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV314RenameUnitWriteTest);

end.
