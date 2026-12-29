unit DLT.T4cs6.Defaults152;

/// <summary>Twin of run_v152_DEFAULTS.ps1 (1.52 lane DEFAULTS, PLAN D3): dataset-edit-without-post, foreign-form-control-access are default_enabled in `rules --json`, form-object-without-field is off since 2.12; the form-object-without-field exempt-class list, in a SANDBOX copy of the engine (so the shipped list can be edited): a class on the list is silent, removed from the list it fires, "use_default_list": false makes it fire, a project "exempt_classes" entry silences it (case-insensitive), a trailing * wildcard works.</summary>
/// <remarks>11 runner checks -> 11 tests, 1:1 (ids = the runner Check names). The runner's non-failing datamodule-form-global line (a PASS or HANDOVER-PENDING note without -Strict) is not a Check and has no test. The sandbox is a copy of the lane engine's exe / dll / json / castlib files plus its rules folder inside the scratch folder; the fixture tests\autotest\fixtures\v1511-V151F\t03 is linted in place. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_DEFAULTS.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6Defaults152Test = class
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
    procedure T4cs6Defaults_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_ON_EDIT = 'default ON: dataset-edit-without-post';
  ID_ON_FOREIGN = 'default ON: foreign-form-control-access';
  ID_OFF_FORM = 'default OFF since 2.12: form-object-without-field';
  ID_LISTED_SILENT = 'list has TLabel: Label1 silent';
  ID_LISTED_CTRL = 'list has TLabel: dxBarButton2 (not listed) still fires (positive control)';
  ID_NODEFAULT = 'use_default_list false: Label1 fires';
  ID_REMOVED = 'TLabel removed from list: Label1 fires';
  ID_WILD_BTN = 'wildcard TdxBarB*: dxBarButton2 silent';
  ID_WILD_LABEL = 'wildcard TdxBarB*: Label1 fires';
  ID_PROJ_SILENT = 'project exempt_classes tlabel (case-insensitive): Label1 silent';
  ID_PROJ_BTN = 'project exempt_classes: dxBarButton2 fires';
  RULE = 'form-object-without-field';
  DEFAULT_ON: array[0..2] of string = ('dataset-edit-without-post', 'foreign-form-control-access', 'form-object-without-field');
  DEFAULT_WANT: array[0..2] of Boolean = (True, True, False); { 2.12: form-object-without-field is off by default }
  DEFAULT_IDS: array[0..2] of string = (ID_ON_EDIT, ID_ON_FOREIGN, ID_OFF_FORM);

/// <summary>The runner's Lines(): the rule's start lines when linting UBars.pas with the sandbox engine and an optional config.</summary>
function BoxLines(pFx: TC4Fx; const pBox, pPas, pCfg: string): TArray<Integer>;
begin
  var A: TArray<string>:= ['lint', pPas, '--json', '--rule', RULE];
  if pCfg <> '' then
    A:= A + ['--config', pCfg];
  Result:= TT4cs6.Lines(TTwinKit.FindsOf(TDLProcess.Run(pBox + '\drag-lint.exe', A, pFx.Work).StdOut), RULE);
end;

/// <summary>Copies the engine's exe / dll / json / castlib files and its rules folder into the sandbox.</summary>
procedure MakeBox(const pBox: string);
begin
  var SrcDir: string:= ExtractFileDir(TT3.Exe);
  TDirectory.CreateDirectory(pBox);
  for var F: string in TDirectory.GetFiles(SrcDir) do
    if MatchText(ExtractFileExt(F), ['.exe', '.dll', '.json', '.castlib']) then
      TFile.Copy(F, TPath.Combine(pBox, ExtractFileName(F)), True);
  var RulesSrc: string:= TPath.Combine(SrcDir, 'rules');
  if TDirectory.Exists(RulesSrc) then
    for var F: string in TDirectory.GetFiles(RulesSrc, '*', TSearchOption.soAllDirectories) do
    begin
      var Dst: string:= TPath.Combine(TPath.Combine(pBox, 'rules'), F.Substring(RulesSrc.Length + 1));
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
  TDirectory.CreateDirectory(TPath.Combine(pBox, 'rules'));
end;

procedure TDLT4cs6Defaults152Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6defaults');
  try
    var Box: string:= Fx.P('box');
    MakeBox(Box);
    var ListFile: string:= Box + '\rules\form-object-without-field.exempt.txt';
    var Fix: string:= TDLPaths.Repo('tests\autotest\fixtures\v1511-V151F\t03');
    var Pas: string:= Fix + '\UBars.pas';
    var Dfm: string:= Fix + '\UBars.dfm';

    var Rules: TJSONValue:= TT4cs6.Json(TDLProcess.Run(Box + '\drag-lint.exe', ['rules', '--json'], Fx.Work).StdOut);
    try
      for var N: Integer:= 0 to High(DEFAULT_ON) do
      begin
        var Row: TJSONObject:= TT4cs6.RuleRow(Rules, DEFAULT_ON[N]);
        var On_: Boolean:= False;
        if Row <> nil then
          Row.TryGetValue<Boolean>('default_enabled', On_);
        FRec.Add(DEFAULT_IDS[N], (Row <> nil) and (On_ = DEFAULT_WANT[N]), 'default_enabled=' + BoolToStr(On_, True));
      end;
    finally
      Rules.Free;
    end;

    Fx.Put('nolist.json', '{"form_object_without_field": {"use_default_list": false}}');
    Fx.Put('tlabel.json', '{"form_object_without_field": {"exempt_classes": ["tlabel"]}}');
    var LLabel: Integer:= TT4cs6.LineOf(Dfm, 'object Label1\b');
    var LBtn: Integer:= TT4cs6.LineOf(Dfm, 'object dxBarButton2\b');

    TFile.WriteAllText(ListFile, '# test list'#13#10'TLabel'#13#10);
    var G: TArray<Integer>:= BoxLines(Fx, Box, Pas, '');
    FRec.Add(ID_LISTED_SILENT, not TT4cs6.Has(G, LLabel), TT4cs6.Show(G));
    FRec.Add(ID_LISTED_CTRL, TT4cs6.Has(G, LBtn), TT4cs6.Show(G));
    G:= BoxLines(Fx, Box, Pas, Fx.P('nolist.json'));
    FRec.Add(ID_NODEFAULT, TT4cs6.Has(G, LLabel), TT4cs6.Show(G));
    TFile.WriteAllText(ListFile, '# test list'#13#10);
    G:= BoxLines(Fx, Box, Pas, '');
    FRec.Add(ID_REMOVED, TT4cs6.Has(G, LLabel), TT4cs6.Show(G));
    TFile.WriteAllText(ListFile, 'TdxBarB*'#13#10);
    G:= BoxLines(Fx, Box, Pas, '');
    FRec.Add(ID_WILD_BTN, not TT4cs6.Has(G, LBtn), TT4cs6.Show(G));
    FRec.Add(ID_WILD_LABEL, TT4cs6.Has(G, LLabel), TT4cs6.Show(G));
    TFile.WriteAllText(ListFile, '');
    G:= BoxLines(Fx, Box, Pas, Fx.P('tlabel.json'));
    FRec.Add(ID_PROJ_SILENT, not TT4cs6.Has(G, LLabel), TT4cs6.Show(G));
    FRec.Add(ID_PROJ_BTN, TT4cs6.Has(G, LBtn), TT4cs6.Show(G));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6Defaults152Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6Defaults152Test.T4cs6Defaults_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6Defaults_Check', [
    ID_ON_EDIT,
    ID_ON_FOREIGN,
    ID_OFF_FORM,
    ID_LISTED_SILENT,
    ID_LISTED_CTRL,
    ID_NODEFAULT,
    ID_REMOVED,
    ID_WILD_BTN,
    ID_WILD_LABEL,
    ID_PROJ_SILENT,
    ID_PROJ_BTN]);
  TDUnitX.RegisterTestFixture(TDLT4cs6Defaults152Test);

end.
