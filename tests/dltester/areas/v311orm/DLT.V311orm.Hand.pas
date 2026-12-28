unit DLT.V311orm.Hand;

/// <summary>2.11 lane ORM311: update-orm loses no line written by hand. Random edits with fixed seeds, in and beside the regions.</summary>
/// <remarks>Category v311orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>Random hand edits, then every table gets two columns.</summary>
  [TestFixture]
  [Category('v311orm')]
  TDLV311OrmHand = class
  strict private
    FRig: TOrmRig;
    FSetupError: string;
    procedure Edit(const pDir: string; pInside: Boolean);
    procedure Update(const pDir: string; const pExtra: TArray<string>; pExitCode: Integer = 0);
  public
    /// <summary>The units of names.sql, and those of the same tables with two more columns each.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Hand lines beside the regions: each is still there, once and in its order, everything else beside the regions is unchanged,
    /// and the regions equal those of new units.</summary>
    /// <param name="pSeed">Seed of the random numbers.</param>
    [Test]
    [TestCase('1', '1')]
    [TestCase('2', '2')]
    [TestCase('3', '3')]
    [TestCase('4', '4')]
    [TestCase('5', '5')]
    [TestCase('6', '6')]
    [TestCase('7', '7')]
    [TestCase('8', '8')]
    procedure LinesBesideRegions(pSeed: Integer);
    /// <summary>The same with hand lines in regions too: such a region stays as it is, byte for byte.</summary>
    /// <param name="pSeed">Seed of the random numbers.</param>
    [Test]
    [TestCase('11', '11')]
    [TestCase('12', '12')]
    [TestCase('13', '13')]
    [TestCase('14', '14')]
    [TestCase('15', '15')]
    [TestCase('16', '16')]
    [TestCase('17', '17')]
    [TestCase('18', '18')]
    procedure LinesInRegions(pSeed: Integer);
    /// <summary>Control: with --overwrite-edited all a line in a region is lost, and the comparison of the two tests above says so.</summary>
    [Test] procedure OverwriteIsSeen;
    /// <summary>A second run on updated units changes no file.</summary>
    [Test] procedure SecondRunChangesNothing;
    /// <summary>--begin-end on, off and on again: hand lines stay, and the regions are those of new units of the same setting.</summary>
    [Test] procedure BeginEndAndBack;
    /// <summary>Units 2.10 wrote become the units a new project gets; a hand line in them stays.</summary>
    [Test] procedure UnitsOf210;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.RegularExpressions, DLT.Process;

const
  OLD_REPO = 'old.dlrepo';
  NEW_REPO = 'new.dlrepo';
  START_DIR = 'start';
  FRESH_DIR = 'fresh';
  MARK = 'hand ';
  { update-orm kept a region that was edited }
  EXIT_KEPT = 5;
  { every table unit; the base units have no regions }
  PAT_TABLE_UNIT = '(?i)\\[iu](?!Mic|LoggingServiceP)[^\\]+\.pas$';
  PAT_REGION = '(?s)\{\$REGION ''DB-RAD ([^ '']+)[^'']*''\}(.*?)\{\$ENDREGION ''DB-RAD \1''\}';
  PAT_HAND = '//[ ]hand [^\r\n]*|\{ hand [^}]*\}|\(\* hand [^\r\n]*\*\)';
  PAT_USES = '(?ims)^\s*uses\b[^;]*;';

procedure TDLV311OrmHand.SetupFixture;
begin
  try
    FRig:= TOrmRig.Create('v311hand');
    var Script: string:= FRig.Fx.Text('names.sql');
    FRig.Fx.Put('more.sql', TRegEx.Replace(Script, '(CREATE TABLE (?:"[^"]+"|\w+) \()', '$1'#13#10'  ADDED_NUMBER NUMERIC(9, 3),'#13#10'  ADDED_TEXT VARCHAR(10),'));
    FRig.NewRepository(OLD_REPO, 'names.sql');
    FRig.NewRepository(NEW_REPO, 'more.sql');
    FRig.Generate(OLD_REPO, START_DIR);
    FRig.Generate(NEW_REPO, FRESH_DIR);
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-27 v311 ORM311: kept in FSetupError, every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV311OrmHand.TearDownFixture;
begin
  FreeAndNil(FRig);
end;

{ the files of the tables in a folder }
function TableUnits(const pDir: string): TArray<string>;
begin
  Result:= nil;
  var TableUnit: TRegEx:= TRegEx.Create(PAT_TABLE_UNIT);
  for var FileName: string in TDirectory.GetFiles(pDir) do
    if TableUnit.IsMatch(FileName) then
      Result:= Result + [FileName];
  Assert.IsTrue(Length(Result) > 0, 'no unit in ' + pDir);
end;

{ the hand line of a number, in every form a comment has }
function HandLine(pNumber: Integer): string;
begin
  case Random(4) of
    0: Result:= '  // ' + MARK + pNumber.ToString;
    1: Result:= '    { ' + MARK + pNumber.ToString + ': it''s; begin }';
    2: Result:= '(* ' + MARK + pNumber.ToString + ' end; *)';
  else
    Result:= '{ ' + MARK + pNumber.ToString + #13#10'  second line, ' + MARK + pNumber.ToString + ' }';
  end;
end;

{ four hand lines beside the regions of each unit; pInside: one more in a region of every second unit }
procedure TDLV311OrmHand.Edit(const pDir: string; pInside: Boolean);
begin
  var Number: Integer:= 0;
  for var FileName: string in TableUnits(FRig.Fx.P(pDir)) do
  begin
    var Lines: TArray<string>:= TFile.ReadAllText(FileName).Split([#13#10]);
    var Beside: TArray<Integer>:= nil;
    var Within: TArray<Integer>:= nil;
    { a region may hold smaller ones }
    var Depth: Integer:= 0;
    { a new line in front of line I }
    for var I: Integer:= 1 to High(Lines) do
    begin
      if Lines[I - 1].Contains('{$REGION') then
        Inc(Depth)
      else if Lines[I - 1].Contains('{$ENDREGION') then
        Dec(Depth);
      if Depth > 0 then
        Within:= Within + [I]
      else
        Beside:= Beside + [I];
    end;
    var Places: TArray<Integer>:= nil;
    for var K: Integer:= 1 to 4 do
      Places:= Places + [Beside[Random(Length(Beside))]];
    if pInside and (Random(2) = 0) and (Within <> nil) then
      Places:= Places + [Within[Random(Length(Within))]];
    for var Place: Integer in Places do
    begin
      Inc(Number);
      Lines[Place]:= HandLine(Number) + #13#10 + Lines[Place];
    end;
    TFile.WriteAllText(FileName, string.Join(#13#10, Lines), TEncoding.ASCII);
  end;
end;

procedure TDLV311OrmHand.Update(const pDir: string; const pExtra: TArray<string>; pExitCode: Integer);
begin
  FRig.Verb(NEW_REPO, ['update-orm', '--code-dir', FRig.Fx.P(pDir), '--server-dir', FRig.Fx.P(pDir), '--base-units', 'on',
    '--no-backup', '--no-manifest', '--apply'] + pExtra, pExitCode);
end;

{ the lines with a mark }
function Marks(const pText: string): string;
begin
  Result:= '';
  for var Line: string in pText.Split([#13#10]) do
    if Line.Contains(MARK) then
      Result:= Result + Line + #10;
end;

{ the text beside the regions: no hand line (Marks compares them), no uses clause, no empty line }
function Outside(const pText: string): string;
begin
  Result:= TRegEx.Replace(TRegEx.Replace(pText, PAT_REGION, ''), PAT_HAND, '');
  Result:= TRegEx.Replace(TRegEx.Replace(Result, PAT_USES, ''), '(?:[ \t]*\r\n)+', #13#10).Trim;
end;

{ what is lost or changed; pFresh = '' leaves the regions out }
function Damage(const pBefore, pAfter, pFresh: string): string;
begin
  Result:= '';
  if Marks(pBefore) <> Marks(pAfter) then
    Result:= '[hand lines] ' + Marks(pBefore) + ' BECAME ' + Marks(pAfter);
  if Outside(pBefore) <> Outside(pAfter) then
    Result:= Result + '[text beside the regions]';
  for var Region: TMatch in TRegEx.Matches(pBefore, PAT_REGION) do
    if Region.Value.Contains(MARK) and not pAfter.Contains(Region.Value) then
      Result:= Result + '[edited region ' + Region.Groups[1].Value + ']';
  if pFresh = '' then
    Exit;
  for var Region: TMatch in TRegEx.Matches(pFresh, PAT_REGION) do
    if not pAfter.Contains(Region.Value) then
      Result:= Result + '[region ' + Region.Groups[1].Value + ' is not the new one]';
end;

procedure TDLV311OrmHand.LinesBesideRegions(pSeed: Integer);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  RandSeed:= pSeed;
  var Before: string:= 'before' + pSeed.ToString;
  var After: string:= 'after' + pSeed.ToString;
  TDirectory.Copy(FRig.Fx.P(START_DIR), FRig.Fx.P(Before));
  Edit(Before, False);
  TDirectory.Copy(FRig.Fx.P(Before), FRig.Fx.P(After));
  Update(After, []);
  for var FileName: string in TableUnits(FRig.Fx.P(Before)) do
    Assert.AreEqual('', Damage(TFile.ReadAllText(FileName), TFile.ReadAllText(FileName.Replace('\' + Before + '\', '\' + After + '\')),
      TFile.ReadAllText(FileName.Replace('\' + Before + '\', '\' + FRESH_DIR + '\'))), TPath.GetFileName(FileName));
end;

procedure TDLV311OrmHand.LinesInRegions(pSeed: Integer);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  RandSeed:= pSeed;
  var Before: string:= 'before' + pSeed.ToString;
  var After: string:= 'after' + pSeed.ToString;
  TDirectory.Copy(FRig.Fx.P(START_DIR), FRig.Fx.P(Before));
  Edit(Before, True);
  TDirectory.Copy(FRig.Fx.P(Before), FRig.Fx.P(After));
  Update(After, [], EXIT_KEPT);
  var InRegions: Integer:= 0;
  var AnyRegion: TRegEx:= TRegEx.Create(PAT_REGION);
  for var FileName: string in TableUnits(FRig.Fx.P(Before)) do
  begin
    var Text: string:= TFile.ReadAllText(FileName);
    for var Region: TMatch in AnyRegion.Matches(Text) do
      Inc(InRegions, Ord(Region.Value.Contains(MARK)));
    Assert.AreEqual('', Damage(Text, TFile.ReadAllText(FileName.Replace('\' + Before + '\', '\' + After + '\')), ''), TPath.GetFileName(FileName));
  end;
  Assert.IsTrue(InRegions > 0, 'control: no region was edited');
end;

procedure TDLV311OrmHand.OverwriteIsSeen;
const
  EDITED = 'edited';
begin
  Assert.AreEqual('', FSetupError, 'setup');
  TDirectory.Copy(FRig.Fx.P(START_DIR), FRig.Fx.P(EDITED));
  var FileName: string:= FRig.Fx.P(EDITED + '\uLINKS_SERVER.PAS');
  var Before: string:= TRegEx.Replace(TFile.ReadAllText(FileName), '(\{\$REGION ''DB-RAD 8 [^\r\n]*\r\n)', '$1  // ' + MARK + '1'#13#10);
  Assert.Contains(Before, MARK, 'the region is there');
  TFile.WriteAllText(FileName, Before, TEncoding.ASCII);
  Update(EDITED, ['--overwrite-edited', 'all']);
  Assert.Contains(Damage(Before, TFile.ReadAllText(FileName), ''), '[hand lines]');
end;

procedure TDLV311OrmHand.SecondRunChangesNothing;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  TDirectory.Copy(FRig.Fx.P(FRESH_DIR), FRig.Fx.P('second'));
  Update('second', []);
  for var FileName: string in TableUnits(FRig.Fx.P(FRESH_DIR)) do
    Assert.AreEqual(TFile.ReadAllText(FileName), TFile.ReadAllText(FileName.Replace('\' + FRESH_DIR + '\', '\second\')), False, FileName);
end;

procedure TDLV311OrmHand.BeginEndAndBack;
const
  BRACKETED = 'bracketed';
  SWITCHED = 'switched';
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Bracket: TRegEx:= TRegEx.Create('then\r\n\s*begin\r\n');
  FRig.Generate(NEW_REPO, BRACKETED, 'on');
  RandSeed:= 1;
  TDirectory.Copy(FRig.Fx.P(FRESH_DIR), FRig.Fx.P(SWITCHED));
  Edit(SWITCHED, False);
  for var Setting: string in ['on', 'off', 'on'] do
  begin
    TDirectory.Copy(FRig.Fx.P(SWITCHED), FRig.Fx.P('last' + Setting));
    Update(SWITCHED, ['--begin-end', Setting]);
    var Expected: string:= if Setting = 'on' then BRACKETED else FRESH_DIR;
    for var FileName: string in TableUnits(FRig.Fx.P(SWITCHED)) do
      Assert.AreEqual('', Damage(TFile.ReadAllText(FileName.Replace('\' + SWITCHED + '\', '\last' + Setting + '\')), TFile.ReadAllText(FileName),
        TFile.ReadAllText(FileName.Replace('\' + SWITCHED + '\', '\' + Expected + '\'))), Setting + ' ' + TPath.GetFileName(FileName));
    Assert.AreEqual(Setting = 'on', Bracket.IsMatch(FRig.Fx.Text(SWITCHED + '\uKEYS_OF_ALL_KINDS_SERVER.PAS')), 'control ' + Setting);
  end;
end;

procedure TDLV311OrmHand.UnitsOf210;
const
  OF_210 = 'of210';
  { the units of the table NUMS as 2.10.0 wrote them, one file with a line '=== <name>' before each }
  LINE_BEFORE = '=== ';
begin
  Assert.AreEqual('', FSetupError, 'setup');
  FRig.NewRepository('nums.dlrepo', 'borders.sql');
  FRig.Generate('nums.dlrepo', 'nums');
  TDirectory.CreateDirectory(FRig.Fx.P(OF_210));
  for var Part: string in FRig.Fx.Text('nums210').Split([LINE_BEFORE], TStringSplitOptions.ExcludeEmpty) do
  begin
    var Name: string:= Part.Substring(0, Part.IndexOf(#13#10));
    FRig.Fx.Put(OF_210 + '\' + Name, Part.Substring(Name.Length + 2).Replace('implementation'#13#10, 'implementation'#13#10'// ' + MARK + '1'#13#10));
  end;
  FRig.Verb('nums.dlrepo', ['update-orm', '--table', 'NUMS', '--code-dir', FRig.Fx.P(OF_210), '--server-dir', FRig.Fx.P(OF_210), '--base-units', 'on',
    '--no-backup', '--no-manifest', '--apply']);
  for var Name: string in ['iNUMS.PAS', 'uNUMS.PAS', 'uNUMS_SERVER.PAS'] do
  begin
    var Updated: string:= FRig.Fx.Text(OF_210 + '\' + Name);
    Assert.Contains(Updated, '// ' + MARK + '1', Name);
    Assert.AreEqual('', Damage(Updated, Updated, FRig.Fx.Text('nums\' + Name)), Name);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311OrmHand);

end.
