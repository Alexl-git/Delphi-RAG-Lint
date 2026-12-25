unit DragLint.Plugin.SettingsLoss;

{ OPTSAVE27 (2.7): what a Save of the Lint rules page would take out of drag-lint-lint.json: members that the page does not
  show and its writer does not know. No list of names here that could drift from the writer: the writer writes a copy, and the
  copy is compared with the file. No ToolsAPI, no VCL here. }

interface

uses
  DRagLint.Lint.Config
  ;

/// <summary>The members of the settings file that a save would remove or empty.</summary>
/// <param name="pPath">drag-lint-lint.json; it is only read.</param>
/// <param name="pProfile">The profile that will be written; '' = the base settings.</param>
/// <param name="pConfig">What the page will write.</param>
/// <returns>Paths below the base settings or the profile, for example 'naming.presets', in the order of the file; nil when
/// nothing is lost.</returns>
/// <exception cref="ESettingsUnreadable">The file is there and cannot be read.</exception>
/// <remarks>Writes a copy into the temporary folder and deletes it.</remarks>
function MembersLostBySave(const pPath, pProfile: string; const pConfig: TLintConfig): TArray<string>;

/// <summary>The question before such a save.</summary>
/// <param name="pPath">The settings file.</param>
/// <param name="pProfile">The profile; '' = the base settings.</param>
/// <param name="pLost">The answer of MembersLostBySave, not empty.</param>
/// <returns>The text; Yes = save and lose them.</returns>
function LossQuestion(const pPath, pProfile: string; const pLost: TArray<string>): string;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.IOUtils
  , System.JSON
  , DRagLint.Core.Encoding
  , DRagLint.Lint.ConfigWriter
  ;

const
  KEY_SEVERITY   = 'severity';
  KEY_THRESHOLDS = 'thresholds';
  { Members the page itself takes out: the retired "autofix", and lists or texts that the user has emptied on the page. }
  TAKEN_OUT_ON_PURPOSE: array[0..3] of string = ('autofix', 'ifdef_allow', 'platform_divergent_allow',
    'params.index-possibly-out-of-range.exception_class');

{ The base settings or one profile of a settings text; nil when there is none. pRoot owns it and is freed by the caller. }
function PartOf(const pText, pProfile: string; out pRoot: TJSONValue): TJSONObject;
begin
  Result:= nil;
  pRoot:= TJSONObject.ParseJSONValue(pText);
  if pRoot is not TJSONObject then Exit;
  if pProfile = '' then Exit(TJSONObject(pRoot));
  var Profiles: TJSONValue:= TJSONObject(pRoot).GetValue('profiles');
  if (Profiles is TJSONObject) and (TJSONObject(Profiles).GetValue(pProfile) is TJSONObject) then
    Result:= TJSONObject(TJSONObject(Profiles).GetValue(pProfile));
end;

{ A severity that is no text and a threshold that is no whole number stay as a name but lose their value. }
function LosesItsValue(const pGroup: string; const pValue: TJSONValue): Boolean;
begin
  var Number: Integer;
  Result:= SameText(pGroup, KEY_SEVERITY) and (pValue is not TJSONString)
    or SameText(pGroup, KEY_THRESHOLDS) and not TryStrToInt(pValue.Value, Number);
end;

{ Path by path, pOld against pNew (nil = the whole object is gone). }
procedure Compare(const pOld, pNew: TJSONObject; const pGroup: string; var pLost: TArray<string>);
begin
  for var Pair: TJSONPair in pOld do
  begin
    var Path: string:= (if pGroup = '' then '' else pGroup + '.') + Pair.JsonString.Value;
    if MatchText(Path, TAKEN_OUT_ON_PURPOSE) then Continue;
    var Written: TJSONValue:= if pNew = nil then nil else pNew.GetValue(Pair.JsonString.Value);
    var Below: TArray<string>:= nil;
    if (Pair.JsonValue is TJSONObject) and ((Written = nil) or (Written is TJSONObject)) and not LosesItsValue(pGroup, Pair.JsonValue) then
    begin
      if TJSONObject(Pair.JsonValue).Count > 0 then
      begin
        Compare(TJSONObject(Pair.JsonValue), TJSONObject(Written), Path, Below);
        if (Written = nil) and (Below <> nil) then Below:= [Path]; { one name for an object that goes as a whole }
      end;
    end
    else if (Written = nil) or LosesItsValue(pGroup, Pair.JsonValue) then Below:= [Path];
    pLost:= pLost + Below;
  end;
end;

function MembersLostBySave(const pPath, pProfile: string; const pConfig: TLintConfig): TArray<string>;
begin
  Result:= nil;
  if not TFile.Exists(pPath) then Exit;
  var Before: string:= TSourceFile.ReadSettings(pPath);
  var OldRoot: TJSONValue:= nil;
  var NewRoot: TJSONValue:= nil;
  var Copied: string:= TPath.GetTempFileName;
  try
    var Old: TJSONObject:= PartOf(Before, pProfile, OldRoot);
    if Old = nil then Exit; { a new profile }
    TFile.WriteAllText(Copied, Before, TEncoding.UTF8);
    if pProfile = '' then TLintConfigWriter.SaveToFile(Copied, pConfig)
    else TLintConfigWriter.SaveToProfile(Copied, pProfile, pConfig);
    Compare(Old, PartOf(TSourceFile.ReadSettings(Copied), pProfile, NewRoot), '', Result);
  finally
    OldRoot.Free;
    NewRoot.Free;
    TFile.Delete(Copied);
  end;
end;

function LossQuestion(const pPath, pProfile: string; const pLost: TArray<string>): string;
begin
  Result:= 'Save would remove from ' + pPath + (if pProfile = '' then '' else ', profile ' + pProfile) + ': ' + string.Join(', ', pLost) + '.' +
    sLineBreak + sLineBreak + 'This page does not show them. To keep them, answer No and edit the file by hand. Save anyway?';
end;

end.