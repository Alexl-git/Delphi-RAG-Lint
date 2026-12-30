unit DRagLint.Refactor.DeleteComponent;

{ drag-lint 2.13: safe-delete of a component of a form. The field of the form class and the object of the form file are one thing: with the field gone
  and the object left, the form does not load (EClassNotFound) when no other field has that class. This unit adds the object to the plan, or says why
  the component must stay. Nothing is written here. }

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.TextEdit;

/// <summary>Adds the object of the form file to the plan that deletes a field of a form class.</summary>
/// <param name="pStore">The project index: it names the other form files and the forms that inherit.</param>
/// <param name="pQName">The qualified name of the field, `Unit.TForm.Name`.</param>
/// <param name="pEdits">The plan for the unit. The deletion of the object is added; unchanged when the field is no component of a form.</param>
/// <returns>'' when the plan is good, else the reason to delete nothing: child components, a form or frame that inherits the component, a property that
/// links to it, a declaration or an object that shares its line, a binary form file, or an object of a form file that was named in place of the
/// field.</returns>
/// <remarks>The form files are read from disk, not from the index. Forms that the index does not hold are not known.</remarks>
function AddFormObject(const pStore: ISymbolStore; const pQName: string; var pEdits: TArray<TTextEdit>): string;

/// <summary>Is a component of a form needed by another form file: one that inherits it, holds it in a frame, or names it as `Form1.Panel1`?</summary>
/// <param name="pStore">The project index: it names the other form files.</param>
/// <param name="pFormFile">The form file of the component.</param>
/// <param name="pClass">The class of the form.</param>
/// <param name="pRoot">The name of the form.</param>
/// <param name="pName">The component.</param>
/// <returns>'' or a sentence with the first form file that needs it.</returns>
function NeededElsewhere(const pStore: ISymbolStore; const pFormFile, pClass, pRoot, pName: string): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param,
  DRagLint.Core.DelphiName,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.Sql.WideBind,
  DRagLint.Storage.SQLite;

const
  FORM_FILES: array[0..1] of string = ('.dfm', '.fmx');
  KIND_INLINE = 'inline';
  KIND_INHERITED = 'inherited';
  LINE_FEED = 10;
  { every class that inherits from a class, itself included, and the form files that hold one of them }
  RELATED_SQL = 'WITH RECURSIVE d(id, name) AS (SELECT 0, :n UNION SELECT s.id, s.name FROM d JOIN type_ancestors a ON a.ancestor_name = d.name COLLATE NOCASE ' +
    'JOIN symbols s ON s.id = a.symbol_id) SELECT DISTINCT f.path FROM dfm_objects o JOIN files f ON f.id = o.file_id ' +
    'WHERE LOWER(o.class_name) IN (SELECT LOWER(name) FROM d) ORDER BY f.path';
  FORMS_SQL = 'SELECT DISTINCT f.path FROM dfm_objects o JOIN files f ON f.id = o.file_id ORDER BY f.path';

function LineOf(const pBytes: TBytes; pPos: Integer): Integer;
begin
  Result:= 1;
  for var Index:= 0 to pPos - 1 do
    if pBytes[Index] = LINE_FEED then
      Inc(Result);
end;

function IsForm(const pPath: string): Boolean;
begin
  Result:= MatchText(TPath.GetExtension(pPath), FORM_FILES);
end;

function FormFileOf(const pUnitPath: string): string;
begin
  for var Extension in FORM_FILES do
  begin
    Result:= TPath.ChangeExtension(pUnitPath, Extension);
    if TFile.Exists(Result) then
      Exit;
  end;
  Result:= '';
end;

function PathsOf(const pStore: ISymbolStore; const pSql, pClass: string): TArray<string>;
begin
  Result:= nil;
  var Query:= TFDQuery.Create(nil);
  try
    Query.Connection:= (pStore as TSQLiteSymbolStore).GetConnection;
    Query.SQL.Text:= pSql;
    if pClass <> '' then
      BindText(Query.ParamByName('n'), pClass);
    Query.Open;
    while not Query.Eof do
    begin
      Result:= Result + [Query.Fields[0].AsString];
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ The component of the form itself: an object inside a frame belongs to the frame. -1 = none. }
function OwnObject(pForm: TDfmDocument; const pName: string): Integer;
begin
  for Result:= 1 to High(pForm.Objects) do
    if SameText(pForm.Objects[Result].Name, pName) then
    begin
      var Outer:= pForm.Objects[Result].Parent;
      while (Outer > 0) and (pForm.Objects[Outer].Kind <> KIND_INLINE) do
        Outer:= pForm.Objects[Outer].Parent;
      if Outer <= 0 then
        Exit;
    end;
  Result:= -1;
end;

function ChildrenOf(pForm: TDfmDocument; pObject: Integer): Integer;
begin
  Result:= 0;
  for var Child in pForm.Objects do
    if Child.Parent = pObject then
      Inc(Result);
end;

{ A form that inherits from the class, or that has it as a frame. }
function RelatedNeeds(pForm: TDfmDocument; const pPath, pName: string): string;
begin
  for var Item in pForm.Objects do
    if (Item.Kind = KIND_INHERITED) and SameText(Item.Name, pName) then
      Exit(Format('%s inherits it', [pPath]));
  var Links:= pForm.ReferencesTo(pName);
  Result:= if Links = nil then '' else Format('%s of %s names it', [Links[0], pPath]);
end;

{ '' or the first form file, other than its own, that needs the component. pRoot = name of the form, for `Partner = MainForm.Name` elsewhere. }
function NeededElsewhere(const pStore: ISymbolStore; const pFormFile, pClass, pRoot, pName: string): string;
begin
  var Roots: TArray<string>:= [pRoot];
  for var Related in PathsOf(pStore, RELATED_SQL, pClass) do
    if IsForm(Related) and not SameText(Related, pFormFile) and TFile.Exists(Related) then
    begin
      var Form:= TDfmDocument.CreateAny(TSourceFile.ReadAllBytes(Related), Related);
      try
        Result:= RelatedNeeds(Form, Related, pName);
        if Result <> '' then
          Exit;
        Roots:= Roots + [Form.Objects[0].Name];
      finally
        Form.Free;
      end;
    end;
  var Link:= TNameRegEx.Create('\b(' + string.Join('|', Roots) + ')\.' + pName + '\b', [roIgnoreCase]);
  for var Other in PathsOf(pStore, FORMS_SQL, '') do
    if not SameText(Other, pFormFile) and TFile.Exists(Other) then
    begin
      { also in a binary form file a name stands as plain text }
      var Text:= TSourceFile.DecodeText(TSourceFile.ReadAllBytes(Other), Other);
      if ContainsText(Text, '.' + pName) and Link.IsMatch(Text) then
        Exit(Format('%s names it', [Other]));
    end;
  Result:= '';
end;

{ '' when the field stands alone on its lines, among the components of the class. }
function FieldNeeds(const pUnitPath, pClass, pName: string): string;
begin
  var Source:= TDfmUnitDocument.Create(TSourceFile.ReadAllBytes(pUnitPath), pUnitPath);
  try
    if IndexOfDecl(Source.Declarations(pClass), pName) < 0 then
      Exit(Format('%s does not declare it among the components of %s', [pUnitPath, pClass]));
    Source.RemoveField(pClass, pName); { raises when other text is on its lines; the document is not written }
    Result:= '';
  finally
    Source.Free;
  end;
end;

function ObjectNeeds(pForm: TDfmDocument; pObject: Integer; const pFormFile: string): string;
begin
  var Item:= pForm.Objects[pObject];
  if pForm.IsBinary then
    Exit(Format('%s is a binary form file; save it as text first', [pFormFile]));
  if Item.Kind = KIND_INHERITED then
    Exit(Format('%s inherits it from another form', [pFormFile]));
  var Children:= ChildrenOf(pForm, pObject);
  if Children > 0 then
    Exit(Format('it holds %d child component(s) in %s', [Children, pFormFile]));
  var Links:= pForm.ReferencesTo(Item.Name);
  if Links <> nil then
    Exit(Format('%s of %s names it', [Links[0], pFormFile]));
  pForm.RemoveObject(pObject); { raises when other text is on its lines; the document is not written }
  Result:= '';
end;

function ObjectEdit(const pFormFile, pQName: string; const pBytes: TBytes; const pObject: TDfmwObject): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath:= pFormFile;
  Result.Kind:= tekDeleteLines;
  Result.Line:= LineOf(pBytes, pObject.Start);
  Result.EndLine:= LineOf(pBytes, pObject.Finish - 1);
  Result.ExpectLine:= Result.Line;
  Result.ExpectText:= pObject.Name;
  Result.AtomGroup:= 'safe-delete:' + pQName;
end;

{ The plan for one form file. pReason as the answer of AddFormObject. }
function PlanObject(const pStore: ISymbolStore; const pQName, pUnitPath, pFormFile: string; out pReason: string): TArray<TTextEdit>;
begin
  Result:= nil;
  pReason:= '';
  var Parts:= pQName.Split(['.']);
  if Length(Parts) < 2 then
    Exit;
  var Name:= Parts[High(Parts)];
  var ClassOfForm:= Parts[High(Parts) - 1];
  var Bytes:= TSourceFile.ReadAllBytes(pFormFile);
  var Form:= TDfmDocument.CreateAny(Bytes, pFormFile);
  try
    if (Form.Objects = nil) or not SameText(Form.Objects[0].ObjClass, ClassOfForm) then
      Exit;
    var Found:= OwnObject(Form, Name);
    if Found < 0 then
      Exit; { a field without an object: only the unit has it }
    pReason:= ObjectNeeds(Form, Found, pFormFile);
    if pReason = '' then
      pReason:= FieldNeeds(pUnitPath, ClassOfForm, Name);
    if pReason = '' then
      pReason:= NeededElsewhere(pStore, pFormFile, ClassOfForm, Form.Objects[0].Name, Name);
    if pReason = '' then
      Result:= [ObjectEdit(pFormFile, pQName, Bytes, Form.Objects[Found])];
  finally
    Form.Free;
  end;
end;

function AddFormObject(const pStore: ISymbolStore; const pQName: string; var pEdits: TArray<TTextEdit>): string;
begin
  Result:= '';
  if pEdits = nil then
    Exit;
  var UnitPath:= pEdits[0].FilePath;
  if IsForm(UnitPath) then
    Exit(Format('"%s" is the object of a form file; name the field of the form class (Unit.TForm.Name), then both go together', [pQName]));
  var FormFile:= FormFileOf(UnitPath);
  if (FormFile = '') or ((pStore as TObject) is not TSQLiteSymbolStore) then
    Exit;
  var Reason: string;
  try
    pEdits:= pEdits + PlanObject(pStore, pQName, UnitPath, FormFile, Reason);
  except
    on E: EDfmWriteError do
      Reason:= E.Message;
  end;
  if Reason <> '' then
    Result:= Format('"%s" is a component of a form, and it cannot go: %s -- refusing to delete', [pQName, Reason]);
end;

end.
