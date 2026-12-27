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
    procedure PutForm(const pField, pOrder: string; pBinary: Boolean);
    function LintForm: TDLFindings;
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
    /// <summary>A finding in a form file is reviewed on the field of its control, in text and in binary form: silent, stale when the
    /// field changes, unused when the finding is gone; the finding beside it stays.</summary>
    [Test]
    [TestCase('text form', 'False')]
    [TestCase('binary form', 'True')]
    procedure FormMarker_OnTheField(const pBinary: Boolean);
    /// <summary>A control without a field is reviewed with the control around it, the form on the line of its class.</summary>
    [Test] procedure FormMarker_Places;
    /// <summary>`rules disable --scope line` of a form writes into the unit and never into the form, and `rules enable` takes the
    /// marker out there; without a unit it refuses with 2.</summary>
    [Test] procedure FormMarker_DisableWritesTheUnit;
    /// <summary>`format` refuses every file that is not Pascal source with 2, in all three modes, and leaves it as it is.</summary>
    /// <param name="pName">The file.</param>
    [Test]
    [TestCase('form', 'Fm.dfm')]
    [TestCase('form in capitals', 'FM.DFM')]
    [TestCase('FireMonkey form', 'Fm.Fmx')]
    [TestCase('Kylix form', 'Fm.xfm')]
    [TestCase('project file', 'P.dproj')]
    [TestCase('text', 'readme.txt')]
    [TestCase('no extension', 'readme')]
    procedure Format_OnlyPascal(const pName: string);
    /// <summary>`format` still takes Pascal source.</summary>
    /// <param name="pName">The file.</param>
    [Test]
    [TestCase('unit', 'U.pas')]
    [TestCase('capitals', 'U.PAS')]
    [TestCase('program', 'P.dpr')]
    [TestCase('package', 'P.dpk')]
    [TestCase('include', 'P.inc')]
    procedure Format_TakesPascal(const pName: string);
    /// <summary>`allow` of a form writes into the unit and never into the form; without a unit it refuses with 2.</summary>
    [Test] procedure FormMarker_AllowWritesTheUnit;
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
  DRagLint.Lint.FormMarker,
  DRagLint.Lint.RefTypeRules,
  DRagLint.Lint.ReviewMarker,
  DRagLint.Refactor.ExtractInterface.Units,
  DRagLint.Storage.SQLite,
  DRagLint.V167.RCG4.Support,
  DragLint.Plugin.FontReport,
  DLT.Engine,
  DLT.WorkDir;

// positive-control: unit-not-in-dpr, gettickcount-wraparound, write-only-local, default-encoding-io, dfm-duplicate-tab-order
const
  AREA = 'v300r4';
  RULE_MEMBER   = 'unit-not-in-dpr';
  RULE_TICK     = 'gettickcount-wraparound';
  RULE_WRITE    = 'write-only-local';
  RULE_ENCODING = 'default-encoding-io';
  RULE_ORDER    = 'dfm-duplicate-tab-order';
  RULE_STALE    = 'review-marker-stale';
  RULE_UNUSED   = 'review-marker-unused';
  EDIT2_LINE = 9;
  FORM_UNIT = 'unit Fm;~interface~uses~  Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;~type~  TFm = class(TForm)~    Panel1: TPanel;~    Edit1: TEdit;~    %s~' +
    '    Edit3, Edit4: TEdit;~  end;~implementation~{$R *.dfm}~end.~';
  FORM_TEXT = 'object Fm: TFm~  Caption = ''Fm''~  object Panel1: TPanel~    object Edit1: TEdit~      Top = 8~      TabOrder = 0~    end~' +
    '    object Edit2: TEdit~      Top = 40~      TabOrder = %s~    end~  end~  object Edit3: TEdit~    TabOrder = 1~  end~  object Edit4: TEdit~    TabOrder = 1~  end~end~';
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
    var Held: IInterface:= LockForUpdate(pHeld);  // dl:ok write-only-local@3afc -- the reference is the lock: it is held until the variable is cleared
    var Other: TThread:= TThread.CreateAnonymousThread(
      procedure  // dl:ok exception-escapes-thread@0487 -- a thread that failed leaves the event unset, and the test asserts it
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
  if not ExtractFileName(Short).Contains('~') then Assert.Pass('SKIP: the volume keeps no 8.3 names');
  CheckOneLock(Short);
end;

procedure TDLV300R4Test.Lock_UncPath;
begin
  Put('settings of one.json', '{}');
  var Unc: string:= '\\localhost\' + FWork[1] + '$' + Copy(FWork, 3, MaxInt) + '\settings of one.json';
  if not TFile.Exists(Unc) then Assert.Pass('SKIP: no administrative share here');
  CheckOneLock(Unc);
end;

procedure TDLV300R4Test.Lock_OtherFileIsFree;
begin
  Assert.IsTrue(AnotherGetsIt(PathOf('one.json'), PathOf('two.json')));
end;

procedure TDLV300R4Test.PutForm(const pField, pOrder: string; pBinary: Boolean);
begin
  Put('app\Fm.pas', Format(FORM_UNIT, [pField]));
  Put('app\Fm.dfm', Format(FORM_TEXT, [pOrder]));
  if not pBinary then Exit;
  var Source: TBytesStream:= TBytesStream.Create(TFile.ReadAllBytes(PathOf('app\Fm.dfm')));
  try
    var Target: TMemoryStream:= TMemoryStream.Create;
    try
      ObjectTextToResource(Source, Target);
      Target.SaveToFile(PathOf('app\Fm.dfm'));
    finally
      Target.Free;
    end;
  finally
    Source.Free;
  end;
end;

function TDLV300R4Test.LintForm: TDLFindings;
begin
  IndexAs('f.sqlite', [PathOf('app')]);
  Result:= TDLJson.Findings(TDLEngine.Run(['lint-all', '--db', PathOf('f.sqlite'), '--enable', RULE_ORDER, '--rule',
    RULE_ORDER + ',' + RULE_STALE + ',' + RULE_UNUSED, '--json'], FWork).StdOut);
end;

procedure TDLV300R4Test.FormMarker_OnTheField(const pBinary: Boolean);

  procedure CheckCounts(const pField, pOrder: string; pOrders, pStale, pUnused: Integer);
  begin
    PutForm(pField, pOrder, pBinary);
    var Found: TDLFindings:= LintForm;
    Assert.AreEqual(pOrders, Found.CountOf(RULE_ORDER), pField + ' ' + Found.Summary);
    Assert.AreEqual(pStale, Found.CountOf(RULE_STALE), pField + ' ' + Found.Summary);
    Assert.AreEqual(pUnused, Found.CountOf(RULE_UNUSED), pField + ' ' + Found.Summary);
  end;

begin
  CheckCounts('Edit2: TEdit;', '0', 2, 0, 0);
  var Lines: TArray<string>:= TFile.ReadAllLines(PathOf('app\Fm.pas'));
  var Marker: string:= ' // dl:ok ' + RULE_ORDER + '@' + TReviewMarkers.HashWindow(Lines, EDIT2_LINE - 1) + ' -- two pages';
  CheckCounts('Edit2: TEdit;' + Marker, '0', 1, 0, 0);
  CheckCounts('Edit2: TMemo;' + Marker, '0', 2, 1, 0);
  CheckCounts('Edit2: TEdit;' + Marker, '1', 1, 0, 1);
end;

procedure TDLV300R4Test.FormMarker_Places;
begin
  Put('F.pas', 'unit F;~interface~type~  TF = class;~  TF = class(TForm)~    { Lost: TEdit; }~    A,~    B: TPanel;~    C, D: TEdit;~  end;~implementation~end.~');
  Put('F.dfm', 'object F: TF~  Tag = 1~  object A: TPanel~    object TLabel~      Tag = 2~    end~    Tag = 3~  end~  object D: TEdit~    Items = <~      item~' +
    '        Tag = 4~      end>~  end~  object Lost: TEdit~  end~end~');
  var Sites: TFormMarkerSites:= TFormMarkerSites.Create;
  try
    var AUnit: string;
    var Places: string:= '';
    for var I: Integer:= 1 to 18 do
    begin
      var Line: Integer;
      Sites.Find(PathOf('F.dfm'), I, AUnit, Line);
      Places:= Places + Line.ToString + ' ';
    end;
    Assert.AreEqual('5 5 5 5 5 5 5 5 9 9 9 9 9 9 5 5 5 0 ', Places);
  finally
    Sites.Free;
  end;
end;

procedure TDLV300R4Test.FormMarker_AllowWritesTheUnit;
begin
  PutForm('Edit2: TEdit;', '0', False);
  var Form: string:= TFile.ReadAllText(PathOf('app\Fm.dfm'));
  var Args: TArray<string>:= ['allow', PathOf('app\Fm.dfm'), '--fix-line', '10', '--fix-rule', RULE_ORDER, '--reason', 'two pages', '--apply'];
  var Run: TDLRunResult:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.StdOut);
  Assert.AreEqual(Form, TFile.ReadAllText(PathOf('app\Fm.dfm')), 'the form is not touched');
  Assert.Contains(TFile.ReadAllLines(PathOf('app\Fm.pas'))[EDIT2_LINE - 1], 'dl:ok ' + RULE_ORDER);
  Assert.AreEqual(1, LintForm.CountOf(RULE_ORDER));
  TFile.Delete(PathOf('app\Fm.pas'));
  Assert.AreEqual(2, TDLEngine.Run(Args, FWork).ExitCode, 'no unit: refused');
  Assert.AreEqual(Form, TFile.ReadAllText(PathOf('app\Fm.dfm')), 'the form is not touched');
end;

procedure TDLV300R4Test.FormMarker_DisableWritesTheUnit;
begin
  PutForm('Edit2: TEdit;', '0', False);
  var FormFile: string:= PathOf('app\Fm.dfm');
  var UnitFile: string:= PathOf('app\Fm.pas');
  var Form: string:= TFile.ReadAllText(FormFile);
  var Source: string:= TFile.ReadAllText(UnitFile);
  var Disable: TArray<string>:= ['rules', 'disable', '--rule', RULE_ORDER, '--scope', 'line', '--in', FormFile, '--line', '10', '--reason', 'two pages'];
  var Enable: TArray<string>:= ['rules', 'enable', '--rule', RULE_ORDER, '--scope', 'line', '--in', FormFile, '--line', '10'];
  var Run: TDLRunResult:= TDLEngine.Run(Disable, FWork);
  Assert.AreEqual(Form, TFile.ReadAllText(FormFile), 'the form is not touched');
  Assert.AreEqual(0, Run.ExitCode, Run.StdOut);
  Assert.Contains(TFile.ReadAllLines(UnitFile)[EDIT2_LINE - 1], 'dl:ok ' + RULE_ORDER);
  Assert.AreEqual(1, LintForm.CountOf(RULE_ORDER));
  Run:= TDLEngine.Run(Enable, FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.StdOut);
  Assert.AreEqual(Source, TFile.ReadAllText(UnitFile), 'enable takes it out of the unit');
  TFile.Delete(UnitFile);
  Assert.AreEqual(2, TDLEngine.Run(Disable, FWork).ExitCode, 'no unit: refused');
  Assert.AreEqual(Form, TFile.ReadAllText(FormFile), 'the form is not touched');
end;

procedure TDLV300R4Test.Format_OnlyPascal(const pName: string);
begin
  Put(pName, 'object Fm1: TFm1~  Left = 0~end~');
  Put('yadf.bat', '@echo off~echo.>> %1~exit /b 0~');
  var Before: string:= TFile.ReadAllText(PathOf(pName));
  for var Mode: string in ['', '--dry-run', '--diff'] do
  begin
    var Args: TArray<string>:= ['format', PathOf(pName), '--yadf-path', PathOf('yadf.bat')];
    if Mode <> '' then Args:= Args + [Mode];
    var Run: TDLRunResult:= TDLEngine.Run(Args, FWork);
    Assert.AreEqual(Before, TFile.ReadAllText(PathOf(pName)), 'the file is not touched');
    Assert.AreEqual(2, Run.ExitCode, Run.StdOut);
    Assert.Contains(Run.StdOut, 'no Pascal source');
  end;
end;

procedure TDLV300R4Test.Format_TakesPascal(const pName: string);
begin
  Put(pName, 'unit U;~interface~implementation~end.~');
  Put('yadf.bat', '@echo off~echo.>> %1~exit /b 0~');
  var Run: TDLRunResult:= TDLEngine.Run(['format', PathOf(pName), '--yadf-path', PathOf('yadf.bat')], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.StdOut);
  Assert.Contains(Run.StdOut, 'Formatted: ' + PathOf(pName));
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
    Assert.IsTrue(Walker.Descends('TMine', 'TControl', ['libmid', 'libtool']) = tdNo, 'the first form: a tool');
    Assert.IsTrue(Walker.Descends('TMine', 'TControl', ['libmid', 'libedit']) = tdYes, 'the second form: a control');
    Assert.IsTrue(Walker.Descends('TMine', 'TControl', ['libtool', 'libmid']) = tdNo, 'a tool again');
  finally
    Walker.Free;
  end;
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV300R4Test);

end.
