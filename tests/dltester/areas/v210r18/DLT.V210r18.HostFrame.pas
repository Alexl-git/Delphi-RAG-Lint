unit DLT.V210r18.HostFrame;

/// <summary>R18 (2.1, DL Console S3-A): the plugin's Tools > Options frames run outside the IDE through
/// IDLHostContext (DragLint.Plugin.HostContext).</summary>
/// <remarks>This tester is a plain Win64 exe, and ToolsAPI ships only inside designide.dcp: linking
/// DragLint.Plugin.OptionsFrames and DragLint.Plugin.LintOptionsFrame here at all is the proof that the frames
/// no longer need ToolsAPI (before R18 the build failed with "Unit ToolsAPI not found"). The tests host the
/// Linter page on a hidden form with a fake host and read what it shows. No registry writes: the frame's Save
/// is never called. Category v210r18.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Default host, a registered fake host, and the Linter page hosted by it.</summary>
  [TestFixture]
  [Category('v210r18')]
  TDLTV210r18HostFrameTest = class
  public
    /// <summary>Restores the default host after every test.</summary>
    [TearDown] procedure TearDown;
    /// <summary>With no host registered: no project, no rule catalog; DLSetHostContext(nil) restores that.</summary>
    [Test] procedure DefaultHost_NoProjectNoCatalog;
    /// <summary>The hosted Linter page reads docs.max_return_cases from the HOST's project folder
    /// (.drag-lint.json there); with the default host it shows another value (positive control).</summary>
    [Test] procedure LinterPage_ReadsManifestOfHostProject;
    /// <summary>The Linter page's "Edit rules" button asks the host for the rule catalog.</summary>
    [Test] procedure LinterPage_EditRulesAsksHost;
    /// <summary>The DL Console's host (TDLConsoleHostContext): the project bar's project file gives the project folder,
    /// no project gives ''; no rule catalog; the Linter page hosted by it reads that folder's .drag-lint.json.</summary>
    [Test] procedure ConsoleHost_ProjectFolderDrivesLinterPage;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Samples.Spin,
  DLT.Temp,
  DragLint.Plugin.HostContext,
  DragLint.Plugin.OptionsFrames,
  DragLint.Plugin.LintOptionsFrame,
  DRagLint.Console.HostContext;

const
  HOST_MAX_RETURN_CASES = 7;

type
  TFakeHost = class(TInterfacedObject, IDLHostContext)
  private
    FDir: string;
    FCatalogCalls: Integer;
  public
    constructor Create(const pDir: string);
    function ActiveProjectDir: string;
    function ShowRuleCatalog: Boolean;
    property CatalogCalls: Integer read FCatalogCalls;
  end;

constructor TFakeHost.Create(const pDir: string);
begin
  inherited Create;
  FDir:= pDir;
end;

function TFakeHost.ActiveProjectDir: string;
begin
  Result:= FDir;
end;

function TFakeHost.ShowRuleCatalog: Boolean;
begin
  Inc(FCatalogCalls);
  Result:= True;
end;

function FindSpin(pRoot: TWinControl): TSpinEdit;
begin
  Result:= nil;
  for var I:= 0 to pRoot.ControlCount - 1 do
  begin
    if pRoot.Controls[I] is TSpinEdit then Exit(TSpinEdit(pRoot.Controls[I]));
    if pRoot.Controls[I] is TWinControl then
    begin
      Result:= FindSpin(TWinControl(pRoot.Controls[I]));
      if Result <> nil then Exit;
    end;
  end;
end;

function FindButton(pRoot: TWinControl; const pCaptionPart: string): TButton;
begin
  Result:= nil;
  for var I:= 0 to pRoot.ControlCount - 1 do
  begin
    if (pRoot.Controls[I] is TButton) and (Pos(pCaptionPart, string(TButton(pRoot.Controls[I]).Caption)) > 0) then
      Exit(TButton(pRoot.Controls[I]));
    if pRoot.Controls[I] is TWinControl then
    begin
      Result:= FindButton(TWinControl(pRoot.Controls[I]), pCaptionPart);
      if Result <> nil then Exit;
    end;
  end;
end;

{ Hosts the Linter page on a hidden form, calls Load and returns the spin edit value. }
function HostedMaxReturnCases: Integer;
begin
  var Form:= TForm.CreateNew(nil);
  try
    var Frame:= TDLLinterOptionsFrame.Create(Form);
    Frame.Parent:= Form;
    Frame.Load;
    var Spin:= FindSpin(Frame);
    Assert.IsNotNull(Spin, 'the Linter page has a max_return_cases spin edit');
    Result:= Spin.Value;
  finally
    Form.Free;
  end;
end;

procedure TDLTV210r18HostFrameTest.TearDown;
begin
  DLSetHostContext(nil);
end;

procedure TDLTV210r18HostFrameTest.DefaultHost_NoProjectNoCatalog;
begin
  Assert.AreEqual('', DLHostContext.ActiveProjectDir, 'default host: no project');
  Assert.IsFalse(DLHostContext.ShowRuleCatalog, 'default host: no rule catalog');
  DLSetHostContext(TFakeHost.Create('C:\x\'));
  Assert.AreEqual('C:\x\', DLHostContext.ActiveProjectDir, 'registered host answers');
  DLSetHostContext(nil);
  Assert.AreEqual('', DLHostContext.ActiveProjectDir, 'nil restores the default host');
end;

procedure TDLTV210r18HostFrameTest.LinterPage_ReadsManifestOfHostProject;
begin
  var Dir:= IncludeTrailingPathDelimiter(TDLTemp.NewTestDir('V210r18', 'ReadsManifest'));
  TFile.WriteAllText(Dir + '.drag-lint.json',
    '{"docs": {"max_return_cases": ' + IntToStr(HOST_MAX_RETURN_CASES) + '}}');
  { Positive control: without the host's project the page does not show the fixture value. }
  Assert.AreNotEqual(HOST_MAX_RETURN_CASES, HostedMaxReturnCases, 'default host: not the fixture value');
  DLSetHostContext(TFakeHost.Create(Dir));
  Assert.AreEqual(HOST_MAX_RETURN_CASES, HostedMaxReturnCases, 'host project manifest is read');
end;

procedure TDLTV210r18HostFrameTest.LinterPage_EditRulesAsksHost;
begin
  var Host:= TFakeHost.Create('');
  var Keep: IDLHostContext:= Host;
  DLSetHostContext(Keep);
  var Form:= TForm.CreateNew(nil);
  try
    var Frame:= TDLLinterOptionsFrame.Create(Form);
    Frame.Parent:= Form;
    var Btn:= FindButton(Frame, 'rules');
    Assert.IsNotNull(Btn, 'the Linter page has an Edit rules button');
    Btn.Click;
    Assert.AreEqual(1, Host.CatalogCalls, 'Edit rules asks the host once');
  finally
    Form.Free;
  end;
end;

procedure TDLTV210r18HostFrameTest.ConsoleHost_ProjectFolderDrivesLinterPage;
begin
  var Dir:= IncludeTrailingPathDelimiter(TDLTemp.NewTestDir('V210r18', 'ConsoleHost'));
  TFile.WriteAllText(Dir + '.drag-lint.json',
    '{"docs": {"max_return_cases": ' + IntToStr(HOST_MAX_RETURN_CASES) + '}}');
  var Project:= '';
  var Host: IDLHostContext:= TDLConsoleHostContext.Create(function: string begin Result:= Project; end);
  Assert.AreEqual('', Host.ActiveProjectDir, 'no project open: no folder');
  Assert.IsFalse(Host.ShowRuleCatalog, 'console: no rule catalog view yet');
  Project:= Dir + 'App.dproj';
  Assert.AreEqual(Dir, Host.ActiveProjectDir, 'project file -> its folder');
  DLSetHostContext(Host);
  Assert.AreEqual(HOST_MAX_RETURN_CASES, HostedMaxReturnCases, 'Linter page reads the console project manifest');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210r18HostFrameTest);

end.
