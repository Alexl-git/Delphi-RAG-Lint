unit DLT.T4gs2.UsesDepsTabContract;

/// <summary>Twin of run_uses_deps_tab_contract.ps1: the source-level contract of the "Uses &amp; Deps" dock tab (DragLint.Plugin.UsesDepsFrame.pas) -- registered in the .dpk and the .dproj, no file writer in the frame, both apply command lines pass --only, no query on activation, the outcome is read from `applied`, the revert needs a backup, modules are reloaded after a write (deferred), and the other tabs survive this one failing.</summary>
/// <remarks>Same 16 checks as the runner (one test per Check line). Pure text scan of src\delphi-plugin in the repo (no engine, no scratch folder); the regular expressions are the runner's, case-insensitive as PowerShell -match. Category t4gs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uses_deps_tab_contract.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs2')]
  TDLT4gs2UsesDepsTabContractTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UsesDepsTabContractCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4gs1.Common;

function ReadPlugin(const pName: string): string;
begin
  var F: string:= TDLPaths.Repo('src\delphi-plugin\' + pName);
  Result:= (if TFile.Exists(F) then TFile.ReadAllText(F, TEncoding.ANSI) else '');
end;

procedure TDLT4gs2UsesDepsTabContractTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Src: string:= ReadPlugin('DragLint.Plugin.UsesDepsFrame.pas');
  var Dock: string:= ReadPlugin('DragLint.Plugin.DockForm.pas');
  var Reload: string:= ReadPlugin('DragLint.Plugin.ModuleReload.pas'); { 1.69.1: the one reload of every writing command }
  var Dpk: string:= ReadPlugin('dclDragLintWizard.dpk');
  var Dproj: string:= ReadPlugin('dclDragLintWizard.dproj');

  FRec.Add('0 the frame unit exists', Src <> '', 'DragLint.Plugin.UsesDepsFrame.pas');
  if Src = '' then
    Exit;  // the runner stops here
  FRec.Add('1a the unit is in the .dpk contains clause', TT4g.Rx(Dpk, 'DragLint\.Plugin\.UsesDepsFrame\s+in\s+'),
    'without it the unit is not compiled into the BPL and the tab is simply absent');
  FRec.Add('1b the unit has a <DCCReference> in the .dproj', TT4g.Rx(Dproj, 'DCCReference\s+Include="DragLint\.Plugin\.UsesDepsFrame\.pas"'),
    'a unit in the .dpk but not the .dproj fails the build with F2613');

  var Hits: string:= '';
  for var W: string in ['TFile\.WriteAllText\(', 'TFile\.WriteAllLines\(', 'TFile\.AppendAllText\(', 'TStringList\.SaveToFile\(',
    '\.SaveToFile\(', 'Rewrite\(', 'TFile\.Copy\('] do
    if TT4g.Rx(Src, W) then
      Hits:= Hits + (if Hits = '' then '' else ', ') + W;
  FRec.Add('2 the frame writes no source file itself (the engine owns the edit)', Hits = '', 'found: ' + Hits);
  var OnlyArms: Integer:= TRegEx.Matches(Src, 'Format\(''[^''\r\n]*--only %s --apply').Count;
  FRec.Add('2b BOTH apply command lines pass the ticked names as --only', OnlyArms = 2, 'found ' + IntToStr(OnlyArms) + ' of 2');

  var Factory: string:= TRegEx.Match(Src, 'procedure CreateEmbeddedUsesDeps\([^)]*\);\r?\nvar[\s\S]*?\r?\nend;').Value;
  FRec.Add('3a the factory IMPLEMENTATION body was found', TT4g.Rx(Factory, 'TUsesDepsFrame\.Create'),
    'matched text that is not the factory -- 3b would then be measuring nothing');
  FRec.Add('3b the factory runs no query', (Factory <> '') and not TT4g.Rx(Factory, 'RefreshAll|RunEngine|\.Refresh\b'),
    'uses-fix shadow-compiles per candidate; querying on open makes the dock feel hung');

  FRec.Add('4a the outcome is read from the document''s `applied` field', TT4g.Rx(Src, 'TryGetValue<Boolean>\(''applied'''),
    'reporting the --apply FLAG instead is defect 1 of session 77, in a new place');
  FRec.Add('4b a revert is offered only when a backup path came back', TT4g.Rx(Src, 'if Length\(AOutcome\.Backups\) > 0 then'),
    'offering a revert for a .bak that was never written is the same defect');
  FRec.Add('4c an unreadable document is NOT reported as "nothing was written"',
    TT4g.Rx(Src, 'Readable') and TT4g.Rx(Src, 'may or may not have been written'),
    'the engine may have written before whatever spoiled the document; silence there loses a change');

  FRec.Add('5a a successful apply reloads the affected modules', TT4g.Rx(Src, 'OpenFileStamps\(\[Scope\.Pas, Scope\.Proj\]\)[\s\S]{0,600}ReloadAfterRun\(Before,'),
    'a stale IDE buffer silently overwrites the fix on the next save');
  FRec.Add('5b the reload is deferred with ForceQueue, not called inline', TT4g.Rx(Reload, '\b(TThread\.ForceQueue|ForceQueueOwned)\('),
    'refreshing a module from inside a control''s own dispatch left a dangling TEditSource');
  FRec.Add('5c the project section reloads exactly the files the engine says it edited', TT4g.Rx(Src, 'ReloadAfterRun\(Before, ReadOutcome\(AOutput\)\.Edited\)'),
    'reloading a guessed set disturbs modules that did not change');

  FRec.Add('6a the dock builds the tab as the sixth tab', TT4g.Rx(Dock, 'AddTab\(''Uses && Deps'''), 'the tab is not constructed at all');
  FRec.Add('6b the embed is wrapped in its own try/except',
    TT4g.Rx(Dock, 'try\s*\r?\n\s*CreateEmbeddedUsesDeps\(Self, FTabUsesDeps\);\s*\r?\n\s*except'),
    'without it, one tab failing to build takes the other five with it');
  FRec.Add('6c the dead FTabGraph field is gone', not TRegEx.IsMatch(Dock, '^\s*FTabGraph\s*:\s*TTabSheet', [roIgnoreCase, roMultiLine]),
    'it was declared and never assigned, and is what made a tab count read one too high');
end;

procedure TDLT4gs2UsesDepsTabContractTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs2UsesDepsTabContractTest.T1UsesDepsTabContractCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsesDepsTabContractCheck', ['0 the frame unit exists',
    '1a the unit is in the .dpk contains clause',
    '1b the unit has a <DCCReference> in the .dproj',
    '2 the frame writes no source file itself (the engine owns the edit)',
    '2b BOTH apply command lines pass the ticked names as --only',
    '3a the factory IMPLEMENTATION body was found',
    '3b the factory runs no query',
    '4a the outcome is read from the document''s `applied` field',
    '4b a revert is offered only when a backup path came back',
    '4c an unreadable document is NOT reported as "nothing was written"',
    '5a a successful apply reloads the affected modules',
    '5b the reload is deferred with ForceQueue, not called inline',
    '5c the project section reloads exactly the files the engine says it edited',
    '6a the dock builds the tab as the sixth tab',
    '6b the embed is wrapped in its own try/except',
    '6c the dead FTabGraph field is gone']);
  TDUnitX.RegisterTestFixture(TDLT4gs2UsesDepsTabContractTest);

end.
