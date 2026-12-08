unit DLT.T4ds4.NamingPresetsRoundtrip;

/// <summary>Twin of run_naming_presets_roundtrip.ps1: the naming.presets read-modify-write CONTRACT of drag-lint-lint.json (the format the IDE frame WriteNamingPreset / DeleteNamingPreset must satisfy): a new top-level naming object holding a presets array is added / overwritten by name (SameText, no duplicate) / deleted without dropping the sibling rules and profiles keys.</summary>
/// <remarks>20 runner checks -> 20 tests, 1:1 (ids = the runner Check messages). The runner never calls the engine (a pure read-modify-write model of the file format); the twin models the same RMW with System.JSON over a file in the scratch folder. No engine call. Category t4ds4.</remarks>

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
  System.IOUtils,
  System.JSON;

const
  IDS: array[0..19] of string = (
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
    'delete: sibling "profiles" key still preserved');
  SEED = '{ "rules": [ { "id": "naming-method-case", "enabled": true } ], "profiles": { "strict": { "rules": [] } } }';

/// <summary>Reads the file as a JSON object (the caller frees it).</summary>
function Load(const pPath: string): TJSONObject;
begin
  Result:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pPath, TEncoding.ASCII)) as TJSONObject;
end;

/// <summary>Writes the whole root back (the runner's ConvertTo-Json | Set-Content).</summary>
procedure Save(const pPath: string; pRoot: TJSONObject);
begin
  TFile.WriteAllText(pPath, pRoot.ToJSON, TEncoding.ASCII);
end;

/// <summary>One preset object { name, values{8 keys} } with the given param prefix.</summary>
function NewPreset(const pParamPrefix: string): TJSONObject;
begin
  var V: TJSONObject:= TJSONObject.Create;
  V.AddPair('param_prefix', pParamPrefix).AddPair('field_prefix', 'F').AddPair('class_prefix', 'T').AddPair('exception_prefix', 'E');
  V.AddPair('interface_prefix', 'I').AddPair('pointer_prefix', 'P').AddPair('method_case', 'PascalCase').AddPair('local_case', 'PascalCase');
  Result:= TJSONObject.Create;
  Result.AddPair('name', 'My').AddPair('values', V);
end;

/// <summary>The runner's rebuild: the presets array minus any entry named pName (case-insensitive).</summary>
function WithoutName(pPresets: TJSONArray; const pName: string): TJSONArray;
begin
  Result:= TJSONArray.Create;
  if pPresets <> nil then
    for var E: TJSONValue in pPresets do
      if not SameText(E.GetValue<string>('name'), pName) then
        Result.Add(E.Clone as TJSONObject);
end;

/// <summary>The runner's overwrite / delete step: rebuild presets minus any entry named My, append pAdd when given, re-serialize the WHOLE root.</summary>
procedure RewritePresets(const pPath: string; pAdd: TJSONObject);
begin
  var J: TJSONObject:= Load(pPath);
  try
    var Kept: TJSONArray:= WithoutName(J.FindValue('naming.presets') as TJSONArray, 'MY');
    if pAdd <> nil then
      Kept.Add(pAdd);
    (J.FindValue('naming') as TJSONObject).RemovePair('presets').Free;
    (J.FindValue('naming') as TJSONObject).AddPair('presets', Kept);
    Save(pPath, J);
  finally
    J.Free;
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
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4presets');
  try
    var Path: string:= Fx.P('presets.json');
    TFile.WriteAllText(Path, SEED, TEncoding.ASCII);
    var J: TJSONObject:= Load(Path);
    try
      FRec.Add(IDS[0], Cnt(J, 'rules') = 1, '');
      FRec.Add(IDS[1], J.FindValue('profiles.strict') <> nil, '');
      // WriteNamingPreset("My", [p,F,T,E,I,P,PascalCase,PascalCase]): reuse/create naming, set presets, re-serialize the WHOLE root
      var Naming: TJSONObject:= TJSONObject.Create;
      var Arr: TJSONArray:= TJSONArray.Create;
      Arr.Add(NewPreset('p'));
      Naming.AddPair('presets', Arr);
      J.AddPair('naming', Naming);
      Save(Path, J);
    finally
      J.Free;
    end;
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
    // overwrite-by-name: rebuild presets minus any same-name entry, then append
    RewritePresets(Path, NewPreset('A'));
    var R2: TJSONObject:= Load(Path);
    try
      FRec.Add(IDS[14], Cnt(R2, 'naming.presets') = 1, '');
      FRec.Add(IDS[15], PresetVal(R2, 'values.param_prefix') = 'A', '');
      FRec.Add(IDS[16], Cnt(R2, 'rules') = 1, '');
    finally
      R2.Free;
    end;
    // DeleteNamingPreset("My"): rebuild presets minus the named entry
    RewritePresets(Path, nil);
    var R3: TJSONObject:= Load(Path);
    try
      FRec.Add(IDS[17], Cnt(R3, 'naming.presets') = 0, '');
      FRec.Add(IDS[18], Cnt(R3, 'rules') = 1, '');
      FRec.Add(IDS[19], R3.FindValue('profiles.strict') <> nil, '');
    finally
      R3.Free;
    end;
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
