unit DragLint.Plugin.SettingsStamp;

{ OPTSAVE27 (2.7), LOCK28 (2.8): what a settings page of the plugin or of DL Console knows about the file it shows. A page
  takes a stamp when it loads and asks it before it saves. So it never replaces a file it did not read or a file of another
  project, it keeps what another program changed elsewhere in the file, and it asks before it replaces a value that another
  program changed. No ToolsAPI, no VCL here. }

interface

type
  /// <summary>How the read of a settings file ended.</summary>
  TSettingsRead = (srFailed, srMissing, srRead);

  /// <summary>May a page write its values into the settings file?</summary>
  /// <remarks>svAsk: only when the user agrees, another program changed the same values.</remarks>
  TSaveVerdict = (svRefuse, svAsk, svWrite);

  /// <summary>One settings file as it was at one moment: path, result of the read, hash of the values the page shows.</summary>
  /// <remarks>A value record. Take it BEFORE the page reads its values: a change in between then counts as a change.</remarks>
  TSettingsStamp = record
  strict private
    FPath  : string;
    FRead  : TSettingsRead;
    FKeys  : TArray<string>;
    FDigest: string;
    FReason: string;
    FDamage: string;
  public
    /// <summary>Reads the file and remembers what it was.</summary>
    /// <param name="pPath">The settings file; '' = no project is open.</param>
    /// <param name="pKeys">The top-level members of the file that the page shows and writes.</param>
    /// <returns>The stamp. An unreadable file gives a stamp that refuses every save, never an exception.</returns>
    /// <remarks>Waits about half a second for a file that another program holds.</remarks>
    class function Take(const pPath: string; const pKeys: TArray<string>): TSettingsStamp; static;
    /// <summary>May the page write this file now?</summary>
    /// <param name="pTarget">The file the page would write; '' = no project is open.</param>
    /// <param name="pWhy">One sentence for the user that says what is different; '' for svWrite.</param>
    /// <returns>svWrite: it is the file of the stamp, it was read (or was not there), and the members the page writes are still
    /// the same; a change elsewhere in the file is kept by the writers. svAsk: another program changed those members.
    /// svRefuse: anything else.</returns>
    function Judge(const pTarget: string; out pWhy: string): TSaveVerdict;
    /// <summary>Why the page cannot show the file.</summary>
    /// <returns>'' when it shows it (ShowsTheFile); otherwise path and reason, with the program that holds the file when Windows
    /// tells it, or line and column of a typing error.</returns>
    function WhyNotShown: string;
    /// <summary>True when the file was read, or was not there, and has no typing error: the page shows what is in it.</summary>
    /// <returns>False for a file that was held or is no valid JSON.</returns>
    function ShowsTheFile: Boolean;
  end;

/// <summary>The message of a page that did not save.</summary>
/// <param name="pWhy">The sentence of TSettingsStamp.Judge.</param>
/// <param name="pNext">What the user can do now, a sentence.</param>
/// <returns>The text: nothing was saved, why, what to do.</returns>
function NotSavedText(const pWhy, pNext: string): string;

/// <summary>The question for svAsk.</summary>
/// <param name="pWhy">The sentence of TSettingsStamp.Judge.</param>
/// <returns>The text; Yes = replace the values of the other program by those of the page.</returns>
function ReplaceQuestion(const pWhy: string): string;

implementation

uses
  System.SysUtils
  , System.Hash
  , System.IOUtils
  , System.JSON
  , DRagLint.Core.Encoding
  , DragLint.Plugin.FileHolder
  ;

{ The hash of the members pKeys of a settings object, in the order of pKeys. A member that is not there and an empty one
  have the same hash: the writers add empty lists. }
function DigestOf(const pRoot: TJSONObject; const pKeys: TArray<string>): string;
begin
  var Text: string:= '';
  for var Key: string in pKeys do
  begin
    var Value: TJSONValue:= if pRoot = nil then nil else pRoot.GetValue(Key);
    var Json: string:= if Value = nil then '' else Value.ToJSON;
    if (Json <> '') and (Json <> '[]') and (Json <> '{}') then Text:= Text + Key + ':' + Json + #10;
  end;
  Result:= THashSHA2.GetHashString(Text);
end;

{ What is wrong with the text of a settings file; '' for a JSON object and for a file with nothing in it. pDigest: see DigestOf. }
function DamageOf(const pBytes: TBytes; const pKeys: TArray<string>; var pDigest: string): string;
begin
  Result:= '';
  try
    var Encoding: TEncoding:= nil;
    var Start: Integer:= TEncoding.GetBufferEncoding(pBytes, Encoding, TEncoding.UTF8);
    var Text: string:= Encoding.GetString(pBytes, Start, Length(pBytes) - Start);
    if Text.Trim = '' then Exit;
    var Root: TJSONValue:= TJSONObject.ParseJSONValue(Text, False, True);
    try
      if Root is not TJSONObject then Result:= 'it does not hold a JSON object'
      else pDigest:= DigestOf(TJSONObject(Root), pKeys);
    finally
      Root.Free;
    end;
  except
    on E: EJSONParseException do Result:= Format('typing error at line %d, column %d', [E.Line, E.Position]);
    on E: EJSONException do Result:= E.Message;
    on E: EEncodingError do Result:= 'it is not UTF-8 text';
  end;
end;

class function TSettingsStamp.Take(const pPath: string; const pKeys: TArray<string>): TSettingsStamp;
begin
  Result:= Default(TSettingsStamp);
  Result.FPath:= pPath;
  Result.FKeys:= pKeys;
  Result.FDigest:= DigestOf(nil, pKeys);
  Result.FRead:= srMissing;
  if (pPath = '') or not TFile.Exists(pPath) then Exit;
  try
    var Bytes: TBytes:= TSourceFile.ReadAllBytes(pPath);
    Result.FDamage:= DamageOf(Bytes, pKeys, Result.FDigest);
    Result.FRead:= srRead;
  except
    on E: EInOutError do
    begin
      Result.FRead:= srFailed;
      var Holder: string:= ProgramsHolding(pPath);
      Result.FReason:= if Holder <> '' then 'it is open in ' + Holder else SystemReason(E.Message);
    end;
  end;
end;

{ '' when pTarget is the file of the stamp, otherwise what is different. }
function OtherFile(const pShown, pTarget: string): string;
begin
  Result:= '';
  if SameText(pTarget, pShown) then Exit(if pTarget = '' then 'No project is open.' else '');
  if pTarget = '' then Exit('This page shows ' + pShown + ', and no project is open now.');
  if pShown = '' then Exit('This page was loaded when no project was open; the active project has its own settings in ' + pTarget + '.');
  Result:= 'This page shows ' + pShown + ', but the active project has its settings in ' + pTarget + '.';
end;

function TSettingsStamp.Judge(const pTarget: string; out pWhy: string): TSaveVerdict;
begin
  Result:= svRefuse;
  pWhy:= OtherFile(FPath, pTarget);
  if pWhy = '' then pWhy:= WhyNotShown;
  if pWhy <> '' then Exit;
  var Now: TSettingsStamp:= Take(pTarget, FKeys);
  pWhy:= Now.WhyNotShown;
  if pWhy <> '' then Exit;
  if Now.FDigest = FDigest then Exit(svWrite);
  Result:= svAsk;
  pWhy:= FPath + (if Now.FRead = srMissing then ' was deleted' else if FRead = srMissing then ' was created by another program'
    else ' was changed by another program, in values that this page shows,') + ' since this page was loaded.';
end;

function TSettingsStamp.WhyNotShown: string;
begin
  Result:= '';
  if FRead = srFailed then Result:= FPath + ' could not be read: ' + FReason + '.'
  else if FDamage <> '' then Result:= FPath + ' is damaged: ' + FDamage + '. Correct the file first.';
end;
function TSettingsStamp.ShowsTheFile: Boolean;
begin
  Result:= (FRead <> srFailed) and (FDamage = '');
end;

function NotSavedText(const pWhy, pNext: string): string;
begin
  Result:= 'Nothing was saved.' + sLineBreak + sLineBreak + pWhy + sLineBreak + sLineBreak + pNext;
end;

function ReplaceQuestion(const pWhy: string): string;
begin
  Result:= pWhy + sLineBreak + sLineBreak +
    'Save the values of this page all the same? Yes replaces them; the rest of the file stays as it is. No saves nothing.';
end;

end.
