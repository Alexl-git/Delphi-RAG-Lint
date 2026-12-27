unit DLT.V300formv12.Report;

/// <summary>The verb form-check on the project of tests\lint-project\formcheck.</summary>
/// <remarks>A control whose name starts with Hit has a finding. The expected rectangles are the numbers of uOrder.dfm added up; a page
/// of a TPageControl begins 4 pixels right of and 24 below its control (rules\visual-classes.json). The verb starts lint-all as a
/// child process, so it runs from the exe and not inside the tester. Category v300formv12.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>JSON, page, picture and refusals.</summary>
  [TestFixture]
  [Category('v300formv12')]
  TDLTV300FormCheckTest = class
  strict private
    FWork: string;
    FJson: string;
    FPage: string;
    function Check(const pProject: string; const pMore: array of string): TDLProcResult;
    function PageOf(const pProject: string; const pMore: array of string): string;
    class procedure MakeBinary(const pForm: string);
    class function FramesIn(const pPage: string): string; static;
    class function PicturesIn(const pPage: string): TArray<string>; static;
    class function FormNamed(const pDoc: TJSONValue; const pName: string): TJSONObject; static;
  public
    /// <summary>Indexes the project twice, the second time with binary forms, and runs the verb on the first.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>The JSON has the schema, every rule of the category visual that `rules --json` lists, and each finding with its control
    /// and its rectangle on the form.</summary>
    [Test]
    procedure Json;
    /// <summary>The verb finds what lint-all finds with the same rules.</summary>
    [Test]
    procedure SameAsLintAll;
    /// <summary>The page has one numbered frame for each finding, at the rectangle of the control on the form; the page that is not
    /// the active one has a picture of its own.</summary>
    [Test]
    procedure OneFrameForEachFinding;
    /// <summary>Every number in the list leads to a frame and every frame to its line in the list.</summary>
    [Test]
    procedure FramesAndListAreLinked;
    /// <summary>Each picture is well-formed XML, also with a caption that holds markup.</summary>
    [Test]
    procedure PicturesAreXml;
    /// <summary>Forms stored in the binary format give the same pictures.</summary>
    [Test]
    procedure BinaryFormsGiveTheSamePictures;
    /// <summary>A form given as argument, or by --form, is the only one looked at; all its pages are shown, also without findings. The
    /// form stores no client size: the picture then shows the controls in it.</summary>
    [Test]
    procedure OneForm;
    /// <summary>Exit 2 with a reason for a missing index, an unknown form and no source; exit 3 for an unknown flag.</summary>
    [Test]
    [TestCase('NoSource', '|2|give a form', '|')]
    [TestCase('NoIndex', '--db missing.sqlite|2|no index', '|')]
    [TestCase('NoForm', '--db app.sqlite --form Nowhere|2|Nowhere', '|')]
    [TestCase('Flag', '--db app.sqlite --colour|3|--colour', '|')]
    procedure Refusals(const pArguments: string; pExit: Integer; const pSays: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.ActiveX,
  Xml.XMLIntf,
  Xml.XMLDoc,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v300formv12';
  VERB = 'form-check';
  FIXTURE = 'tests\lint-project\formcheck';
  APP = 'app';
  BINARY = 'binary';
  LIBRARY_NAME = 'lib';
  ORDER_FORM = 'OrderForm';
  CLEAN_FORM = 'CleanForm';
  FINDINGS = 5;
  { number, left, top, width, height; in the order of the form file }
  EXPECTED = '1:8,9,60,13 2:300,30,75,25 3:31,72,61,13 4:29,180,62,13 5:31,182,63,13';

function TDLTV300FormCheckTest.Check(const pProject: string; const pMore: array of string): TDLProcResult;
begin
  var Arguments: TArray<string>:= [VERB, '--db', TPath.Combine(FWork, pProject + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  for var Argument in pMore do
    Arguments:= Arguments + [Argument];
  Result:= TDLProcess.Run(TDLPaths.EngineExe, Arguments, FWork);
end;

function TDLTV300FormCheckTest.PageOf(const pProject: string; const pMore: array of string): string;
begin
  var Path:= TPath.Combine(FWork, pProject + '.html');
  var Arguments: TArray<string>:= ['--html', Path];
  for var Argument in pMore do
    Arguments:= Arguments + [Argument];
  var Run:= Check(pProject, Arguments);
  Assert.AreEqual(0, Integer(Run.ExitCode), Run.Both);
  Result:= TFile.ReadAllText(Path, TEncoding.UTF8);
end;

{ As Delphi 5 stores a form: a resource header, then TPF0. }
class procedure TDLTV300FormCheckTest.MakeBinary(const pForm: string);
begin
  var Text:= TBytesStream.Create(TFile.ReadAllBytes(pForm));
  var Stored:= TBytesStream.Create;
  try
    ObjectTextToResource(Text, Stored);
    TFile.WriteAllBytes(pForm, Copy(Stored.Bytes, 0, Stored.Size));
  finally
    Stored.Free;
    Text.Free;
  end;
end;

procedure TDLTV300FormCheckTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  var Source:= TPath.Combine(FWork, 'src');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), Source);
  TDirectory.Copy(TPath.Combine(Source, APP), TPath.Combine(Source, BINARY));
  for var Form in TDirectory.GetFiles(TPath.Combine(Source, BINARY), '*.dfm') do
    MakeBinary(Form);
  for var Project in [LIBRARY_NAME, APP, BINARY] do
    TDLEngine.Run(['index', TPath.Combine(Source, Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  FJson:= Check(APP, ['--json']).StdOut;
  FPage:= PageOf(APP, []);
end;

procedure TDLTV300FormCheckTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ `1:8,9,60,13 2:..` sorted by number }
class function TDLTV300FormCheckTest.FramesIn(const pPage: string): string;
begin
  var Found:= TStringList.Create;
  try
    for var Match: TMatch in TRegEx.Matches(pPage, '<rect class="mark" data-no="(\d+)" x="(-?\d+)" y="(-?\d+)" width="(\d+)" height="(\d+)"') do
      Found.Add(Format('%s:%s,%s,%s,%s', [Match.Groups[1].Value, Match.Groups[2].Value, Match.Groups[3].Value, Match.Groups[4].Value, Match.Groups[5].Value]));
    Found.Sort;
    Result:= string.Join(' ', Found.ToStringArray);
  finally
    Found.Free;
  end;
end;

{ The pictures as they stand in the page: clip areas are svg elements inside, so the outer end is the one before </figure>. }
class function TDLTV300FormCheckTest.PicturesIn(const pPage: string): TArray<string>;
begin
  Result:= nil;
  for var Match: TMatch in TRegEx.Matches(pPage, '(?s)<svg class="form".*?</svg>(?=\s*</figure>)') do
    Result:= Result + [Match.Value];
end;

class function TDLTV300FormCheckTest.FormNamed(const pDoc: TJSONValue; const pName: string): TJSONObject;
begin
  Result:= nil;
  for var Item in pDoc.GetValue<TJSONArray>('forms') do
    if Item.GetValue<string>('name') = pName then
      Result:= TJSONObject(Item);
  Assert.IsNotNull(Result, pName + ' is in the answer');
end;

procedure TDLTV300FormCheckTest.Json;
begin
  var Doc:= TJSONObject.ParseJSONValue(FJson);
  var Rules:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json', '--category', 'visual'], FWork).StdOut);
  try
    Assert.IsTrue(Doc is TJSONObject, 'answer parsed: ' + FJson);
    Assert.AreEqual('form-check/1', Doc.GetValue<string>('schema'));
    var Listed: TArray<string>:= nil;
    for var Row in (if Rules is TJSONArray then TJSONArray(Rules) else Rules.GetValue<TJSONArray>('rules')) do
      if Row.GetValue<string>('category', '') = 'visual' then
        Listed:= Listed + [Row.GetValue<string>('id')];
    var Used: TArray<string>:= nil;
    for var Row in Doc.GetValue<TJSONArray>('rules') do
      Used:= Used + [Row.GetValue<string>('id')];
    Assert.Contains(string.Join(' ', Used), 'dfm-text-cut');
    Assert.AreEqual(string.Join(' ', Listed), string.Join(' ', Used), 'every rule of the category runs');
    var Seen: TArray<string>:= nil;
    for var Item in FormNamed(Doc, ORDER_FORM).GetValue<TJSONArray>('findings') do
      Seen:= Seen + [Format('%s %d:%d,%d,%d,%d', [Item.GetValue<string>('control'), Item.GetValue<Integer>('no'), Item.GetValue<Integer>('frame.left'),
        Item.GetValue<Integer>('frame.top'), Item.GetValue<Integer>('frame.width'), Item.GetValue<Integer>('frame.height')])];
    Assert.AreEqual('HitOnForm 1:8,9,60,13;HitButton 2:300,30,75,25;HitInPanel 3:31,72,61,13;HitOnFirst 4:29,180,62,13;HitOnSecond 5:31,182,63,13', string.Join(';', Seen));
    Assert.AreEqual(0, FormNamed(Doc, CLEAN_FORM).GetValue<TJSONArray>('findings').Count, 'a form without findings is listed');
  finally
    Rules.Free;
    Doc.Free;
  end;
end;

procedure TDLTV300FormCheckTest.SameAsLintAll;
begin
  var Doc:= TJSONObject.ParseJSONValue(FJson);
  var Lint:= TJSONObject.ParseJSONValue(TDLEngine.Run(['lint-all', '--quiet', '--json', '--db', TPath.Combine(FWork, APP + '.sqlite'), '--library-db',
    TPath.Combine(FWork, LIBRARY_NAME + '.sqlite'), '--rule', 'dfm-text-cut,dfm-caption-cut'], FWork).StdOut);
  try
    var Wanted:= TList<string>.Create;
    var Got:= TList<string>.Create;
    try
      for var Item in TJSONArray(Lint) do
        Wanted.Add(Item.GetValue<string>('message'));
      for var Form in Doc.GetValue<TJSONArray>('forms') do
        for var Item in Form.GetValue<TJSONArray>('findings') do
          if MatchStr(Item.GetValue<string>('rule'), ['dfm-text-cut', 'dfm-caption-cut']) then
            Got.Add(Item.GetValue<string>('message'));
      Wanted.Sort;
      Got.Sort;
      Assert.IsTrue(Wanted.Count > 0, 'lint-all has findings');
      Assert.AreEqual(string.Join('|', Wanted.ToArray), string.Join('|', Got.ToArray));
    finally
      Got.Free;
      Wanted.Free;
    end;
  finally
    Lint.Free;
    Doc.Free;
  end;
end;

procedure TDLTV300FormCheckTest.OneFrameForEachFinding;
begin
  Assert.AreEqual(EXPECTED, FramesIn(FPage));
  var Pictures:= PicturesIn(FPage);
  Assert.AreEqual(2, Integer(Length(Pictures)), 'the form and the page that is not open');
  Assert.AreEqual(EXPECTED.Substring(0, EXPECTED.IndexOf(' 5:')), FramesIn(Pictures[0]));
  Assert.AreEqual(EXPECTED.Substring(EXPECTED.IndexOf('5:')), FramesIn(Pictures[1]));
end;

procedure TDLTV300FormCheckTest.FramesAndListAreLinked;
begin
  var Links:= 0;
  for var Match: TMatch in TRegEx.Matches(FPage, 'href="#([^"]+)"') do
  begin
    Inc(Links);
    Assert.AreEqual(1, TRegEx.Matches(FPage, ' id="' + TRegEx.Escape(Match.Groups[1].Value) + '"').Count, Match.Value);
  end;
  Assert.IsTrue(Links >= 2 * FINDINGS, 'links there and back');
end;

procedure TDLTV300FormCheckTest.PicturesAreXml;
begin
  CoInitialize(nil);
  try
    var Pictures:= PicturesIn(FPage) + PicturesIn(PageOf(APP, ['--form', CLEAN_FORM]));
    Assert.AreEqual(4, Integer(Length(Pictures)));
    for var Picture in Pictures do
    begin
      var Doc:= LoadXMLData(Picture);
      Assert.AreEqual('svg', Doc.DocumentElement.LocalName);
    end;
    Assert.Contains(Pictures[2], 'Order &lt;1&gt; &amp; more');
  finally
    CoUninitialize;
  end;
end;

procedure TDLTV300FormCheckTest.BinaryFormsGiveTheSamePictures;
begin
  Assert.AreEqual(string.Join('|', PicturesIn(FPage)), string.Join('|', PicturesIn(PageOf(BINARY, []))));
end;

procedure TDLTV300FormCheckTest.OneForm;
begin
  var Page:= PageOf(APP, [TPath.Combine(FWork, 'src\app\uClean.dfm')]);
  Assert.AreEqual(2, Integer(Length(PicturesIn(Page))), 'by path');
  Assert.Contains(PicturesIn(Page)[0], 'viewBox="-4 -4 204 106"');
  Assert.AreEqual('', FramesIn(Page));
  Assert.IsFalse(Page.Contains(ORDER_FORM), 'the other form is left out');
  Assert.AreEqual(2, Integer(Length(PicturesIn(PageOf(APP, ['--form', 'uClean'])))), 'by unit name');
end;

procedure TDLTV300FormCheckTest.Refusals(const pArguments: string; pExit: Integer; const pSays: string);
begin
  var Arguments: TArray<string>:= [VERB];
  if pArguments <> '' then
    Arguments:= Arguments + pArguments.Split([' ']);
  var Run:= TDLProcess.Run(TDLPaths.EngineExe, Arguments, FWork);
  Assert.AreEqual(pExit, Integer(Run.ExitCode), Run.Both);
  Assert.Contains(Run.Both, pSays);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300FormCheckTest);

end.
