unit DLT.T5bs2.ConvertSelectionEditorWiring;

/// <summary>Twin of run_convert_selection_editor_wiring.ps1: the wizard's Register calls RegisterConvertSelectionEditor, the package contains the unit, every designer verb caption is an ide-context surface of convert-components.json, and the guard fails on a copy with the Register call removed (positive control).</summary>
/// <remarks>Text-only checks over the repo (TDLPaths.Repo); no engine. One test per PASS/FAIL line of the runner. Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_selection_editor_wiring.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2ConvertSelectionEditorWiringTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per PASS/FAIL line of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ConvertSelectionEditorWiringCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths;

const
  CNoCall = 'Register does not call RegisterConvertSelectionEditor';
  CMinVerbs = 2;

function RegisterBody(const pText: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '^procedure Register;\s*\r?\nbegin(.*?)^end;', [roIgnoreCase, roMultiLine, roSingleLine]);
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

function Wiring(const pWizard, pDpk, pUnit: string; const pCaptions: TArray<string>): TArray<string>;
begin
  Result:= nil;
  if not TRegEx.IsMatch(RegisterBody(pWizard), '\bRegisterConvertSelectionEditor\b', [roIgnoreCase]) then
    Result:= Result + [CNoCall];
  if not TRegEx.IsMatch(pDpk, 'DragLint\.Plugin\.ConvertSelectionEditor in ', [roIgnoreCase]) then
    Result:= Result + ['dclDragLintWizard.dpk does not contain the unit'];
  var Verbs: TArray<string>:= nil;
  for var M: TMatch in TRegEx.Matches(pUnit, 'CONVERT_VERB_\w+\s*=\s*''([^'']+)''') do
    Verbs:= Verbs + [M.Groups[1].Value];
  if Length(Verbs) < CMinVerbs then
    Result:= Result + [Format('expected 2 verb captions in the unit, found %d', [Length(Verbs)])];
  for var V: string in Verbs do
  begin
    var Found: Boolean:= False;
    for var C: string in pCaptions do
      if SameText(C, V) then
        Found:= True;
    if not Found then
      Result:= Result + ['verb ''' + V + ''' is not an ide-context caption of convert-components'];
  end;
end;

function IdeCaptions(const pJsonFile: string): TArray<string>;
begin
  Result:= nil;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pJsonFile, TEncoding.UTF8));
  try
    var Surfaces: TJSONArray:= nil;
    if (J is TJSONObject) and J.TryGetValue<TJSONArray>('surfaces', Surfaces) then
      for var S: TJSONValue in Surfaces do
        if (S.GetValue<string>('type', '') = 'ide-context') then
          Result:= Result + [S.GetValue<string>('caption', '')];
  finally
    J.Free;
  end;
end;

procedure TDLT5bs2ConvertSelectionEditorWiringTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var UnitPath: string:= TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.ConvertSelectionEditor.pas');
  var Wizard: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.Wizard.pas'));
  var Dpk: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\dclDragLintWizard.dpk'));
  var UnitText: string:= (if TFile.Exists(UnitPath) then TFile.ReadAllText(UnitPath) else '');
  var Captions: TArray<string>:= IdeCaptions(TDLPaths.Repo('features\entries\convert-components.json'));
  var Real: TArray<string>:= Wiring(Wizard, Dpk, UnitText, Captions);
  FRec.Add('wiring: Register call, package, registry captions', Length(Real) = 0, string.Join('; ', Real));
  var Mutated: string:= TRegEx.Replace(Wizard, '^.*RegisterConvertSelectionEditor;.*\r?\n', '', [roMultiLine]);
  var Ctrl: TArray<string>:= Wiring(Mutated, Dpk, UnitText, Captions);
  var Caught: Boolean:= False;
  for var S: string in Ctrl do
    if S = CNoCall then
      Caught:= True;
  FRec.Add('positive control: the guard fails with the Register call removed', Caught, string.Join('; ', Ctrl));
end;

procedure TDLT5bs2ConvertSelectionEditorWiringTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2ConvertSelectionEditorWiringTest.T1ConvertSelectionEditorWiringCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ConvertSelectionEditorWiringCheck', ['wiring: Register call, package, registry captions', 'positive control: the guard fails with the Register call removed']);
  TDUnitX.RegisterTestFixture(TDLT5bs2ConvertSelectionEditorWiringTest);

end.
