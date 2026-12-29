unit DLT.V311forms.Scale;

/// <summary>The pages of the form commands on a screen of 100, 150 and 200 %: drawn by a headless Edge at that scale, in a window of 1000 pixels
/// of the screen, nothing sticks out of the page.</summary>
/// <remarks>The scale of the page only: what RAD Studio does around it at that scale is not shown here. Skips without Edge. Category v311forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Asks the browser how wide the page got.</summary>
  [TestFixture]
  [Category('v311forms')]
  TDLTV311ScaleTest = class
  strict private
    FWork: string;
  public
    /// <summary>Writes and indexes a project with one form of a long name.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The page has the width of the window at each scale, and the browser did use the scale.</summary>
    [TestCase('FormCheck', 'form-check')]
    [TestCase('Realign', 'form-realign')]
    [TestCase('Fonts', 'font-report')]
    procedure ThePageFitsAtEveryScale(const pVerb: string);
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  AREA = 'v311scale';
  FIXTURE = 'tests\lint-project\visualrealign\';
  PROJECT = 'app';
  LIBRARY_NAME = 'lib';
  LONG_NAME = 'CustomerAddressSelectionBeforeTheOrderIsSentToTheWarehouseForm';
  EDGE_EXE = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe';
  SCREEN_WIDTH = 1000;
  TRY_MS = 100000;
  STEP_MS = 200;
  TRIES = 3;
  { opens what can be opened, then writes into the title what the browser measured }
  PROBE = '<script>addEventListener("load",()=>{for(const d of document.querySelectorAll("details"))d.open=true;const e=document.documentElement;' +
    'document.title="SCALE "+devicePixelRatio+" "+e.scrollWidth+" "+e.clientWidth;});</script>';
  BODY_END = '</body>';

procedure TDLTV311ScaleTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  for var Folder in [PROJECT, LIBRARY_NAME] do
    TDirectory.Copy(TDLPaths.Repo(FIXTURE + Folder), TPath.Combine(FWork, Folder));
  for var Extension in ['.pas', '.dfm'] do
    TFile.WriteAllText(TPath.Combine(FWork, PROJECT + '\u' + LONG_NAME + Extension),
      TFile.ReadAllText(TPath.Combine(FWork, PROJECT + '\uGrow' + Extension)).Replace('GrowForm', LONG_NAME).Replace('uGrow', 'u' + LONG_NAME), TEncoding.ASCII);
  for var Folder in [LIBRARY_NAME, PROJECT] do
    TDLProcess.Run(TDLPaths.EngineExe, ['index', TPath.Combine(FWork, Folder), '--db', TPath.Combine(FWork, Folder + '.sqlite')], FWork);
end;

procedure TDLTV311ScaleTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV311ScaleTest.ThePageFitsAtEveryScale(const pVerb: string);
begin
  if not FileExists(EDGE_EXE) then
    Assert.Pass('SKIP: Edge is not installed');
  var Page:= TPath.Combine(FWork, pVerb + '.html');
  var What: TArray<string>;
  if pVerb = 'font-report' then
    What:= [pVerb, '--root', TPath.Combine(FWork, PROJECT)]
  else
    What:= [pVerb, '--db', TPath.Combine(FWork, PROJECT + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  if pVerb = 'form-check' then
    What:= What + ['--html', Page]
  else
    What:= What + ['--html', '--output', Page];
  var Ran:= TDLProcess.Run(TDLPaths.EngineExe, What, FWork);
  Assert.IsTrue(FileExists(Page), Ran.Both);
  var Text:= TFile.ReadAllText(Page, TEncoding.UTF8);
  Assert.Contains(Text, LONG_NAME);
  Assert.Contains(Text, BODY_END);
  TFile.WriteAllText(Page, Text.Replace(BODY_END, PROBE + BODY_END), TEncoding.UTF8);
  var Answer: TRegEx:= TRegEx.Create('<title>SCALE ([\d.]+) (\d+) (\d+)</title>');
  for var Percent in [100, 150, 200] do
  begin
    var Title: TMatch;
    var Errors: string;
    // Until the page has said its size, not until the browser ends: it can stay for minutes after its answer, or never give one, and is
    // asked again then. Each has a folder of its own, because one that is still closing keeps its folder locked.
    for var I:= 1 to TRIES do
    begin
      var Edge: TDLAsyncProcess:= nil;
      TDLProcess.AtNormalPriority(
        procedure
        begin
          Edge:= TDLAsyncProcess.Start(EDGE_EXE, ['--headless=new', '--disable-gpu', '--no-first-run',
            '--user-data-dir=' + TPath.Combine(FWork, Format('edge-%s-%d-%d', [pVerb, Percent, I])),
            Format('--force-device-scale-factor=%d.%.2d', [Percent div 100, Percent mod 100]), Format('--window-size=%d,%d', [SCREEN_WIDTH * 100 div Percent, 800]),
            '--virtual-time-budget=10000', '--dump-dom', 'file:///' + Page.Replace('\', '/')], FWork);
        end);
      try
        repeat
          var Ended: Boolean:= Edge.WaitFor(STEP_MS);
          Title:= Answer.Match(Edge.StdOutSoFar);
          if Ended or Title.Success then
            Break;
        until Edge.ElapsedMs > TRY_MS;
        Errors:= Edge.StdErrSoFar;
      finally
        Edge.Free;
      end;
      if Title.Success then
        Break;
    end;
    Assert.IsTrue(Title.Success, 'the page did not say its size: ' + Errors);
    Assert.AreEqual(Percent / 100, StrToFloat(Title.Groups[1].Value, TFormatSettings.Invariant), 0.01, 'the scale the page was drawn with');
    Assert.IsTrue(StrToInt(Title.Groups[2].Value) <= StrToInt(Title.Groups[3].Value),
      Format('%d %%: the page is %s wide, the window %s', [Percent, Title.Groups[2].Value, Title.Groups[3].Value]));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311ScaleTest);

end.
