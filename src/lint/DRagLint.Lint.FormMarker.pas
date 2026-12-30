unit DRagLint.Lint.FormMarker;

/// <summary>Where the review of a finding in a form file is written. RAD Studio writes a .dfm / .fmx anew on every save and a comment
/// in it is no form text, so the dl:ok stands in the form's unit, on the declaration of the control: the field of the control, or the
/// line of the form class for the form itself. RAD Studio keeps the comments of both lines.</summary>

interface

uses
  System.Generics.Collections;

type
  /// <summary>Finds the declaration line for a line of a form file.</summary>
  /// <remarks>One instance serves a run: every form is read once. Not thread-safe.</remarks>
  TFormMarkerSites = class
  strict private
    FForms: TDictionary<string, TArray<Integer>>; { form file in lower case -> per line of its text the line in the unit; 0 = none }
  public
    /// <summary>Constructor. Nothing is read yet.</summary>
    constructor Create;
    /// <summary>Releases what was read.</summary>
    destructor Destroy; override;
    /// <summary>The place of the review of a finding in a form file.</summary>
    /// <param name="AForm">The file of the finding.</param>
    /// <param name="ALine">Its line, from 1; for a binary form the line of its text.</param>
    /// <param name="AUnit">Receives the unit beside the form; '' on False.</param>
    /// <param name="AUnitLine">Receives the line of the field of the innermost control that has one. A control without a field (it has
    /// no name, or belongs to a frame or to an ancestor of the form) is reviewed with the control around it, at last with the form,
    /// whose place is the line of its class. 0 on False.</param>
    /// <returns>False when the file is no form, or no unit with the form's class stands beside it.</returns>
    function Find(const AForm: string; ALine: Integer; out AUnit: string; out AUnitLine: Integer): Boolean;
    /// <summary>Whether a file is a form file by its extension (.dfm, .fmx, .xfm).</summary>
    /// <param name="AFile">The path.</param>
    /// <returns>True for a form file.</returns>
    class function IsForm(const AFile: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.IOUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.Core.Encoding,
  DRagLint.Core.FormText,
  DRagLint.Lint.ProjectChecks.Parse;

const
  HEADER_RX = '^\s*(?:object|inherited|inline)\s+(?:(\w+)\s*:\s*)?([\w.]+)';
  CLASS_RX  = '^\s*%s\s*=\s*class\b';
  FIELD_RX  = '^\s*((?:\w+\s*,\s*)*\w+)\s*:\s*[\w.]+\s*;';

constructor TFormMarkerSites.Create;
begin
  inherited Create;
  FForms:= TDictionary<string, TArray<Integer>>.Create;
end;

destructor TFormMarkerSites.Destroy;
begin
  FForms.Free;
  inherited;
end;

class function TFormMarkerSites.IsForm(const AFile: string): Boolean;
begin
  Result:= MatchText(ExtractFileExt(AFile), ['.dfm', '.fmx', '.xfm']);
end;

{ The lines of a text, whatever its line ends are. }
function LinesOfText(const AText: string): TArray<string>;
begin
  Result:= AText.Replace(#13#10, #10).Split([#10]);
end;

{ The fields that class AClass declares, lower-case name -> line; AClassLine is 0 when the unit has no such class. }
procedure ReadFields(const ALines: TArray<string>; const AClass: string; AFields: TDictionary<string, Integer>; out AClassLine: Integer);
begin
  AClassLine:= 0;
  var ClassRx: TRegEx:= TRegEx.Create(Format(CLASS_RX, [TRegEx.Escape(AClass)]), [roIgnoreCase]);
  var FieldRx: TRegEx:= TRegEx.Create(FIELD_RX);
  for var I: Integer:= 0 to High(ALines) do
    if AClassLine = 0 then
    begin
      if ClassRx.IsMatch(ALines[I]) and not ALines[I].TrimRight.EndsWith('class;', True) then
        AClassLine:= I + 1;
    end
    else
    begin
      if SameText(ALines[I].Replace(' ', '').Trim, 'end;') then Exit;
      var Field: TMatch:= FieldRx.Match(ALines[I]);
      if Field.Success then
        for var Name: string in Field.Groups[1].Value.Split([',']) do AFields.TryAdd(LowerCase(Name.Trim), I + 1);
    end;
end;

{ Per line of the text of form AForm the line of its declaration in AUnit; 0 = none. }
function SitesOf(const AForm, AUnit: string): TArray<Integer>;
begin
  var HeaderRx: TRegEx:= TRegEx.Create(HEADER_RX, [roIgnoreCase]);
  var Lines: TArray<string>:= LinesOfText(TSourceFile.DecodeText(ReadFormBytes(AForm), AForm));
  SetLength(Result, Length(Lines));
  var Open: TStack<Integer>:= TStack<Integer>.Create; { the place of every object and collection item that is open }
  var Fields: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var I: Integer:= 0 to High(Lines) do
    begin
      var Text: string:= Lines[I].Trim;
      var Header: TMatch:= HeaderRx.Match(Text);
      if Header.Success then
      begin
        var Place: Integer:= 0;
        if Open.Count > 0 then
        begin
          if not Fields.TryGetValue(LowerCase(Header.Groups[1].Value), Place) then Place:= Open.Peek;
        end
        else
        begin
          Fields.Clear;
          ReadFields(LinesOfText(StripPasCommentsKeepLayout(TSourceFile.ReadAllText(AUnit))), Header.Groups[2].Value, Fields, Place);
        end;
        Open.Push(Place);
      end
      else if SameText(Text, 'item') and (Open.Count > 0) then Open.Push(Open.Peek);
      if Open.Count = 0 then Continue;
      Result[I]:= Open.Peek;
      if MatchText(Text, ['end', 'end>']) then Open.Pop;
    end;
  finally
    Fields.Free;
    Open.Free;
  end;
end;

function TFormMarkerSites.Find(const AForm: string; ALine: Integer; out AUnit: string; out AUnitLine: Integer): Boolean;
begin
  AUnit    := '';
  AUnitLine:= 0;
  if not IsForm(AForm) then Exit(False);
  var Beside: string:= ChangeFileExt(AForm, '.pas');
  var Sites: TArray<Integer>;
  if not FForms.TryGetValue(LowerCase(AForm), Sites) then
  begin
    if TFile.Exists(AForm) and TFile.Exists(Beside) then Sites:= SitesOf(AForm, Beside);
    FForms.Add(LowerCase(AForm), Sites);
  end;
  if InRange(ALine, 1, Length(Sites)) then AUnitLine:= Sites[ALine - 1];
  Result:= AUnitLine > 0;
  if Result then AUnit:= Beside;
end;

end.
