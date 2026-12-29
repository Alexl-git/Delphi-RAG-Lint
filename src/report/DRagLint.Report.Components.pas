unit DRagLint.Report.Components;

{ drag-lint 2.11: the components of a set of .dfm files -- class, form, place and the properties that are really set. A .dfm,
  text or binary, is read with the reader the field repository uses. No index is needed; what only an index knows (unit and
  library of a class, code) is added by DRagLint.Report.ComponentCode. }

interface

uses
  System.Generics.Collections;

type
  /// <summary>One property a component sets in a form file.</summary>
  TSetProperty = record
    /// <summary>The path as in the file: `Font.Name`; a property of a collection item is `Columns[].Width`.</summary>
    Path: string;
    /// <summary>1-based line; for a binary form the line of its text form.</summary>
    Line: Integer;
    /// <summary>The method an event is wired to; '' for a property that is no event.</summary>
    Handler: string;
    /// <summary>The value as the file writes it, on one line and without the end of a long one; a text stands in quotes. `(data)`, `(lines)` and
    /// `(items)` stand for a picture, a list of texts and a collection.</summary>
    Value: string;
  end;

  /// <summary>One component block of a form file.</summary>
  TFormComponent = record
    /// <summary>The names from the form down, without the form itself: `PanelTop.ButtonOk`.</summary>
    Path: string;
    /// <summary>The class as the file gives it.</summary>
    ClassName: string;
    /// <summary>`object`, `inherited` or `inline`.</summary>
    BlockKind: string;
    /// <summary>Index into TComponentForms.Forms.</summary>
    FormNo: Integer;
    /// <summary>1-based line of the block.</summary>
    Line: Integer;
    /// <summary>The properties this block sets.</summary>
    Props: TArray<TSetProperty>;
    /// <summary>True for a block that changes a component another form file declares.</summary>
    /// <returns>True for `inherited`.</returns>
    function IsOverride: Boolean;
  end;

  /// <summary>One form file.</summary>
  TReadForm = record
    /// <summary>The full path.</summary>
    FilePath: string;
    /// <summary>The name of the form object.</summary>
    Name: string;
    /// <summary>The class of the form object.</summary>
    ClassName: string;
    /// <summary>True for a binary .dfm.</summary>
    Binary: Boolean;
  end;

  /// <summary>The components of a set of form files.</summary>
  TComponentForms = record
    /// <summary>The form files that could be read.</summary>
    Forms: TArray<TReadForm>;
    /// <summary>Every component block below a form object, by file and line. The form objects themselves are not in it.</summary>
    Components: TArray<TFormComponent>;
    /// <summary>One line per file or block that could not be read.</summary>
    Problems: TArray<string>;
    /// <summary>Number of binary form files.</summary>
    /// <returns>The count.</returns>
    function BinaryCount: Integer;
  end;

/// <summary>Reads the components of form files.</summary>
/// <param name="pFiles">Full paths; a file without the extension .dfm is skipped, each other one is read once.</param>
/// <returns>The components. A file that cannot be read is named in Problems and the others are still read.</returns>
/// <remarks>A component inside a collection item is read too. A property counts at the block that sets it, so an `inherited`
/// block has only what the descendant form changes.</remarks>
function ReadComponentForms(const pFiles: TArray<string>): TComponentForms;

/// <summary>The part of a property path that names a property of the component itself or of its sub-objects, without what stands in
/// collection items.</summary>
/// <param name="pPath">A path as in TSetProperty.Path.</param>
/// <returns>`Columns` for `Columns[].Width`; any other path unchanged.</returns>
function PropertyOfItem(const pPath: string): string;

implementation

uses
  System.SysUtils
, System.StrUtils
, System.Character
, System.Math
, System.RegularExpressions, DRagLint.Core.NameRegEx
, DRagLint.Core.Encoding
, DRagLint.Core.Model
, DRagLint.FieldRepo.DfmRead
, DRagLint.Parser.DFM
, DRagLint.Parser.DfmNav
  ;

const
  KIND_INHERITED = 'inherited';
  VALUE_ITEM = 'item';
  VALUE_IDENT = 'ident';
  ITEM_MARK = '[]';
  EVENT_PREFIXES: array[0..2] of string = ('On', 'Before', 'After');
  NO_HANDLER: array[0..2] of string = ('nil', 'True', 'False');
  { the method headers of an implementation section }
  METHOD_HEADER = '^[ \t]*(?:class[ \t]+)?(?:procedure|function)[ \t]+(?:\w+[ \t]*\.[ \t]*)+(\w+)';

type
  TFormFileReader = class
  private
    FPath: string;
    FFormNo: Integer;
    FLines: TArray<string>;
    FMethods: TDictionary<string, Boolean>; { of the unit beside the form, lower case; nil until asked for }
    FComponents: TList<TFormComponent>;
    FProblems: TList<string>;
    function HasMethod(const pName: string): Boolean;
    function HandlerOf(const pRow: TDfmPropertyRow): string;
    function BlockEnd(pStart: Integer): Integer;
    procedure ReadBlocks(const pText: string; pLineOffset: Integer; const pParent: string; pWithRoot: Boolean; out pRoot: TDfmObjectRow);
    procedure ReadMissed(const pText: string; pLineOffset: Integer; const pObjects: TArray<TDfmObjectRow>; const pPaths: TArray<string>);
  public
    constructor Create(const pPath: string; pFormNo: Integer; const pComponents: TList<TFormComponent>; const pProblems: TList<string>);
    destructor Destroy; override;
    { False when the file holds no form object }
    function Read(out pForm: TReadForm): Boolean;
  end;

function TFormComponent.IsOverride: Boolean;
begin
  Result:= SameText(BlockKind, KIND_INHERITED);
end;

function TComponentForms.BinaryCount: Integer;
begin
  Result:= 0;
  for var Form in Forms do
    if Form.Binary then
      Inc(Result);
end;

function PropertyOfItem(const pPath: string): string;
begin
  var Mark:= pPath.IndexOf('[');
  Result:= if Mark > 0 then pPath.Substring(0, Mark) else pPath;
end;

{ OnClick, Properties.OnChange, BeforePost; not OnlyOne }
function IsEventName(const pPath: string): Boolean;
begin
  var Leaf:= pPath.Substring(pPath.LastIndexOf('.') + 1);
  for var Prefix in EVENT_PREFIXES do
    if Leaf.StartsWith(Prefix) and (Leaf.Length > Prefix.Length) and Leaf.Chars[Prefix.Length].IsUpper then
      Exit(True);
  Result:= False;
end;

{ The path of each property row; '' for a row that is no property (a list element, the item itself). }
function PropertyPaths(const pRows: TArray<TDfmPropertyRow>): TArray<string>;
begin
  SetLength(Result, Length(pRows));
  var Full: TArray<string>;
  SetLength(Full, Length(pRows)); { with the item marks, also for item rows }
  for var I:= 0 to High(pRows) do
  begin
    var Parent:= pRows[I].Parent;
    if pRows[I].ValueKind = VALUE_ITEM then
      Full[I]:= Full[Parent] + ITEM_MARK
    else if pRows[I].Name <> '' then
    begin
      Full[I]:= if InRange(Parent, 0, I - 1) then Full[Parent] + '.' + pRows[I].Name else pRows[I].Name;
      Result[I]:= Full[I];
    end;
  end;
end;

{ The path of each object below the form. pWithRoot: object 0 is the form and has no part in the paths. }
function ObjectPaths(const pObjects: TArray<TDfmObjectRow>; const pParent: string; pWithRoot: Boolean): TArray<string>;
begin
  SetLength(Result, Length(pObjects));
  var Open:= TList<Integer>.Create; { the enclosing objects by depth }
  try
    for var I:= 0 to High(pObjects) do
    begin
      while Open.Count > pObjects[I].Depth do
        Open.Delete(Open.Count - 1);
      var Above:= if Open.Count > 0 then Result[Open.Last] else pParent;
      if not (pWithRoot and (I = 0)) then
        Result[I]:= if Above = '' then pObjects[I].Name else Above + '.' + pObjects[I].Name;
      Open.Add(I);
    end;
  finally
    Open.Free;
  end;
end;

{ TSetProperty.Value }
function ValueOf(const pRow: TDfmPropertyRow): string;
const
  LONGEST = 60;
  CUT = '...';
  KINDS: array[0..2] of string = ('binary', 'list', 'collection');
  WORDS: array[0..2] of string = ('(data)', '(lines)', '(items)');
begin
  var Kind:= IndexText(pRow.ValueKind, KINDS);
  if Kind >= 0 then
    Exit(WORDS[Kind]);
  Result:= TRegEx.Replace(pRow.ValueText, '\s+', ' ');
  if Result.Length > LONGEST then
    Result:= Result.Substring(0, LONGEST) + CUT;
  if pRow.ValueKind = 'string' then
    Result:= '''' + Result + '''';
end;

function TextLines(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
end;

constructor TFormFileReader.Create(const pPath: string; pFormNo: Integer; const pComponents: TList<TFormComponent>; const pProblems: TList<string>);
begin
  inherited Create;
  FPath:= pPath;
  FFormNo:= pFormNo;
  FComponents:= pComponents;
  FProblems:= pProblems;
end;

destructor TFormFileReader.Destroy;
begin
  FMethods.Free;
  inherited;
end;

function TFormFileReader.HasMethod(const pName: string): Boolean;
begin
  if FMethods = nil then
  begin
    FMethods:= TDictionary<string, Boolean>.Create;
    var CodePath:= ChangeFileExt(FPath, '.pas');
    if FileExists(CodePath) then
      for var Found in TRegEx.Matches(TSourceFile.ReadAllText(CodePath), METHOD_HEADER, [roIgnoreCase, roMultiLine]) do
        FMethods.AddOrSetValue(LowerCase(Found.Groups[1].Value), True);
  end;
  Result:= FMethods.ContainsKey(LowerCase(pName));
end;

function TFormFileReader.HandlerOf(const pRow: TDfmPropertyRow): string;
begin
  Result:= '';
  if (pRow.ValueKind <> VALUE_IDENT) or MatchText(pRow.ValueText, NO_HANDLER) then
    Exit;
  if IsEventName(pRow.Name) or (not pRow.ValueText.Contains('.') and HasMethod(pRow.ValueText)) then
    Result:= pRow.ValueText;
end;

{ The index of the line that closes the block that starts at line index pStart: the first `end` with the same indent. -1 = none. }
function TFormFileReader.BlockEnd(pStart: Integer): Integer;
begin
  var Indent:= FLines[pStart].Length - FLines[pStart].TrimLeft.Length;
  for var I:= pStart + 1 to High(FLines) do
    if StartsText('end', FLines[I].TrimLeft) and (FLines[I].Length - FLines[I].TrimLeft.Length = Indent) then
      Exit(I);
  Result:= -1;
end;

{ The object walk has no rows for a component inside a collection item, and none behind a syntax error. Each such block is a
  form text of its own and is read as one. }
procedure TFormFileReader.ReadMissed(const pText: string; pLineOffset: Integer; const pObjects: TArray<TDfmObjectRow>; const pPaths: TArray<string>);
begin
  var Nodes: TArray<TDfmNavNodeRow>;
  var NavProps: TArray<TDfmNavPropRow>;
  ScanDfmNav(TextLines(pText), Nodes, NavProps);
  var Known:= TDictionary<Integer, Boolean>.Create;
  try
    for var Obj in pObjects do
      Known.AddOrSetValue(Obj.StartLine, True);
    var Done:= 0; { the last line of the block read last }
    for var Node in Nodes do
    begin
      if Node.IsItem or (Node.Line <= Done) or Known.ContainsKey(Node.Line) then
        Continue;
      var First:= pLineOffset + Node.Line - 1;
      var Last:= BlockEnd(First);
      var Root:= Default(TDfmObjectRow);
      if (Last > First) and ((pLineOffset > 0) or (First > 0)) and not ((Node.Line = 1) and (Length(pObjects) = 0)) then
      begin
        var Above:= '';
        for var I:= 0 to High(pObjects) do
          if (pObjects[I].StartLine <= Node.Line) and (pObjects[I].EndLine >= Node.Line) then
            Above:= pPaths[I]; { the innermost one comes last }
        ReadBlocks(string.Join(#13#10, Copy(FLines, First, Last - First + 1)), First, Above, False, Root);
        Done:= Last - pLineOffset + 1;
      end;
      if Root.StartLine = 0 then
        FProblems.Add(Format('%s:%d: component block not understood: %s', [FPath, First + 1, FLines[First].Trim]));
    end;
  finally
    Known.Free;
  end;
end;

{ pWithRoot: the first object is the form and is no component. pRoot.StartLine = 0 when the text has no object. }
procedure TFormFileReader.ReadBlocks(const pText: string; pLineOffset: Integer; const pParent: string; pWithRoot: Boolean; out pRoot: TDfmObjectRow);
begin
  pRoot:= Default(TDfmObjectRow);
  var Bytes:= TEncoding.UTF8.GetBytes(pText);
  var Objects: TArray<TDfmObjectRow>;
  var Parser:= TDFMParser.Create;
  try
    Objects:= Parser.Parse(Bytes, FPath).DfmObjects;
  finally
    Parser.Free;
  end;
  var Paths:= ObjectPaths(Objects, pParent, pWithRoot);
  if Length(Objects) > 0 then
  begin
    pRoot:= Objects[0];
    var Rows:= ExtractDfmPropertyRowsFromBytes(Bytes);
    var RowPaths:= PropertyPaths(Rows);
    var Sets: TArray<TArray<TSetProperty>>;
    SetLength(Sets, Length(Objects));
    for var I:= 0 to High(Rows) do
      if (RowPaths[I] <> '') and InRange(Rows[I].ObjectOrdinal, 0, High(Objects)) then
      begin
        var Prop: TSetProperty;
        Prop.Path:= RowPaths[I];
        Prop.Line:= pLineOffset + Rows[I].StartLine;
        Prop.Handler:= HandlerOf(Rows[I]);
        Prop.Value:= ValueOf(Rows[I]);
        Sets[Rows[I].ObjectOrdinal]:= Sets[Rows[I].ObjectOrdinal] + [Prop];
      end;
    for var I:= (if pWithRoot then 1 else 0) to High(Objects) do
    begin
      var Component:= Default(TFormComponent);
      Component.Path:= Paths[I];
      { `object TLabel` is a component without a name }
      Component.ClassName:= if Objects[I].ClassName <> '' then Objects[I].ClassName else Objects[I].Name;
      Component.BlockKind:= Objects[I].ObjKind;
      Component.FormNo:= FFormNo;
      Component.Line:= pLineOffset + Objects[I].StartLine;
      Component.Props:= Sets[I];
      FComponents.Add(Component);
    end;
  end;
  ReadMissed(pText, pLineOffset, Objects, Paths);
end;

function TFormFileReader.Read(out pForm: TReadForm): Boolean;
begin
  pForm:= Default(TReadForm);
  pForm.FilePath:= FPath;
  var Text:= TEncoding.UTF8.GetString(DfmTextBytes(FPath, pForm.Binary));
  FLines:= TextLines(Text);
  var Root: TDfmObjectRow;
  ReadBlocks(string.Join(#13#10, FLines), 0, '', True, Root);
  pForm.Name:= Root.Name;
  pForm.ClassName:= Root.ClassName;
  Result:= Root.StartLine > 0;
end;

function ReadComponentForms(const pFiles: TArray<string>): TComponentForms;
begin
  Result:= Default(TComponentForms);
  var Seen:= TDictionary<string, Boolean>.Create;
  var Forms:= TList<TReadForm>.Create;
  var Components:= TList<TFormComponent>.Create;
  var Problems:= TList<string>.Create;
  try
    for var Path in pFiles do
    begin
      if not SameText(ExtractFileExt(Path), '.dfm') or not Seen.TryAdd(LowerCase(Path), True) then
        Continue;
      var Before:= Components.Count;
      try
        var Reader:= TFormFileReader.Create(Path, Forms.Count, Components, Problems);
        try
          var Form: TReadForm;
          if Reader.Read(Form) then
            Forms.Add(Form)
          else
          begin
            Problems.Add(Path + ': no form object found');
            Components.Count:= Before;
          end;
        finally
          Reader.Free;
        end;
      except
        on E: Exception do
        begin
          Components.Count:= Before; { no half form }
          Problems.Add(if E.Message.Contains(Path) then E.Message else Path + ': ' + E.Message);
        end;
      end;
    end;
    Result.Forms:= Forms.ToArray;
    Result.Components:= Components.ToArray;
    Result.Problems:= Problems.ToArray;
  finally
    Problems.Free;
    Components.Free;
    Forms.Free;
    Seen.Free;
  end;
end;

end.