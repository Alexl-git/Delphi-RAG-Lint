unit DRagLint.FieldRepo.EventRegions;

{ drag-lint 2.9 -- lane FEV29-B: puts the regions with stored event code into a generated unit.

  A region is hashed as every DLFR region. One that was changed by hand is never replaced here unless the caller allows it. The
  declarations in the class are made from the methods that stand in the unit at the end, so a method a person kept or
  changed is still declared. }

interface

uses
  System.SysUtils;

const
  /// <summary>The last part of the id of a region that is not one event: declarations, methods on the row, the call in Save, the
  /// comment at the top.</summary>
  EVENT_REGION_DECL = 'Decl';
  EVENT_REGION_ROW = 'Row';
  EVENT_REGION_CALL = 'Call';
  EVENT_REGION_HEADER = 'Header';

type
  /// <summary>A unit the regions cannot be put into.</summary>
  EFevError = class(Exception);

  /// <summary>One region to write.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFevRegion = record
    /// <summary>The part of the id behind the prefix of the unit.</summary>
    Name: string;
    /// <summary>Whole lines.</summary>
    Content: string;
    /// <summary>Makes a region.</summary>
    /// <param name="pName">The part of the id behind the prefix.</param>
    /// <param name="pLines">The lines, without line ends.</param>
    /// <returns>The region.</returns>
    class function Make(const pName: string; const pLines: TArray<string>): TFevRegion; static;
  end;

  /// <summary>Asked for a region that was changed by hand.</summary>
  /// <param name="pId">The whole region id.</param>
  /// <returns>True = replace it.</returns>
  TFevMayReplace = reference to function(const pId: string): Boolean;

  /// <summary>The text of one unit and its event regions.</summary>
  /// <remarks>Works on the text only; not thread-safe.</remarks>
  TFevUnit = class  // dl:ok high-response@b036 -- FEV29-B: all operations on the event regions of one unit stand together; most calls are string functions
  strict private
    FText: string;
    FEol: string;
    FPrefix: string;
    FClass: string;
    FKept: TArray<string>;
    function PlaceOf(const pId: string): Integer;
    function LineStart(pPos: Integer): Integer;
    function LineEnd(pPos: Integer): Integer;
    function MatchPos(const pPattern: string; pFrom: Integer; pAtEnd: Boolean): Integer;
    procedure PutText(const pId, pRegionText: string);
    procedure Settle(const pWanted: TArray<string>; const pMayReplace: TFevMayReplace);
    function Declarations: string;
  public
    /// <summary>Takes a unit.</summary>
    /// <param name="pText">Its text.</param>
    /// <param name="pPrefix">The start of the region ids, e.g. `DEMO_ORDER.Event.`.</param>
    /// <param name="pClass">The class or interface that gets the declarations.</param>
    constructor Create(const pText, pPrefix, pClass: string);
    /// <summary>The ids of its event regions.</summary>
    /// <returns>Whole ids, in the order of the text.</returns>
    /// <exception cref="EFevError">The regions do not nest, or an id is there twice.</exception>
    function Ids: TArray<string>;
    /// <summary>The event regions that were changed by hand.</summary>
    /// <returns>Whole ids.</returns>
    /// <exception cref="EFevError">As Ids.</exception>
    function Edited: TArray<string>;
    /// <summary>Copies the event regions of an older text of the unit into this one, hash and all.</summary>
    /// <param name="pOldText">The older text.</param>
    /// <exception cref="EFevError">The older text cannot be read, or this one has no place for a region.</exception>
    procedure Carry(const pOldText: string);
    /// <summary>Makes the event regions agree with a list: writes, replaces and removes.</summary>
    /// <param name="pRegions">The regions that have to be there.</param>
    /// <param name="pMayReplace">Asked for each region changed by hand; nil = keep them all.</param>
    /// <exception cref="EFevError">The unit has no place for a region, or a region the others depend on was changed by hand and
    /// would have to change. The text is then as it was.</exception>
    /// <remarks>A region changed by hand is kept and named in Kept. A kept method stays declared.</remarks>
    procedure Apply(const pRegions: TArray<TFevRegion>; const pMayReplace: TFevMayReplace);
    /// <summary>Removes every event region.</summary>
    /// <exception cref="EFevError">One was changed by hand; the text is then as it was.</exception>
    procedure RemoveAll;
    /// <summary>The text without the event regions.</summary>
    /// <returns>The lines outside them.</returns>
    function WithoutRegions: string;
    /// <summary>The text of the event regions of one part of the unit.</summary>
    /// <param name="pInterface">True = the declarations, False = the other regions.</param>
    /// <returns>Their content.</returns>
    function Contents(pInterface: Boolean): string;
    /// <summary>The unit.</summary>
    property Text: string read FText write FText;
    /// <summary>The regions Apply kept because they were changed by hand.</summary>
    property Kept: TArray<string> read FKept;
  end;

implementation

uses
  System.StrUtils,
  System.RegularExpressions,
  DRagLint.FieldRepo.HandlersRegions;

const
  BLANK = ' ';
  DECL_INDENT = '    ';
  PAT_METHOD = '(?im)^[ \t]*((class[ \t]+)?(?:procedure|function))[ \t]+%s\.(\w+[^;(]*(?:\([^)]*\)[^;]*)?;)';
  PAT_DOC = '\A//[ \t]*([^\r\n]*)';
  PAT_CLASS_END = '(?ims)^[ \t]*%s\s*=\s*(?:class|interface)\s*\(.*?^[ \t]*end\s*;';
  PAT_END = '(?im)^[ \t]*(?:initialization|finalization)\b|^[ \t]*end\s*\.';
  PAT_UNIT = '(?im)^[ \t]*unit\s+[\w.]+\s*;';
  PAT_IMPLEMENTATION = '(?im)^[ \t]*implementation\b';
  ORM_KEY_REGION = '9K';

class function TFevRegion.Make(const pName: string; const pLines: TArray<string>): TFevRegion;
begin
  Result.Name := pName;
  Result.Content := string.Join(DLFR_CRLF, pLines) + DLFR_CRLF;
end;

constructor TFevUnit.Create(const pText, pPrefix, pClass: string);
begin
  inherited Create;
  FText := pText;
  FEol := EolOf(pText);
  FPrefix := pPrefix;
  FClass := pClass;
end;

function TFevUnit.LineStart(pPos: Integer): Integer;
begin
  Result := pPos;
  while (Result > 1) and (FText[Result - 1] <> #10) do
    Dec(Result);
end;

function TFevUnit.LineEnd(pPos: Integer): Integer;
begin
  Result := PosEx(#10, FText, pPos) + 1;
  if Result = 1 then
    Result := Length(FText) + 1;
end;

{ The start of the first match, or of its last line; 0 = none. Comments and strings do not count. }
function TFevUnit.MatchPos(const pPattern: string; pFrom: Integer; pAtEnd: Boolean): Integer;
var
  VScan: TPasScan;
  VMatch: TMatch;
begin
  VScan := ScanPascal(FText);
  VMatch := TRegEx.Match(Copy(VScan.Code, pFrom, MaxInt), pPattern);
  if not VMatch.Success then
    Exit(0);
  Result := pFrom + VMatch.Index - 1;
  if pAtEnd then
    Inc(Result, VMatch.Length - 1);
  Result := LineStart(Result);
  if VScan.IfDepthAt(Result) > 0 then
    raise EFevError.Create('the place for the event code is in a conditional part of the unit');
end;

{ Where a new region goes: the start of a line. }
function TFevUnit.PlaceOf(const pId: string): Integer;
var
  VName: string;
  VRegion: TDlfrRegion;
begin
  VName := pId.Substring(Length(FPrefix));
  if VName = EVENT_REGION_DECL then
    Result := MatchPos(Format(PAT_CLASS_END, [FClass]), 1, True)
  else if VName = EVENT_REGION_HEADER then
  begin
    Result := MatchPos(PAT_UNIT, 1, True);
    if Result > 0 then
      Result := LineEnd(Result);
  end
  else if VName = EVENT_REGION_CALL then
    Result := if FindOrmRegion(FText, ORM_KEY_REGION, VRegion) then LineStart(VRegion.Start.Start) else 0
  else
  begin
    Result := MatchPos(PAT_IMPLEMENTATION, 1, False);
    if Result > 0 then
      Result := MatchPos(PAT_END, Result, False);
  end;
  if Result = 0 then
    raise EFevError.Create('the unit has no place for region ' + pId);
end;

function TFevUnit.Ids: TArray<string>;
var
  VReason, VId: string;
  VSeen: TArray<string>;
begin
  Result := DlfrRegionIds(FText, FPrefix, VReason);
  if VReason <> '' then
    raise EFevError.Create(VReason);
  VSeen := nil;
  for VId in Result do
  begin
    if MatchText(VId, VSeen) then
      raise EFevError.Create('region ' + VId + ' is in the unit more than once');
    VSeen := VSeen + [VId];
  end;
end;

function TFevUnit.Edited: TArray<string>;
var
  VId, VReason: string;
  VRegion: TDlfrRegion;
begin
  Result := nil;
  for VId in Ids do
    case FindDlfrRegion(FText, VId, VRegion, VReason) of
      drsEdited: Result := Result + [VId];
      drsUnusable: raise EFevError.Create('region ' + VId + ': ' + VReason);
    end;
end;

{ Writes a region with its marker lines, over the one with the same id or at its place. '' removes it. }
procedure TFevUnit.PutText(const pId, pRegionText: string);
var
  VRegion: TDlfrRegion;
  VReason: string;
  VAt, VNext: Integer;
begin
  if FindDlfrRegion(FText, pId, VRegion, VReason) in [drsIntact, drsEdited] then
  begin
    VAt := LineStart(VRegion.Start.Start);
    VNext := LineEnd(VRegion.Finish.Start);
    { a removed method takes the blank line behind it along }
    if (pRegionText = '') and (Copy(FText, VNext, Length(FEol)) = FEol) and not EndsText('.' + EVENT_REGION_DECL, pId) then
      Inc(VNext, Length(FEol));
    FText := Copy(FText, 1, VAt - 1) + pRegionText + Copy(FText, VNext);
  end
  else if pRegionText <> '' then
  begin
    VAt := PlaceOf(pId);
    FText := Copy(FText, 1, VAt - 1) + pRegionText +
      (if MatchText(pId.Substring(Length(FPrefix)), [EVENT_REGION_DECL, EVENT_REGION_CALL]) then '' else FEol) + Copy(FText, VAt);
  end;
end;

procedure TFevUnit.Carry(const pOldText: string);
var
  VOld: TFevUnit;
  VId, VReason: string;
  VRegion: TDlfrRegion;
  VAt: Integer;
begin
  VOld := TFevUnit.Create(pOldText, FPrefix, FClass);
  try
    for VId in VOld.Ids do
    begin
      if FindDlfrRegion(pOldText, VId, VRegion, VReason) = drsUnusable then
        raise EFevError.Create('region ' + VId + ': ' + VReason);
      VAt := VOld.LineStart(VRegion.Start.Start);
      PutText(VId, Copy(pOldText, VAt, VOld.LineEnd(VRegion.Finish.Start) - VAt));
    end;
  finally
    VOld.Free;
  end;
end;

{ The methods of the event regions as the class declares them. }
function TFevUnit.Declarations: string;
var
  VId, VReason, VContent, VCode, VDoc: string;
  VRegion: TDlfrRegion;
  VMatch: TMatch;
begin
  Result := '  public' + FEol;
  for VId in Ids do
  begin
    FindDlfrRegion(FText, VId, VRegion, VReason);
    VContent := VRegion.Content(FText);
    VCode := ScanPascal(VContent).Code;
    for VMatch in TRegEx.Matches(VCode, Format(PAT_METHOD, [FClass])) do
    begin
      { the comment above the method is its summary }
      VDoc := '';
      for VReason in Copy(VContent, 1, VMatch.Index - 1).TrimRight.Split([#10]) do
        if not TRegEx.IsMatch(VReason, PAT_DOC) then
          VDoc := ''
        else if VDoc = '' then
          VDoc := TRegEx.Match(VReason, PAT_DOC).Groups[1].Value;
      if VDoc <> '' then
        Result := Result + DECL_INDENT + '/// <summary>' +
          VDoc.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;') + '</summary>' + FEol;
      Result := Result + DECL_INDENT + Copy(VContent, VMatch.Groups[1].Index, VMatch.Groups[1].Length) + BLANK +
        Copy(VContent, VMatch.Groups[3].Index, VMatch.Groups[3].Length) + (if VMatch.Groups[2].Length > 0 then ' static;' else '') + FEol;
    end;
  end;
end;

{ The regions nothing wants any more: removed, or kept when they were changed by hand. }
procedure TFevUnit.Settle(const pWanted: TArray<string>; const pMayReplace: TFevMayReplace);
var
  VId: string;
  VEdited: TArray<string>;
begin
  VEdited := Edited;
  for VId in Ids do
    if not MatchText(VId, pWanted) then
    begin
      if MatchText(VId, VEdited) and not (Assigned(pMayReplace) and pMayReplace(VId)) then
        FKept := FKept + [VId]
      else
        PutText(VId, '');
    end;
end;

procedure TFevUnit.Apply(const pRegions: TArray<TFevRegion>; const pMayReplace: TFevMayReplace);
var
  VBefore, VId, VContent: string;
  VWanted, VEdited: TArray<string>;
  VRegion: TFevRegion;
  VOwnDecl, VDone: Boolean;

  { a region every other one depends on: not changed by hand, or the same as before }
  procedure PutShared(const pId, pContent: string);
  var
    VOld: TDlfrRegion;
    VReason: string;
  begin
    if MatchText(pId, VEdited) and not (Assigned(pMayReplace) and pMayReplace(pId)) then
    begin
      FindDlfrRegion(FText, pId, VOld, VReason);
      if VOld.Content(FText) <> pContent then
        raise EFevError.Create('region ' + pId + ' was changed by hand and has to change with the stored events');
    end
    else
      PutText(pId, RenderDlfrRegion(pId, pContent, '', FEol));
  end;

begin
  VBefore := FText;
  FKept := nil;
  VOwnDecl := False;
  VDone := False;
  try
    VEdited := Edited;
    VWanted := [FPrefix + EVENT_REGION_DECL];
    for VRegion in pRegions do
      VWanted := VWanted + [FPrefix + VRegion.Name];
    Settle(VWanted, pMayReplace);
    for VRegion in pRegions do
    begin
      VId := FPrefix + VRegion.Name;
      VOwnDecl := VOwnDecl or (VRegion.Name = EVENT_REGION_DECL);
      VContent := VRegion.Content.Replace(DLFR_CRLF, #10).Replace(#10, FEol);
      if MatchText(VRegion.Name, [EVENT_REGION_ROW, EVENT_REGION_CALL, EVENT_REGION_HEADER, EVENT_REGION_DECL]) then
        PutShared(VId, VContent)
      else if MatchText(VId, VEdited) and not (Assigned(pMayReplace) and pMayReplace(VId)) then
        FKept := FKept + [VId]
      else
        PutText(VId, RenderDlfrRegion(VId, VContent, '', FEol));
    end;
    { an interface gives its declarations itself }
    if not VOwnDecl then
      PutShared(FPrefix + EVENT_REGION_DECL, Declarations);
    VDone := True;
  finally
    if not VDone then
      FText := VBefore;
  end;
end;

procedure TFevUnit.RemoveAll;
var
  VEdited: TArray<string>;
  VId: string;
begin
  VEdited := Edited;
  if VEdited <> nil then
    raise EFevError.Create('region ' + VEdited[0] + ' was changed by hand');
  for VId in Ids do
    PutText(VId, '');
end;

function TFevUnit.WithoutRegions: string;
var
  VCopy: TFevUnit;
  VId: string;
begin
  VCopy := TFevUnit.Create(FText, FPrefix, FClass);
  try
    for VId in VCopy.Ids do
      VCopy.PutText(VId, '');
    Result := VCopy.Text;
  finally
    VCopy.Free;
  end;
end;

function TFevUnit.Contents(pInterface: Boolean): string;
var
  VId, VReason: string;
  VRegion: TDlfrRegion;
  VParts: TArray<string>;
begin
  VParts := nil;
  for VId in Ids do
    if SameText(VId, FPrefix + EVENT_REGION_DECL) = pInterface then
    begin
      FindDlfrRegion(FText, VId, VRegion, VReason);
      VParts := VParts + [VRegion.Content(FText)];
    end;
  Result := string.Join('', VParts);
end;

end.
