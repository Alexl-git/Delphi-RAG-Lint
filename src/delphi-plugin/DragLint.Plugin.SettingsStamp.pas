unit DragLint.Plugin.SettingsStamp;

{ OPTSAVE27 (2.7): what a settings page of the plugin knows about the file it shows. A page takes a stamp when it loads and
  asks it before it saves, so it never replaces a file it did not read, a file of another project, or one that somebody
  changed since. No ToolsAPI, no VCL here. }

interface

type
  /// <summary>How the read of a settings file ended.</summary>
  TSettingsRead = (srFailed, srMissing, srRead);

  /// <summary>One settings file as it was at one moment: path, result of the read, hash of the bytes.</summary>
  /// <remarks>A value record. Take it BEFORE the page reads its values: a change in between then counts as a change.</remarks>
  TSettingsStamp = record
  strict private
    FPath  : string;
    FRead  : TSettingsRead;
    FDigest: string;
    FReason: string;
    FDamage: string;
  public
    /// <summary>Reads the file and remembers what it was.</summary>
    /// <param name="pPath">The settings file; '' = no project is open.</param>
    /// <returns>The stamp. An unreadable file gives a stamp that refuses every save, never an exception.</returns>
    /// <remarks>Waits about half a second for a file that another program holds.</remarks>
    class function Take(const pPath: string): TSettingsStamp; static;
    /// <summary>May the page write this file now?</summary>
    /// <param name="pTarget">The file the page would write; '' = no project is open.</param>
    /// <returns>'' = yes: it is the file of the stamp, it was read (or was not there) and it is still the same. Otherwise one
    /// sentence for the user that says what is different.</returns>
    function WhyNotToSave(const pTarget: string): string;
    /// <summary>True when the file was read, or was not there, and has no typing error: the page shows what is in it.</summary>
    /// <returns>False for a file that was held or is no valid JSON.</returns>
    function ShowsTheFile: Boolean;
  end;

/// <summary>The message of a page that did not save.</summary>
/// <param name="pWhy">The answer of TSettingsStamp.WhyNotToSave.</param>
/// <param name="pNext">What the user can do now, a sentence.</param>
/// <returns>The text: nothing was saved, why, what to do.</returns>
function NotSavedText(const pWhy, pNext: string): string;

implementation

uses
  System.SysUtils
  , System.Hash
  , System.IOUtils
  , System.JSON
  , DRagLint.Core.Encoding
  ;

{ What is wrong with the text of a settings file; '' for a JSON object and for a file with nothing in it. }
function DamageOf(const pBytes: TBytes): string;
begin
  Result:= '';
  try
    var Encoding: TEncoding:= nil;
    var Start: Integer:= TEncoding.GetBufferEncoding(pBytes, Encoding, TEncoding.UTF8);
    var Text: string:= Encoding.GetString(pBytes, Start, Length(pBytes) - Start);
    if Text.Trim = '' then Exit;
    var Root: TJSONValue:= TJSONObject.ParseJSONValue(Text, False, True);
    try
      if Root is not TJSONObject then Result:= 'it does not hold a JSON object';
    finally
      Root.Free;
    end;
  except
    on E: EJSONParseException do Result:= Format('typing error at line %d, column %d', [E.Line, E.Position]);
    on E: EJSONException do Result:= E.Message;
    on E: EEncodingError do Result:= 'it is not UTF-8 text';
  end;
end;

class function TSettingsStamp.Take(const pPath: string): TSettingsStamp;
begin
  Result:= Default(TSettingsStamp);
  Result.FPath:= pPath;
  Result.FRead:= srMissing;
  if (pPath = '') or not TFile.Exists(pPath) then Exit;
  try
    var Bytes: TBytes:= TSourceFile.ReadAllBytes(pPath);
    var Hash: THashSHA2:= THashSHA2.Create;
    Hash.Update(Bytes);
    Result.FDigest:= Hash.HashAsString;
    Result.FDamage:= DamageOf(Bytes);
    Result.FRead:= srRead;
  except
    on E: EInOutError do
    begin
      Result.FRead:= srFailed;
      Result.FReason:= SystemReason(E.Message);
    end;
  end;
end;

function TSettingsStamp.WhyNotToSave(const pTarget: string): string;  // dl:ok too-many-exit-points@cd5a -- REVIEWED 2026-12-25 OPTSAVE27: a list of reasons, the first that holds is the answer
begin
  Result:= '';
  if not SameText(pTarget, FPath) then
  begin
    if pTarget = '' then Exit('This page shows ' + FPath + ', and no project is open now.');
    if FPath = '' then Exit('This page was loaded when no project was open; the active project has its own settings in ' + pTarget + '.');
    Exit('This page shows ' + FPath + ', but the active project has its settings in ' + pTarget + '.');
  end;
  if pTarget = '' then Exit('No project is open.');
  if FRead = srFailed then Exit(FPath + ' could not be read when this page was loaded: ' + FReason);
  if FDamage <> '' then Exit(FPath + ' is damaged: ' + FDamage + '. Correct the file first.');
  var Now: TSettingsStamp:= Take(pTarget);
  if Now.FRead = srFailed then Exit(FPath + ' cannot be read at the moment: ' + Now.FReason);
  if (Now.FRead = srMissing) and (FRead = srRead) then Exit(FPath + ' was deleted since this page was loaded.');
  if (Now.FRead = srRead) and (FRead = srMissing) then Exit(FPath + ' was created by another program since this page was loaded.');
  if Now.FDigest <> FDigest then Exit(FPath + ' was changed by another program since this page was loaded.');
end;

function TSettingsStamp.ShowsTheFile: Boolean;
begin
  Result:= (FRead <> srFailed) and (FDamage = '');
end;

function NotSavedText(const pWhy, pNext: string): string;
begin
  Result:= 'Nothing was saved.' + sLineBreak + sLineBreak + pWhy + sLineBreak + sLineBreak + pNext;
end;

end.