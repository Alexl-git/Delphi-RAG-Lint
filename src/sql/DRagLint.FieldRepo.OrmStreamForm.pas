unit DRagLint.FieldRepo.OrmStreamForm;

{ 2.7 ORMBIN27: the ORM generator without the MStreams form. The generator writes both stream forms of an object; the functions
  here turn that text into the binary form only -- the same way for a unit the generator has just written and for one that
  exists, so the two cannot differ. Hand code is never removed: a method or a unit that holds any is left as it is and named. }

interface

uses
  System.Classes,
  DRagLint.FieldRepo.OrmUses,  // dl:unit DRagLint.FieldRepo.OrmUses accepted -- the resolver type and the mark of a file question belong together
  DRagLint.FieldRepo.Schema;

const
  /// <summary>The DL_META key of the stored --stream-form value; '' = none stored: new units are binary, existing ones keep
  /// their form (2.10; it was both before).</summary>
  ORM_STREAM_FORM_META_KEY = 'stream_form';
  /// <summary>The DL_META key of the stored --base-units value; '' = off.</summary>
  ORM_BASE_UNITS_META_KEY = 'base_units';
  /// <summary>The DL_META key of the stored --begin-end value; '' = off.</summary>
  ORM_BEGIN_END_META_KEY = 'begin_end';
  /// <summary>First line of the routine through which a test unit sends an object with Writer and Reader (2.17).</summary>
  ORM_MSTREAMS_HELPER = '{ sends pFrom through Writer and Reader into pTo; the result is the number of bytes Reader left }';
  /// <summary>The --stream-form value that writes both stream forms (the default until 2.9).</summary>
  ORM_STREAM_FORM_BOTH = 'both';
  /// <summary>The --stream-form value that writes the binary form only; the form of new units when a run names none (2.10).</summary>
  ORM_STREAM_FORM_BINARY = 'binary';
  /// <summary>The --base-units value that writes the public base units.</summary>
  ORM_BASE_UNITS_ON = 'on';
  /// <summary>The --base-units value that writes none (the default).</summary>
  ORM_BASE_UNITS_OFF = 'off';
  /// <summary>Unit (and file stem) of the field / parameter helpers of the _SERVER units in the binary form.</summary>
  ORM_FIELD_HELPER_UNIT = 'uMicFieldHelpers';

type
  /// <summary>Raised when the options contradict each other or the base units of the project do not fit the binary form.</summary>
  EOrmFormError = class(ERepoError);

  /// <summary>What a generator run leaves out or adds. ofoBinaryObjects: the row classes have no Writer / Reader.
  /// ofoBinaryServices: the data services send the binary form and take their helpers from uMicFieldHelpers. ofoPublicBase: the
  /// public base units are written when absent, and the services need no Spring4D. ofoKeepOld: neither the run nor the repository
  /// names a form, so update-orm leaves each existing unit in the form it has. ofoBeginEnd: one statement behind then, else and do
  /// stands between begin and end (2.11). ofoNewKey: Save of a _CLIENT unit takes the key 0 of a new row and gets the key from the reply
  /// (2.12). ofoListDelete: the _SERVER units get List and Delete (2.14, gen-dataservice only). ofoFieldLabels: the properties of the row
  /// classes carry their labels as attributes; ofoNoFieldLabels: none does; neither: update-orm leaves each unit as it is (2.16). ofoRowLock: the
  /// _SERVER units get the lock on a record, List and Delete with it (2.17, gen-dataservice only).</summary>
  TOrmFormOption = (ofoBinaryObjects, ofoBinaryServices, ofoPublicBase, ofoKeepOld, ofoBeginEnd, ofoNewKey, ofoListDelete, ofoFieldLabels,
    ofoNoFieldLabels, ofoRowLock);
  /// <summary>The options of one run; [] = the output of 2.6.</summary>
  TOrmFormOptions = set of TOrmFormOption;

  /// <summary>What a conversion did to one unit.</summary>
  TOrmFormNotes = record
    /// <summary>One line per thing removed or rewritten.</summary>
    Done: TArray<string>;
    /// <summary>One 'REFUSED, ...' line per thing left in the old form because of hand code.</summary>
    Refused: TArray<string>;
  end;

/// <summary>The options of a run from the two command line values or settings.</summary>
/// <param name="pStreamForm">both, services or binary; '' = binary, and with pBaseUnits off also ofoKeepOld.</param>
/// <param name="pBaseUnits">on or off; '' = off.</param>
/// <returns>The options.</returns>
/// <exception cref="EOrmFormError">An unknown value, or base units together with another form than binary.</exception>
function OrmFormOptions(const pStreamForm, pBaseUnits: string): TOrmFormOptions;

/// <summary>The options update-orm uses for one existing unit.</summary>
/// <param name="pClassText">The text of the row class unit of the table; '' = there is none.</param>
/// <param name="pUnitText">The text of the unit itself (interface, class, client or server unit).</param>
/// <param name="pForm">The options of the run.</param>
/// <returns>pForm when it has no ofoKeepOld. Else the form the units are in: the row class counts as old while it has Writer or
/// Reader, or no BinWrite yet; a unit is old for the services while it names MStreams or its stream class and not the binary
/// form, and follows the row class when it names neither. Comments and strings do not count.</returns>
function OrmKeptForm(const pClassText, pUnitText: string; pForm: TOrmFormOptions): TOrmFormOptions;

/// <summary>True when a unit still holds the older stream form.</summary>
/// <param name="pText">The text of the unit.</param>
/// <returns>True when its code names MStreams or its stream class, outside of comments and strings.</returns>
function OrmHoldsOldForm(const pText: string): Boolean;

/// <summary>The units of a folder that still hold the older stream form.</summary>
/// <param name="pDir">The folder; '' or a missing one gives nothing.</param>
/// <param name="pLeftOut">Full paths of the units that do not count: those the run writes.</param>
/// <returns>Their full paths; only names of generated units (u.. and i..) are read.</returns>
function OrmOldFormUnits(const pDir: string; const pLeftOut: TArray<string>): TArray<string>;

/// <summary>A row class unit without the MStreams methods Writer and Reader.</summary>
/// <param name="pText">The unit with regions 18 / 19 in place.</param>
/// <param name="pClass">The class, Tmc&lt;TABLE&gt;.</param>
/// <param name="pKeptRegions">Ids of the regions kept because of hand code.</param>
/// <param name="pNotes">Receives what was removed, or why nothing was.</param>
/// <returns>pText without the declarations (with their machine-written documentation) and the bodies of both methods; pText
/// itself when it has neither, or when one of them holds or is documented by hand code, when a region of theirs is kept, or
/// when the class has no BinWrite / BinRead: both methods stay or go together.</returns>
function OrmBinaryObjectText(const pText, pClass: string; const pKeptRegions: TArray<string>; out pNotes: TOrmFormNotes): string;

/// <summary>A data service unit that sends the object with WriteTo / ReadFrom in the binary form.</summary>
/// <param name="pText">A _CLIENT unit, uMicClientDataService, or any other unit (which comes back unchanged).</param>
/// <param name="pForm">The options of the run; ofoBeginEnd brackets the new lines.</param>
/// <param name="pNotes">Receives what was rewritten, or why nothing was.</param>
/// <returns>The unit; pText itself when it streams nothing or its stream code is not the generated one.</returns>
function OrmBinaryServiceText(const pText: string; pForm: TOrmFormOptions; out pNotes: TOrmFormNotes): string;

/// <summary>A generated unit without Spring4D and without the names of the project the generator was written for.</summary>
/// <param name="pText">A unit the generator has just written.</param>
/// <returns>The unit.</returns>
function OrmPublicText(const pText: string): string;

/// <summary>Removes the MStreams test from a gen-orm-tests unit.</summary>
/// <param name="pLines">The unit, before its review markers get their hashes.</param>
procedure OrmTestWithoutMStreams(pLines: TStrings);

/// <summary>Refuses the binary form when the base units of the project cannot take it.</summary>
/// <param name="pDirs">The folders of the run; the folder above each is searched too.</param>
/// <param name="pForm">The options of the run.</param>
/// <param name="pResolver">The index; asked for the file of a base unit none of the folders holds (2.11). nil = none.</param>
/// <exception cref="EOrmFormError">TMicObjectBase still declares Writer / Reader abstract, or IMicObject has no WriteTo /
/// ReadFrom. A base unit found neither in the folders nor in the index is not checked.</exception>
procedure CheckOrmFormBase(const pDirs: TArray<string>; pForm: TOrmFormOptions; const pResolver: TOrmUnitResolver);

/// <summary>The base units CheckOrmFormBase could not check.</summary>
/// <param name="pDirs">The folders of the run.</param>
/// <param name="pForm">The options of the run.</param>
/// <param name="pResolver">As CheckOrmFormBase.</param>
/// <returns>One line for the output that names the units and what they must have; '' = both found, or the form needs neither.</returns>
function OrmFormBaseUnchecked(const pDirs: TArray<string>; pForm: TOrmFormOptions; const pResolver: TOrmUnitResolver): string;

/// <summary>The file of a unit in the folders of a run or the folder above each.</summary>
/// <param name="pUnit">The unit name.</param>
/// <param name="pDirs">The folders; '' is skipped.</param>
/// <returns>The full path; '' = in none of them.</returns>
function OrmBaseUnitFile(const pUnit: string; const pDirs: TArray<string>): string;

/// <summary>The hand code in a folder that calls Writer or Reader of a generated class.</summary>
/// <param name="pDir">The folder; '' gives nothing.</param>
/// <param name="pTables">The tables of the run, as they stand in Imc&lt;TABLE&gt; / Tmc&lt;TABLE&gt;.</param>
/// <param name="pPlanned">Full paths of the units the run writes; they are not searched.</param>
/// <returns>One 'hand code &lt;file&gt;(&lt;line&gt;): ...' line per call, in a unit that names a class or interface of a table.</returns>
function OrmStreamCallers(const pDir: string; const pTables, pPlanned: TArray<string>): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.OrmUnitSet;  // dl:ok uses-global-census@0f06 -- REVIEWED 2026-12-28 v311 ORM311: the hand-code line prefix belongs to the unit that writes those lines

const
  OLD_STREAM = 'TABZMemoryStream';
  OBJECT_BASE_UNIT = 'uMicObjectBase';
  INTERFACE_UNIT = 'IuMicObject';
  PASCAL_EXT = '.PAS';
  METHODS: array [0 .. 1] of string = ('Writer', 'Reader');
  METHOD_REGIONS: array [0 .. 1] of string = ('10', '11');
  WAY_OUT = 'move it into BinWrite / BinRead of a descendant or delete it, and run again';
  PAT_OLD_UNIT = '(?i)\b(?:MStreams|' + OLD_STREAM + ')\b';

type
  { a part of a text: the first character and the one behind the last (1-based) }
  TSpan = record
    First: Integer;
    Behind: Integer;
  end;

function LineOf(const pText: string; pAt: Integer): Integer;
begin
  Result:= 1 + pText.Substring(0, pAt - 1).CountChar(#10);
end;

{ the start of the line of pAt }
function LineStart(const pText: string; pAt: Integer): Integer;
begin
  Result:= pAt;
  while (Result > 1) and (pText[Result - 1] <> #10) do
    Dec(Result);
end;

{ the start of the next line, or behind the text }
function NextLine(const pText: string; pAt: Integer): Integer;
begin
  Result:= PosEx(#10, pText, pAt);
  Result:= if Result = 0 then Length(pText) + 1 else Result + 1;
end;

function SpanText(const pText: string; const pSpan: TSpan): string;
begin
  Result:= Copy(pText, pSpan.First, pSpan.Behind - pSpan.First);
end;

procedure Refuse(var pNotes: TOrmFormNotes; const pWhy: string);
begin
  pNotes.Refused:= pNotes.Refused + [pWhy];
end;

function OrmFormOptions(const pStreamForm, pBaseUnits: string): TOrmFormOptions;
const
  FORM_NAMES: array [0 .. 2] of string = (ORM_STREAM_FORM_BOTH, 'services', ORM_STREAM_FORM_BINARY);
  FORMS: array [0 .. 2] of TOrmFormOptions = ([], [ofoBinaryServices], [ofoBinaryServices, ofoBinaryObjects]);
begin
  if (pBaseUnits <> '') and not MatchText(pBaseUnits, [ORM_BASE_UNITS_ON, ORM_BASE_UNITS_OFF]) then
    raise EOrmFormError.CreateFmt('--base-units takes %s or %s, not %s', [ORM_BASE_UNITS_ON, ORM_BASE_UNITS_OFF, pBaseUnits]);
  var Public0: Boolean:= SameText(pBaseUnits, ORM_BASE_UNITS_ON);
  var Name: string:= if pStreamForm <> '' then pStreamForm else ORM_STREAM_FORM_BINARY;
  var Index: Integer:= IndexText(Name, FORM_NAMES);
  if Index < 0 then
    raise EOrmFormError.CreateFmt('--stream-form takes both, services or binary, not %s', [pStreamForm]);
  Result:= FORMS[Index];
  if Public0 and not SameText(Name, ORM_STREAM_FORM_BINARY) then
    raise EOrmFormError.CreateFmt('--base-units on needs --stream-form binary (it is %s): the public base units have no Writer / Reader', [Name]);
  if Public0 then
    Include(Result, ofoPublicBase)
  else if pStreamForm = '' then
    Include(Result, ofoKeepOld);
end;

function OrmHoldsOldForm(const pText: string): Boolean;
begin
  { most units name neither: the scan for comments and strings is for the others }
  Result:= TRegEx.IsMatch(pText, PAT_OLD_UNIT) and TRegEx.IsMatch(CodeOnly(pText), PAT_OLD_UNIT);
end;

function OrmKeptForm(const pClassText, pUnitText: string; pForm: TOrmFormOptions): TOrmFormOptions;
var
  OldObject: Boolean;
  OldService: Boolean;
begin
  if ofoKeepOld not in pForm then
    Exit(pForm);
  if pClassText = '' then
    OldObject:= OrmHoldsOldForm(pUnitText)
  else
  begin
    var Code: string:= CodeOnly(pClassText);
    OldObject:= TRegEx.IsMatch(Code, '(?i)\bfunction\s+(?:\w+\s*\.\s*)?(?:Writer|Reader)\s*\([^)]*\b' + OLD_STREAM + '\b') or
      not TRegEx.IsMatch(Code, '(?i)\bprocedure\s+BinWrite\b');
  end;
  OldService:= not TRegEx.IsMatch(CodeOnly(pUnitText), '(?i)\b(?:msfBinary|' + ORM_FIELD_HELPER_UNIT + ')\b') and
    (OldObject or OrmHoldsOldForm(pUnitText));
  Result:= pForm * [ofoBeginEnd, ofoNewKey, ofoFieldLabels, ofoNoFieldLabels];
  if not OldObject then
    Include(Result, ofoBinaryObjects);
  if not OldService then
    Include(Result, ofoBinaryServices);
end;

function OrmOldFormUnits(const pDir: string; const pLeftOut: TArray<string>): TArray<string>;
begin
  Result:= nil;
  if (pDir = '') or not TDirectory.Exists(pDir) then
    Exit;
  for var FileName: string in TDirectory.GetFiles(pDir, '*' + PASCAL_EXT) do
    if CharInSet(TPath.GetFileName(FileName)[1], ['u', 'U', 'i', 'I']) and not MatchText(FileName, pLeftOut) and
      OrmHoldsOldForm(ReadSourceFileText(FileName)) then
      Result:= Result + [FileName];
end;

{ the /// block above the line pAt starts; First = Behind when there is none }
function DocBlockAbove(const pText: string; pAt: Integer): TSpan;
var
  Above: Integer;
begin
  Result.First:= pAt;
  Result.Behind:= pAt;
  while Result.First > 1 do
  begin
    Above:= LineStart(pText, Result.First - 1);
    if not Copy(pText, Above, Result.First - Above).TrimLeft.StartsWith('///') then
      Break;
    Result.First:= Above;
  end;
end;

{ True when drag-lint wrote the whole block (autodoc): nothing but its marked parts and the tags around them }
function IsMachineDoc(const pBlock: string): Boolean;
var
  Rest: string;
begin
  Rest:= TRegEx.Replace(pBlock, '(?is)<!-- drag-lint:auto BEGIN -->.*?<!-- drag-lint:auto END -->', '');
  Rest:= TRegEx.Replace(Rest, '(?im)^.*<!-- drag-lint:auto\b.*$', '');
  Rest:= TRegEx.Replace(Rest, '(?i)</?remarks>|///', '');
  Result:= Rest.Trim = '';
end;

{ the lines of the declaration of pMethod in the class, its documentation included; First = 0 when there is none }
function DeclSpan(const pText, pCode, pMethod: string; var pNotes: TOrmFormNotes): TSpan;
var
  M: TMatch;
  Doc: TSpan;
begin
  Result:= Default(TSpan);
  M:= TRegEx.Match(pCode, '(?im)^[ \t]*function[ \t]+' + pMethod + '\s*\([^)]*' + OLD_STREAM + '\s*\)\s*:\s*boolean\s*;\s*override\s*;');
  if not M.Success then
    Exit;
  Result.First:= M.Index;
  Result.Behind:= NextLine(pText, M.Index + M.Length);
  var Tail: string:= Copy(pText, M.Index + M.Length, Result.Behind - M.Index - M.Length).Trim;
  if Tail <> '' then
    Refuse(pNotes, Format('line %d, behind the declaration of %s: %s', [LineOf(pText, M.Index), pMethod, Tail]));
  Doc:= DocBlockAbove(pText, M.Index);
  if IsMachineDoc(SpanText(pText, Doc)) then
    Result.First:= Doc.First
  else
    Refuse(pNotes, Format('line %d: documentation of %s written by hand', [LineOf(pText, Doc.First), pMethod]));
end;

{ the first line of pSpan that has a character, for a message }
function FirstLine(const pText: string; const pSpan: TSpan): string;
var
  Body: string;
  Skipped: Integer;
begin
  Body:= SpanText(pText, pSpan);
  Skipped:= Length(Body) - Length(Body.TrimLeft);
  Result:= Format('line %d: %s', [LineOf(pText, pSpan.First + Skipped), Body.Trim.Split([#13, #10])[0].Trim]);
end;

{ the lines of the body of pClass.pMethod; First = 0 when there is none. What is not the generated frame around the region is
  hand code }
function BodySpan(const pText, pCode, pClass: string; pMethod: Integer; var pNotes: TOrmFormNotes): TSpan;
const
  PAT_VARS = '(?is)\A\s*(?:var\b(?:\s*(?:StreamSize|ByteTemp|StreamLen|EnumByte)\s*:\s*(?:integer|byte)\s*;)*)?\s*';
  PAT_FRAME = PAT_VARS + 'begin\s*Result\s*:=\s*(?:System\.)?True\s*;\s*\z';
  { the part of the frame in front of the first line of hand code }
  PAT_KNOWN = PAT_VARS + '(?:begin\s*(?:Result\s*:=\s*(?:System\.)?True\s*;\s*)?)?';
var
  Head: TMatch;
  Start: TMatch;
  Finish: TMatch;
  Last: TMatch;
  Frame: TSpan;
  Tail: TSpan;
  Name: string;
begin
  Result:= Default(TSpan);
  Name:= METHODS[pMethod];
  Head:= TRegEx.Match(pCode, '(?im)^[ \t]*function[ \t]+' + pClass + '\s*\.\s*' + Name + '\s*\([^)]*\)\s*:\s*boolean\s*;');
  if not Head.Success then
    Exit;
  Result.First:= Head.Index;
  Result.Behind:= Head.Index + Head.Length;
  Start:= TRegEx.Match(Copy(pText, Result.Behind, MaxInt), '(?i)\{\$REGION\s+''(?:DB-RAD|DLFR)\s+' + METHOD_REGIONS[pMethod] + '\b[^}]*\}');
  Finish:= TRegEx.Match(Copy(pText, Result.Behind, MaxInt), '(?i)\{\$ENDREGION\s+''(?:DB-RAD|DLFR)\s+' + METHOD_REGIONS[pMethod] + '\b[^}]*\}');
  if not (Start.Success and Finish.Success and (Start.Index < Finish.Index)) then
  begin
    Refuse(pNotes, Format('line %d: %s has no region %s', [LineOf(pText, Head.Index), Name, METHOD_REGIONS[pMethod]]));
    Exit;
  end;
  Frame.First:= Result.Behind;
  Frame.Behind:= Result.Behind + Start.Index - 1;
  if not TRegEx.IsMatch(SpanText(pText, Frame), PAT_FRAME) then
  begin
    var Known: Integer:= TRegEx.Match(SpanText(pText, Frame), PAT_KNOWN).Length;
    if Copy(pText, Frame.First + Known, Frame.Behind - Frame.First - Known).Trim <> '' then
      Inc(Frame.First, Known);
    Refuse(pNotes, Format('%s, in front of region %s in %s', [FirstLine(pText, Frame), METHOD_REGIONS[pMethod], Name]));
  end;
  Tail.First:= Result.Behind + Finish.Index - 1 + Finish.Length;
  Last:= TRegEx.Match(Copy(pCode, Tail.First, MaxInt), '(?i)\bend\s*;');
  if not Last.Success then
  begin
    Refuse(pNotes, Format('line %d: the end of %s was not found', [LineOf(pText, Head.Index), Name]));
    Exit;
  end;
  Tail.Behind:= Tail.First + Last.Index - 1;
  if SpanText(pText, Tail).Trim <> '' then
    Refuse(pNotes, Format('%s, behind region %s in %s', [FirstLine(pText, Tail), METHOD_REGIONS[pMethod], Name]));
  Result.Behind:= NextLine(pText, Tail.Behind + Last.Length);
  { one empty line goes with the method }
  if Copy(pText, Result.Behind, NextLine(pText, Result.Behind) - Result.Behind).Trim = '' then
    Result.Behind:= NextLine(pText, Result.Behind);
  { a comment right above the method describes it }
  var Above: string:= Copy(pText, 1, Result.First - 1).TrimRight;
  var AboveLine: string:= Copy(Above, LineStart(Above, Length(Above) + 1), MaxInt).Trim;
  if AboveLine.StartsWith('//') or (AboveLine.EndsWith('}') and not AboveLine.StartsWith('{$')) or AboveLine.EndsWith('*)') then
    Refuse(pNotes, Format('line %d, a comment above %s: %s', [LineOf(pText, Length(Above)), Name, AboveLine]));
end;

function OrmBinaryObjectText(const pText, pClass: string; const pKeptRegions: TArray<string>; out pNotes: TOrmFormNotes): string;
var
  Code: string;
  Spans: TArray<TSpan>;
  Found: TOrmFormNotes;
begin
  pNotes:= Default(TOrmFormNotes);
  Found:= Default(TOrmFormNotes);
  Result:= pText;
  Code:= CodeOnly(pText);
  SetLength(Spans, 2 * Length(METHODS)); { the declarations, then the bodies }
  for var I: Integer:= 0 to High(METHODS) do
  begin
    Spans[I]:= DeclSpan(pText, Code, METHODS[I], Found);
    Spans[I + Length(METHODS)]:= BodySpan(pText, Code, pClass, I, Found);
    if MatchText(METHOD_REGIONS[I], pKeptRegions) then
      Refuse(Found, Format('hand code in region %s of %s (--overwrite-edited %0:s removes it with the method)', [METHOD_REGIONS[I], METHODS[I]]));
  end;
  if Spans[0].First + Spans[1].First + Spans[2].First + Spans[3].First = 0 then
    Exit;
  if not (TRegEx.IsMatch(Code, '(?i)\bprocedure\s+BinWrite\b') and TRegEx.IsMatch(Code, '(?i)\bprocedure\s+BinRead\b')) then
    Refuse(Found, 'the class has no BinWrite / BinRead');
  if Found.Refused <> nil then
  begin
    for var Why: string in Found.Refused do
      Refuse(pNotes, Format('REFUSED regions 10 / 11, Writer / Reader stay (--stream-form binary): %s -- %s', [Why, WAY_OUT]));
    Exit;
  end;
  { from the end to the start, so the spans in front stay right }
  TArray.Sort<TSpan>(Spans, TComparer<TSpan>.Construct(
    function(const pLeft, pRight: TSpan): Integer
    begin
      Result:= pRight.First - pLeft.First;
    end));
  for var Span: TSpan in Spans do
    if Span.First > 0 then
      Delete(Result, Span.First, Span.Behind - Span.First);
  pNotes.Done:= ['Writer / Reader (regions 10 / 11) removed'];
end;

function OrmBinaryServiceText(const pText: string; pForm: TOrmFormOptions; out pNotes: TOrmFormNotes): string;
const
  { the parts of a _CLIENT unit (Obj) and of uMicClientDataService (pObj) that name the old form, and how often }
  PARTS: array [0 .. 3] of string = (
    '(?i)\b(\w+)(\s*:\s*)TABZMemoryStream\s*;',
    '(?i)\bTABZMemoryStream\s*\.\s*Create\b',
    '(?i)\bResult\s*:=\s*(\w+)\s*\.\s*Reader\s*\(\s*(\w+)\s*\)\s*;',
    '(?i)\b(?:(if)\s+not|Result\s*:=)\s*(\w+)\s*\.\s*Writer\s*\(\s*(\w+)\s*\)\s*(?:then\b|;)');
  PART_COUNTS: array [0 .. 3] of Integer = (2, 2, 1, 1);
  PAT_OLD = '(?i)\b(?:TABZMemoryStream\b|\w+\s*\.\s*(?:Reader|Writer)\s*\()';
  GENERATED_OLD = 6; { the PART_COUNTS together: every place PAT_OLD finds is one of the parts }
var
  Code: string;
  Indent: string;
  NewText: string;
  Foreign: Boolean;
  Lines: TArray<string>;
begin
  pNotes:= Default(TOrmFormNotes);
  Result:= pText;
  Code:= CodeOnly(pText);
  if not TRegEx.IsMatch(Code, PAT_OLD) then
    Exit;
  Foreign:= (TRegEx.Matches(Code, PAT_OLD).Count <> GENERATED_OLD) or TRegEx.IsMatch(Code, '(?i)\bOutcome\b');
  for var I: Integer:= 0 to High(PARTS) do
    Foreign:= Foreign or (TRegEx.Matches(Code, PARTS[I]).Count <> PART_COUNTS[I]);
  if Foreign then
  begin
    Lines:= nil;
    for var M: TMatch in TRegEx.Matches(Code, PAT_OLD) do
      Lines:= Lines + [LineOf(Code, M.Index).ToString];
    Refuse(pNotes, Format('REFUSED stream code, it stays as it is (--stream-form): it is not the generated one (line(s) %s); ' +
      'write WriteTo / ReadFrom with msfBinary there by hand', [string.Join(', ', Lines)]));
    Exit;
  end;
  { the shared base knows the outcome in ObjectPayload only: that method logs it }
  if ContainsText(Code, 'ObjectPayload') then
    Result:= Result.Replace(''': Writer returned False''', ''': the object was not sent''');
  if Length(Result) <> Length(pText) then
    Code:= CodeOnly(Result);
  { the last place first: the offsets in front of it stay right }
  for var Pass: Integer:= 1 to GENERATED_OLD do
  begin
    var Part: Integer:= 0;
    var Best: TMatch:= Default(TMatch);
    var BestAt: Integer:= 0;
    for var I: Integer:= 0 to High(PARTS) do
      for var M: TMatch in TRegEx.Matches(Code, PARTS[I]) do
        if M.Index > BestAt then
        begin
          BestAt:= M.Index;
          Best:= M;
          Part:= I;
        end;
    Indent:= #13#10 + StringOfChar(' ', BestAt - LineStart(Result, BestAt));
    case Part of
      0: NewText:= Best.Groups[1].Value + Best.Groups[2].Value + 'TMemoryStream;' + Indent + 'Outcome' + Best.Groups[2].Value + 'TMicStreamResult;';
      1: NewText:= 'TMemoryStream.Create';
      2: NewText:= Format('Outcome:= %s.ReadFrom(%s, msfBinary);', [Best.Groups[1].Value, Best.Groups[2].Value]) + Indent + 'Result:= Outcome.Ok;';
    else
      NewText:= Format('Outcome:= %s.WriteTo(%s, msfBinary);', [Best.Groups[2].Value, Best.Groups[3].Value]) + Indent +
        (if Best.Groups[1].Value <> '' then 'if not Outcome.Ok then' else 'Result:= Outcome.Ok;' + Indent + 'if not Result then' + Indent +
        (if ofoBeginEnd in pForm then 'begin' + Indent else '') + '  Log(mtError, FTableId + '': '' + Outcome.Msg);' +
        (if ofoBeginEnd in pForm then Indent + 'end;' else ''));
    end;
    Result:= Copy(Result, 1, BestAt - 1) + NewText + Copy(Result, BestAt + Best.Length, MaxInt);
    Code:= Copy(Code, 1, BestAt - 1);
  end;
  Result:= Result.Replace(': Reader returned False''', ': '' + Outcome.Msg').Replace(': Writer returned False''', ': '' + Outcome.Msg');
  Result:= Result.Replace('TABZMemoryStream serialization', 'binary serialization (WriteTo / ReadFrom)');
  Result:= Result.Replace('its TABZMemoryStream form', 'its binary form (WriteTo / ReadFrom)');
  pNotes.Done:= ['the object travels in the binary form (WriteTo / ReadFrom)'];
end;

function OrmPublicText(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '(?im)^[ \t]*\[InjectAttribute\][ \t]*\r?\n', '');
  Result:= Result.Replace('The service on a thread storage; Spring4D injects both.', 'The service on a connection holder.');
  { "(COMMON); a per-table unit": the sentence goes on with "a" }
  Result:= Result.Replace(' ORM3 keeps one copy (COMMON); a', ' A');
  Result:= Result.Replace(' (a machine rule the owner approved, Q158-ORM; the hash', ' (the hash');
end;

procedure OrmTestWithoutMStreams(pLines: TStrings);

  { deletes pCount lines from the one pStart begins, once }
  procedure Cut(const pStart: string; pCount: Integer);
  begin
    for var I: Integer:= 0 to pLines.Count - 1 do
      if pLines[I].StartsWith(pStart) then
      begin
        for var N: Integer:= 1 to pCount do
          pLines.Delete(I);
        Exit;
      end;
  end;

begin
  Cut('  MStreams,', 1);
  { the routine and the blank line behind it }
  Cut(ORM_MSTREAMS_HELPER, 16);
  { two lines of documentation, [Test], the declaration }
  Cut('    /// <summary>A filled object reads back equal through the MStreams Writer / Reader', 4);
  for var I: Integer:= pLines.Count - 1 downto 0 do
    pLines[I]:= pLines[I].Replace('the MStreams and the Component stream', 'the Component stream');
  for var I: Integer:= 0 to pLines.Count - 1 do
    if pLines[I].StartsWith('procedure ') and pLines[I].Contains('.MStreamsRoundTrip;') then
    begin
      while pLines[I] <> 'end;' do
        pLines.Delete(I);
      pLines.Delete(I);
      if (I < pLines.Count) and (pLines[I] = '') then
        pLines.Delete(I);
      Exit;
    end;
end;

function OrmBaseUnitFile(const pUnit: string; const pDirs: TArray<string>): string;
begin
  for var Dir: string in pDirs do
  begin
    if Dir = '' then
      Continue;
    Result:= TPath.Combine(Dir, pUnit + PASCAL_EXT);
    if TFile.Exists(Result) then
      Exit;
    Result:= TPath.Combine(TPath.GetDirectoryName(ExcludeTrailingPathDelimiter(TPath.GetFullPath(Dir))), pUnit + PASCAL_EXT);
    if TFile.Exists(Result) then
      Exit;
  end;
  Result:= '';
end;

{ 2.11: a unit of a shared folder is known to the project index only }
function BaseFile(const pUnit: string; const pDirs: TArray<string>; const pResolver: TOrmUnitResolver): string;
begin
  Result:= OrmBaseUnitFile(pUnit, pDirs);
  if (Result = '') and Assigned(pResolver) then
    Result:= pResolver(ORM_UNIT_FILE_QUERY + pUnit);
end;

procedure CheckOrmFormBase(const pDirs: TArray<string>; pForm: TOrmFormOptions; const pResolver: TOrmUnitResolver);
var
  FileName: string;
begin
  var ByDefault: string:= if ofoKeepOld in pForm then ' (the default since 2.10)' else '';
  FileName:= if ofoBinaryObjects in pForm then BaseFile(OBJECT_BASE_UNIT, pDirs, pResolver) else '';
  if (FileName <> '') and TRegEx.IsMatch(CodeOnly(ReadSourceFileText(FileName)),
    '(?i)\bfunction\s+(?:Writer|Reader)\s*\([^)]*\)\s*:\s*boolean\s*;\s*virtual\s*;\s*abstract\b') then
  begin
    raise EOrmFormError.CreateFmt('--stream-form binary%s: %s still declares Writer / Reader abstract, so a class without them could not be ' +
      'created. Give both a body that raises an error (or remove them) first, or keep the older form with --stream-form both; ' +
      'nothing was written', [ByDefault, FileName]);
  end;
  FileName:= if ofoBinaryServices in pForm then BaseFile(INTERFACE_UNIT, pDirs, pResolver) else '';
  if FileName = '' then
    Exit;
  var Code: string:= CodeOnly(ReadSourceFileText(FileName));
  if not (TRegEx.IsMatch(Code, '(?i)\bfunction\s+WriteTo\b') and TRegEx.IsMatch(Code, '(?i)\bfunction\s+ReadFrom\b')) then
    raise EOrmFormError.CreateFmt('--stream-form binary or services%s: IMicObject in %s declares no WriteTo / ReadFrom, which the data ' +
      'services call in the binary form. Add both to the interface first, or keep the older form with --stream-form both; nothing was ' +
      'written', [ByDefault, FileName]);
end;

function OrmFormBaseUnchecked(const pDirs: TArray<string>; pForm: TOrmFormOptions; const pResolver: TOrmUnitResolver): string;
begin
  Result:= '';
  { --base-units on: the run writes them itself }
  if ofoPublicBase in pForm then
    Exit;
  if (ofoBinaryObjects in pForm) and (BaseFile(OBJECT_BASE_UNIT, pDirs, pResolver) = '') then
    Result:= OBJECT_BASE_UNIT + PASCAL_EXT + ' (TMicObjectBase must not declare Writer / Reader abstract)';
  if (ofoBinaryServices in pForm) and (BaseFile(INTERFACE_UNIT, pDirs, pResolver) = '') then
    Result:= Result + (if Result = '' then '' else ', ') + INTERFACE_UNIT + PASCAL_EXT + ' (IMicObject must have WriteTo / ReadFrom)';
  if Result <> '' then
    Result:= 'binary stream form, not checked: ' + Result + ' -- not in the folders of this run nor in the folder above one' +
      (if Assigned(pResolver) then ', and the index has no file for it' else '; --db <project index> finds it wherever it is');
end;

function OrmStreamCallers(const pDir: string; const pTables, pPlanned: TArray<string>): TArray<string>;
var
  Code: string;
begin
  Result:= nil;
  if (pDir = '') or not TDirectory.Exists(pDir) then
    Exit;
  var Generated: TRegEx:= TRegEx.Create('(?i)\b[IT]mc(?:' + string.Join('|', pTables) + ')\b');
  { 2.10: also behind a cast, `(Row as TmcA).Writer(S)` }
  var Calls: TRegEx:= TRegEx.Create('(?i)(?<!\w)(function\s+)?(?:\w+(?:\([^()]*\))?|\([^()]*\))\s*\.\s*(?:Writer|Reader)\s*\(');
  for var FileName: string in TDirectory.GetFiles(pDir, '*' + PASCAL_EXT) do
  begin
    if MatchText(FileName, pPlanned) then
      Continue;
    Code:= CodeOnly(ReadSourceFileText(FileName));
    if not Generated.IsMatch(Code) then
      Continue;
    for var M: TMatch in Calls.Matches(Code) do
      { with "function" it is the header of the method }
      if (M.Groups.Count = 1) or not M.Groups[1].Success or (M.Groups[1].Length = 0) then
        Result:= Result + [Format('%s%s(%d): calls %s(...); a generated class in the binary form has WriteTo / ReadFrom instead',
        [ORM_HAND_CODE_PREFIX, FileName, LineOf(Code, M.Index), M.Value.TrimRight(['(', ' '])])];
  end;
end;

end.
