unit DLT.T4ds4.NamingPresetsRoundtrip;

/// <summary>Twin of run_naming_presets_roundtrip.ps1: the naming.presets read-modify-write CONTRACT of drag-lint-lint.json (the format the IDE frame WriteNamingPreset / DeleteNamingPreset must satisfy): a new top-level naming object holding a presets array is added / overwritten by name (SameText, no duplicate) / deleted without dropping the sibling rules and profiles keys. The twin runs the PRODUCT routines.</summary>
/// <remarks>20 runner checks -> 20 tests, 1:1 (ids = the runner Check messages); the three 'held:' checks came with 2.9 W3-6: a file another program holds. The runner only models the read-modify-write in PowerShell, so no change of the
/// product could ever turn it red. The twin takes TNamingPreset, NAMING_PRESET_PARAMS and the bodies of TLintOptionsFrame.WriteNamingPreset / DeleteNamingPreset
/// out of DragLint.Plugin.LintOptionsFrame.pas as they stand, compiles them with dcc64 into a console program whose CfgPath is its first argument (the frame
/// itself needs a live IDE), and runs that. No engine call. SKIP without RAD Studio. Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_naming_presets_roundtrip.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4NamingPresetsRoundtripTest = class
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
    procedure T1PresetCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc;

const
  IDS: array[0..22] of string = (
    'fixture seeded: rules present',
    'fixture seeded: profiles present',
    'exactly one saved preset',
    'preset name survives ("My")',
    'values.param_prefix survives ("p")',
    'values.field_prefix survives ("F")',
    'values.class_prefix survives ("T")',
    'values.exception_prefix survives ("E")',
    'values.interface_prefix survives ("I")',
    'values.pointer_prefix survives ("P")',
    'values.method_case survives',
    'values.local_case survives',
    'sibling "rules" key preserved',
    'sibling "profiles" key preserved',
    'overwrite-by-name: still exactly one preset (no duplicate)',
    'overwrite-by-name: values updated ("A")',
    'overwrite: sibling "rules" key still preserved',
    'delete: no presets remain',
    'delete: sibling "rules" key still preserved',
    'delete: sibling "profiles" key still preserved',
    'held: the page is told why the presets are not there',
    'held: a delete fails aloud',
    'control: the free file gives its preset and no message');
  PRESETS_SEED = '{ "naming": { "presets": [ { "name": "My", "values": { "param_prefix": "p" } } ] } }';
  SEED = '{ "rules": [ { "id": "naming-method-case", "enabled": true } ], "profiles": { "strict": { "rules": [] } } }';

/// <summary>Reads the file as a JSON object (the caller frees it).</summary>
function Load(const pPath: string): TJSONObject;
begin
  Result:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pPath, TEncoding.ASCII)) as TJSONObject;
end;

/// <summary>The one match of pRx in the frame unit; raises when the product text moved (the twin must not go vacuous).</summary>
function Cut(const pSrc, pWhat, pRx: string): string;
begin
  var M: TMatch:= TRegEx.Match(pSrc, pRx, [roSingleLine, roMultiLine]);
  if not M.Success then
    raise EArgumentException.Create('LintOptionsFrame.pas: ' + pWhat + ' not found');
  Result:= M.Value;
end;

/// <summary>Writes and compiles the probe program around the product routines.</summary>
/// <param name="pDir">Scratch folder.</param>
/// <param name="pWhy">Receives the compiler output when the build fails.</param>
/// <returns>The probe exe, '' when it did not compile.</returns>
function BuildProbe(const pDir: string; out pWhy: string): string;
const
  METHOD_RX = '^procedure TLintOptionsFrame\.%s\(.*?^end;';
  READ_RX   = '^function TLintOptionsFrame\.ReadNamingPresets:.*?^end;';
begin
  pWhy:= '';
  var Src: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.LintOptionsFrame.pas'), TEncoding.ANSI);
  TFile.WriteAllText(TPath.Combine(pDir, 'PresetProbe.dpr'), string.Join(#13#10, [
    'program PresetProbe;', '{$APPTYPE CONSOLE}', 'uses System.SysUtils, System.IOUtils, System.JSON, System.Generics.Collections, DRagLint.Core.Encoding, DRagLint.Core.JsonFile, DragLint.Plugin.SettingsStamp;',
    'type', Cut(Src, 'TNamingPreset', '^  TNamingPreset = record.*?^  end;'),
    '  TLintOptionsFrame = class', '    function CfgPath: string;', '    procedure WriteNamingPreset(const APreset: TNamingPreset);',
    '    procedure DeleteNamingPreset(const AName: string);', '    function ReadNamingPresets: TArray<TNamingPreset>;',
    '    procedure ShowReadState(const pWhy: string);', '  end;',
    'const', Cut(Src, 'NAMING_PRESET_PARAMS', '^  NAMING_PRESET_PARAMS: array.*?\);'), '  PAGE_KEYS: TArray<string> = [''naming''];',
    'procedure TLintOptionsFrame.ShowReadState(const pWhy: string);', 'begin', '  if pWhy <> '''' then Writeln(''STATE '', pWhy);', 'end;',
    'function TLintOptionsFrame.CfgPath: string;', 'begin', '  Result:= ParamStr(1);', 'end;',
    Cut(Src, 'WriteNamingPreset', Format(METHOD_RX, ['WriteNamingPreset'])),
    Cut(Src, 'DeleteNamingPreset', Format(METHOD_RX, ['DeleteNamingPreset'])),
    Cut(Src, 'ReadNamingPresets', READ_RX),
    '// args: <json file> read  |  <json file> delete <name>  |  <json file> write <name> <value 1> .. <value 8>',
    'begin', '  var F: TLintOptionsFrame:= TLintOptionsFrame.Create;', '  if ParamStr(2) = ''delete'' then F.DeleteNamingPreset(ParamStr(3))',
    '  else if ParamStr(2) = ''read'' then Writeln(''PRESETS '', Length(F.ReadNamingPresets))', '  else', '  begin',
    '    var P: TNamingPreset;', '    P.Name:= ParamStr(3);', '    for var I: Integer:= 0 to 7 do P.Values[I]:= ParamStr(4 + I);', '    F.WriteNamingPreset(P);', '  end;',
    '  F.Free;', 'end.', '']), TEncoding.ASCII);
  var B: TDLProcResult:= TT4eDcc.Dcc64(pDir, 'PresetProbe.dpr', '-NSSystem;Winapi -U"' + TDLPaths.Repo('src\core') + ';' + TDLPaths.Repo('src\delphi-plugin') + '"');
  Result:= TPath.Combine(pDir, 'bin\PresetProbe.exe');
  if not TFile.Exists(Result) then
  begin
    pWhy:= B.Both;
    Result:= '';
  end;
end;

/// <summary>Reads and deletes a preset while this process holds the file.</summary>
procedure CheckHeld(const pProbe: string; pFx: TC4Fx; pRec: TC4Rec);
begin
  var Path: string:= pFx.P('held.json');
  TFile.WriteAllText(Path, PRESETS_SEED, TEncoding.ASCII);
  var Free: string:= TDLProcess.Run(pProbe, [Path, 'read'], pFx.Work).Both;
  pRec.Add(IDS[22], Free.Contains('PRESETS 1') and not Free.Contains('STATE'), Free);
  var Holder: TFileStream:= TFileStream.Create(Path, fmOpenRead or fmShareExclusive);
  try
    var Read: string:= TDLProcess.Run(pProbe, [Path, 'read'], pFx.Work).Both;
    pRec.Add(IDS[20], Read.Contains('STATE ') and Read.TrimRight.EndsWith('0'), Read);
    var Gone: TDLProcResult:= TDLProcess.Run(pProbe, [Path, 'delete', 'My'], pFx.Work);
    pRec.Add(IDS[21], Gone.ExitCode <> 0, Gone.Both);
  finally
    Holder.Free;
  end;
end;

/// <summary>Number of items of a JSON array child, 0 when absent.</summary>
function Cnt(pObj: TJSONValue; const pKey: string): Integer;
begin
  var A: TJSONValue:= (if pObj = nil then nil else pObj.FindValue(pKey));
  Result:= (if A is TJSONArray then TJSONArray(A).Count else 0);
end;

/// <summary>A string value at a dotted path (naming.presets[0].values.x), '' when absent.</summary>
function PresetVal(pRoot: TJSONValue; const pField: string): string;
begin
  var P: TJSONValue:= pRoot.FindValue('naming.presets');
  Result:= '';
  if (P is TJSONArray) and (TJSONArray(P).Count > 0) then
  begin
    var V: TJSONValue:= TJSONArray(P).Items[0].FindValue(pField);
    if V <> nil then
      Result:= V.Value;
  end;
end;

procedure TDLT4ds4NamingPresetsRoundtripTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TT4eDcc.Available then
  begin
    for var Id: string in IDS do
      FRec.Add(Id, True, 'SKIP: RAD Studio is not installed, the product routines cannot be compiled');
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4presets');
  try
    var Path: string:= Fx.P('presets.json');
    TFile.WriteAllText(Path, SEED, TEncoding.ASCII);
    var J: TJSONObject:= Load(Path);
    try
      FRec.Add(IDS[0], Cnt(J, 'rules') = 1, '');
      FRec.Add(IDS[1], J.FindValue('profiles.strict') <> nil, '');
    finally
      J.Free;
    end;
    var Why: string;
    var Probe: string:= BuildProbe(Fx.Work, Why);
    if Probe = '' then
      raise EInvalidOpException.Create('the product routines did not compile: ' + Why);
    TDLProcess.Run(Probe, [Path, 'write', 'My', 'p', 'F', 'T', 'E', 'I', 'P', 'PascalCase', 'PascalCase'], Fx.Work);
    var R: TJSONObject:= Load(Path);
    try
      FRec.Add(IDS[2], Cnt(R, 'naming.presets') = 1, '');
      FRec.Add(IDS[3], PresetVal(R, 'name') = 'My', '');
      FRec.Add(IDS[4], PresetVal(R, 'values.param_prefix') = 'p', '');
      FRec.Add(IDS[5], PresetVal(R, 'values.field_prefix') = 'F', '');
      FRec.Add(IDS[6], PresetVal(R, 'values.class_prefix') = 'T', '');
      FRec.Add(IDS[7], PresetVal(R, 'values.exception_prefix') = 'E', '');
      FRec.Add(IDS[8], PresetVal(R, 'values.interface_prefix') = 'I', '');
      FRec.Add(IDS[9], PresetVal(R, 'values.pointer_prefix') = 'P', '');
      FRec.Add(IDS[10], PresetVal(R, 'values.method_case') = 'PascalCase', '');
      FRec.Add(IDS[11], PresetVal(R, 'values.local_case') = 'PascalCase', '');
      FRec.Add(IDS[12], Cnt(R, 'rules') = 1, '');
      FRec.Add(IDS[13], R.FindValue('profiles.strict') <> nil, '');
    finally
      R.Free;
    end;
    // overwrite-by-name: the same name in another case replaces the entry
    TDLProcess.Run(Probe, [Path, 'write', 'my', 'A', 'F', 'T', 'E', 'I', 'P', 'PascalCase', 'PascalCase'], Fx.Work);
    var R2: TJSONObject:= Load(Path);
    try
      FRec.Add(IDS[14], Cnt(R2, 'naming.presets') = 1, '');
      FRec.Add(IDS[15], PresetVal(R2, 'values.param_prefix') = 'A', '');
      FRec.Add(IDS[16], Cnt(R2, 'rules') = 1, '');
    finally
      R2.Free;
    end;
    TDLProcess.Run(Probe, [Path, 'delete', 'MY'], Fx.Work);
    var R3: TJSONObject:= Load(Path);
    try
      FRec.Add(IDS[17], Cnt(R3, 'naming.presets') = 0, '');
      FRec.Add(IDS[18], Cnt(R3, 'rules') = 1, '');
      FRec.Add(IDS[19], R3.FindValue('profiles.strict') <> nil, '');
    finally
      R3.Free;
    end;
    CheckHeld(Probe, Fx, FRec);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4NamingPresetsRoundtripTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4NamingPresetsRoundtripTest.T1PresetCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PresetCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4NamingPresetsRoundtripTest);

end.
