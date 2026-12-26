unit DragLint.Plugin.FormDeps;

{ drag-lint 2.9 -- lane FONTIDE29: which open forms stand in the way of a run that rewrites .dfm files.

  The designer keeps its own copy of a form, and of everything the form inherits. When the file of a parent form or of a frame changes
  below it, saving the open form can write the old values back. So a form that is open in the designer must be closed first, changed
  or not, when the run changes the form itself, a form it descends from, or a frame that stands on it.

  The project index knows the links. If it cannot answer, or is older than the files, every open form counts.

  No VCL and no ToolsAPI here: DLTester links it (area v290fontide29). }

interface

type
  /// <summary>One link between a form and a class, or between two classes; lower case.</summary>
  TFormLink = record
    /// <summary>A form file without its extension, or a class.</summary>
    From: string;
    /// <summary>The class it is linked to.</summary>
    ToClass: string;
  end;

  /// <summary>How the forms of a project depend on each other, as its index has it.</summary>
  TFormLinks = record
    /// <summary>False when the index gave no answer or is older than the files; the lists are empty then.</summary>
    Known: Boolean;
    /// <summary>A form file and the class of its form.</summary>
    Forms: TArray<TFormLink>;
    /// <summary>A form file and the class of a frame placed on it.</summary>
    Parts: TArray<TFormLink>;
    /// <summary>A class and one of its ancestors.</summary>
    Classes: TArray<TFormLink>;
  end;

/// <summary>The command line that reads the links.</summary>
/// <param name="pExe">drag-lint.exe.</param>
/// <param name="pDb">The project index.</param>
/// <returns>A read-only `sql` command with a JSON answer.</returns>
function FormLinksCmdLine(const pExe, pDb: string): string;

/// <summary>Reads the answer of FormLinksCmdLine.</summary>
/// <param name="pExitCode">Its exit code.</param>
/// <param name="pOutput">Its output.</param>
/// <returns>The links; Known = False for a failure, an answer that is not complete, and a stale index.</returns>
function ParseFormLinks(pExitCode: Integer; const pOutput: string): TFormLinks;

/// <summary>The open forms that must be closed before a run.</summary>
/// <param name="pChanged">The files the run changes.</param>
/// <param name="pOpen">The .dfm (or .pas) files of the forms that are open in the designer.</param>
/// <param name="pLinks">The links between the forms.</param>
/// <returns>Those of pOpen that are changed, descend from a changed form or carry a changed frame, at any depth; in the order of pOpen.
/// An open form the index does not have counts too, and every one when the links are not known.</returns>
/// <remarks>A changed .pas holds only its own form: fonts set in code are not kept in the .dfm of another form.</remarks>
function FormsToClose(const pChanged, pOpen: TArray<string>; const pLinks: TFormLinks): TArray<string>;

/// <summary>Why the run is not started now.</summary>
/// <param name="pWhat">The command as the user knows it ('Replace Font').</param>
/// <param name="pForms">FormsToClose.</param>
/// <param name="pKnown">TFormLinks.Known.</param>
/// <returns>One text that names every form; '' when pForms is empty.</returns>
function OpenFormsRefusal(const pWhat: string; const pForms: TArray<string>; pKnown: Boolean): string;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DragLint.Plugin.CmdQuote;

const
  DFM_EXT = '.dfm';
  KIND_FORM = 'form';
  KIND_PART = 'part';
  COLUMNS = 3;
  LINKS_SQL =
    'SELECT ''form'', f.path, s.signature FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind = ''form''' +
    ' UNION ALL SELECT ''part'', f.path, s.signature FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind = ''component''' +
    ' AND lower(s.signature) IN (SELECT lower(signature) FROM symbols WHERE kind = ''form'')' +
    ' UNION ALL SELECT ''class'', s.name, a.ancestor_name FROM type_ancestors a JOIN symbols s ON s.id = a.symbol_id';

function FormLinksCmdLine(const pExe, pDb: string): string;
begin
  Result:= QuoteCmdArgAlways(pExe) + ' sql --query ' + QuoteCmdArgAlways(LINKS_SQL) + ' --db ' + QuoteCmdArgAlways(pDb) + ' --limit 0 --json';
end;

{ A class name as a key; the unit before it is dropped. }
function ClassKey(const pName: string): string;
begin
  Result:= pName.Substring(pName.LastIndexOf('.') + 1).Trim.ToLower;
end;

{ A form by its unit: the .pas and the .dfm are one. }
function UnitKey(const pPath: string): string;
begin
  Result:= ChangeFileExt(pPath, '').ToLower;
end;

function ParseFormLinks(pExitCode: Integer; const pOutput: string): TFormLinks;
var
  Rows: TJSONArray;
begin
  Result:= Default(TFormLinks);
  if pExitCode <> 0 then Exit;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pOutput);
  try
    if (Root is not TJSONObject) or not Root.TryGetValue<TJSONArray>('rows', Rows) then Exit;
    { no word about the age, or not every row: not to be trusted }
    if Root.GetValue<Boolean>('stale', True) or Root.GetValue<Boolean>('truncated', True) then Exit;
    var Links: TFormLinks:= Default(TFormLinks);
    for var Item in Rows do
    begin
      if (Item is not TJSONArray) or (TJSONArray(Item).Count <> COLUMNS) then Exit;
      var Kind: string:= TJSONArray(Item).Items[0].Value;
      var Link: TFormLink;
      Link.ToClass:= ClassKey(TJSONArray(Item).Items[COLUMNS - 1].Value);
      Link.From:= TJSONArray(Item).Items[1].Value;
      if Kind = KIND_FORM then
      begin
        Link.From:= UnitKey(Link.From);
        Links.Forms:= Links.Forms + [Link];
      end
      else if Kind = KIND_PART then
      begin
        Link.From:= UnitKey(Link.From);
        Links.Parts:= Links.Parts + [Link];
      end
      else
      begin
        Link.From:= ClassKey(Link.From);
        Links.Classes:= Links.Classes + [Link];
      end;
    end;
    Links.Known:= True;
    Result:= Links;
  finally
    Root.Free;
  end;
end;

{ The unit keys and the classes that a change of pUnits reaches, at any depth. }
procedure Spread(const pLinks: TFormLinks; pUnits, pClasses: THashSet<string>);
var
  Before: Integer;
begin
  repeat
    Before:= pUnits.Count + pClasses.Count;
    for var Form in pLinks.Forms do
      if pUnits.Contains(Form.From) then pClasses.Add(Form.ToClass)
      else if pClasses.Contains(Form.ToClass) then pUnits.Add(Form.From);
    for var Part in pLinks.Parts do
      if pClasses.Contains(Part.ToClass) then pUnits.Add(Part.From);
    for var Child in pLinks.Classes do
      if pClasses.Contains(Child.ToClass) then pClasses.Add(Child.From);
  until pUnits.Count + pClasses.Count = Before;
end;

function FormsToClose(const pChanged, pOpen: TArray<string>; const pLinks: TFormLinks): TArray<string>;
begin
  if not pLinks.Known then Exit(pOpen);
  Result:= nil;
  var Own: THashSet<string>:= THashSet<string>.Create;
  var Indexed: THashSet<string>:= THashSet<string>.Create;
  var Units: THashSet<string>:= THashSet<string>.Create;
  var Classes: THashSet<string>:= THashSet<string>.Create;
  try
    for var Form in pLinks.Forms do Indexed.Add(Form.From);
    for var Path in pChanged do
    begin
      Own.Add(UnitKey(Path));
      if not SameText(ExtractFileExt(Path), DFM_EXT) then Continue;
      if not Indexed.Contains(UnitKey(Path)) then Exit(pOpen); { a form without known links }
      Units.Add(UnitKey(Path));
    end;
    Spread(pLinks, Units, Classes);
    for var Path in pOpen do
      if Own.Contains(UnitKey(Path)) or Units.Contains(UnitKey(Path)) or not Indexed.Contains(UnitKey(Path)) then Result:= Result + [Path];
  finally
    Classes.Free;
    Units.Free;
    Indexed.Free;
    Own.Free;
  end;
end;

function OpenFormsRefusal(const pWhat: string; const pForms: TArray<string>; pKnown: Boolean): string;
begin
  if Length(pForms) = 0 then Exit('');
  var Names: TArray<string>:= Copy(pForms);
  for var I:= 0 to High(Names) do Names[I]:= ChangeFileExt(ExtractFileName(Names[I]), '');
  Result:= Format('%s not run -- close these forms first: %s. ', [pWhat, string.Join(', ', Names)]) +
    (if pKnown then 'The designer holds them with the old fonts, their own or those of a parent form or a frame, and could write them back.'
     else 'The project index is missing or older than the files, so every open form counts; index the project to keep other forms open.');
end;

end.