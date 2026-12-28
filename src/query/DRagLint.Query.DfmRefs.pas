unit DRagLint.Query.DfmRefs;

{ drag-lint 1.67 -- lane DATAMOD-1 (data-module tooling slice D1, gap G1): the .dfm properties that NAME a
  component, read from the index (dfm_objects, dfm_properties; nothing is parsed, nothing is extracted).

  A .dfm refers to a component of its own form by its bare name (DataSet = qryCust) and to a component of ANOTHER
  form or data module through that module's root object name (DataSet = dmMain.qryCust, Connection =
  frmMain.IBD, Styles.Content = dmStyles.cxStyle1). The code index records neither as a reference, so `usages` and
  `impact` did not count them: a dataset bound by thirty forms read as unused. This unit answers "which .dfm
  properties name X" for the two verbs and for `datamodule report`.

  Matching (case-insensitive, value_kind = 'ident' only, so a string or a number never matches):
    component target  an object of that name below the root of some .dfm. A bare value binds it in the SAME .dfm;
                      a dotted value <root>.<name> binds it from any .dfm, where <root> is the root object name of
                      the .dfm that declares it.
    root target       the root object of a .dfm (dmMain: the data module instance, by convention also the name of
                      its global variable). Every dotted value <root>.<anything> binds it.
  A homonym (two forms with a component qryCust) is told apart by the .dfm: a bare value binds only its own
  form's component, a dotted value only the component of the module named by its prefix. pScopeFiles narrows
  the targets to the components declared by given units (the declaration a qualified name or a position bound). }

interface

uses
  System.JSON, FireDAC.Comp.Client;

type
  /// <summary>One .dfm property whose value names a component.</summary>
  TDfmBinding = record
    /// <summary>files.path of the .dfm that holds the property.</summary>
    FilePath: string;
    /// <summary>1-based line of the property in that .dfm.</summary>
    Line: Integer;
    /// <summary>1-based column of the property.</summary>
    Col: Integer;
    /// <summary>The component that owns the property (dsForm).</summary>
    ObjectName: string;
    /// <summary>Its class (TDataSource).</summary>
    ObjectClass: string;
    /// <summary>The property as written in the .dfm (DataSet, Connection, Styles.Content).</summary>
    PropName: string;
    /// <summary>The value as written (qryCust, dmMain.qryCust).</summary>
    ValueText: string;
    /// <summary>files.path of the .dfm that declares the named component.</summary>
    TargetDfm: string;
    /// <summary>The root object name of that .dfm (dmMain).</summary>
    TargetRoot: string;
    /// <summary>The component named: the value's last identifier (qryCust).</summary>
    TargetName: string;
    /// <summary>True when the property sits in another .dfm than the named component.</summary>
    CrossFile: Boolean;
    /// <summary>True when the queried name was the ROOT of the target .dfm (dmMain in dmMain.qryCust).</summary>
    ViaRoot: Boolean;
    /// <summary>True for an event binding (OnClick = Button1Click): the value names a handler method, not a component.</summary>
    IsEvent: Boolean;
  end;

const
  /// <summary>The confidence and resolution word of a .dfm row in `query find-callers`.</summary>
  DFM_ROW_CONFIDENCE = 'dfm';
  /// <summary>The kind of the .dfm reference that binds an event to a handler, and the mark of such a row.</summary>
  DFM_EVENT_KIND = 'event-binding';

/// <summary>Every .dfm property that names a component called pName, or names a component THROUGH a root object
/// called pName (see the unit header).</summary>
/// <param name="pConn">An open connection to a project index (SQLite); only read, not owned.</param>
/// <param name="pName">A bare identifier; a qualified name keeps its last segment. Case-insensitive.</param>
/// <param name="pScopeFiles">Source or .dfm paths of the declarations to keep; a target counts when its .dfm has
/// the same path without extension as one of them. Empty = every component of that name (scope project).</param>
/// <returns>The bindings ordered by .dfm path, line, column; empty when the index holds no .dfm property table, no
/// component of that name, or no property naming it.</returns>
/// <remarks>
/// Read-only; one SELECT on dfm_objects and one on dfm_properties. Not thread-safe on a shared
/// connection. A component reached only from code (FindComponent('qryCust'), `with dmMain do`) is not seen here.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas), DRagLint.CLI.QueryVerbs.DoUsagesReadersWriters (DRagLint.CLI.QueryVerbs.pas), DRagLint.CLI.Wiring.DoImpact (DRagLint.CLI.Wiring.pas), DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Query.DfmRefs.LastIdentOf, DRagLint.Query.DfmRefs.LoadTargets, DRagLint.Query.DfmRefs.MatchTarget, DRagLint.Query.DfmRefs.SqlLit, DRagLint.Query.DfmRefs.TableExists, System.Classes.TStrings.SetTextStr, System.SysUtils.IntToStr/1, System.SysUtils.Trim</para>
/// <para>SQL: reads DFM_OBJECTS, DFM_PROPERTIES, FILES</para>
/// <seealso cref="DRagLint.Query.DfmRefs.LastIdentOf"/>
/// <seealso cref="DRagLint.Query.DfmRefs.LoadTargets"/>
/// <seealso cref="DRagLint.Query.DfmRefs.MatchTarget"/>
/// <seealso cref="DRagLint.Query.DfmRefs.SqlLit"/>
/// <seealso cref="DRagLint.Query.DfmRefs.TableExists"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DfmBindingsOf(pConn: TFDConnection; const pName: string; const pScopeFiles: TArray<string>): TArray<TDfmBinding>;

/// <summary>Every .dfm event property bound to a handler called pName (OnClick = Button1Click).</summary>
/// <param name="pConn">An open connection to a project index; only read, not owned.</param>
/// <param name="pName">A handler name. A qualified name (TForm1.Button1Click) keeps only the forms whose root
/// class is the segment before the method name. Case-insensitive.</param>
/// <returns>The bindings ordered by .dfm path, line, column, with IsEvent True, TargetRoot = the form's root
/// object name and TargetName = the handler; empty when nothing binds the name.</returns>
/// <remarks>A binding is not a call: callers of this list it apart from the call rows.</remarks>
function DfmEventBindingsOf(pConn: TFDConnection; const pName: string): TArray<TDfmBinding>;

/// <summary>One binding as a text line: Stem.Object.Property = Value  (file:line)  [mark].</summary>
/// <param name="pBinding">A binding of DfmBindingsOf or DfmEventBindingsOf.</param>
/// <returns>The line, without indent.</returns>
function DfmBindingText(const pBinding: TDfmBinding): string;

/// <summary>The .dfm files a list of bindings comes from, each once, in first-seen order.</summary>
/// <param name="pBindings">Bindings of DfmBindingsOf.</param>
/// <returns>files.path values.</returns>
function DfmBindingFiles(const pBindings: TArray<TDfmBinding>): TArray<string>;

/// <summary>One binding as a JSON row: file, line, col first (the shape of every `usages --json` row), then
/// object, class, property, value, target_dfm, cross_file.</summary>
/// <param name="pBinding">A binding of DfmBindingsOf.</param>
/// <returns>A new object the caller owns (or hands to a JSON array).</returns>
function DfmBindingJson(const pBinding: TDfmBinding): TJSONObject;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils, System.IOUtils, System.StrUtils,
  FireDAC.Stan.Param;

type
  TDfmTarget = record
    FileId: Int64;
    Path, Root, Name: string;
    IsRoot: Boolean;
  end;

const
  NAME_SEP = '.';

function SqlLit(const pText: string): string;
begin
  Result:= QuotedStr(pText);
end;

function TableExists(pConn: TFDConnection; const pTable: string): Boolean;
begin
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.SQL.Text:= 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = :t';
    BindText(Q.ParamByName('t'), pTable);
    Q.Open;
    Result:= not Q.Eof;
  finally
    Q.Free;
  end;
end;

function SamePathStem(const pA, pB: string): Boolean;
begin
  Result:= SameText(TPath.ChangeExtension(pA, ''), TPath.ChangeExtension(pB, ''));
end;

function InScope(const pPath: string; const pScopeFiles: TArray<string>): Boolean;
begin
  if Length(pScopeFiles) = 0 then Exit(True);
  for var F: string in pScopeFiles do
    if SamePathStem(pPath, F) then Exit(True);
  Result:= False;
end;

{ Every object called pName (a root or a component), with its .dfm and that .dfm's root name. }
function LoadTargets(pConn: TFDConnection; const pName: string; const pScopeFiles: TArray<string>): TArray<TDfmTarget>;
begin
  Result:= nil;
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.SQL.Text:= 'SELECT o.file_id, f.path, o.depth, o.name, ' +
      '(SELECT r.name FROM dfm_objects r WHERE r.file_id = o.file_id AND r.depth = 0 ORDER BY r.ordinal LIMIT 1) ' +
      'FROM dfm_objects o JOIN files f ON f.id = o.file_id WHERE o.name = ' + SqlLit(pName) + ' COLLATE NOCASE ' +
      'ORDER BY f.path, o.ordinal';
    Q.Open;
    while not Q.Eof do
    begin
      var T: TDfmTarget;
      T.FileId:= Q.Fields[0].AsLargeInt;
      T.Path:= Q.Fields[1].AsString;
      T.IsRoot:= Q.Fields[2].AsInteger = 0;
      T.Name:= Q.Fields[3].AsString;
      T.Root:= Q.Fields[4].AsString;
      if InScope(T.Path, pScopeFiles) then Result:= Result + [T];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ The part of a dotted value before its last dot ('' for a bare value). }
function PrefixOf(const pValue: string): string;
begin
  var P: Integer:= LastDelimiter(NAME_SEP, pValue);
  Result:= if P > 0 then Copy(pValue, 1, P - 1) else '';
end;

function LastIdentOf(const pValue: string): string;
begin
  Result:= Copy(pValue, LastDelimiter(NAME_SEP, pValue) + 1, MaxInt);
end;

{ The target a property value binds, or False. pFileId / pPath = where the property sits. }
function MatchTarget(const pTargets: TArray<TDfmTarget>; const pValue: string; pFileId: Int64;
  out pTarget: TDfmTarget): Boolean;
begin
  var Prefix: string:= PrefixOf(pValue);
  var Last: string:= LastIdentOf(pValue);
  for var T: TDfmTarget in pTargets do
  begin
    if T.IsRoot then
    begin
      { dmMain.<anything>: the first segment names the root }
      if (Prefix <> '') and SameText(Copy(pValue, 1, Length(T.Name) + 1), T.Name + NAME_SEP) then
      begin
        pTarget:= T;
        Exit(True);
      end;
    end
    else if SameText(Last, T.Name) then
    begin
      if (Prefix = '') and (pFileId = T.FileId) then
      begin
        pTarget:= T;
        Exit(True);
      end;
      if (Prefix <> '') and SameText(Prefix, T.Root) then
      begin
        pTarget:= T;
        Exit(True);
      end;
    end;
  end;
  pTarget:= Default(TDfmTarget);
  Result:= False;
end;

function DfmBindingsOf(pConn: TFDConnection; const pName: string; const pScopeFiles: TArray<string>): TArray<TDfmBinding>;
begin
  Result:= nil;
  var Name: string:= Trim(LastIdentOf(Trim(pName)));
  if (pConn = nil) or (Name = '') then Exit;
  if not (TableExists(pConn, 'dfm_properties') and TableExists(pConn, 'dfm_objects')) then Exit;
  var Targets: TArray<TDfmTarget>:= LoadTargets(pConn, Name, pScopeFiles);
  if Length(Targets) = 0 then Exit;
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    { candidates by text: the bare name, <x>.name or name.<x>; MatchTarget decides }
    Q.SQL.Text:= 'SELECT f.path, p.file_id, p.start_line, p.start_col, o.name, o.class_name, p.name, p.value_text ' +
      'FROM dfm_properties p JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal ' +
      'JOIN files f ON f.id = p.file_id WHERE p.value_kind = ''ident'' AND (' +
      'p.value_text = ' + SqlLit(Name) + ' COLLATE NOCASE OR ' +
      'SUBSTR(p.value_text, -' + IntToStr(Length(Name) + 1) + ') = ' + SqlLit(NAME_SEP + Name) + ' COLLATE NOCASE OR ' +
      'SUBSTR(p.value_text, 1, ' + IntToStr(Length(Name) + 1) + ') = ' + SqlLit(Name + NAME_SEP) + ' COLLATE NOCASE) ' +
      'ORDER BY f.path, p.start_line, p.start_col';
    Q.Open;
    while not Q.Eof do
    begin
      var T: TDfmTarget;
      var FileId: Int64:= Q.Fields[1].AsLargeInt;
      var Value: string:= Q.Fields[7].AsString;
      if MatchTarget(Targets, Value, FileId, T) then
      begin
        var B: TDfmBinding;
        B.FilePath:= Q.Fields[0].AsString;
        B.Line:= Q.Fields[2].AsInteger;
        B.Col:= Q.Fields[3].AsInteger;
        B.ObjectName:= Q.Fields[4].AsString;
        B.ObjectClass:= Q.Fields[5].AsString;
        B.PropName:= Q.Fields[6].AsString;
        B.ValueText:= Value;
        B.TargetDfm:= T.Path;
        B.TargetRoot:= if T.IsRoot then T.Name else T.Root;
        B.TargetName:= LastIdentOf(Value);
        B.CrossFile:= FileId <> T.FileId;
        B.ViaRoot:= T.IsRoot;
        B.IsEvent:= False;
        Result:= Result + [B];
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function DfmEventBindingsOf(pConn: TFDConnection; const pName: string): TArray<TDfmBinding>;
begin
  Result:= nil;
  var Parts: TArray<string>:= Trim(pName).Split([NAME_SEP]);
  if (pConn = nil) or (Parts = nil) or not TableExists(pConn, 'dfm_objects') then Exit;
  var Handler: string:= Parts[High(Parts)];
  var OfClass: string:= if Length(Parts) > 1 then Parts[High(Parts) - 1] else '';
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.SQL.Text:= 'SELECT f.path, r.start_line, r.start_col, o.name, o.class_name, p.name, r.name_text, t.name, t.class_name ' +
      'FROM refs r JOIN files f ON f.id = r.file_id ' +
      'LEFT JOIN dfm_properties p ON p.file_id = r.file_id AND p.start_line = r.start_line ' +
      'LEFT JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal ' +
      'LEFT JOIN dfm_objects t ON t.file_id = r.file_id AND t.parent_name = '''' ' +
      'WHERE r.name_text = ' + SqlLit(Handler) + ' COLLATE NOCASE AND r.kind = ' + SqlLit(DFM_EVENT_KIND) +
      ' ORDER BY f.path, r.start_line, r.start_col';
    Q.Open;
    while not Q.Eof do
    begin
      if (OfClass = '') or SameText(Q.Fields[8].AsString, OfClass) then
      begin
        var B: TDfmBinding:= Default(TDfmBinding);
        B.FilePath:= Q.Fields[0].AsString;
        B.Line:= Q.Fields[1].AsInteger;
        B.Col:= Q.Fields[2].AsInteger;
        B.ObjectName:= Q.Fields[3].AsString;
        B.ObjectClass:= Q.Fields[4].AsString;
        B.PropName:= Q.Fields[5].AsString;
        B.ValueText:= Q.Fields[6].AsString;
        B.TargetDfm:= B.FilePath;
        B.TargetRoot:= Q.Fields[7].AsString;
        B.TargetName:= B.ValueText;
        B.IsEvent:= True;
        Result:= Result + [B];
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ The mark of a binding in its text row: 'event-binding' for an event, else 'dfm'. }
function DfmBindingMark(const pBinding: TDfmBinding): string;
begin
  Result:= if pBinding.IsEvent then DFM_EVENT_KIND else DFM_ROW_CONFIDENCE;
end;

function DfmBindingText(const pBinding: TDfmBinding): string;
begin
  Result:= Format('%s.%s.%s = %s  (%s:%d)  [%s]', [TPath.GetFileNameWithoutExtension(pBinding.FilePath), pBinding.ObjectName,
    pBinding.PropName, pBinding.ValueText, pBinding.FilePath, pBinding.Line, DfmBindingMark(pBinding)]);
end;

function DfmBindingFiles(const pBindings: TArray<TDfmBinding>): TArray<string>;
begin
  Result:= nil;
  for var B: TDfmBinding in pBindings do
    if IndexText(B.FilePath, Result) < 0 then Result:= Result + [B.FilePath];
end;

function DfmBindingJson(const pBinding: TDfmBinding): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('file', pBinding.FilePath);
  Result.AddPair('line', TJSONNumber.Create(pBinding.Line));
  Result.AddPair('col', TJSONNumber.Create(pBinding.Col));
  Result.AddPair('object', pBinding.ObjectName);
  Result.AddPair('class', pBinding.ObjectClass);
  Result.AddPair('property', pBinding.PropName);
  Result.AddPair('value', pBinding.ValueText);
  Result.AddPair('target_dfm', pBinding.TargetDfm);
  Result.AddPair('cross_file', TJSONBool.Create(pBinding.CrossFile));
end;

end.
