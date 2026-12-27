unit DLT.V300r4.Leftovers;

/// <summary>2.10 R4: units of required packages, form headers with blanks, mixed tick count types, line ends and comments that a fix
/// leaves, the receiver of LoadFromFile, one lock per file, and the class walk of the form rules.</summary>
/// <remarks>Category v300r4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>Each test writes its files into a folder of its own.</summary>
  [TestFixture]
  [Category('v300r4')]
  TDLV300R4Test = class
  strict private
    FWork: string;
    procedure Put(const pName, pText: string);
    procedure PutPackages(const pProject: string);
    function PathOf(const pName: string): string;
    function LintFile(const pName, pRule: string): TDLFindings;
    procedure IndexAs(const pDb: string; const pWhat: TArray<string>);
    procedure CheckOneLock(const pOther: string);
  public
    /// <summary>Makes the folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A unit of a required package is not to be listed; a loose unit is, with and without a .dproj.</summary>
    [Test]
    [TestCase('a .dpk alone', 'PkA.dpk')]
    [TestCase('with a .dproj', 'PkA.dproj')]
    procedure Package_RequiredUnitIsNoMember(const pProject: string);
    /// <summary>reconcile-project names the loose unit alone, not a unit of `contains` and not one of a required package.</summary>
    [Test]
    [TestCase('a .dpk alone', 'PkA.dpk')]
    [TestCase('with a .dproj', 'PkA.dproj')]
    procedure Reconcile_NamesTheLooseUnitOnly(const pProject: string);
    /// <summary>The report page finds the component whose header has blanks before the colon.</summary>
    [Test]
    [TestCase('as Delphi writes it', 'object X: TField,X')]
    [TestCase('blanks before the colon', 'object X   : TField,X')]
    [TestCase('no blank after it', 'object X:TField,X')]
    [TestCase('a component without a name', 'object TField,')]
    procedure FontPage_FindsTheComponent(const pHeader, pName: string);
    /// <summary>A Cardinal minus an Integer that holds a reading: reported where all 64 bits count.</summary>
    [Test]
    [TestCase('compared', 'if GetTickCount - S > 500 then Exit;,1')]
    [TestCase('in parentheses', 'if (GetTickCount - S) > 500 then Exit;,1')]
    [TestCase('kept in an Int64', 'E := GetTickCount - S;,1')]
    [TestCase('both signed', 'if Integer(GetTickCount) - S > 500 then Exit;,0')]
    [TestCase('both unsigned', 'if GetTickCount - Cardinal(S) > 500 then Exit;,0')]
    [TestCase('cut to 32 bits by a cast', 'if Integer(GetTickCount - S) > 500 then Exit;,0')]
    [TestCase('cut to 32 bits by the variable', 'I := GetTickCount - S;,0')]
    [TestCase('a variable that holds no reading', 'if GetTickCount - I > 500 then Exit;,0')]
    procedure TickCount_MixedDifference(const pStatement: string; pCount: Integer);
    /// <summary>The fix of write-only-local takes the comment that speaks of the deleted store alone, and keeps another.</summary>
    [Test] procedure WriteOnlyLocal_FixTakesTheComment;
    /// <summary>extract-interface --own-unit changes the lines it has to; every other line keeps its line end.</summary>
    [Test]
    [TestCase('one kind of line end', 'False')]
    [TestCase('both kinds', 'True')]
    procedure OwnUnit_KeepsMixedLineEnds(const pMixed: Boolean);
    /// <summary>LoadFromFile of a class that is no string list, however the text names the class.</summary>
    [Test]
    [TestCase('a string list', 'L.LoadFromFile(P);,1')]
    [TestCase('a string list, inline', 'var M := TStringList.Create; M.LoadFromFile(P);,1')]
    [TestCase('a string list made in place', 'TStringList.Create.LoadFromFile(P);,1')]
    [TestCase('a cast to TStrings', '(O as TStrings).SaveToFile(P);,1')]
    [TestCase('a stream, inline', 'var S := TMemoryStream.Create; S.LoadFromFile(P);,0')]
    [TestCase('a stream, inline with its type', 'var S: TMemoryStream := TMemoryStream.Create; S.LoadFromFile(P);,0')]
    [TestCase('two types and no string list', 'begin var S := TPicture.Create; S.LoadFromFile(P); end; begin var S := TIcon.Create; S.SaveToFile(P); end;,0')]
    [TestCase('two types and one is a string list', 'begin var S := TStringList.Create; S.LoadFromFile(P); end; begin var S := TIcon.Create; end;,1')]
    [TestCase('a stream made in place', 'TMemoryStream.Create.LoadFromFile(P);,0')]
    [TestCase('a cast to a stream', '(O as TMemoryStream).SaveToFile(P);,0')]
    [TestCase('a method of an own class', 'Self.Make.ReadAllText(P);,0')]
    procedure Encoding_TheClassDecides(const pStatement: string; pCount: Integer);
    /// <summary>The field was a string list when the index was made and is a stream now: the text wins.</summary>
    [Test] procedure Encoding_TextWinsOverAnOldIndex;
    /// <summary>A SUBST drive and the folder behind it: one lock.</summary>
    [Test] procedure Lock_SubstDrive;
    /// <summary>An 8.3 name: one lock. Passes without a check on a volume without such names.</summary>
    [Test] procedure Lock_ShortName;
    /// <summary>The administrative share of the drive: one lock. Passes without a check where it cannot be opened.</summary>
    [Test] procedure Lock_UncPath;
    /// <summary>Another file of the folder has its own lock.</summary>
    [Test] procedure Lock_OtherFileIsFree;
    /// <summary>A class of the library whose parent is known by name only: the uses clause of each form decides, not the form that was
    /// asked first.</summary>
    [Test] procedure ClassWalk_EachFormByItsUses;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.SyncObjs,
  DRagLint.Core.JsonFile,
  DRagLint.Lint.RefTypeRules,
  DRagLint.Refactor.ExtractInterface.Units,
  DRagLint.Storage.SQLite,
  DRagLint.V167.RCG4.Support,
  DragLint.Plugin.FontReport,
  DLT.Engine,
  DLT.WorkDir;

// positive-control: unit-not-in-dpr, gettickcount-wraparound, write-only-local, default-encoding-io
const
  AREA = 'v300r4';
  RULE_MEMBER   = 'unit-not-in-dpr';
  RULE_TICK     = 'gettickcount-wraparound';
  RULE_WRITE    = 'write-only-local';
  RULE_ENCODING = 'default-encoding-io';
  BUSY_MS = 400;
  PACKAGE_PROJECT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">~<PropertyGroup><MainSource>PkA.dpk</MainSource>' +
    '</PropertyGroup>~<ItemGroup><DCCReference Include="PkB.dcp"/><DCCReference Include="MainA.pas"/></ItemGroup>~</Project>~';
  TICK_UNIT = 'unit Tk;~{$Q-}~interface~implementation~uses Windows;~procedure A;~var S, I: Integer; E: Int64;~begin~  I := 7;~' +
    '  S := GetTickCount;~  %s~  if E > I then Exit;~end;~end.~';
  WRITE_UNIT = 'unit Wo;~interface~procedure A(var P: Integer);~implementation~procedure A(var P: Integer);~var~  Z: Integer;~begin~' +
    '  P := 1;~~  // remember the start value~  Z := 5;~~  // both of these matter~  Z := 6;~  P := P + 2;~end;~end.~';
  ENCODING_UNIT = 'unit De;~interface~uses Classes;~type~  THelper = class~    function ReadAllText(const P: string): string;~  end;~' +
    '  TBox = class~    FData: %s;~    function Make: THelper;~    procedure Go(const P: string; O: TObject);~  end;~implementation~' +
    'function THelper.ReadAllText(const P: string): string;~begin~  Result := P;~end;~function TBox.Make: THelper;~begin~  Result := nil;~end;~' +
    'procedure TBox.Go(const P: string; O: TObject);~var~  L: TStringList;~begin~  L := nil;~  %s~end;~end.~';
  OWN_UNIT = 'unit Shapes;~interface~uses~  Classes;~type~  TShape = class~  public~    function Area: Integer;~  end;~implementation~' +
    'function TShape.Area: Integer;~begin~  Result := 1;~end;~end.~';

procedure TDLV300R4Test.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLV300R4Test.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLV300R4Test.PathOf(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLV300R4Test.Put(const pName, pText: string);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(PathOf(pName)));
  TFile.WriteAllText(PathOf(pName), pText.Replace('~', #13#10), TEncoding.ASCII);
end;

function TDLV300R4Test.LintFile(const pName, pRule: string): TDLFindings;
begin
  Result:= TDLJson.Findings(TDLEngine.Run(['lint', PathOf(pName), '--rule', pRule, '--json'], FWork).StdOut);
end;

procedure TDLV300R4Test.IndexAs(const pDb: string; const pWhat: TArray<string>);
begin
  var Args: TArray<string>:= ['index'];
  Args:= Args + pWhat;
  Args:= Args + ['--db', PathOf(pDb)];
  var Run: TDLRunResult:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.StdOut);
end;

procedure TDLV300R4Test.PutPackages(const pProject: string);
begin
  Put('PkA.dpk', 'package PkA;~requires~  rtl, PkB;~contains~  MainA in ''MainA.pas'';~end.~');
  Put('PkB.dpk', 'package PkB;~requires~  rtl;~contains~  SharedB in ''SharedB.pas'';~end.~');
  Put('MainA.pas', 'unit MainA;~interface~uses SharedB, LooseA;~implementation~end.~');
  Put('SharedB.pas', 'unit SharedB;~interface~implementation~end.~');
  Put('LooseA.pas', 'unit LooseA;~interface~implementation~end.~');
  if pProject.EndsWith('.dproj') then Put(pProject, PACKAGE_PROJECT);
end;

procedure TDLV300R4Test.Package_RequiredUnitIsNoMember(const pProject: string);
begin
  PutPackages(pProject);
  var Found: TDLFindings:= TDLJson.Findings(TDLEngine.Run(['lint', '--project', PathOf(pProject), '--rule', RULE_MEMBER, '--json'], FWork).StdOut);
  Assert.AreEqual(1, Found.CountOf(RULE_MEMBER), Found.Summary);
  Assert.Contains(Found.Items[0].Message, '"LooseA"');
end;

procedure TDLV300R4Test.Reconcile_NamesTheLooseUnitOnly(const pProject: string);
begin
  PutPackages(pProject);
  var Answer: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(['reconcile-project', PathOf(pProject), '--json'], FWork).StdOut);
  try
    Assert.IsNotNull(Answer);
    var Missing: TJSONArray:= Answer.GetValue<TJSONArray>('missing');
    Assert.AreEqual(1, Missing.Count, Missing.ToJSON);
    Assert.AreEqual('LooseA', Missing[0].GetValue<string>('unit'));
  finally
    Answer.Free;
  end;
end;

procedure TDLV300R4Test.FontPage_FindsTheComponent(const pHeader, pName: string);
begin
  Put('F.dfm', 'object Frm: TFrm~  ' + pHeader + '~    Tag = 1~  end~end~');
  var Lines: TArray<string>:= TFile.ReadAllLines(PathOf('F.dfm'));
  Assert.AreEqual(pName, ComponentAtLine(Lines, 3));
end;

procedure TDLV300R4Test.TickCount_MixedDifference(const pStatement: string; pCount: Integer);
begin
  Put('Tk.pas', Format(TICK_UNIT, [pStatement]));
  var Found: TDLFindings:= LintFile('Tk.pas', RULE_TICK);
  Assert.AreEqual(pCount, Found.CountOf(RULE_TICK), Found.Summary);
end;

procedure TDLV300R4Test.WriteOnlyLocal_FixTakesTheComment;
begin
  Put('Wo.pas', WRITE_UNIT);
  IndexAs('w.sqlite', [PathOf('Wo.pas')]);
  var Run: TDLRunResult:= TDLEngine.Run(['lint', '--in', PathOf('Wo.pas'), '--db', PathOf('w.sqlite'), '--rule', RULE_WRITE, '--fix', '--fix-rule', RULE_WRITE,
    '--apply', '--no-backup', '--no-compile-gate'], FWork);
  var Text: string:= TFile.ReadAllText(PathOf('Wo.pas'));
  Assert.DoesNotContain(Text, 'Z :=', Run.StdOut);
  Assert.DoesNotContain(Text, 'remember the start value');
  Assert.Contains(Text, 'both of these matter');
end;

procedure TDLV300R4Test.OwnUnit_KeepsMixedLineEnds(const pMixed: Boolean);
const
  TYPE_LINE = 7;
begin
  var Text: string:= OWN_UNIT.Replace('~', #13#10);
  if pMixed then Text:= Text.Replace('unit Shapes;'#13#10, 'unit Shapes;'#10).Replace('  Result := 1;'#13#10'end;'#13#10, '  Result := 1;'#10'end;'#10);
  var Changed: string;
  Assert.IsTrue(AddToSectionUses(Text, #13#10, TYPE_LINE, 'ShapeIntf', Changed));
  Assert.AreEqual(Text.Replace('  Classes;', '  ShapeIntf,'#13#10'  Classes;'), Changed);
  var Change: TLineChange:= ChangeOf(Text, Changed, #13#10);
  Assert.AreEqual(4, Change.Line, 'the line of the change');
end;
procedure TDLV300R4Test.Encoding_TheClassDecides(const pStatement: string; pCount: Integer);
begin
  Put('De.pas', Format(ENCODING_UNIT, ['TObject', pStatement]));
  var Found: TDLFindings:= LintFile('De.pas', RULE_ENCODING);
  Assert.AreEqual(pCount, Found.CountOf(RULE_ENCODING), Found.Summary);
end;

procedure TDLV300R4Test.Encoding_TextWinsOverAnOldIndex;
const
  CALL = 'FData.LoadFromFile(P);';

  function CountNow: Integer;
  begin
    Result:= TDLJson.Findings(TDLEngine.Run(['lint', PathOf('De.pas'), '--db', PathOf('d.sqlite'), '--no-reindex', '--rule', RULE_ENCODING, '--json'],
      FWork).StdOut).CountOf(RULE_ENCODING);
  end;

begin
  { the library part: without the ancestors of TStringList the index proves nothing }
  Put('Classes.pas', 'unit Classes;~interface~type~  TStrings = class~  end;~  TStringList = class(TStrings)~  end;~  TMemoryStream = class~  end;~' +
    'implementation~end.~');
  Put('De.pas', Format(ENCODING_UNIT, ['TStringList', CALL]));
  IndexAs('d.sqlite', [FWork]);
  Assert.AreEqual(1, CountNow, 'the control: a string list');
  Put('De.pas', Format(ENCODING_UNIT, ['TMemoryStream', CALL]));
  Assert.AreEqual(0, CountNow, 'the field is a stream now');
end;

{ True when another thread gets the lock of pPath within BUSY_MS while this one holds the lock of pHeld. }
function AnotherGetsIt(const pHeld, pPath: string): Boolean;
begin
  var Got: TEvent:= TEvent.Create(nil, True, False, '');
  try
    var Held: IInterface:= LockForUpdate(pHeld);
    var Other: TThread:= TThread.CreateAnonymousThread(
      procedure
      begin
        LockForUpdate(pPath);
        Got.SetEvent;
      end);
    Other.FreeOnTerminate:= False;
    try
      Other.Start;
      Result:= Got.WaitFor(BUSY_MS) = wrSignaled;
      Held:= nil;
      Other.WaitFor;
      Assert.IsTrue(Got.WaitFor(0) = wrSignaled, 'the other one gets it in the end');
    finally
      Other.Free;
    end;
  finally
    Got.Free;
  end;
end;

procedure TDLV300R4Test.CheckOneLock(const pOther: string);
begin
  Assert.IsFalse(AnotherGetsIt(PathOf('settings of one.json'), pOther), pOther);
  Assert.IsFalse(AnotherGetsIt(pOther, PathOf('settings of one.json')), pOther);
end;

procedure TDLV300R4Test.Lock_SubstDrive;
begin
  Put('settings of one.json', '{}');
  var Drive: string:= '';
  for var Letter: Char:= 'Z' downto 'H' do
    if GetDriveType(PChar(Letter + ':\')) = DRIVE_NO_ROOT_DIR then
    begin
      Drive:= Letter + ':';
      Break;
    end;
  Assert.IsTrue(DefineDosDevice(0, PChar(Drive), PChar(FWork)), 'a free drive letter');
  try
    CheckOneLock(Drive + '\Settings Of One.json');
  finally
    DefineDosDevice(DDD_REMOVE_DEFINITION, PChar(Drive), nil);
  end;
end;

procedure TDLV300R4Test.Lock_ShortName;
begin
  Put('settings of one.json', '{}');
  var Short: string:= ExtractShortPathName(PathOf('settings of one.json'));
  if not ExtractFileName(Short).Contains('~') then Assert.Pass('the volume keeps no 8.3 names');
  CheckOneLock(Short);
end;

procedure TDLV300R4Test.Lock_UncPath;
begin
  Put('settings of one.json', '{}');
  var Unc: string:= '\\localhost\' + FWork[1] + '$' + Copy(FWork, 3, MaxInt) + '\settings of one.json';
  if not TFile.Exists(Unc) then Assert.Pass('no administrative share here');
  CheckOneLock(Unc);
end;

procedure TDLV300R4Test.Lock_OtherFileIsFree;
begin
  Assert.IsTrue(AnotherGetsIt(PathOf('one.json'), PathOf('two.json')));
end;

procedure TDLV300R4Test.ClassWalk_EachFormByItsUses;
const
  LIB_BASE = 'unit LibBase;~interface~type~  TComponent = class~  end;~  TControl = class(TComponent)~  end;~implementation~end.~';
  ONE_CLASS = 'unit %s;~interface~uses %s;~type~  %s = class(%s)~  end;~implementation~end.~';
begin
  Put('lib\LibBase.pas', LIB_BASE);
  Put('lib\LibEdit.pas', Format(ONE_CLASS, ['LibEdit', 'LibBase', 'TPart', 'TControl']));
  Put('lib\LibTool.pas', Format(ONE_CLASS, ['LibTool', 'LibBase', 'TPart', 'TComponent']));
  Put('lib\LibMid.pas', Format(ONE_CLASS, ['LibMid', 'Elsewhere', 'TMine', 'TPart']));
  Put('app\App.pas', 'unit App;~interface~implementation~end.~');
  IndexAs('lib.sqlite', [PathOf('lib')]);
  IndexAs('app.sqlite', [PathOf('app')]);
  var Walker: TFormClassWalker:= TFormClassWalker.Create(TSQLiteSymbolStore.Create(PathOf('app.sqlite'), True), TSQLiteSymbolStore.Create(PathOf('lib.sqlite'), True));
  try
    Assert.IsTrue(Walker.Descends('TMine', 'TControl', ['LibMid', 'LibTool']) = tdNo, 'the first form: a tool');
    Assert.IsTrue(Walker.Descends('TMine', 'TControl', ['LibMid', 'LibEdit']) = tdYes, 'the second form: a control');
    Assert.IsTrue(Walker.Descends('TMine', 'TControl', ['LibTool', 'LibMid']) = tdNo, 'a tool again');
  finally
    Walker.Free;
  end;
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV300R4Test);

end.
