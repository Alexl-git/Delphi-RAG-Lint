unit DRagLint.V280.FontSettings;

{ What a project says about the PCs it runs on, for the font rules of 2.8. Three keys at the top level of drag-lint-lint.json:
  "lowest_windows": 10 or 11, "office_installed": true or false, "allowed_fonts": names of fonts and font files, a * at the end is
  any rest. }

interface

uses
  DRagLint.Lint.Config // dl:unit DRagLint.Lint.Config accepted -- the names of the three settings
  ;

type
  /// <summary>The font settings of one run.</summary>
  TFontSettings = record
    /// <summary>True when every PC has Windows 11 or later.</summary>
    OnlyWindows11: Boolean;
    /// <summary>True when every PC has Office.</summary>
    HasOffice: Boolean;
    /// <summary>The names the project allows, lower case.</summary>
    Allowed: TArray<string>;
    /// <summary>Reads the settings.</summary>
    /// <param name="AConfig">The lint configuration of the run.</param>
    /// <returns>The settings; without the keys Windows 10, no Office, nothing allowed.</returns>
    class function Read(const AConfig: TLintConfig): TFontSettings; static;
    /// <summary>Does the project allow a font or a font file?</summary>
    /// <param name="AName">Font name, with or without Bold and Italic, or a file name; the folder of a file does not count.</param>
    /// <returns>True when a name of the list fits.</returns>
    function Allows(const AName: string): Boolean;
  end;

implementation

uses
  System.SysUtils
  , DRagLint.Report.FontOrigin
  ;

const
  ANY_REST = '*';
  WINDOWS_11 = '11';

class function TFontSettings.Read(const AConfig: TLintConfig): TFontSettings;
begin
  Result:= Default(TFontSettings);
  Result.OnlyWindows11:= AConfig.StringOption(STROPT_LOWEST_WINDOWS, '') = WINDOWS_11;
  Result.HasOffice:= SameText(AConfig.StringOption(STROPT_OFFICE_INSTALLED, ''), 'true');
  for var LName: string in AConfig.StringOption(STROPT_ALLOWED_FONTS, '').Split([#13, #10], TStringSplitOptions.ExcludeEmpty) do
    Result.Allowed:= Result.Allowed + [LowerCase(LName.Trim)];
end;

function TFontSettings.Allows(const AName: string): Boolean;
begin
  Result:= False;
  var LFull: string:= LowerCase(ExtractFileName(AName.Trim));
  var LFamily: string:= LowerCase(FontFamilyOf(AName));
  for var LItem: string in Allowed do
    if LItem.EndsWith(ANY_REST) then
      Result:= Result or LFull.StartsWith(LItem.TrimRight([ANY_REST]))
    else
      Result:= Result or (LFull = LItem) or (LFamily = LItem);
end;

end.
